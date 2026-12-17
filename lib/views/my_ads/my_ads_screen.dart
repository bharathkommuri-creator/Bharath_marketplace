import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/resale_listing.dart';
import '../../providers/auth_provider.dart';
import '../../providers/marketplace_provider.dart';
import '../../theme/app_theme.dart';
import '../common/empty_state_card.dart';
import '../common/share_ad_modal.dart';
import '../detail/booking_detail_screen.dart';
import '../seller/create_listing_screen.dart';
import '../seller/edit_listing_screen.dart';
import 'widgets/delete_ad_dialog.dart';
import 'widgets/mark_transferred_dialog.dart';

class MyAdsScreen extends StatefulWidget {
  const MyAdsScreen({super.key});

  @override
  State<MyAdsScreen> createState() => _MyAdsScreenState();
}

class _MyAdsScreenState extends State<MyAdsScreen> {
  String _loadedForUserId = '';

  Future<void> _refreshSellerData(
    MarketplaceProvider marketplace,
    String userId,
  ) async {
    if (userId.isEmpty) return;
    await Future.wait([
      marketplace.loadMyListings(userId),
      marketplace.loadMyListingStats(),
    ]);
  }

  void _openEditScreen(BuildContext context, ResaleListing listing) {
    if (listing.isTransferred) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        settings: RouteSettings(name: '/edit-ad?id=${listing.id}'),
        builder: (_) => EditListingScreen(listing: listing),
      ),
    );
  }

  Future<void> _confirmMarkTransferred(
    BuildContext context,
    ResaleListing listing,
    MarketplaceProvider marketplace,
  ) async {
    if (listing.isTransferred) return;
    final bool? marked = await MarkTransferredDialog.show(
      context,
      listing: listing,
      marketplace: marketplace,
    );

    if (marked == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Awesome! Listing marked as transferred.'),
          backgroundColor: AppTheme.primaryGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    ResaleListing listing,
    MarketplaceProvider marketplace,
    String sellerId,
  ) async {
    final bool? deleted = await DeleteAdDialog.show(
      context,
      listing: listing,
      sellerId: sellerId,
      marketplace: marketplace,
    );

    if (deleted == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✓ Listing successfully deleted from the marketplace.'),
          backgroundColor: AppTheme.primaryGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  /// Shows the ⋮ action sheet for mobile ad cards
  void _showAdOptions(
    BuildContext context,
    ResaleListing listing,
    MarketplaceProvider marketplace,
    String userId,
    bool isExpired,
  ) {
    final isTransferred = listing.isTransferred;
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
              // Handle
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              // Title
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                child: Text(
                  listing.booking.title,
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

              // 👁️ View Ad
              ListTile(
                leading: const Icon(Icons.visibility_outlined, color: AppTheme.primaryGreen),
                title: const Text('View Ad Details', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('See booking summary page', style: TextStyle(fontSize: 12, color: AppTheme.textMuted)),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      settings: RouteSettings(name: '/ad?id=${listing.id}'),
                      builder: (_) => BookingDetailScreen(listing: listing),
                    ),
                  );
                },
              ),

              // ✅ Mark as Transferred
              if (!isTransferred)
                ListTile(
                  leading: const Icon(
                    Icons.check_circle_outline_rounded,
                    color: AppTheme.primaryGreen,
                  ),
                  title: const Text(
                    'Mark as Transferred',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.primaryGreen,
                    ),
                  ),
                  subtitle: const Text(
                    'Close deal & keep existing chat threads working',
                    style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    _confirmMarkTransferred(context, listing, marketplace);
                  },
                ),

              // 🔗 Share Ad
              if (!isExpired && !isTransferred)
                ListTile(
                  leading: const Icon(Icons.share_rounded, color: AppTheme.primaryGreen),
                  title: const Text('Share Ad', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Share on WhatsApp, social media or copy link', style: TextStyle(fontSize: 12, color: AppTheme.textMuted)),
                  onTap: () {
                    Navigator.pop(context);
                    ShareAdModal.show(context, listing: listing);
                  },
                ),

              // ✏️ Edit Ad / Update Date (disabled once transferred)
              if (!isTransferred)
                ListTile(
                  leading: Icon(
                    isExpired ? Icons.event_repeat_rounded : Icons.edit_rounded,
                    color: isExpired ? const Color(0xFFB45309) : const Color(0xFF2563EB),
                  ),
                  title: Text(
                    isExpired ? 'Update Date & Re-list' : 'Edit Listing',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    isExpired
                        ? 'Pick a new future reservation date to show in feed again'
                        : 'Update price, date, or details',
                    style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    _openEditScreen(context, listing);
                  },
                ),

              // 🗑️ Delete Ad
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded, color: Colors.red),
                title: const Text(
                  'Delete Ad',
                  style: TextStyle(fontWeight: FontWeight.w600, color: Colors.red),
                ),
                subtitle: const Text('Permanently remove listing from marketplace', style: TextStyle(fontSize: 12, color: AppTheme.textMuted)),
                onTap: () {
                  Navigator.pop(context);
                  _confirmDelete(context, listing, marketplace, userId);
                },
              ),

              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  /// Compact traction bar (`<N> view(s) • <M> chat(s)`) rendered on each seller ad card.
  Widget _buildTractionBar(ListingStats stats) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.visibility_outlined,
                size: 14.5,
                color: Color(0xFF64748B),
              ),
              const SizedBox(width: 4),
              Text(
                stats.viewsLabel,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF475569),
                ),
              ),
            ],
          ),
          const Text(
            '•',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
              color: Color(0xFF94A3B8),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.chat_bubble_outline_rounded,
                size: 14,
                color: Color(0xFF64748B),
              ),
              const SizedBox(width: 4),
              Text(
                stats.chatsLabel,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF475569),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge({
    required bool isTransferred,
    required bool isExpired,
    required bool isDesktop,
  }) {
    if (isTransferred) {
      return Container(
        padding: EdgeInsets.symmetric(horizontal: isDesktop ? 8 : 7, vertical: 2),
        decoration: BoxDecoration(
          color: const Color(0xFFDCFCE7),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFF86EFAC)),
        ),
        child: Text(
          '✓ Transferred',
          style: TextStyle(
            fontSize: isDesktop ? 10 : 9.5,
            color: const Color(0xFF15803D),
            fontWeight: FontWeight.bold,
          ),
        ),
      );
    }
    if (isExpired) {
      return Container(
        padding: EdgeInsets.symmetric(horizontal: isDesktop ? 8 : 7, vertical: 2),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF3C7),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFFFDE68A)),
        ),
        child: Text(
          isDesktop ? '● Date Passed (Hidden from Feed)' : '● Date Passed',
          style: TextStyle(
            fontSize: isDesktop ? 10 : 9.5,
            color: const Color(0xFFB45309),
            fontWeight: FontWeight.bold,
          ),
        ),
      );
    }
    return Container(
      padding: EdgeInsets.symmetric(horizontal: isDesktop ? 8 : 7, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.green.shade200),
      ),
      child: Text(
        isDesktop ? '● Active in Feed' : '● Active',
        style: TextStyle(
          fontSize: isDesktop ? 10 : 9.5,
          color: Colors.green,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final marketplace = context.watch<MarketplaceProvider>();
    final auth = context.watch<AuthProvider>();
    final isDesktop = MediaQuery.of(context).size.width >= 768;

    final userId = auth.currentProfile?.id ?? '';
    if (userId.isNotEmpty && _loadedForUserId != userId) {
      _loadedForUserId = userId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _refreshSellerData(context.read<MarketplaceProvider>(), userId);
      });
    } else if (userId.isEmpty && _loadedForUserId.isNotEmpty) {
      _loadedForUserId = '';
    }

    // Safety guard: never show all listings as "mine" — show empty state if no user
    final myAds = userId.isNotEmpty
        ? marketplace.userListings(userId)
        : <ResaleListing>[];
    final nowUtc = DateTime.now().toUtc();
    final transferredCount = myAds.where((l) => l.isTransferred).length;
    final expiredCount = myAds
        .where(
          (l) =>
              !l.isTransferred &&
              MarketplaceProvider.isExpiredInIst(
                l.booking.eventDate,
                now: nowUtc,
              ),
        )
        .length;
    final activeCount = myAds.length - transferredCount - expiredCount;

    String headerCountLabel;
    if (transferredCount == 0 && expiredCount == 0) {
      headerCountLabel = '${myAds.length} Active Listings in Marketplace';
    } else {
      final parts = <String>['$activeCount Active'];
      if (transferredCount > 0) parts.add('$transferredCount Transferred');
      if (expiredCount > 0) parts.add('$expiredCount Date Passed');
      headerCountLabel = parts.join(' • ');
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: isDesktop
          ? null
          : AppBar(
              title: Row(
                children: [
                  Image.asset('assets/images/logo.png', height: 26),
                  const SizedBox(width: 10),
                  const Text(
                    'My Listed Ads',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                  ),
                ],
              ),
              actions: [
                if (userId.isNotEmpty)
                  IconButton(
                    tooltip: 'Refresh stats',
                    icon: const Icon(Icons.refresh_rounded, size: 20),
                    onPressed: () => _refreshSellerData(marketplace, userId),
                  ),
              ],
            ),
      body: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 1200),
          padding: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 16, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Stats Card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0F9D58), Color(0xFF064E3B)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.primaryGreen.withOpacity(0.2),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Seller: ${auth.currentProfile?.fullName ?? "Active Seller"}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            headerCountLabel,
                            style: const TextStyle(color: Colors.white70, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFD97706),
                        foregroundColor: Colors.white,
                        elevation: 2,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                      label: Text(
                        isDesktop ? '+ Post New Ad' : '+ Post Ad',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            settings: const RouteSettings(name: '/create-ad'),
                            builder: (_) => const CreateListingScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              Row(
                children: [
                  Expanded(
                    child: Text(
                      (transferredCount == 0 && expiredCount == 0)
                          ? 'My Active Advertisements (${myAds.length})'
                          : 'My Advertisements (${myAds.length})',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textDark,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (isDesktop && userId.isNotEmpty)
                    TextButton.icon(
                      onPressed: () => _refreshSellerData(marketplace, userId),
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: const Text(
                        'Refresh Stats',
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: AppTheme.primaryGreen,
                      ),
                    ),
                ],
              ),

              const SizedBox(height: 12),

              // Ads List
              Expanded(
                child: myAds.isEmpty
                    ? EmptyStateCard(
                        icon: Icons.inventory_2_outlined,
                        title: 'You have not published any resale ads yet.',
                        subtitle:
                            'Have a non-refundable booking you cannot use? Resell it now!',
                        primaryLabel: 'Publish Your First Ad',
                        primaryIcon: Icons.add_rounded,
                        onPrimary: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              settings: const RouteSettings(name: '/create-ad'),
                              builder: (_) => const CreateListingScreen(),
                            ),
                          );
                        },
                      )
                    : RefreshIndicator(
                        color: AppTheme.primaryGreen,
                        onRefresh: () => _refreshSellerData(marketplace, userId),
                        child: ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          itemCount: myAds.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final listing = myAds[index];
                            final isExpired = !listing.isTransferred &&
                                MarketplaceProvider.isExpiredInIst(
                                  listing.booking.eventDate,
                                  now: nowUtc,
                                );
                            final stats = marketplace.statsForListing(listing.id);

                            if (isDesktop) {
                              return _buildDesktopCard(
                                context,
                                listing,
                                marketplace,
                                userId,
                                stats: stats,
                                isExpired: isExpired,
                              );
                            } else {
                              return _buildMobileCard(
                                context,
                                listing,
                                marketplace,
                                userId,
                                stats: stats,
                                isExpired: isExpired,
                              );
                            }
                          },
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Clean Mobile Ad Card with ⋮ Three-Dot Menu in the top-right corner
  Widget _buildMobileCard(
    BuildContext context,
    ResaleListing listing,
    MarketplaceProvider marketplace,
    String userId, {
    required ListingStats stats,
    required bool isExpired,
  }) {
    final isTransferred = listing.isTransferred;
    final isMuted = isTransferred || isExpired;

    return Opacity(
      opacity: isMuted ? 0.86 : 1.0,
      child: Card(
        elevation: isMuted ? 0 : 1,
        color: isMuted ? const Color(0xFFF8FAFC) : Colors.white,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: isTransferred
                ? const Color(0xFFBBF7D0)
                : (isExpired ? const Color(0xFFCBD5E1) : AppTheme.borderLight),
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                settings: RouteSettings(name: '/ad?id=${listing.id}'),
                builder: (_) => BookingDetailScreen(listing: listing),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(
                    listing.booking.imageUrl,
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      width: 64,
                      height: 64,
                      color: AppTheme.lightMintBg,
                      child: const Icon(Icons.event, color: AppTheme.primaryGreen, size: 28),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppTheme.lightMintBg,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              listing.booking.category.toUpperCase(),
                              style: const TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primaryGreen,
                              ),
                            ),
                          ),
                          _buildStatusBadge(
                            isTransferred: isTransferred,
                            isExpired: isExpired,
                            isDesktop: false,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        listing.booking.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: AppTheme.textDark,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Resale: ${NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0).format(listing.resalePrice)} • Save ${NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0).format(listing.buyerSavings)} (${listing.discountPercentage}%)',
                        style: TextStyle(
                          color: isMuted
                              ? AppTheme.textMuted
                              : AppTheme.primaryGreen,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 7),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _buildTractionBar(stats),
                          if (!isTransferred && !isExpired)
                            InkWell(
                              onTap: () => _confirmMarkTransferred(
                                context,
                                listing,
                                marketplace,
                              ),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF0FDF4),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: const Color(0xFF86EFAC),
                                  ),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.check_circle_outline_rounded,
                                      size: 13.5,
                                      color: AppTheme.primaryGreen,
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      'Mark Transferred',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF15803D),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if (!isTransferred && isExpired)
                            InkWell(
                              onTap: () => _openEditScreen(context, listing),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFFBEB),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: const Color(0xFFFDE68A)),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.event_repeat_rounded,
                                      size: 13.5,
                                      color: Color(0xFFB45309),
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      'Update Date',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFFB45309),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),

                // ⋮ Three-dot button in right corner
                IconButton(
                  icon: const Icon(Icons.more_vert_rounded, color: AppTheme.textMuted, size: 20),
                  onPressed: () =>
                      _showAdOptions(context, listing, marketplace, userId, isExpired),
                  tooltip: 'Ad options',
                  splashRadius: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Desktop Ad Card (Horizontal layout)
  Widget _buildDesktopCard(
    BuildContext context,
    ResaleListing listing,
    MarketplaceProvider marketplace,
    String userId, {
    required ListingStats stats,
    required bool isExpired,
  }) {
    final isTransferred = listing.isTransferred;
    final isMuted = isTransferred || isExpired;

    return Opacity(
      opacity: isMuted ? 0.88 : 1.0,
      child: Container(
        decoration: BoxDecoration(
          color: isMuted ? const Color(0xFFF8FAFC) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isTransferred
                ? const Color(0xFFBBF7D0)
                : (isExpired ? const Color(0xFFCBD5E1) : AppTheme.borderLight),
          ),
          boxShadow: [
            BoxShadow(
              color: AppTheme.darkForest.withOpacity(isMuted ? 0.02 : 0.04),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(14.0),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network(
                  listing.booking.imageUrl,
                  width: 90,
                  height: 90,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    width: 90,
                    height: 90,
                    color: AppTheme.lightMintBg,
                    child: const Icon(Icons.hotel, color: AppTheme.primaryGreen, size: 36),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppTheme.lightMintBg,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            listing.booking.category.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryGreen,
                            ),
                          ),
                        ),
                        _buildStatusBadge(
                          isTransferred: isTransferred,
                          isExpired: isExpired,
                          isDesktop: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      listing.booking.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppTheme.textDark),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Resale Price: ${NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0).format(listing.resalePrice)}  •  Buyer Saves: ${NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0).format(listing.buyerSavings)} (${listing.discountPercentage}% off)',
                      style: TextStyle(
                        color: isMuted
                            ? AppTheme.textMuted
                            : AppTheme.primaryGreen,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildTractionBar(stats),
                  ],
                ),
              ),
              const SizedBox(width: 16),

              // Action Buttons: View, Share (active only), Mark Transferred, Edit (disabled if transferred), Delete
              Flexible(
                flex: 0,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.darkForest,
                        side: const BorderSide(color: AppTheme.borderLight),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      icon: const Icon(Icons.visibility_outlined, size: 16),
                      label: const Text('View', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            settings: RouteSettings(name: '/ad?id=${listing.id}'),
                            builder: (_) => BookingDetailScreen(listing: listing),
                          ),
                        );
                      },
                    ),
                    if (!isExpired && !isTransferred)
                      IconButton(
                        tooltip: 'Share Ad',
                        icon: Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: AppTheme.lightMintBg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppTheme.primaryGreen.withOpacity(0.3)),
                          ),
                          child: const Icon(Icons.share_rounded, size: 16, color: AppTheme.primaryGreen),
                        ),
                        onPressed: () => ShareAdModal.show(context, listing: listing),
                      ),
                    if (!isTransferred)
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFF0FDF4),
                          foregroundColor: const Color(0xFF15803D),
                          elevation: 0,
                          side: const BorderSide(color: Color(0xFF86EFAC)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        ),
                        icon: const Icon(Icons.check_circle_outline_rounded, size: 16),
                        label: const Text(
                          'Mark Transferred',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                        onPressed: () =>
                            _confirmMarkTransferred(context, listing, marketplace),
                      ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isTransferred
                            ? const Color(0xFFF1F5F9)
                            : (isExpired
                                ? const Color(0xFFFFFBEB)
                                : const Color(0xFFEFF6FF)),
                        foregroundColor: isTransferred
                            ? AppTheme.textMuted
                            : (isExpired
                                ? const Color(0xFFB45309)
                                : const Color(0xFF2563EB)),
                        disabledBackgroundColor: const Color(0xFFF1F5F9),
                        disabledForegroundColor: AppTheme.textMuted,
                        elevation: 0,
                        side: BorderSide(
                          color: isTransferred
                              ? const Color(0xFFE2E8F0)
                              : (isExpired
                                  ? const Color(0xFFFDE68A)
                                  : const Color(0xFFBFDBFE)),
                        ),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      icon: Icon(
                        isExpired ? Icons.event_repeat_rounded : Icons.edit_rounded,
                        size: 16,
                      ),
                      label: Text(
                        isExpired ? 'Update Date' : 'Edit Ad',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                      onPressed: isTransferred
                          ? null
                          : () => _openEditScreen(context, listing),
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red.shade50,
                        foregroundColor: Colors.red.shade700,
                        elevation: 0,
                        side: BorderSide(color: Colors.red.shade200),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      icon: const Icon(Icons.delete_outline_rounded, size: 16),
                      label: const Text('Delete Ad', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                      onPressed: () => _confirmDelete(context, listing, marketplace, userId),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
