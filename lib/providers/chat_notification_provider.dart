import 'dart:async';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/in_app_notification_service.dart';
import '../services/push_notification_service.dart';

/// Tracks unread message counts per private thread for the logged-in user,
/// and triggers in-app heads-up notifications with sound/haptics when new
/// messages arrive.
///
/// Uses Supabase Realtime with a periodic 15-second polling fallback to ensure
/// mobile devices never miss notifications even on unstable mobile network connections.
///
/// Keyed by [threadId] = "{listingId}_{buyerId}" — the private conversation scope.
class ChatNotificationProvider extends ChangeNotifier {
  static final _db = Supabase.instance.client;
  static const _table = 'transfer_chats';
  static const _prefPrefix = 'chat_last_seen_';
  static const _prefNotifKey = 'notifications_enabled';

  /// threadId → unread count
  final Map<String, int> _unreadCounts = {};

  /// threadId → last seen DateTime (persisted in SharedPreferences)
  final Map<String, DateTime> _lastSeen = {};

  /// threadId → last notified message ID or timestamp (to prevent duplicate banners)
  final Set<String> _notifiedMessageIds = {};

  /// Set of active threadIds involving this user (for showing badge on nav icon)
  final Set<String> _activeThreadIds = {};

  /// threadId → known other participant userId (buyer or seller)
  final Map<String, String> _threadOtherUserIds = {};

  /// Currently blocked user IDs synced from [BlockProvider].
  Set<String> _blockedUserIds = const <String>{};

  SharedPreferences? _prefs;
  RealtimeChannel? _channel;
  Timer? _pollingTimer;
  bool _initialized = false;
  String _currentUserId = '';
  List<String> _userOwnedListingIds = [];

  /// Whether in-app notifications are enabled (persisted in SharedPreferences).
  bool _notificationsEnabled = true;

  /// The thread currently being viewed by the user (if any).
  /// Notifications for this thread will not show a floating banner to avoid distraction.
  String? _currentOpenThreadId;

  /// Total unread messages across all non-blocked private threads.
  int get totalUnread {
    int sum = 0;
    _unreadCounts.forEach((threadId, count) {
      if (!_isThreadBlocked(threadId)) {
        sum += count;
      }
    });
    return sum;
  }

  /// Unread count for a specific thread (returns 0 when the other user is blocked).
  int unreadFor(String threadId) {
    if (_isThreadBlocked(threadId)) return 0;
    return _unreadCounts[threadId] ?? 0;
  }

  /// Updates blocked user IDs so unread badges & banners exclude blocked users immediately.
  void setBlockedUserIds(Set<String> ids) {
    if (setEquals(_blockedUserIds, ids)) return;
    _blockedUserIds = Set<String>.unmodifiable(ids);
    notifyListeners();
  }

  bool _isThreadBlocked(String threadId) {
    if (_blockedUserIds.isEmpty) return false;
    final knownOther = _threadOtherUserIds[threadId];
    if (knownOther != null &&
        knownOther.isNotEmpty &&
        _blockedUserIds.contains(knownOther)) {
      return true;
    }
    if (threadId.contains('_')) {
      final buyerPart = threadId.split('_').last;
      if (buyerPart.isNotEmpty &&
          buyerPart != _currentUserId &&
          _blockedUserIds.contains(buyerPart)) {
        return true;
      }
    }
    return false;
  }

  /// Set of active thread IDs.
  Set<String> get activeThreadIds => _activeThreadIds;

  // Backward compat
  Set<String> get userChatListingIds => _activeThreadIds;

  /// Whether in-app notifications are currently enabled.
  bool get notificationsEnabled => _notificationsEnabled;

