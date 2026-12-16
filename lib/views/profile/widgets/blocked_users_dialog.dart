import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../providers/block_provider.dart';
import '../../../theme/app_theme.dart';

/// Responsive Blocked Users management modal allowing 1-tap unblocking.
class BlockedUsersDialog extends StatefulWidget {
  final bool isBottomSheet;

  const BlockedUsersDialog({
    super.key,
    this.isBottomSheet = false,
  });

  static Future<void> show(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 600;
    if (isWide) {
      return showDialog<void>(
        context: context,
        builder: (_) => Dialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 500,
              maxHeight: MediaQuery.sizeOf(context).height * 0.78,
            ),
            child: const BlockedUsersDialog(isBottomSheet: false),
          ),
        ),
      );
    }

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        final maxSheetHeight = MediaQuery.sizeOf(sheetCtx).height * 0.84;
        return Container(
          constraints: BoxConstraints(maxHeight: maxSheetHeight),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          clipBehavior: Clip.antiAlias,
          child: const BlockedUsersDialog(isBottomSheet: true),
        );
      },
    );
  }

  @override
  State<BlockedUsersDialog> createState() => _BlockedUsersDialogState();
}

class _BlockedUsersDialogState extends State<BlockedUsersDialog> {
  List<BlockedUserProfile> _profiles = const <BlockedUserProfile>[];
  bool _isLoading = true;
  final Set<String> _unblockingIds = <String>{};

  @override
  void initState() {
    super.initState();
    _loadProfiles();
  }

  Future<void> _loadProfiles() async {
    final blockProvider = Provider.of<BlockProvider?>(context, listen: false);
    if (blockProvider == null || blockProvider.blockedUserIds.isEmpty) {
      if (mounted) {
        setState(() {
          _profiles = const <BlockedUserProfile>[];
          _isLoading = false;
        });
      }
      return;
    }

    setState(() => _isLoading = true);
    final loaded = await blockProvider.fetchBlockedProfiles();
    if (!mounted) return;
    setState(() {
      _profiles = loaded;
      _isLoading = false;
    });
  }

  Future<void> _handleUnblock(BlockedUserProfile profile) async {
    final blockProvider = Provider.of<BlockProvider?>(context, listen: false);
    if (blockProvider == null) return;

    setState(() => _unblockingIds.add(profile.userId));
    final ok = await blockProvider.unblockUser(profile.userId);
    if (!mounted) return;

    setState(() {
      _unblockingIds.remove(profile.userId);
      if (ok) {
        _profiles = _profiles
            .where((p) => p.userId != profile.userId)
            .toList();
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? '${profile.fullName} has been unblocked.'
              : (blockProvider.lastError ??
                  'Unable to unblock user right now.'),
        ),
        backgroundColor: ok ? AppTheme.primaryGreen : Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final blockProvider = Provider.of<BlockProvider?>(context);
    final blockedSet = blockProvider?.blockedUserIds ?? const <String>{};
    final visibleProfiles = _profiles
        .where((p) => blockedSet.contains(p.userId))
        .toList();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.isBottomSheet)
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.only(top: 10, bottom: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFCBD5E1),
              borderRadius: BorderRadius.circular(2),
            ),
          ),

        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 12, 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.block_rounded,
                  color: Colors.red.shade700,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Blocked Users',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textDark,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Unblocking restores their listings and private chats',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(
                  Icons.close_rounded,
                  color: AppTheme.textMuted,
                  size: 20,
                ),
              ),
            ],
          ),
        ),

        const Divider(height: 1, color: Color(0xFFE2E8F0)),

        Flexible(
          child: _isLoading
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(
                    child: CircularProgressIndicator(
                      color: AppTheme.primaryGreen,
                      strokeWidth: 2.5,
                    ),
                  ),
                )
              : visibleProfiles.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 40,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: const BoxDecoration(
                              color: AppTheme.lightMintBg,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.verified_user_outlined,
                              size: 30,
                              color: AppTheme.primaryGreen,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            "You haven't blocked anyone.",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textDark,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Members you block from a listing, profile, or chat will appear here.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppTheme.textMuted,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.all(16),
                      itemCount: visibleProfiles.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, idx) {
                        final item = visibleProfiles[idx];
                        final isBusy = _unblockingIds.contains(item.userId);
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Row(
                            children: [
                              _buildAvatar(item),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  item.fullName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textDark,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              OutlinedButton(
                                onPressed:
                                    isBusy ? null : () => _handleUnblock(item),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppTheme.primaryGreen,
                                  side: const BorderSide(
                                    color: AppTheme.primaryGreen,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                child: isBusy
                                    ? const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppTheme.primaryGreen,
                                        ),
                                      )
                                    : const Text(
                                        'Unblock',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }

  Widget _buildAvatar(BlockedUserProfile item) {
    final initial =
        item.fullName.isNotEmpty ? item.fullName[0].toUpperCase() : '?';
    if (item.avatarUrl.isNotEmpty) {
      return ClipOval(
        child: Image.network(
          item.avatarUrl,
          width: 40,
          height: 40,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _initialsCircle(initial),
        ),
      );
    }
    return _initialsCircle(initial);
  }

  Widget _initialsCircle(String initial) {
    return CircleAvatar(
      radius: 20,
      backgroundColor: AppTheme.lightMintBg,
      child: Text(
        initial,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w800,
          color: AppTheme.primaryGreen,
        ),
      ),
    );
  }
}
