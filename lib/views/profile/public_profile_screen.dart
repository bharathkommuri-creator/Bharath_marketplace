import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/profile.dart';
import '../../models/resale_listing.dart';
import '../../providers/marketplace_provider.dart';
import '../../theme/app_theme.dart';
import '../detail/booking_detail_screen.dart';

class PublicProfileScreen extends StatelessWidget {
  final String userId;
  final String userName;
  final String? avatarUrl;
  final UserRole role;
  final DateTime? memberSince;

  const PublicProfileScreen({
    super.key,
    required this.userId,
    required this.userName,
    this.avatarUrl,
    required this.role,
    this.memberSince,
  });

  @override
  Widget build(BuildContext context) {
    final marketplace = context.watch<MarketplaceProvider>();
    final userListings = marketplace.userListings(userId)
        .where((l) => l.status == ListingStatus.active)
        .toList();
    final currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

    final roleLabel = role == UserRole.serviceProvider
        ? 'Service Provider'
        : role == UserRole.seller
            ? 'Verified Seller'
            : 'Marketplace Member';

    final roleColor = role == UserRole.serviceProvider
        ? const Color(0xFF2563EB)
        : role == UserRole.seller
            ? AppTheme.primaryGreen
            : const Color(0xFF7C3AED);

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: AppTheme.lightMintBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.arrow_back_rounded, color: AppTheme.darkForest, size: 20),
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Member Profile',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: AppTheme.textDark),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Profile Hero Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [roleColor.withOpacity(0.08), Colors.white],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: roleColor.withOpacity(0.2)),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 14, offset: const Offset(0, 4)),
                ],
              ),
              child: Column(
                children: [
                  Container(
                    width: 90,
                    height: 90,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: roleColor.withOpacity(0.4), width: 3),
                    ),
                    child: ClipOval(
                      child: avatarUrl != null && avatarUrl!.isNotEmpty
                          ? Image.network(avatarUrl!, fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => _buildInitialsAvatar(userName, roleColor))
                          : _buildInitialsAvatar(userName, roleColor),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(userName,
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppTheme.textDark, letterSpacing: -0.4),
                      textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                    decoration: BoxDecoration(
                      color: roleColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: roleColor.withOpacity(0.3)),
                    ),
                    child: Text(roleLabel,
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: roleColor)),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildStatChip(Icons.calendar_today_rounded, 'Member Since',
                          memberSince != null ? DateFormat('MMM yyyy').format(memberSince!) : 'N/A', AppTheme.textMuted),
                      const SizedBox(width: 12),
                      _buildStatChip(Icons.storefront_rounded, 'Active Ads', '${userListings.length}', AppTheme.primaryGreen),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    runSpacing: 6,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.connect_without_contact_rounded, color: AppTheme.primaryGreen, size: 15),
                          SizedBox(width: 4),
                          Text('Direct P2P Member', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: AppTheme.primaryGreen)),
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.phone_in_talk_rounded, color: Color(0xFF2563EB), size: 15),
                          SizedBox(width: 4),
                          Text('Verify with Host Directly', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: Color(0xFF2563EB))),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Registration Date Card
            if (memberSince != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(10)),
                      child: const Icon(Icons.event_available_rounded, color: Color(0xFFD97706), size: 20),
                    ),
                    const SizedBox(width: 14),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Account Registered On', style: TextStyle(fontSize: 11, color: AppTheme.textMuted, fontWeight: FontWeight.w500)),
                        const SizedBox(height: 2),
                        Text(DateFormat('EEEE, dd MMMM yyyy').format(memberSince!),
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppTheme.textDark)),
                      ],
                    ),
                  ],
                ),
              ),

            // Active Listings
            Row(children: [
              const Text('Active Listings', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppTheme.textDark)),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: AppTheme.primaryGreen, borderRadius: BorderRadius.circular(10)),
                child: Text('${userListings.length}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
              ),
            ]),
            const SizedBox(height: 12),
            if (userListings.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: const Column(
                  children: [
                    Icon(Icons.inbox_rounded, size: 44, color: AppTheme.textMuted),
                    SizedBox(height: 10),
                    Text('No Active Listings', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppTheme.textDark)),
                    SizedBox(height: 4),
                    Text('This member has no active resale ads right now.', style: TextStyle(fontSize: 13, color: AppTheme.textMuted), textAlign: TextAlign.center),
                  ],
                ),
              )
            else
              ...userListings.map((listing) => _buildListingCard(context, listing, currency)),
          ],
        ),
      ),
    );
  }

  Widget _buildInitialsAvatar(String name, Color color) {
    return Container(
      color: color.withOpacity(0.12),
      alignment: Alignment.center,
      child: Text(name.isNotEmpty ? name.substring(0, 1).toUpperCase() : 'U',
          style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: color)),
    );
  }

  Widget _buildStatChip(IconData icon, String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 10, color: AppTheme.textMuted)),
              Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildListingCard(BuildContext context, ResaleListing listing, NumberFormat currency) {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          settings: RouteSettings(name: '/ad?id=${listing.id}'),
          builder: (_) => BookingDetailScreen(listing: listing),
        ),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 6, offset: const Offset(0, 2))],
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(listing.booking.imageUrl, width: 64, height: 64, fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(width: 64, height: 64, color: AppTheme.lightMintBg, child: const Icon(Icons.image, color: AppTheme.primaryGreen))),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(listing.booking.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: AppTheme.textDark), maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 3),
                Text(listing.booking.location, style: const TextStyle(fontSize: 12, color: AppTheme.textMuted), maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 6),
                Row(children: [
                  Text(currency.format(listing.resalePrice), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppTheme.primaryGreen)),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: AppTheme.primaryGreen, borderRadius: BorderRadius.circular(6)),
                    child: Text('-${listing.discountPercentage}% OFF', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                  ),
                ]),
              ]),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: AppTheme.textMuted),
          ],
        ),
      ),
    );
  }
}
