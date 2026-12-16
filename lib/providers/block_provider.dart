import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Lightweight profile info displayed in the Blocked Users management modal.
class BlockedUserProfile {
  final String userId;
  final String fullName;
  final String avatarUrl;

  const BlockedUserProfile({
    required this.userId,
    required this.fullName,
    this.avatarUrl = '',
  });
}

typedef FetchBlockedIdsCallback = Future<Set<String>> Function(String userId);
typedef MutateBlockCallback = Future<void> Function(
  String blockerId,
  String blockedId,
);
typedef FetchBlockedProfilesCallback = Future<List<BlockedUserProfile>> Function(
  Set<String> blockedIds,
);

/// Manages blocked user IDs for App Store (Guideline 1.2) and Google Play UGC
/// compliance, with optimistic UI updates, rollback on DB failure, and automatic
/// auth-session sync.
class BlockProvider extends ChangeNotifier {
  final Set<String> _blockedUserIds = <String>{};
  bool _isLoading = false;
  String? _lastError;
  String? _syncedUserId;

  final String? Function()? _currentUserIdOverride;
  final FetchBlockedIdsCallback? _fetchBlockedIdsOverride;
  final MutateBlockCallback? _insertBlockOverride;
  final MutateBlockCallback? _deleteBlockOverride;
  final FetchBlockedProfilesCallback? _fetchProfilesOverride;
  ValueChanged<Set<String>>? onBlockedIdsChanged;

  BlockProvider({
    String? Function()? currentUserIdFn,
    FetchBlockedIdsCallback? fetchBlockedIdsFn,
    MutateBlockCallback? insertBlockFn,
    MutateBlockCallback? deleteBlockFn,
    FetchBlockedProfilesCallback? fetchProfilesFn,
    this.onBlockedIdsChanged,
  })  : _currentUserIdOverride = currentUserIdFn,
        _fetchBlockedIdsOverride = fetchBlockedIdsFn,
        _insertBlockOverride = insertBlockFn,
        _deleteBlockOverride = deleteBlockFn,
        _fetchProfilesOverride = fetchProfilesFn;

  Set<String> get blockedUserIds => Set<String>.unmodifiable(_blockedUserIds);
  bool get isLoading => _isLoading;
  String? get lastError => _lastError;

  bool isBlocked(String? userId) {
    if (userId == null || userId.trim().isEmpty) return false;
    return _blockedUserIds.contains(userId.trim());
  }

  String? _resolveCurrentUserId([String? explicitUserId]) {
    if (explicitUserId != null && explicitUserId.trim().isNotEmpty) {
      return explicitUserId.trim();
    }
    if (_syncedUserId != null && _syncedUserId!.isNotEmpty) {
      return _syncedUserId;
    }
    if (_currentUserIdOverride != null) {
      return _currentUserIdOverride!()?.trim();
    }
    try {
      return Supabase.instance.client.auth.currentUser?.id;
    } catch (_) {
      return null;
    }
  }

  void _emitBlockedIds() {
    onBlockedIdsChanged?.call(Set<String>.unmodifiable(_blockedUserIds));
  }

  /// Syncs automatically with [AuthProvider] login/logout transitions so
  /// switching accounts never leaks cached blocked IDs.
  void syncAuthUser(String? userId) {
    final normalized =
        (userId != null && userId.trim().isNotEmpty) ? userId.trim() : null;
    if (normalized == null) {
      final hadState =
          _syncedUserId != null || _blockedUserIds.isNotEmpty || _isLoading;
      _syncedUserId = null;
      _lastError = null;
      _blockedUserIds.clear();
      _isLoading = false;
      _emitBlockedIds();
      if (hadState) {
        notifyListeners();
      }
      return;
    }

    if (normalized == _syncedUserId) return;

    _syncedUserId = normalized;
    _lastError = null;

    // Clear previous user's set immediately before loading the new account.
    _blockedUserIds.clear();
    _emitBlockedIds();
    Future.microtask(() => loadBlockedUsers(userId: normalized));
  }

  /// Clears all local state (called on sign-out).
  void reset() {
    _syncedUserId = null;
    _isLoading = false;
    _lastError = null;
    _blockedUserIds.clear();
    _emitBlockedIds();
    notifyListeners();
  }

  /// Fetches `blocked_id` rows for the current authenticated user.
  Future<void> loadBlockedUsers({String? userId}) async {
    final uid = _resolveCurrentUserId(userId);
    if (uid == null || uid.isEmpty) {
      if (_blockedUserIds.isNotEmpty) {
        _blockedUserIds.clear();
        _emitBlockedIds();
        notifyListeners();
      }
      return;
    }

    _isLoading = true;
    _lastError = null;
    notifyListeners();

    try {
      Set<String> fetched;
      if (_fetchBlockedIdsOverride != null) {
        fetched = await _fetchBlockedIdsOverride!(uid);
      } else {
        final rows = await Supabase.instance.client
            .from('user_blocks')
            .select('blocked_id')
            .eq('blocker_id', uid);
        fetched = (rows as List)
            .map((r) => r['blocked_id']?.toString().trim() ?? '')
            .where((id) => id.isNotEmpty && id != uid)
            .toSet();
      }

      // Guard against stale async completion after account switch/sign-out.
      if (_syncedUserId != null && _syncedUserId != uid) return;

      _blockedUserIds
        ..clear()
        ..addAll(fetched);
      _isLoading = false;
      _emitBlockedIds();
      notifyListeners();
    } catch (e) {
      debugPrint('[BlockProvider] loadBlockedUsers error: $e');
      _isLoading = false;
      _lastError = 'Could not load blocked users.';
      notifyListeners();
    }
  }

