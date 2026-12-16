import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/resale_listing.dart';
import '../../models/profile.dart';
import '../../providers/auth_provider.dart';
import '../../providers/block_provider.dart';
import '../../providers/chat_notification_provider.dart';
import '../../providers/marketplace_provider.dart';
import '../../providers/navigation_provider.dart';
import '../../services/chat_service.dart';
import '../../theme/app_theme.dart';
import '../common/empty_state_card.dart';
import 'chat_detail_screen.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

/// A "conversation" card shown in the chat list.
class _ChatThread {
  final String threadId;
  final String adId;
  final String otherUserId;
  final String otherUserName; // buyer name for seller, seller name for buyer
  final String lastMessage;
  final DateTime lastMessageTime;
  final ResaleListing? listing;

  _ChatThread({
    required this.threadId,
    required this.adId,
    required this.otherUserId,
    required this.otherUserName,
    required this.lastMessage,
    required this.lastMessageTime,
    this.listing,
  });
}

class ChatsListScreen extends StatefulWidget {
  const ChatsListScreen({super.key});

  @override
  State<ChatsListScreen> createState() => _ChatsListScreenState();
}

class _ChatsListScreenState extends State<ChatsListScreen> {
  List<_ChatThread> _threads = [];
  bool _isLoading = true;
  RealtimeChannel? _realtimeChannel;

  @override
  void initState() {
    super.initState();
    _loadThreads();
    _subscribeToChatUpdates();
  }

  @override
  void dispose() {
    _realtimeChannel?.unsubscribe();
    super.dispose();
  }

