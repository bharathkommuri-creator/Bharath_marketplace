import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/profile.dart';
import '../../models/resale_listing.dart';
import '../../providers/auth_provider.dart';
import '../../providers/marketplace_provider.dart';
import '../../providers/transfer_provider.dart';
import '../../theme/app_theme.dart';
import '../feed/marketplace_feed_screen.dart';
import '../my_ads/widgets/delete_ad_dialog.dart';
import '../profile/public_profile_screen.dart';
import 'widgets/tri_party_chat.dart';
import 'widgets/tri_party_status_stepper.dart';

class BookingDetailScreen extends StatelessWidget {
  final ResaleListing listing;

  const BookingDetailScreen({super.key, required this.listing});

  Future<void> _handleDelete(BuildContext context, String sellerId) async {
    final marketplace = Provider.of<MarketplaceProvider>(context, listen: false);
    final bool? deleted = await DeleteAdDialog.show(
      context,
      listing: listing,
      sellerId: sellerId,
      marketplace: marketplace,
    );

    if (deleted == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✓ Listing successfully deleted.'),
          backgroundColor: AppTheme.primaryGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.pop(context);
    }
  }

  void _showContactDialog(BuildContext context, String name, String phone, String role) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.phone_in_talk_rounded, color: AppTheme.primaryGreen, size: 24),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Contact $name',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Role: $role',
              style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppTheme.lightMintBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.primaryGreen.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.phone_rounded, color: AppTheme.primaryGreen, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SelectableText(
                      phone.isNotEmpty ? phone : '+91 98765 43210 (Host Desk)',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppTheme.darkForest),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Tip: You can also verify booking details and complete the official name transfer in the 3-Party Chat room below.',
              style: TextStyle(fontSize: 12, color: AppTheme.textMuted, height: 1.4),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryGreen,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final transferProvider = Provider.of<TransferProvider>(context);

    // Retrieve active step from live Provider state
    final currentStep = transferProvider.getStepForListing(listing.id);
    final currency = NumberFormat.currency(symbol: '\$', decimalDigits: 0);
    final isOwner = authProvider.currentProfile != null && authProvider.currentProfile!.id == listing.sellerId;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        titleSpacing: 0,
        leading: IconButton(
          tooltip: 'Back to Feed',
          icon: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: AppTheme.lightMintBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.arrow_back_rounded, color: AppTheme.darkForest, size: 20),
          ),
          onPressed: () {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const MarketplaceFeedScreen()),
              );
            }
          },
        ),
        title: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const MarketplaceFeedScreen()),
              );
            }
          },
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Text(
              'ResaleHub',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppTheme.darkForest,
              ),
            ),
          ),
        ),
        actions: [
          if (isOwner)
            Padding(
              padding: const EdgeInsets.only(right: 14.0),
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade50,
                  foregroundColor: Colors.red.shade700,
                  elevation: 0,
                  side: BorderSide(color: Colors.red.shade200),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                ),
                icon: const Icon(Icons.delete_outline_rounded, size: 16),
                label: const Text('Delete Listing', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                onPressed: () => _handleDelete(context, authProvider.currentProfile!.id),
              ),
            ),
        ],
      ),
      body: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 960),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Image with Overlays
                Stack(
                  children: [
                    Image.network(
                      listing.booking.imageUrl,
                      height: 260,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        height: 260,
                        color: AppTheme.lightMintBg,
                        child: const Center(child: Icon(Icons.hotel, size: 60, color: AppTheme.primaryGreen)),
                      ),
                    ),
                    Positioned(
                      top: 16,
                      left: 16,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryGreen,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '-${listing.discountPercentage}% DISCOUNT',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ),
                    ),
                    if (listing.booking.isVerified)
                      Positioned(
                        top: 16,
                        right: 16,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 6)],
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.verified, color: AppTheme.primaryGreen, size: 16),
                              SizedBox(width: 4),
                              Text(
                                'Provider Verified',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppTheme.darkForest),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),

                Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Category & Title
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppTheme.lightMintBg,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          listing.booking.category.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryGreen,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        listing.booking.title,
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: AppTheme.textDark),
                      ),
                      const SizedBox(height: 8),

                      Row(
                        children: [
                          const Icon(Icons.location_on_outlined, size: 16, color: AppTheme.textMuted),
                          const SizedBox(width: 4),
                          Text(
                            listing.booking.location,
                            style: const TextStyle(fontSize: 14, color: AppTheme.textMuted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // Seller info row (clickable profile link)
                      GestureDetector(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PublicProfileScreen(
                              userId: listing.sellerId,
                              userName: listing.sellerName,
                              role: UserRole.seller,
                            ),
                          ),
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: AppTheme.lightMintBg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const CircleAvatar(
                                radius: 13,
                                backgroundColor: AppTheme.primaryGreen,
                                child: Icon(Icons.person, size: 14, color: Colors.white),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'Listed by ${listing.sellerName}',
                                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppTheme.darkForest),
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(Icons.open_in_new_rounded, size: 13, color: AppTheme.primaryGreen),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Pricing & Savings Breakdown Box
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: AppTheme.cardWhite,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppTheme.primaryGreen.withOpacity(0.3)),
                          boxShadow: [
                            BoxShadow(color: AppTheme.primaryGreen.withOpacity(0.06), blurRadius: 12, offset: const Offset(0, 4)),
                          ],
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Original Booking Price:', style: TextStyle(color: AppTheme.textMuted)),
                                Text(currency.format(listing.booking.originalPrice),
                                    style: const TextStyle(decoration: TextDecoration.lineThrough, color: AppTheme.textMuted)),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Seller Deposit Lost:', style: TextStyle(color: AppTheme.badgeRed, fontWeight: FontWeight.w600)),
                                Text('-${currency.format(listing.depositLost)}',
                                    style: const TextStyle(color: AppTheme.badgeRed, fontWeight: FontWeight.bold)),
                              ],
                            ),
                            const Divider(height: 24, color: AppTheme.borderLight),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Resale Asking Price:', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textDark)),
                                    Text('You save ${currency.format(listing.buyerSavings)}',
                                        style: const TextStyle(fontSize: 12, color: AppTheme.primaryGreen, fontWeight: FontWeight.bold)),
                                  ],
                                ),
                                Text(
                                  currency.format(listing.resalePrice),
                                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppTheme.primaryGreen),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Description & Inclusions Tab
                      _buildDescriptionCard(listing),
                      const SizedBox(height: 20),

                      // Direct Reachout Contact Box (Seller & Service Provider Phone)
                      _buildDirectContactSection(context, listing),
                      const SizedBox(height: 20),

                      // Booking Metadata Info Grid
                      Row(
                        children: [
                          _buildInfoTile(
                            Icons.calendar_month_rounded,
                            'Event Date',
                            DateFormat('EEE, MMM dd, yyyy').format(listing.booking.eventDate),
                          ),
                          const SizedBox(width: 12),
                          _buildInfoTile(
                            Icons.business_rounded,
                            'Host / Provider',
                            listing.booking.providerName,
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // 3-Party Transfer Stepper
                      TriPartyStatusStepper(currentStep: currentStep),
                      const SizedBox(height: 24),

                      // Integrated 3-Party Chat Stream
                      TriPartyChat(listing: listing),
                      const SizedBox(height: 24),

                      // Dynamic 3-Party Action Button
                      _buildActionButton(context, authProvider, transferProvider, currentStep),
                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDescriptionCard(ResaleListing listing) {
    final desc = listing.booking.description.isNotEmpty
        ? listing.booking.description
        : 'Confirmed non-refundable booking reassignment for ${listing.booking.title}. Contact the seller and service provider directly in the 3-party chat for room details, check-in instructions, and name transfer approval.';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.cardWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.description_outlined, color: AppTheme.primaryGreen, size: 20),
              SizedBox(width: 8),
              Text(
                'Description & Booking Inclusions',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppTheme.textDark),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            desc,
            style: const TextStyle(fontSize: 13.5, height: 1.55, color: AppTheme.textDark),
          ),
        ],
      ),
    );
  }

  Widget _buildDirectContactSection(BuildContext context, ResaleListing listing) {
    final providerPhone = listing.booking.providerPhone.isNotEmpty
        ? listing.booking.providerPhone
        : '+91 98765 43210';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.cardWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.contact_phone_rounded, color: AppTheme.primaryGreen, size: 20),
              SizedBox(width: 8),
              Text(
                'Direct Contact & Verification',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppTheme.textDark),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Reach out directly to both the seller and service provider to ask questions or verify booking details.',
            style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
          ),
          const SizedBox(height: 14),

          // Contact Cards Grid
          Row(
            children: [
              // 1. Seller Contact Card
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const CircleAvatar(
                            radius: 14,
                            backgroundColor: AppTheme.lightMintBg,
                            child: Icon(Icons.person, size: 16, color: AppTheme.primaryGreen),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  listing.sellerName,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const Text('Original Buyer', style: TextStyle(fontSize: 10.5, color: AppTheme.textMuted)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            side: const BorderSide(color: AppTheme.primaryGreen),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          icon: const Icon(Icons.chat_bubble_outline_rounded, size: 14, color: AppTheme.primaryGreen),
                          label: const Text('Chat with Seller', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppTheme.primaryGreen)),
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Use the 3-Party Chat room below to communicate directly with the Seller and Host.'),
                                duration: Duration(seconds: 3),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // 2. Service Provider / Host Contact Card
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFBBF7D0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const CircleAvatar(
                            radius: 14,
                            backgroundColor: Color(0xFFDCFCE7),
                            child: Icon(Icons.business_rounded, size: 16, color: AppTheme.primaryGreen),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  listing.booking.providerName,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF14532D)),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const Text('Service Provider / Host', style: TextStyle(fontSize: 10.5, color: Color(0xFF166534))),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryGreen,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          icon: const Icon(Icons.phone_rounded, size: 14),
                          label: const Text('Call Host / Desk', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                          onPressed: () => _showContactDialog(
                            context,
                            listing.booking.providerName,
                            providerPhone,
                            'Service Provider / Host Desk',
                          ),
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
    );
  }

  Widget _buildInfoTile(IconData icon, String title, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.lightMintBg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, color: AppTheme.primaryGreen, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 11, color: AppTheme.textMuted)),
                  const SizedBox(height: 2),
                  Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.textDark), maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton(
    BuildContext context,
    AuthProvider authProvider,
    TransferProvider transferProvider,
    TransferStep step,
  ) {
    final role = authProvider.currentRole;

    if (step == TransferStep.completed) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.lightMintBg,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Center(
          child: Text(
            '✓ Transfer Complete - Booking Successfully Reassigned',
            style: TextStyle(color: AppTheme.primaryGreen, fontWeight: FontWeight.bold, fontSize: 16),
          ),
        ),
      );
    }

    if (role == UserRole.buyer && step == TransferStep.listed) {
      return SizedBox(
        width: double.infinity,
        height: 52,
        child: ElevatedButton.icon(
          icon: const Icon(Icons.shopping_cart_checkout_rounded),
          label: const Text('Buy / Claim Slot Now', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          onPressed: () {
            final profile = authProvider.currentProfile;
            if (profile == null) return;
            try {
              transferProvider.claimSlot(listing, profile);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Slot claimed! Funds held in 3-party escrow until Provider approves.'),
                  backgroundColor: AppTheme.primaryGreen,
                ),
              );
            } on UnimplementedError catch (e) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Not allowed: $e'), backgroundColor: Colors.red),
              );
            } on StateError catch (e) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('State error: $e'), backgroundColor: Colors.orange),
              );
            }
          },
        ),
      );
    }

    if (role == UserRole.serviceProvider && step == TransferStep.claimed) {
      return SizedBox(
        width: double.infinity,
        height: 52,
        child: ElevatedButton.icon(
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2563EB)),
          icon: const Icon(Icons.verified_user_rounded),
          label: const Text('Verify Guest Transfer & Approve', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          onPressed: () {
            final profile = authProvider.currentProfile;
            if (profile == null) return;
            try {
              transferProvider.providerApprove(listing, profile);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Service Provider approved reservation transfer!'),
                  backgroundColor: Color(0xFF2563EB),
                ),
              );
            } on UnimplementedError catch (e) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Unauthorized: $e'), backgroundColor: Colors.red),
              );
            } on StateError catch (e) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('State error: $e'), backgroundColor: Colors.orange),
              );
            }
          },
        ),
      );
    }

    if (role == UserRole.seller && step == TransferStep.providerVerified) {
      return SizedBox(
        width: double.infinity,
        height: 52,
        child: ElevatedButton.icon(
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFD97706)),
          icon: const Icon(Icons.lock_open_rounded),
          label: const Text('Release Slot & Receive Payout', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          onPressed: () {
            final profile = authProvider.currentProfile;
            if (profile == null) return;
            try {
              transferProvider.sellerComplete(listing, profile);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Payout released! Escrow transfer complete.'),
                  backgroundColor: Color(0xFFD97706),
                ),
              );
            } on UnimplementedError catch (e) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Not allowed: $e'), backgroundColor: Colors.red),
              );
            } on StateError catch (e) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('State error: $e'), backgroundColor: Colors.orange),
              );
            }
          },
        ),
      );
    }

    return const SizedBox.shrink();
  }
}