  static bool isDuplicateBlockError(Object error) {
    if (error is PostgrestException) {
      if (error.code == '23505') return true;
      final lower = error.message.toLowerCase();
      if (lower.contains('duplicate key') || lower.contains('unique')) {
        return true;
      }
    }
    final text = error.toString().toLowerCase();
    return text.contains('23505') ||
        text.contains('duplicate key') ||
        text.contains('user_blocks_unique_pair');
  }

  static bool isRlsBlockedChatError(Object error) {
    if (error is PostgrestException) {
      if (error.code == '42501') return true;
      final lower = error.message.toLowerCase();
      if (lower.contains('row-level security') ||
          lower.contains('violates row-level security policy')) {
        return true;
      }
    }
    final text = error.toString().toLowerCase();
    return text.contains('42501') ||
        text.contains('row-level security') ||
        text.contains('is_blocked_between');
  }

  /// Optimistically blocks [targetUserId] so content vanishes immediately,
  /// then persists to `public.user_blocks` (rolling back on failure).
  Future<bool> blockUser(String targetUserId, {String? currentUserId}) async {
    final target = targetUserId.trim();
    final uid = _resolveCurrentUserId(currentUserId);

    if (target.isEmpty) {
      _lastError = 'Invalid user selected.';
      notifyListeners();
      return false;
    }
    if (uid == null || uid.isEmpty) {
      _lastError = 'Please log in to block a user.';
      notifyListeners();
      return false;
    }
    if (target == uid) {
      _lastError = 'You cannot block yourself.';
      notifyListeners();
      return false;
    }
    if (_blockedUserIds.contains(target)) {
      _lastError = null;
      return true;
    }

    // Optimistic addition: listings & chats vanish immediately.
    _syncedUserId ??= uid;
    _lastError = null;
    _blockedUserIds.add(target);
    _emitBlockedIds();
    notifyListeners();

    try {
      if (_insertBlockOverride != null) {
        await _insertBlockOverride!(uid, target);
      } else {
        await Supabase.instance.client.from('user_blocks').insert({
          'blocker_id': uid,
          'blocked_id': target,
        });
      }
      return true;
    } catch (e) {
      if (isDuplicateBlockError(e)) {
        return true;
      }
      debugPrint('[BlockProvider] blockUser error: $e');
      _blockedUserIds.remove(target);
      _lastError = 'Unable to block this user right now. Please try again.';
      _emitBlockedIds();
      notifyListeners();
      return false;
    }
  }

  /// Unblocks [targetUserId] from `public.user_blocks` and restores content.
  Future<bool> unblockUser(String targetUserId, {String? currentUserId}) async {
    final target = targetUserId.trim();
    final uid = _resolveCurrentUserId(currentUserId);

    if (target.isEmpty || uid == null || uid.isEmpty) return false;
    final wasPresent = _blockedUserIds.remove(target);
    _lastError = null;
    if (wasPresent) {
      _emitBlockedIds();
      notifyListeners();
    }

    try {
      if (_deleteBlockOverride != null) {
        await _deleteBlockOverride!(uid, target);
      } else {
        await Supabase.instance.client
            .from('user_blocks')
            .delete()
            .eq('blocker_id', uid)
            .eq('blocked_id', target);
      }
      return true;
    } catch (e) {
      debugPrint('[BlockProvider] unblockUser error: $e');
      if (wasPresent) {
        _blockedUserIds.add(target);
        _emitBlockedIds();
      }
      _lastError = 'Unable to unblock this user right now. Please try again.';
      notifyListeners();
      return false;
    }
  }

  /// Returns lightweight display info for all currently blocked user IDs.
  Future<List<BlockedUserProfile>> fetchBlockedProfiles() async {
    if (_blockedUserIds.isEmpty) return const <BlockedUserProfile>[];
    final idsSnapshot = Set<String>.from(_blockedUserIds);

    if (_fetchProfilesOverride != null) {
      return _fetchProfilesOverride!(idsSnapshot);
    }

    final Map<String, BlockedUserProfile> resolved = {};
    try {
      final rows = await Supabase.instance.client
          .from('profiles')
          .select('id, full_name, email, avatar_url')
          .inFilter('id', idsSnapshot.toList());

      for (final row in (rows as List)) {
        final id = row['id']?.toString().trim() ?? '';
        if (id.isEmpty) continue;
        final rawName = row['full_name']?.toString().trim() ?? '';
        final rawEmail = row['email']?.toString().trim() ?? '';
        final avatar = row['avatar_url']?.toString().trim() ?? '';

        final displayName = (rawName.isNotEmpty && rawName.toLowerCase() != 'null')
            ? rawName
            : (rawEmail.isNotEmpty ? rawEmail.split('@').first : 'Member');

        resolved[id] = BlockedUserProfile(
          userId: id,
          fullName: displayName,
          avatarUrl: avatar,
        );
      }
    } catch (e) {
      debugPrint('[BlockProvider] fetchBlockedProfiles error: $e');
    }

    final list = idsSnapshot.map((id) {
      if (resolved.containsKey(id)) return resolved[id]!;
      final shortId = id.length > 6 ? id.substring(0, 6) : id;
      return BlockedUserProfile(
        userId: id,
        fullName: 'Member ($shortId)',
      );
    }).toList();

    list.sort(
      (a, b) => a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase()),
    );
    return list;
  }
}