  void _subscribeToChatUpdates() {
    try {
      _realtimeChannel = Supabase.instance.client
          .channel('public:transfer_chats')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'transfer_chats',
            callback: (payload) {
              if (mounted) _loadThreads();
            },
          )
          .subscribe();
    } catch (e) {
      debugPrint('[ChatsListScreen] Realtime subscription error: $e');
    }
  }

  Future<void> _loadThreads() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    final auth = context.read<AuthProvider>();
    final marketplace = context.read<MarketplaceProvider>();
    final profile = auth.currentProfile;
    if (profile == null) {
      setState(() => _isLoading = false);
      return;
    }

    final allListings = marketplace.allListings;

    // Collect all listing IDs owned by this user
    final Set<String> myListingIds = allListings
        .where((l) => l.sellerId == profile.id)
        .map((l) => l.id)
        .toSet();

    // Also query Supabase directly to ensure we don't miss any listings owned by this user
    try {
      final dbListings = await Supabase.instance.client
          .from('resale_listings')
          .select('id')
          .eq('seller_id', profile.id);
      for (final item in dbListings) {
        final id = item['id']?.toString() ?? '';
        if (id.isNotEmpty) myListingIds.add(id);
      }
    } catch (_) {}

    final rawThreads = await ChatService.getAllUserThreads(
      userId: profile.id,
      myListingIds: myListingIds.toList(),
    );

    // Resolve seller_id for any thread whose listing is not in the currently cached page
    final Map<String, String> adSellerMap = {
      for (final l in allListings)
        if (l.id.isNotEmpty && l.sellerId.isNotEmpty) l.id: l.sellerId,
    };
    final missingAdIds = rawThreads
        .map((r) => r['ad_id']?.toString() ?? '')
        .where((id) => id.isNotEmpty && !adSellerMap.containsKey(id))
        .toSet()
        .toList();
    if (missingAdIds.isNotEmpty) {
      try {
        final adRows = await Supabase.instance.client
            .from('resale_listings')
            .select('id, seller_id')
            .inFilter('id', missingAdIds);
        for (final r in adRows) {
          final id = r['id']?.toString() ?? '';
          final sid = r['seller_id']?.toString() ?? '';
          if (id.isNotEmpty && sid.isNotEmpty) {
            adSellerMap[id] = sid;
          }
        }
      } catch (_) {}
    }

    // Collect all other user IDs across all threads to batch-fetch their names from Supabase profiles
    final Set<String> userIdsToFetch = {};
    for (final row in rawThreads) {
      final threadId = row['thread_id']?.toString() ?? '';
      final adId = row['ad_id']?.toString() ?? '';
      final buyerId = row['buyer_id']?.toString() ??
          (threadId.contains('_') ? threadId.split('_').last : '');
      final senderId = row['sender_id']?.toString() ?? '';
      final sellerId = adSellerMap[adId] ?? '';

      if (buyerId.isNotEmpty && buyerId != profile.id) {
        userIdsToFetch.add(buyerId);
      }
      if (senderId.isNotEmpty && senderId != profile.id) {
        userIdsToFetch.add(senderId);
      }
      if (sellerId.isNotEmpty && sellerId != profile.id) {
        userIdsToFetch.add(sellerId);
      }
    }

    // Batch query profiles for names
    final Map<String, String> userNamesMap = {};
    if (userIdsToFetch.isNotEmpty) {
      try {
        final profileRows = await Supabase.instance.client
            .from('profiles')
            .select('id, full_name, email')
            .inFilter('id', userIdsToFetch.toList());
        for (final p in profileRows) {
          final pid = p['id']?.toString() ?? '';
          final name = p['full_name']?.toString() ?? '';
          final email = p['email']?.toString() ?? '';
          if (pid.isNotEmpty) {
            if (name.isNotEmpty && name.toLowerCase() != 'null') {
              userNamesMap[pid] = name;
            } else if (email.isNotEmpty) {
              userNamesMap[pid] = email.split('@').first;
            }
          }
        }
      } catch (e) {
        debugPrint('[ChatsListScreen] Batch profile fetch error: $e');
      }
    }

    // Also look up any sender_name in transfer_chats where sender_id != profile.id
    final Map<String, String> threadSenderNames = {};
    for (final row in rawThreads) {
      final threadId = row['thread_id']?.toString() ?? '';
      final senderId = row['sender_id']?.toString() ?? '';
      final senderName = row['sender_name']?.toString() ?? '';
      if (senderId != profile.id && senderName.isNotEmpty && senderName != 'Unknown' && senderName != 'null') {
        threadSenderNames[threadId] = senderName;
      }
    }

    // Map raw DB rows to _ChatThread objects
    final threads = rawThreads.map((row) {
      final adId = row['ad_id']?.toString() ?? '';
      final threadId = row['thread_id']?.toString() ?? '';
      final buyerId = row['buyer_id']?.toString() ??
          (threadId.contains('_') ? threadId.split('_').last : '');
      final lastMsg = row['message']?.toString() ?? '';
      final ts = DateTime.tryParse(row['created_at']?.toString() ?? '') ?? DateTime.now();

      final ResaleListing? listing = marketplace.findCachedListingById(adId);

      // Am I the seller of this listing?
      final isMeSeller = (listing != null && listing.sellerId == profile.id) ||
          myListingIds.contains(adId);

      String otherUser = '';
      if (isMeSeller) {
        // Current user is seller -> other user is the BUYER
        // 1. Check if buyerId matches a profile in userNamesMap
        if (buyerId.isNotEmpty && userNamesMap.containsKey(buyerId)) {
          otherUser = userNamesMap[buyerId]!;
        }
        // 2. Check if a sender name was stored in this thread
        else if (threadSenderNames.containsKey(threadId)) {
          otherUser = threadSenderNames[threadId]!;
        }
        // 3. Check if current row sender_id matches a profile
        else if (row['sender_id'] != profile.id && userNamesMap.containsKey(row['sender_id'])) {
          otherUser = userNamesMap[row['sender_id']]!;
        }
        // 4. Check row sender_name
        else if (row['sender_id'] != profile.id && (row['sender_name']?.toString().isNotEmpty ?? false)) {
          otherUser = row['sender_name'].toString();
        }
        // 5. Clean Fallback
        else {
          otherUser = buyerId.isNotEmpty && buyerId.length > 6
              ? 'Buyer (${buyerId.substring(0, 6)})'
              : 'Buyer';
        }
      } else {
        // Current user is buyer -> other user is the SELLER
        if (listing != null && listing.sellerName.isNotEmpty) {
          otherUser = listing.sellerName;
        } else if (userNamesMap.containsKey(row['sender_id'])) {
          otherUser = userNamesMap[row['sender_id']]!;
        } else if (threadSenderNames.containsKey(threadId)) {
          otherUser = threadSenderNames[threadId]!;
        } else {
          otherUser = 'Seller';
        }
      }

      final rowSenderId = row['sender_id']?.toString() ?? '';
      final resolvedSellerId =
          (listing != null && listing.sellerId.isNotEmpty)
              ? listing.sellerId
              : (adSellerMap[adId] ?? '');
      final String otherUserId;
      if (isMeSeller) {
        otherUserId = buyerId.isNotEmpty && buyerId != profile.id
            ? buyerId
            : (rowSenderId != profile.id ? rowSenderId : '');
      } else {
        otherUserId = resolvedSellerId.isNotEmpty
            ? resolvedSellerId
            : (rowSenderId != profile.id ? rowSenderId : '');
      }

      return _ChatThread(
        threadId: threadId,
        adId: adId,
        otherUserId: otherUserId,
        otherUserName: otherUser,
        lastMessage: lastMsg,
        lastMessageTime: ts,
        listing: listing,
      );
    }).where((t) => t.threadId.isNotEmpty).toList();

    // Sort by most recent
    threads.sort((a, b) => b.lastMessageTime.compareTo(a.lastMessageTime));

    if (mounted) {
      setState(() {
        _threads = threads;
        _isLoading = false;
      });
    }
  }

  String _formatTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  void _openThread(BuildContext context, _ChatThread thread) async {
    final auth = context.read<AuthProvider>();
    final marketplace = context.read<MarketplaceProvider>();
    final profile = auth.currentProfile;
    if (profile == null) return;

    ResaleListing? listing = thread.listing;
    listing ??= await marketplace.getOrFetchListing(thread.adId);

    if (listing == null) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Listing information could not be loaded.')),
      );
      return;
    }

    // Extract buyerId from threadId: "{adId}_{buyerId}"
    String buyerId = '';
    final parts = thread.threadId.split('_');
    if (parts.length >= 2) {
      buyerId = parts.last;
    }

    if (!context.mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        settings: RouteSettings(name: '/chat?id=${listing.id}'),
        builder: (_) => ChatDetailScreen(
          listing: listing!,
          threadId: thread.threadId,
          buyerId: buyerId,
          otherUserName: thread.otherUserName,
        ),
      ),
    ).then((_) => _loadThreads()); // Refresh on return
  }

  void _confirmDeleteThread(BuildContext context, _ChatThread thread) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.delete_sweep_rounded, color: Colors.red),
            SizedBox(width: 8),
            Text('Delete Conversation?', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text(
          'All messages with "${thread.otherUserName}" will be permanently deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              final messenger = ScaffoldMessenger.of(context);
              final chatNotif = context.read<ChatNotificationProvider>();
              try {
                await ChatService.deleteAllMessages(thread.threadId);
                chatNotif.removeActiveChat(thread.threadId);
                if (mounted) {
                  _loadThreads();
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text('Conversation deleted'),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text('Failed: $e'),
                      backgroundColor: Colors.red.shade700,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final chatNotifications = context.watch<ChatNotificationProvider>();
    final blockProvider = Provider.of<BlockProvider?>(context);
    final visibleThreads = _threads
        .where((t) => !(blockProvider?.isBlocked(t.otherUserId) ?? false))
        .toList();
    final profile = auth.currentProfile;
    final isSeller = profile?.role == UserRole.seller ||
        profile?.role == UserRole.serviceProvider;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Image.asset('assets/images/logo.png', height: 28),
            const SizedBox(width: 10),
            const Text(
              'My Conversations',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppTheme.primaryGreen),
            onPressed: _loadThreads,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: Column(
        children: [
          // Info banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            color: AppTheme.lightMintBg,
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryGreen.withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.lock_rounded, color: AppTheme.primaryGreen, size: 18),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isSeller ? 'Buyer Enquiries' : 'My Conversations',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: AppTheme.darkForest,
                        ),
                      ),
                      const Text(
                        'Private messages — only you and the other party can see these.',
                        style: TextStyle(fontSize: 11, color: AppTheme.textMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: AppTheme.primaryGreen,
                      strokeWidth: 2,
                    ),
                  )
                : visibleThreads.isEmpty
                    ? _buildEmptyState(isSeller)
                    : RefreshIndicator(
                        color: AppTheme.primaryGreen,
                        onRefresh: _loadThreads,
                        child: ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: visibleThreads.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final thread = visibleThreads[index];
                            final unread = chatNotifications.unreadFor(thread.threadId);

                            return _buildThreadCard(context, thread, unread);
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildThreadCard(BuildContext context, _ChatThread thread, int unread) {
    return Card(
      elevation: 1,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppTheme.borderLight),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openThread(context, thread),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
          child: Row(
            children: [
              // Avatar
              CircleAvatar(
                radius: 24,
                backgroundColor: AppTheme.primaryGreen.withOpacity(0.12),
                child: Text(
                  thread.otherUserName.isNotEmpty
                      ? thread.otherUserName[0].toUpperCase()
                      : '?',
                  style: const TextStyle(
                    color: AppTheme.primaryGreen,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            thread.otherUserName,
                            style: TextStyle(
                              fontWeight: unread > 0 ? FontWeight.bold : FontWeight.w600,
                              fontSize: 14.5,
                              color: AppTheme.textDark,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          _formatTime(thread.lastMessageTime),
                          style: TextStyle(
                            fontSize: 11,
                            color: unread > 0 ? AppTheme.primaryGreen : AppTheme.textMuted,
                            fontWeight: unread > 0 ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                    if (thread.listing != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        thread.listing!.booking.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.primaryGreen,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            thread.lastMessage,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: unread > 0 ? AppTheme.textDark : AppTheme.textMuted,
                              fontWeight: unread > 0 ? FontWeight.w600 : FontWeight.normal,
                            ),
                          ),
                        ),
                        if (unread > 0) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppTheme.primaryGreen,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              unread > 99 ? '99+' : '$unread',
                              style: const TextStyle(
                                fontSize: 10,
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),

              // ⋮ Options
              IconButton(
                icon: const Icon(Icons.more_vert_rounded, color: AppTheme.textMuted, size: 20),
                splashRadius: 20,
                onPressed: () => _showThreadOptions(context, thread),
                tooltip: 'Options',
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showThreadOptions(BuildContext context, _ChatThread thread) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                child: Text(
                  'Chat with ${thread.otherUserName}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: AppTheme.textDark,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Divider(height: 16),
              ListTile(
                leading: const Icon(Icons.chat_bubble_outline_rounded, color: AppTheme.primaryGreen),
                title: const Text('Open Chat', style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.pop(context);
                  _openThread(context, thread);
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete_sweep_rounded, color: Colors.red),
                title: const Text(
                  'Delete Conversation',
                  style: TextStyle(fontWeight: FontWeight.w600, color: Colors.red),
                ),
                subtitle: const Text(
                  'Permanently removes all messages',
                  style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _confirmDeleteThread(context, thread);
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool isSeller) {
    NavigationProvider? nav;
    try {
      nav = context.read<NavigationProvider>();
    } catch (_) {}

    return EmptyStateCard(
      icon: Icons.chat_bubble_outline_rounded,
      title: isSeller ? 'No Buyer Enquiries Yet' : 'No Conversations Yet',
      subtitle: isSeller
          ? 'When a buyer messages you about your listing, their conversation will appear here — privately between you and them.'
          : 'Browse the marketplace and tap "Chat with Seller" on any booking to start a private conversation.',
      primaryLabel: nav != null ? 'Explore Deals' : null,
      primaryIcon: Icons.explore_outlined,
      onPrimary: nav != null ? () => nav!.setTabIndex(0) : null,
    );
  }
}
