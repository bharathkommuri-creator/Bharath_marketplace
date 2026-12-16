import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/profile.dart';
import '../../models/resale_listing.dart';
import '../../models/transfer_chat.dart';
import '../../providers/auth_provider.dart';
import '../../providers/block_provider.dart';
import '../../providers/chat_notification_provider.dart';
import '../../providers/marketplace_provider.dart';
import '../../providers/transfer_provider.dart';
import '../../services/chat_service.dart';
import '../../theme/app_theme.dart';
import '../common/block_user_dialog.dart';
import '../detail/booking_detail_screen.dart';

/// Private 1-to-1 chat screen between a Buyer and a Seller.
///
/// [threadId]     = "{listingId}_{buyerId}" — scopes this conversation privately.
/// [buyerId]      = the buyer's UUID (used for RLS and isMe logic).
/// [otherUserName] = the name displayed in the chat header.
class ChatDetailScreen extends StatefulWidget {
  final ResaleListing listing;
  final String threadId;
  final String buyerId;
  final String otherUserName;

  const ChatDetailScreen({
    super.key,
    required this.listing,
    required this.threadId,
    required this.buyerId,
    required this.otherUserName,
  });

  @override
  State<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends State<ChatDetailScreen> {
  static const List<String> _icebreakers = [
    'Hi, is this booking still available?',
    'Does the host charge a name-change fee?',
    'Can we do a 3-way call with reception?',
    'Is the asking price negotiable?',
  ];

  final TextEditingController _msgController = TextEditingController();
  final FocusNode _msgFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  bool _isSending = false;
  bool _showSafetyBanner = true;
  bool _filterStarredOnly = false;
  final Set<String> _starredMessages = {};
  final Set<String> _deletedMessages = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<ChatNotificationProvider>().setCurrentOpenThread(widget.threadId);
        context.read<ChatNotificationProvider>().markAsRead(widget.threadId);
      }
    });
  }

  @override
  void dispose() {
    try {
      context.read<ChatNotificationProvider>().setCurrentOpenThread(null);
    } catch (_) {}
    _msgController.dispose();
    _msgFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _applyIcebreaker(String text) {
    HapticFeedback.selectionClick();
    _msgController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _msgFocusNode.requestFocus();
    setState(() {});
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage(BuildContext context, Profile profile) async {
    final text = _msgController.text.trim();
    if (text.isEmpty) return;

    final blockProvider = Provider.of<BlockProvider?>(context, listen: false);
    final isBuyer = profile.id == widget.buyerId;
    final otherUserId = isBuyer ? widget.listing.sellerId : widget.buyerId;
    if (blockProvider != null && blockProvider.isBlocked(otherUserId)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('You can no longer message this user.'),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    final transferProvider = context.read<TransferProvider>();
    final notifProvider = context.read<ChatNotificationProvider>();

    setState(() {
      _isSending = true;
      _filterStarredOnly = false;
    });
    _msgController.clear();

    try {
      await transferProvider.sendMessage(
        listingId: widget.listing.id,
        threadId: widget.threadId,
        buyerId: widget.buyerId,
        sender: profile,
        text: text,
      );
      if (mounted) {
        notifProvider.addActiveChat(widget.threadId);
      }
      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        final friendly = BlockProvider.isRlsBlockedChatError(e)
            ? 'You can no longer message this user.'
            : 'Unable to send message right now. Please try again.';
        messenger.showSnackBar(
          SnackBar(
            content: Text(friendly),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  void _showMessageActions(BuildContext context, TransferChatMessage msg, bool isMe) {
    final isStarred = _starredMessages.contains(msg.id);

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
              ListTile(
                leading: Icon(
                  isStarred ? Icons.star_rounded : Icons.star_border_rounded,
                  color: isStarred ? Colors.amber : AppTheme.textMuted,
                ),
                title: Text(
                  isStarred ? 'Unstar Message' : 'Star Message',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: () {
                  Navigator.pop(context);
                  setState(() {
                    if (isStarred) {
                      _starredMessages.remove(msg.id);
                    } else {
                      _starredMessages.add(msg.id);
                    }
                  });
                },
              ),
              if (isMe)
                ListTile(
                  leading: const Icon(Icons.delete_outline_rounded, color: Colors.red),
                  title: const Text(
                    'Delete Message',
                    style: TextStyle(fontWeight: FontWeight.w600, color: Colors.red),
                  ),
                  onTap: () async {
                    Navigator.pop(context);
                    setState(() => _deletedMessages.add(msg.id));
                    try {
                      await ChatService.deleteMessage(msg.id);
                    } catch (e) {
                      if (mounted) setState(() => _deletedMessages.remove(msg.id));
                    }
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final profile = auth.currentProfile;
    if (profile == null) return const SizedBox.shrink();

    final isBuyer = profile.id == widget.buyerId;
    final allListings = context.watch<MarketplaceProvider>().allListings;
    ResaleListing? resolvedListing;
    for (final item in allListings) {
      if (item.id == widget.listing.id) {
        resolvedListing = item;
        break;
      }
    }
    resolvedListing ??=
        widget.listing.id.trim().isNotEmpty ? widget.listing : null;
    final listing = resolvedListing ?? widget.listing;
    final otherUserId = isBuyer ? listing.sellerId : widget.buyerId;
    final canBlockOtherUser =
        otherUserId.trim().isNotEmpty && otherUserId != profile.id;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded, color: AppTheme.darkForest, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: AppTheme.primaryGreen.withOpacity(0.15),
              child: Text(
                widget.otherUserName.isNotEmpty ? widget.otherUserName[0].toUpperCase() : '?',
                style: const TextStyle(
                  color: AppTheme.primaryGreen,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.otherUserName,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: AppTheme.darkForest,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    isBuyer ? 'Seller · ${listing.booking.title}' : 'Buyer enquiry · ${listing.booking.title}',
                    style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('chat_starred_filter_btn'),
            tooltip: 'Filter starred messages',
            onPressed: () =>
                setState(() => _filterStarredOnly = !_filterStarredOnly),
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  _filterStarredOnly
                      ? Icons.star_rounded
                      : Icons.star_outline_rounded,
                  color: _filterStarredOnly
                      ? Colors.amber.shade600
                      : AppTheme.textMuted,
                ),
                if (_starredMessages.isNotEmpty)
                  Positioned(
                    right: -5,
                    top: -4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade600,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      constraints: const BoxConstraints(minWidth: 15),
                      child: Text(
                        '${_starredMessages.length}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'More options',
            icon: const Icon(Icons.more_vert_rounded, color: AppTheme.textMuted),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            onSelected: (value) {
              if (value == 'starred') {
                setState(() => _filterStarredOnly = !_filterStarredOnly);
              } else if (value == 'block') {
                _handleBlockUser(context, profile.id, otherUserId);
              } else if (value == 'delete_all') {
                _confirmDeleteAll(context);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem<String>(
                value: 'starred',
                child: Row(
                  children: [
                    Icon(
                      _filterStarredOnly
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      size: 19,
                      color: Colors.amber.shade700,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Starred Messages (${_starredMessages.length})',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (canBlockOtherUser)
                PopupMenuItem<String>(
                  value: 'block',
                  child: Row(
                    children: [
                      Icon(
                        Icons.block_rounded,
                        size: 19,
                        color: Colors.red.shade700,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Block User',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.red.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
              const PopupMenuDivider(),
              const PopupMenuItem<String>(
                value: 'delete_all',
                child: Row(
                  children: [
                    Icon(
                      Icons.delete_sweep_rounded,
                      size: 19,
                      color: Colors.red,
                    ),
                    SizedBox(width: 10),
                    Text(
                      'Delete All Messages',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.red,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // Pinned Listing Mini-Card
          if (resolvedListing != null) _buildAdBanner(resolvedListing),

          // Past-Date Booking Notice Pill
          if (resolvedListing != null)
            _buildPastDateNotice(resolvedListing.booking.eventDate),

          // Pinned Top Safety Banner
          if (_showSafetyBanner) _buildPinnedSafetyBanner(),

          // Messages area + 1-Tap Icebreaker Chips (when 0 messages)
          Expanded(
            child: StreamBuilder<List<TransferChatMessage>>(
              stream: ChatService.streamMessages(widget.threadId),
              builder: (context, snapshot) {
                final messages = (snapshot.data ?? [])
                    .where((m) => !_deletedMessages.contains(m.id))
                    .toList();

                if (messages.isEmpty && snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: AppTheme.primaryGreen, strokeWidth: 2),
                  );
                }

                if (_filterStarredOnly) {
                  final visibleMessages = messages
                      .where((m) => _starredMessages.contains(m.id))
                      .toList();
                  return Column(
                    children: [
                      _buildStarredFilterBar(visibleMessages.length),
                      Expanded(
                        child: visibleMessages.isEmpty
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.star_outline_rounded,
                                        size: 36,
                                        color: Colors.amber.shade600,
                                      ),
                                      const SizedBox(height: 10),
                                      const Text(
                                        'No starred messages yet. Long-press any message to star it.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: AppTheme.textMuted,
                                          height: 1.4,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      OutlinedButton(
                                        onPressed: () => setState(
                                          () => _filterStarredOnly = false,
                                        ),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: AppTheme.primaryGreen,
                                          side: const BorderSide(
                                            color: AppTheme.primaryGreen,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                        ),
                                        child: const Text(
                                          'Show All Messages',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : _maybeWrapDesktopSelection(
                                context,
                                ListView.builder(
                                  controller: _scrollController,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 12,
                                  ),
                                  itemCount: visibleMessages.length,
                                  itemBuilder: (ctx, i) {
                                    final msg = visibleMessages[i];
                                    final isMe = msg.senderId == profile.id;
                                    final showDate = i == 0 ||
                                        !_isSameDay(
                                          visibleMessages[i - 1].timestamp,
                                          msg.timestamp,
                                        );
                                    return Column(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        if (showDate) _buildDateDivider(msg.timestamp),
                                        _buildMessageBubble(context, msg, isMe, true),
                                      ],
                                    );
                                  },
                                ),
                              ),
                      ),
                    ],
                  );
                }

                if (messages.isEmpty) {
                  return Column(
                    children: [
                      Expanded(
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24.0),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(18),
                                  decoration: BoxDecoration(
                                    color: AppTheme.primaryGreen.withOpacity(0.08),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.lock_outline_rounded,
                                    size: 36,
                                    color: AppTheme.primaryGreen,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                const Text(
                                  'Private Conversation',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 17,
                                    color: AppTheme.textDark,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  isBuyer
                                      ? 'Send a message to start chatting with ${widget.otherUserName}.'
                                      : 'No messages yet. ${widget.otherUserName} will see your reply here.',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppTheme.textMuted,
                                    height: 1.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      _buildIcebreakerStrip(),
                    ],
                  );
                }

                WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());

                return _maybeWrapDesktopSelection(
                  context,
                  ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    itemCount: messages.length,
                    itemBuilder: (ctx, i) {
                      final msg = messages[i];
                      final isMe = msg.senderId == profile.id;
                      final isStarred = _starredMessages.contains(msg.id);
                      final showDate = i == 0 ||
                          !_isSameDay(messages[i - 1].timestamp, msg.timestamp);

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (showDate) _buildDateDivider(msg.timestamp),
                          _buildMessageBubble(context, msg, isMe, isStarred),
                        ],
                      );
                    },
                  ),
                );
              },
            ),
          ),

          // Input bar
          _buildInputBar(context, profile),
        ],
      ),
    );
  }

  Widget _maybeWrapDesktopSelection(BuildContext context, Widget child) {
    final enableDesktopSelection =
        kIsWeb && MediaQuery.sizeOf(context).width >= 768;
    if (!enableDesktopSelection) return child;
    return SelectionArea(child: child);
  }

  Widget _buildPastDateNotice(DateTime eventDate) {
    final now = DateTime.now();
    final todayOnly = DateTime(now.year, now.month, now.day);
    final eventOnly = DateTime(eventDate.year, eventDate.month, eventDate.day);
    if (!eventOnly.isBefore(todayOnly)) {
      return const SizedBox.shrink();
    }
    final formattedDate = DateFormat('MMM d, yyyy').format(eventDate);
    return Container(
      key: const Key('chat_past_date_notice'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: const BoxDecoration(
        color: Color(0xFFF1F5F9),
        border: Border(bottom: BorderSide(color: Color(0xFFCBD5E1))),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.event_busy_rounded,
            size: 15,
            color: Color(0xFF64748B),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Note: This booking date ($formattedDate) has passed.',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF475569),
                height: 1.25,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStarredFilterBar(int count) {
    return Container(
      key: const Key('chat_starred_filter_bar'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: const BoxDecoration(
        color: Color(0xFFFFFBEB),
        border: Border(bottom: BorderSide(color: Color(0xFFFDE68A))),
      ),
      child: Row(
        children: [
          Icon(Icons.star_rounded, size: 15, color: Colors.amber.shade700),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Showing $count starred ${count == 1 ? 'message' : 'messages'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFF92400E),
              ),
            ),
          ),
          TextButton(
            onPressed: () => setState(() => _filterStarredOnly = false),
            style: TextButton.styleFrom(
              foregroundColor: AppTheme.primaryGreen,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text(
              'Show All',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPinnedSafetyBanner() {
    return Container(
      key: const Key('chat_safety_banner'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: const BoxDecoration(
        color: Color(0xFFFFFBEB),
        border: Border(
          bottom: BorderSide(color: Color(0xFFFDE68A)),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.shield_outlined,
            size: 16,
            color: Color(0xFFB45309),
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Safety tip: Always call the host to confirm name-transfer eligibility before paying.',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF92400E),
                height: 1.3,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Dismiss',
            onPressed: () => setState(() => _showSafetyBanner = false),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            icon: const Icon(
              Icons.close_rounded,
              size: 16,
              color: Color(0xFFB45309),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIcebreakerStrip() {
    return Container(
      key: const Key('chat_icebreaker_chips'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
      decoration: const BoxDecoration(
        color: Color(0xFFF8FAFC),
        border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: _icebreakers.map((prompt) {
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ActionChip(
                label: Text(
                  prompt,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.darkForest,
                  ),
                ),
                backgroundColor: AppTheme.lightMintBg,
                side: BorderSide(
                  color: AppTheme.primaryGreen.withOpacity(0.35),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                onPressed: () => _applyIcebreaker(prompt),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  IconData _categoryIcon(String category) {
    switch (category) {
      case 'Hotels':
        return Icons.hotel_rounded;
      case 'Venues':
        return Icons.villa_rounded;
      case 'Photography':
        return Icons.camera_alt_rounded;
      case 'Catering':
        return Icons.restaurant_rounded;
      case 'Gyms':
        return Icons.fitness_center_rounded;
      case 'Events':
        return Icons.celebration_rounded;
      default:
        return Icons.confirmation_number_rounded;
    }
  }

  Widget _buildAdBanner(ResaleListing listing) {
    final currency =
        NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
    final eventDateStr =
        DateFormat('MMM d, yyyy').format(listing.booking.eventDate);

    return Material(
      color: Colors.white,
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              settings: RouteSettings(name: '/ad?id=${listing.id}'),
              builder: (_) => BookingDetailScreen(listing: listing),
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppTheme.borderLight)),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  listing.booking.galleryImages.isNotEmpty
                      ? listing.booking.galleryImages.first
                      : listing.booking.imageUrl,
                  width: 46,
                  height: 46,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    width: 46,
                    height: 46,
                    color: AppTheme.lightMintBg,
                    child: Icon(
                      _categoryIcon(listing.booking.category),
                      color: AppTheme.primaryGreen,
                      size: 22,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      listing.booking.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: AppTheme.textDark,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Text(
                          currency.format(listing.resalePrice),
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.darkForest,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (listing.discountPercentage > 0) ...[
                          const Text(
                            ' • ',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppTheme.textMuted,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.lightMintBg,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${listing.discountPercentage}% OFF',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.primaryGreen,
                              ),
                            ),
                          ),
                        ],
                        const Text(
                          ' • ',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.textMuted,
                          ),
                        ),
                        Flexible(
                          child: Text(
                            eventDateStr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppTheme.textMuted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: AppTheme.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDateDivider(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final msgDay = DateTime(date.year, date.month, date.day);

    String label;
    if (msgDay == today) {
      label = 'Today';
    } else if (msgDay == today.subtract(const Duration(days: 1))) {
      label = 'Yesterday';
    } else {
      label = DateFormat('MMM d, yyyy').format(date);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          const Expanded(child: Divider()),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              label,
              style: const TextStyle(fontSize: 11, color: AppTheme.textMuted, fontWeight: FontWeight.w600),
            ),
          ),
          const Expanded(child: Divider()),
        ],
      ),
    );
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Widget _buildMessageBubble(
    BuildContext context,
    TransferChatMessage msg,
    bool isMe,
    bool isStarred,
  ) {
    return GestureDetector(
      onLongPress: () => _showMessageActions(context, msg, isMe),
      child: Padding(
        padding: EdgeInsets.only(
          top: 3,
          bottom: 3,
          left: isMe ? 60 : 0,
          right: isMe ? 0 : 60,
        ),
        child: Row(
          mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            // Avatar (other person's side only)
            if (!isMe) ...[
              CircleAvatar(
                radius: 14,
                backgroundColor: const Color(0xFFE0F2FE),
                child: Text(
                  widget.otherUserName.isNotEmpty ? widget.otherUserName[0].toUpperCase() : '?',
                  style: const TextStyle(
                    color: Color(0xFF0284C7),
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],

            // Bubble
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: isMe ? AppTheme.primaryGreen : Colors.white,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(18),
                    topRight: const Radius.circular(18),
                    bottomLeft: isMe ? const Radius.circular(18) : const Radius.circular(4),
                    bottomRight: isMe ? const Radius.circular(4) : const Radius.circular(18),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.06),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                  border: isMe ? null : Border.all(color: AppTheme.borderLight),
                ),
                child: Column(
                  crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                  children: [
                    if (isStarred)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Icon(
                          Icons.star_rounded,
                          size: 12,
                          color: isMe ? Colors.amber.shade300 : Colors.amber,
                        ),
                      ),
                    Text(
                      msg.message,
                      style: TextStyle(
                        color: isMe ? Colors.white : AppTheme.textDark,
                        fontSize: 14.5,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      DateFormat('h:mm a').format(msg.timestamp.toLocal()),
                      style: TextStyle(
                        fontSize: 10,
                        color: isMe ? Colors.white70 : AppTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // My avatar (right side)
            if (isMe) ...[
              const SizedBox(width: 6),
              CircleAvatar(
                radius: 14,
                backgroundColor: AppTheme.primaryGreen.withOpacity(0.15),
                child: const Text(
                  'Me',
                  style: TextStyle(
                    color: AppTheme.primaryGreen,
                    fontWeight: FontWeight.bold,
                    fontSize: 9,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInputBar(BuildContext context, Profile profile) {
    return Container(
      padding: EdgeInsets.only(
        left: 12,
        right: 8,
        top: 8,
        bottom: MediaQuery.of(context).padding.bottom + 8,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppTheme.borderLight)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(24),
              ),
              child: TextField(
                controller: _msgController,
                focusNode: _msgFocusNode,
                maxLines: 4,
                minLines: 1,
                textInputAction: TextInputAction.newline,
                decoration: InputDecoration(
                  hintText: 'Message ${widget.otherUserName}...',
                  hintStyle: const TextStyle(color: AppTheme.textMuted, fontSize: 14),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  border: InputBorder.none,
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
          ),
          const SizedBox(width: 8),
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            child: _isSending
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.primaryGreen),
                    ),
                  )
                : Material(
                    color: _msgController.text.trim().isEmpty
                        ? AppTheme.borderLight
                        : AppTheme.primaryGreen,
                    borderRadius: BorderRadius.circular(24),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(24),
                      onTap: _msgController.text.trim().isEmpty
                          ? null
                          : () => _sendMessage(context, profile),
                      child: const Padding(
                        padding: EdgeInsets.all(11),
                        child: Icon(Icons.send_rounded, color: Colors.white, size: 20),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleBlockUser(
    BuildContext context,
    String currentUserId,
    String otherUserId,
  ) async {
    final blockProvider = Provider.of<BlockProvider?>(context, listen: false);
    if (blockProvider == null || otherUserId.trim().isEmpty) return;

    final display = widget.otherUserName.trim().isNotEmpty
        ? widget.otherUserName.trim()
        : 'User';
    final confirmed = await BlockUserDialog.confirm(
      context,
      userName: display,
    );
    if (!confirmed || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final ok = await blockProvider.blockUser(
      otherUserId,
      currentUserId: currentUserId,
    );
    if (!context.mounted) return;

    if (ok) {
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text('$display has been blocked.'),
          backgroundColor: AppTheme.darkForest,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            blockProvider.lastError ?? 'Unable to block user right now.',
          ),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _confirmDeleteAll(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete All Messages?', style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text('All messages in this private conversation will be permanently deleted.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await ChatService.deleteAllMessages(widget.threadId);
              if (context.mounted) {
                context.read<ChatNotificationProvider>().removeActiveChat(widget.threadId);
                if (Navigator.canPop(context)) Navigator.pop(context);
              }
            },
            child: const Text('Delete All'),
          ),
        ],
      ),
    );
  }
}
