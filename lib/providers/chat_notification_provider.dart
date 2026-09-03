import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Tracks unread message counts per private thread for the logged-in user.
///
/// Uses Supabase Realtime to listen for new messages in threads where
/// the current user is either the buyer or the seller (via RLS).
///
/// Keyed by [threadId] = "{listingId}_{buyerId}" — the private conversation scope.
class ChatNotificationProvider extends ChangeNotifier {
  static final _db = Supabase.instance.client;
  static const _table = 'transfer_chats';
  static const _prefPrefix = 'chat_last_seen_';

  /// threadId → unread count
  final Map<String, int> _unreadCounts = {};

  /// threadId → last seen DateTime (persisted in SharedPreferences)
  final Map<String, DateTime> _lastSeen = {};

  /// Set of active threadIds involving this user (for showing badge on nav icon)
  final Set<String> _activeThreadIds = {};

  SharedPreferences? _prefs;
  RealtimeChannel? _channel;
  bool _initialized = false;
  String _currentUserId = '';
  List<String> _userOwnedListingIds = [];

  /// Total unread messages across all private threads.
  int get totalUnread => _unreadCounts.values.fold(0, (a, b) => a + b);

  /// Unread count for a specific thread (or listing).
  int unreadFor(String threadId) => _unreadCounts[threadId] ?? 0;

  /// Set of active thread IDs.
  Set<String> get activeThreadIds => _activeThreadIds;

  // Backward compat
  Set<String> get userChatListingIds => _activeThreadIds;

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
      _loadLastSeen();
      _subscribeRealtime();
    }

    await _syncUserOwnedListings();
    await _fetchInitialUnreads();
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

  Future<void> _fetchInitialUnreads() async {
    if (_currentUserId.isEmpty) return;
    try {
      await _syncUserOwnedListings();

      final rows = await _db
          .from(_table)
          .select('thread_id, ad_id, buyer_id, sender_id, created_at')
          .order('created_at', ascending: false);

      _activeThreadIds.clear();
      final Map<String, int> counts = {};

      for (final row in rows) {
        final threadId = row['thread_id']?.toString() ?? '';
        final adId = row['ad_id']?.toString() ?? '';
        if (threadId.isEmpty) continue;

        final senderId = row['sender_id']?.toString() ?? '';
        final buyerId = row['buyer_id']?.toString() ??
            (threadId.contains('_') ? threadId.split('_').last : '');

        final isBuyer = buyerId == _currentUserId || threadId.endsWith('_$_currentUserId');
        final isSeller = _userOwnedListingIds.contains(adId);
        final isSender = senderId == _currentUserId;

        if (isBuyer || isSeller || isSender) {
          _activeThreadIds.add(threadId);

          // Calculate unread only if message was from the OTHER party
          if (senderId != _currentUserId && (isBuyer || isSeller)) {
            final lastSeen = _lastSeen[threadId] ?? DateTime(2000);
            final createdAt = DateTime.tryParse(row['created_at']?.toString() ?? '') ?? DateTime(2000);

            if (createdAt.isAfter(lastSeen)) {
              counts[threadId] = (counts[threadId] ?? 0) + 1;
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
            final threadId = newRow['thread_id']?.toString() ?? '';
            final adId = newRow['ad_id']?.toString() ?? '';
            final senderId = newRow['sender_id']?.toString() ?? '';
            if (threadId.isEmpty) return;

            // Ignore messages sent by me
            if (senderId == _currentUserId) return;

            final buyerId = newRow['buyer_id']?.toString() ??
                (threadId.contains('_') ? threadId.split('_').last : '');

            var isBuyer = buyerId == _currentUserId || threadId.endsWith('_$_currentUserId');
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
              _activeThreadIds.add(threadId);
              final lastSeen = _lastSeen[threadId] ?? DateTime(2000);
              final createdAt = DateTime.tryParse(newRow['created_at']?.toString() ?? '') ?? DateTime.now();

              if (createdAt.isAfter(lastSeen)) {
                _unreadCounts[threadId] = (_unreadCounts[threadId] ?? 0) + 1;
                notifyListeners();
              }
            }
          },
        )
        .subscribe();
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
    _channel?.unsubscribe();
    super.dispose();
  }

  void reset() {
    _channel?.unsubscribe();
    _channel = null;
    _unreadCounts.clear();
    _lastSeen.clear();
    _activeThreadIds.clear();
    _initialized = false;
  }
}
