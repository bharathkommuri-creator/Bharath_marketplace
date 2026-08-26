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
    String currentUserName = '', // kept for backward compat (unused)
    List<String> userOwnedListingIds = const [],
  }) async {
    _currentUserId = currentUserId;
    _userOwnedListingIds = userOwnedListingIds;

    if (_initialized) {
      await _fetchInitialUnreads();
      return;
    }
    _initialized = true;

    _prefs = await SharedPreferences.getInstance();
    _loadLastSeen();
    await _fetchInitialUnreads();
    _subscribeRealtime();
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
      // Supabase RLS ensures only messages in threads the user owns are returned
      final rows = await _db
          .from(_table)
          .select('thread_id, ad_id, sender_id, created_at')
          .order('created_at', ascending: false);

      _activeThreadIds.clear();

      // Group the latest message timestamp per thread
      final Map<String, DateTime> latestPerThread = {};
      for (final row in rows) {
        final threadId = row['thread_id']?.toString() ?? '';
        final adId = row['ad_id']?.toString() ?? '';
        if (threadId.isEmpty) continue;

        final senderId = row['sender_id']?.toString() ?? '';
        final buyerId = threadId.contains('_') ? threadId.split('_').last : '';

        // Determine if the current user is in this thread
        final isBuyer = buyerId == _currentUserId;
        final isSeller = _userOwnedListingIds.contains(adId);
        final isSender = senderId == _currentUserId;

        if (isBuyer || isSeller || isSender) {
          _activeThreadIds.add(threadId);
        }

        final createdAt = DateTime.tryParse(row['created_at']?.toString() ?? '') ?? DateTime(2000);
        if (!latestPerThread.containsKey(threadId)) {
          latestPerThread[threadId] = createdAt;
        }
      }

      final Map<String, int> counts = {};
      for (final entry in latestPerThread.entries) {
        final threadId = entry.key;
        final latestMsg = entry.value;

        if (!_activeThreadIds.contains(threadId)) continue;

        if (_lastSeen.containsKey(threadId)) {
          final lastSeen = _lastSeen[threadId]!;
          if (latestMsg.isAfter(lastSeen)) {
            final unreadCount = rows.where((r) {
              if (r['thread_id']?.toString() != threadId) return false;
              final ts = DateTime.tryParse(r['created_at']?.toString() ?? '') ?? DateTime(2000);
              return ts.isAfter(lastSeen);
            }).length;
            counts[threadId] = unreadCount;
          }
        } else {
          final now = DateTime.now();
          _lastSeen[threadId] = now;
          await _prefs?.setString(_prefPrefix + threadId, now.toIso8601String());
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
    _channel = _db
        .channel('private_chat_notifications')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: _table,
          callback: (payload) {
            final newRow = payload.newRecord;
            final threadId = newRow['thread_id']?.toString() ?? '';
            final adId = newRow['ad_id']?.toString() ?? '';
            if (threadId.isEmpty) return;

            final senderId = newRow['sender_id']?.toString() ?? '';
            final buyerId = threadId.contains('_') ? threadId.split('_').last : '';

            final isBuyer = buyerId == _currentUserId;
            final isSeller = _userOwnedListingIds.contains(adId);
            final isSender = senderId == _currentUserId;

            if (isBuyer || isSeller || isSender) {
              _activeThreadIds.add(threadId);
            }

            // Only count as unread if not from the current user
            if ((isBuyer || isSeller) && senderId != _currentUserId) {
              final lastSeen = _lastSeen[threadId] ?? DateTime(2000);
              final createdAt = DateTime.tryParse(newRow['created_at']?.toString() ?? '') ?? DateTime.now();
              if (createdAt.isAfter(lastSeen)) {
                _unreadCounts[threadId] = (_unreadCounts[threadId] ?? 0) + 1;
              }
            }
            notifyListeners();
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
