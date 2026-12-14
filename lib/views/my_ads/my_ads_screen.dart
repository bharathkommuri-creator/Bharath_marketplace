import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/resale_listing.dart';
import '../../providers/auth_provider.dart';
import '../../providers/marketplace_provider.dart';
import '../../theme/app_theme.dart';
import '../common/share_ad_modal.dart';
import '../detail/booking_detail_screen.dart';
import '../seller/create_listing_screen.dart';
import '../seller/edit_listing_screen.dart';
import 'widgets/delete_ad_dialog.dart';

class MyAdsScreen extends StatelessWidget {
  const MyAdsScreen({super.key});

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
  ) {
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
                subtitle: const Text('See public booking page', style: TextStyle(fontSize: 12, color: AppTheme.textMuted)),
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

              // 🔗 Share Ad
              ListTile(
                leading: const Icon(Icons.share_rounded, color: AppTheme.primaryGreen),
                title: const Text('Share Ad', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Share on WhatsApp, social media or copy link', style: TextStyle(fontSize: 12, color: AppTheme.textMuted)),
                onTap: () {
                  Navigator.pop(context);
                  ShareAdModal.show(context, listing: listing);
                },
              ),

              // ✏️ Edit Ad
              ListTile(
                leading: const Icon(Icons.edit_rounded, color: Color(0xFF2563EB)),
                title: const Text('Edit Listing', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Update price, date, or details', style: TextStyle(fontSize: 12, color: AppTheme.textMuted)),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      settings: RouteSettings(name: '/edit-ad?id=${listing.id}'),
                      builder: (_) => EditListingScreen(listing: listing),
                    ),
                  );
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

  @override
  Widget build(BuildContext context) {
    final marketplace = context.watch<MarketplaceProvider>();
    final auth = context.watch<AuthProvider>();
    final isDesktop = MediaQuery.of(context).size.width >= 768;

    final userId = auth.currentProfile?.id ?? '';
    // Safety guard: never show all listings as "mine" — show empty state if no user
    final myAds = userId.isNotEmpty
        ? marketplace.userListings(userId)
        : <ResaleListing>[];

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
                            '${myAds.length} Active Listings in Marketplace',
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

              Text(
                'My Active Advertisements (${myAds.length})',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textDark,
                ),
              ),

              const SizedBox(height: 12),

              // Ads List
              Expanded(
                child: myAds.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.inventory_2_outlined, size: 64, color: AppTheme.textMuted),
                            const SizedBox(height: 16),
                            const Text(
                              'You have not published any resale ads yet.',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.textDark),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Have a non-refundable booking you cannot use? Resell it now!',
                              style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
                            ),
                            const SizedBox(height: 20),
                            ElevatedButton.icon(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    settings: const RouteSettings(name: '/create-ad'),
                                    builder: (_) => const CreateListingScreen(),
                                  ),
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.primaryGreen,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              icon: const Icon(Icons.add_rounded),
                              label: const Text('Publish Your First Ad', style: TextStyle(fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        itemCount: myAds.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final listing = myAds[index];

                          if (isDesktop) {
                            return _buildDesktopCard(context, listing, marketplace, userId);
                          } else {
                            return _buildMobileCard(context, listing, marketplace, userId);
                          }
                        },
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
    String userId,
  ) {
    return Card(
      elevation: 1,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppTheme.borderLight),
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
                    Row(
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
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.green.shade50,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.green.shade200),
                          ),
                          child: const Text(
                            '● Active',
                            style: TextStyle(fontSize: 9.5, color: Colors.green, fontWeight: FontWeight.bold),
                          ),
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
                      style: const TextStyle(
                        color: AppTheme.primaryGreen,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),

              // ⋮ Three-dot button in right corner
              IconButton(
                icon: const Icon(Icons.more_vert_rounded, color: AppTheme.textMuted, size: 20),
                onPressed: () => _showAdOptions(context, listing, marketplace, userId),
                tooltip: 'Ad options',
                splashRadius: 20,
              ),
            ],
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
    String userId,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderLight),
        boxShadow: [
          BoxShadow(
            color: AppTheme.darkForest.withOpacity(0.04),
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
                  Row(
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
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.green.shade200),
                        ),
                        child: const Text(
                          '● Active in Feed',
                          style: TextStyle(fontSize: 10, color: Colors.green, fontWeight: FontWeight.bold),
                        ),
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
                    style: const TextStyle(color: AppTheme.primaryGreen, fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),

            // Action Buttons: View, Share, Edit, Delete
            Row(
              mainAxisSize: MainAxisSize.min,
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
                const SizedBox(width: 8),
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
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFEFF6FF),
                    foregroundColor: const Color(0xFF2563EB),
                    elevation: 0,
                    side: const BorderSide(color: Color(0xFFBFDBFE)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  icon: const Icon(Icons.edit_rounded, size: 16),
                  label: const Text('Edit Ad', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        settings: RouteSettings(name: '/edit-ad?id=${listing.id}'),
                        builder: (_) => EditListingScreen(listing: listing),
                      ),
                    );
                  },
                ),
                const SizedBox(width: 8),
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
          ],
        ),
      ),
    );
  }
}