  /// Toggle notifications on/off. Persists choice, syncs mobile OS push state,
  /// and starts/stops polling.
  Future<void> setNotificationsEnabled(bool value) async {
    _notificationsEnabled = value;
    await _prefs?.setBool(_prefNotifKey, value);
    unawaited(PushNotificationService.syncNotificationsEnabled(value));
    if (value) {
      // Restart polling when turned on
      _startPollingTimer();
    } else {
      // Stop polling when turned off
      _pollingTimer?.cancel();
      _pollingTimer = null;
    }
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Lifecycle & Active Thread
  // ---------------------------------------------------------------------------

  /// Sets the currently active/open thread in view.
  void setCurrentOpenThread(String? threadId) {
    _currentOpenThreadId = threadId;
  }

  // ---------------------------------------------------------------------------
  // Init
  // ---------------------------------------------------------------------------

  Future<void> init(
    String currentUserId, {
    String currentUserName = '',
    List<String> userOwnedListingIds = const [],
  }) async {
    if (currentUserId.isEmpty) return;
    _currentUserId = currentUserId;
    _userOwnedListingIds = List<String>.from(userOwnedListingIds);

    if (!_initialized) {
      _initialized = true;
      _prefs = await SharedPreferences.getInstance();
      // Load persisted notifications setting (default: enabled)
      _notificationsEnabled = _prefs?.getBool(_prefNotifKey) ?? true;
      _loadLastSeen();
      _subscribeRealtime();
      if (_notificationsEnabled) _startPollingTimer();
    }

    await _syncUserOwnedListings();
    await _fetchInitialUnreads(isFirstLoad: true);
  }

  /// Periodic 15-second polling fallback to safeguard mobile WebSocket drops.
  void _startPollingTimer() {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 15), (_) async {
      if (_currentUserId.isNotEmpty && _initialized) {
        await _fetchInitialUnreads(isFirstLoad: false);
      }
    });
  }

  Future<void> _syncUserOwnedListings() async {
    if (_currentUserId.isEmpty) return;
    try {
      final rows = await _db
          .from('resale_listings')
          .select('id')
          .eq('seller_id', _currentUserId);
      final fetchedIds = (rows as List)
          .map((r) => r['id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toList();
      for (final id in fetchedIds) {
        if (!_userOwnedListingIds.contains(id)) {
          _userOwnedListingIds.add(id);
        }
      }
    } catch (e) {
      debugPrint('[ChatNotificationProvider] _syncUserOwnedListings error: $e');
    }
  }

  void _loadLastSeen() {
    final keys = _prefs?.getKeys() ?? {};
    for (final key in keys) {
      if (key.startsWith(_prefPrefix)) {
        final threadId = key.substring(_prefPrefix.length);
        final ts = _prefs?.getString(key);
        if (ts != null) {
          _lastSeen[threadId] = DateTime.tryParse(ts) ?? DateTime(2000);
        }
      }
    }
  }

  Future<void> _fetchInitialUnreads({bool isFirstLoad = true}) async {
    if (_currentUserId.isEmpty) return;
    try {
      await _syncUserOwnedListings();

      final rows = await _db
          .from(_table)
          .select('id, thread_id, ad_id, buyer_id, sender_id, sender_name, message, created_at')
          .order('created_at', ascending: false)
          .limit(100);

      _activeThreadIds.clear();
      final Map<String, int> counts = {};

      for (final row in rows) {
        final msgId = row['id']?.toString() ?? '';
        final threadId = row['thread_id']?.toString() ?? '';
        final adId = row['ad_id']?.toString() ?? '';
        if (threadId.isEmpty) continue;

        final senderId = row['sender_id']?.toString() ?? '';
        final senderName = row['sender_name']?.toString() ?? 'User';
        final messageText = row['message']?.toString() ?? 'Sent a message';
        final buyerId = row['buyer_id']?.toString() ??
            (threadId.contains('_') ? threadId.split('_').last : '');

        final isBuyer = buyerId == _currentUserId ||
            threadId.endsWith('_$_currentUserId') ||
            threadId.contains(_currentUserId);
        final isSeller = _userOwnedListingIds.contains(adId);
        final isSender = senderId == _currentUserId;

        if (isBuyer || isSeller || isSender) {
          if (isSeller && buyerId.isNotEmpty && buyerId != _currentUserId) {
            _threadOtherUserIds[threadId] = buyerId;
          } else if (senderId.isNotEmpty && senderId != _currentUserId) {
            _threadOtherUserIds[threadId] = senderId;
          }

          final threadBlocked =
              _isThreadBlocked(threadId) || _blockedUserIds.contains(senderId);

          if (!threadBlocked) {
            _activeThreadIds.add(threadId);
          }

          // Calculate unread only if message was from the OTHER party
          if (senderId != _currentUserId && (isBuyer || isSeller)) {
            final lastSeen = _lastSeen[threadId] ?? DateTime(2000);
            final createdAt = DateTime.tryParse(row['created_at']?.toString() ?? '') ?? DateTime(2000);

            if (createdAt.isAfter(lastSeen)) {
              counts[threadId] = (counts[threadId] ?? 0) + 1;

              // Suppress heads-up notifications for blocked users
              if (!threadBlocked &&
                  !isFirstLoad &&
                  msgId.isNotEmpty &&
                  !_notifiedMessageIds.contains(msgId)) {
                _notifiedMessageIds.add(msgId);
                _triggerInAppNotification(
                  senderName: senderName,
                  message: messageText,
                  threadId: threadId,
                  adId: adId,
                );
              }
            }
          }
        }
      }

      _unreadCounts.clear();
      _unreadCounts.addAll(counts);
      notifyListeners();
    } catch (e) {
      debugPrint('[ChatNotificationProvider] fetchInitialUnreads error: $e');
    }
  }

  void _subscribeRealtime() {
    _channel?.unsubscribe();
    _channel = _db
        .channel('public:transfer_chats_notifications')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: _table,
          callback: (payload) async {
            final newRow = payload.newRecord;
            final msgId = newRow['id']?.toString() ?? '';
            final threadId = newRow['thread_id']?.toString() ?? '';
            final adId = newRow['ad_id']?.toString() ?? '';
            final senderId = newRow['sender_id']?.toString() ?? '';
            final senderName = newRow['sender_name']?.toString() ?? 'User';
            final messageText = newRow['message']?.toString() ?? 'New message';

            if (threadId.isEmpty) return;

            // Ignore messages sent by current user
            if (senderId == _currentUserId) return;

            final buyerId = newRow['buyer_id']?.toString() ??
                (threadId.contains('_') ? threadId.split('_').last : '');

            var isBuyer = buyerId == _currentUserId ||
                threadId.endsWith('_$_currentUserId') ||
                threadId.contains(_currentUserId);
            var isSeller = _userOwnedListingIds.contains(adId);

            if (!isBuyer && !isSeller && adId.isNotEmpty) {
              // Double check if this listing belongs to current user
              try {
                final check = await _db
                    .from('resale_listings')
                    .select('id')
                    .eq('id', adId)
                    .eq('seller_id', _currentUserId)
                    .maybeSingle();
                if (check != null) {
                  _userOwnedListingIds.add(adId);
                  isSeller = true;
                }
              } catch (_) {}
            }

            if (isBuyer || isSeller) {
              if (isSeller && buyerId.isNotEmpty && buyerId != _currentUserId) {
                _threadOtherUserIds[threadId] = buyerId;
              } else if (senderId.isNotEmpty && senderId != _currentUserId) {
                _threadOtherUserIds[threadId] = senderId;
              }

              if (_isThreadBlocked(threadId) ||
                  _blockedUserIds.contains(senderId)) {
                return;
              }

              _activeThreadIds.add(threadId);
              final lastSeen = _lastSeen[threadId] ?? DateTime(2000);
              final createdAt = DateTime.tryParse(newRow['created_at']?.toString() ?? '') ?? DateTime.now();

              if (createdAt.isAfter(lastSeen)) {
                _unreadCounts[threadId] = (_unreadCounts[threadId] ?? 0) + 1;
                notifyListeners();

                if (msgId.isNotEmpty) {
                  _notifiedMessageIds.add(msgId);
                }

                // Trigger in-app notification banner
                _triggerInAppNotification(
                  senderName: senderName,
                  message: messageText,
                  threadId: threadId,
                  adId: adId,
                );
              }
            }
          },
        )
        .subscribe();
  }

  void _triggerInAppNotification({
    required String senderName,
    required String message,
    required String threadId,
    required String adId,
  }) {
    // Suppress if notifications are disabled by the user
    if (!_notificationsEnabled) return;
    // Suppress notification banner if user is currently inside this chat room
    if (_currentOpenThreadId == threadId) return;

    InAppNotificationService.showNotification(
      title: '💬 $senderName',
      body: message,
      adId: adId,
      threadId: threadId,
    );
  }

  /// Mark a thread as active (e.g. when user sends their first message).
  void addActiveChat(String threadId) {
    if (_activeThreadIds.add(threadId)) {
      notifyListeners();
    }
  }

  /// Remove a thread when all messages are deleted.
  void removeActiveChat(String threadId) {
    _activeThreadIds.remove(threadId);
    _unreadCounts.remove(threadId);
    notifyListeners();
  }

  /// Called when user opens a chat — resets unread count for that thread.
  Future<void> markAsRead(String threadId) async {
    final now = DateTime.now();
    _lastSeen[threadId] = now;
    _unreadCounts[threadId] = 0;
    await _prefs?.setString(_prefPrefix + threadId, now.toIso8601String());
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Cleanup
  // ---------------------------------------------------------------------------

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
    _channel?.unsubscribe();
    super.dispose();
  }

  void reset() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
    _channel?.unsubscribe();
    _channel = null;
    _unreadCounts.clear();
    _lastSeen.clear();
    _activeThreadIds.clear();
    _threadOtherUserIds.clear();
    _notifiedMessageIds.clear();
    _initialized = false;
    notifyListeners();
  }
}
