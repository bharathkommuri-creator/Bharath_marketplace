import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/profile.dart';
import '../../models/resale_listing.dart';
import '../../providers/auth_provider.dart';
import '../../providers/marketplace_provider.dart';
import '../../theme/app_theme.dart';
import '../auth/auth_guard.dart';
import '../chats/chat_detail_screen.dart';
import '../feed/marketplace_feed_screen.dart';
import '../common/share_ad_modal.dart';
import '../my_ads/widgets/delete_ad_dialog.dart';
import '../profile/public_profile_screen.dart';
import '../seller/edit_listing_screen.dart';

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

  Future<void> _openGoogleMaps(BuildContext context, ResaleListing listing) async {
    final rawUrl = listing.booking.mapUrl.trim();
    if (rawUrl.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No Google Maps link was provided for this ad.'),
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    String formattedUrl = rawUrl;
    if (!formattedUrl.startsWith('http://') && !formattedUrl.startsWith('https://')) {
      formattedUrl = 'https://$formattedUrl';
    }

    try {
      final uri = Uri.parse(formattedUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        await launchUrl(uri);
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open map link: $rawUrl'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _openWhatsApp(BuildContext context, String phone, ResaleListing listing) async {
    String cleanDigits = phone.replaceAll(RegExp(r'[^\d]'), '');
    if (cleanDigits.length == 10) {
      cleanDigits = '91$cleanDigits';
    }
    final title = listing.booking.title;
    final dateStr = DateFormat('EEE, MMM dd, yyyy').format(listing.booking.eventDate);
    final msg = 'Hi, I am inquiring about the booking "$title" for $dateStr listed on ResaleHub.';
    final uri = Uri.parse('https://wa.me/$cleanDigits?text=${Uri.encodeComponent(msg)}');

    Clipboard.setData(ClipboardData(text: phone));
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        await launchUrl(uri);
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open WhatsApp. Phone copied: $phone'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _showProviderContactDialog(BuildContext context, ResaleListing listing) {
    final phone = listing.booking.providerPhone.isNotEmpty
        ? listing.booking.providerPhone
        : '+91 98765 43210';
    final providerName = listing.booking.providerName.isNotEmpty
        ? listing.booking.providerName
        : 'Service Provider / Host';
    final location = listing.booking.location.isNotEmpty
        ? listing.booking.location
        : 'Location Not Specified';
    final category = listing.booking.category;
    final dateStr = DateFormat('EEE, MMM dd, yyyy').format(listing.booking.eventDate);
    bool isNumberRevealed = false;

    // Helper masked phone display
    String getMaskedPhone(String raw) {
      if (raw.length <= 5) return '+91 ••••• •••••';
      final prefix = raw.substring(0, 5);
      return '$prefix •••••';
    }

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          contentPadding: const EdgeInsets.fromLTRB(22, 18, 22, 16),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.lightMintBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.business_rounded, color: AppTheme.primaryGreen, size: 22),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Host & Service Provider Details',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppTheme.textDark),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Direct contact for booking verification',
                      style: TextStyle(fontSize: 11.5, color: AppTheme.textMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Property / Business Name Banner (Mandatory)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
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
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppTheme.primaryGreen,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              category.toUpperCase(),
                              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 0.5),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(Icons.verified_rounded, size: 14, color: AppTheme.primaryGreen),
                          const SizedBox(width: 3),
                          const Text(
                            'Verified Property / Host',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.primaryGreen),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        providerName,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF14532D),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(Icons.location_on_rounded, size: 14, color: Color(0xFF166534)),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              location,
                              style: const TextStyle(fontSize: 12.5, color: Color(0xFF166534), fontWeight: FontWeight.w500),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Phone Number Box (Show Number / Copy Flow)
                const Text(
                  'HOST DESK / CONTACT PHONE',
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: AppTheme.textMuted, letterSpacing: 0.5),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppTheme.cardWhite,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.borderLight),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isNumberRevealed ? Icons.phone_rounded : Icons.lock_outline_rounded,
                        color: AppTheme.primaryGreen,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SelectableText(
                          isNumberRevealed ? phone : getMaskedPhone(phone),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: isNumberRevealed ? AppTheme.darkForest : AppTheme.textMuted,
                            letterSpacing: isNumberRevealed ? 0 : 0.8,
                          ),
                        ),
                      ),
                      if (isNumberRevealed) ...[
                        IconButton(
                          icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18, color: Color(0xFF25D366)),
                          tooltip: 'Chat on WhatsApp',
                          splashRadius: 18,
                          onPressed: () => _openWhatsApp(context, phone, listing),
                        ),
                        IconButton(
                          icon: const Icon(Icons.copy_rounded, size: 18, color: AppTheme.primaryGreen),
                          tooltip: 'Copy Number',
                          splashRadius: 18,
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: phone));
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Phone number copied: $phone'),
                                duration: const Duration(seconds: 2),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          },
                        ),
                      ] else
                        TextButton(
                          onPressed: () {
                            setDialogState(() => isNumberRevealed = true);
                            Clipboard.setData(ClipboardData(text: phone));
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Host Phone Number: $phone (Revealed & Copied!)'),
                                duration: const Duration(seconds: 3),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          },
                          style: TextButton.styleFrom(
                            foregroundColor: AppTheme.primaryGreen,
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          ),
                          child: const Text('Show', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Property Location Box
                const Text(
                  'PROPERTY LOCATION',
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: AppTheme.textMuted, letterSpacing: 0.5),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppTheme.cardWhite,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.borderLight),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.location_on_rounded, color: AppTheme.primaryGreen, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          location,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.darkForest),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Booking Context Summary
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    children: [
                      _buildDialogInfoRow('Listing Title', listing.booking.title),
                      const SizedBox(height: 6),
                      _buildDialogInfoRow('Original Booker', listing.sellerName),
                      const SizedBox(height: 6),
                      _buildDialogInfoRow('Reservation Date', dateStr),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Helpful verification guidance tip
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.lightbulb_outline_rounded, size: 16, color: Color(0xFF92400E)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'What to ask the host:\n• Verify booking listed by ${listing.sellerName}\n• Confirm reservation date ($dateStr)\n• Confirm name change / handover policy',
                          style: const TextStyle(fontSize: 11.5, color: Color(0xFF92400E), height: 1.35),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close', style: TextStyle(color: AppTheme.textMuted, fontWeight: FontWeight.bold)),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.primaryGreen,
                side: const BorderSide(color: AppTheme.primaryGreen),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              ),
              icon: const Icon(Icons.location_on_rounded, size: 15, color: AppTheme.primaryGreen),
              label: const Text('Google Maps', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
              onPressed: () => _openGoogleMaps(context, listing),
            ),
            if (isNumberRevealed) ...[
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF25D366),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                ),
                icon: const Icon(Icons.chat_rounded, size: 15),
                label: const Text('WhatsApp', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                onPressed: () => _openWhatsApp(context, phone, listing),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryGreen,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                ),
                icon: const Icon(Icons.call_rounded, size: 15),
                label: const Text('Call Host', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                onPressed: () async {
                  final cleanDigits = phone.replaceAll(RegExp(r'[^\d+]'), '');
                  final uri = Uri.parse('tel:$cleanDigits');
                  Clipboard.setData(ClipboardData(text: phone));
                  try {
                    if (await canLaunchUrl(uri)) {
                      await launchUrl(uri);
                    } else {
                      await launchUrl(uri, mode: LaunchMode.externalApplication);
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Phone number copied: $phone'),
                          behavior: SnackBarBehavior.floating,
                          duration: const Duration(seconds: 2),
                        ),
                      );
                    }
                  }
                },
              ),
            ] else
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryGreen,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                ),
                icon: const Icon(Icons.visibility_rounded, size: 16),
                label: const Text('Show Number', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                onPressed: () {
                  setDialogState(() => isNumberRevealed = true);
                  Clipboard.setData(ClipboardData(text: phone));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Host Phone Number: $phone (Revealed & Copied!)'),
                      behavior: SnackBarBehavior.floating,
                      duration: const Duration(seconds: 3),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildDialogInfoRow(String label, String val) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 11.5, color: AppTheme.textMuted)),
        Flexible(
          child: Text(
            val,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.textDark),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final marketplace = Provider.of<MarketplaceProvider>(context);
    final liveListing = marketplace.allListings.firstWhere(
      (l) => l.id == this.listing.id,
      orElse: () => this.listing,
    );
    final listing = liveListing;
    final currency = NumberFormat.currency(symbol: '\$', decimalDigits: 0);
    final isOwner = authProvider.currentProfile != null && authProvider.currentProfile!.id == listing.sellerId;
    // Guests can read the ad (photo, price, location, description) but seller,
    // host details and contact options require a login.
    final isGuest = !authProvider.isLoggedIn;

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
          // Share Ad Button
          Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: IconButton(
              tooltip: 'Share Ad',
              icon: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppTheme.lightMintBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.primaryGreen.withOpacity(0.3)),
                ),
                child: const Icon(Icons.share_rounded, color: AppTheme.primaryGreen, size: 18),
              ),
              onPressed: () => ShareAdModal.show(context, listing: listing),
            ),
          ),
          if (isOwner) ...[
            Padding(
              padding: const EdgeInsets.only(right: 8.0),
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFEFF6FF),
                  foregroundColor: const Color(0xFF2563EB),
                  elevation: 0,
                  side: const BorderSide(color: Color(0xFFBFDBFE)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                ),
                icon: const Icon(Icons.edit_rounded, size: 16),
                label: const Text('Edit Ad', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => EditListingScreen(listing: listing),
                    ),
                  );
                },
              ),
            ),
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
        ],
      ),
      body: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 960),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Photo Carousel with Overlays (multi-photo + legacy single-photo fallback)
                _ListingPhotoCarousel(listing: listing),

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

                      // Location Badge (OLX style)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFBFDBFE)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.location_on_rounded, size: 16, color: Color(0xFF2563EB)),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                listing.booking.location,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF1E40AF)),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Seller info row (clickable profile link) - hidden for guests
                      if (!isGuest)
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

                      // Connection Platform Notice Banner
                      Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0FDF4),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFBBF7D0)),
                        ),
                        child: const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.connect_without_contact_rounded, color: AppTheme.primaryGreen, size: 20),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'ResaleHub is a direct connection platform connecting buyers, sellers, and service providers. No payments are collected on this app — communicate directly with the parties to verify and finalize the booking handover.',
                                style: TextStyle(fontSize: 12, color: Color(0xFF14532D), height: 1.45),
                              ),
                            ),
                          ],
                        ),
                      ),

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
                                const Text('Seller Deposit:', style: TextStyle(color: AppTheme.badgeRed, fontWeight: FontWeight.w600)),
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
                                    const Text('(Settle directly with seller)', style: TextStyle(fontSize: 10.5, color: AppTheme.textMuted)),
                                    Text('Save ${currency.format(listing.buyerSavings)} off original',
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
                      // Guests only see a login prompt instead of any contact details.
                      isGuest
                          ? _buildGuestContactLock(context)
                          : _buildDirectContactSection(context, listing),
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
                            isGuest ? Icons.lock_outline_rounded : Icons.business_rounded,
                            'Host / Provider',
                            isGuest ? 'Log in to view' : listing.booking.providerName,
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // Share Button Box
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.darkForest,
                            side: const BorderSide(color: AppTheme.borderLight, width: 1.2),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          icon: const Icon(Icons.share_rounded, size: 18, color: AppTheme.primaryGreen),
                          label: const Text(
                            'Share This Deal with Friends',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                          ),
                          onPressed: () => ShareAdModal.show(context, listing: listing),
                        ),
                      ),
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
        : 'Confirmed non-refundable booking reassignment for ${listing.booking.title}. Contact the seller directly to arrange the booking transfer. Host contact details are provided above for direct verification.';
    final reason = listing.cancellationReason;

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
          if (reason != null && reason.trim().isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.help_outline_rounded, size: 17, color: Color(0xFFD97706)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Reason for Reselling',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF92400E),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          reason.trim(),
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF78350F),
                            height: 1.35,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Shown to guests in place of seller/host contact details.
  Widget _buildGuestContactLock(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.cardWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.lock_outline_rounded, color: AppTheme.primaryGreen, size: 20),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Log in to contact the seller & host',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppTheme.textDark),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Seller and host details, chat and phone numbers are available to logged-in members. It only takes a minute to sign up.',
            style: TextStyle(fontSize: 12.5, height: 1.4, color: AppTheme.textMuted),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => requireLogin(context),
              icon: const Icon(Icons.login_rounded, size: 18),
              label: const Text('Log In / Sign Up', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDirectContactSection(BuildContext context, ResaleListing listing) {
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
                            final auth = Provider.of<AuthProvider>(context, listen: false);
                            final currentUserId = auth.currentProfile?.id ?? '';
                            if (currentUserId == listing.sellerId) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('This is your own listing.'),
                                  duration: Duration(seconds: 2),
                                ),
                              );
                              return;
                            }
                            final threadId = '${listing.id}_$currentUserId';
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                settings: RouteSettings(name: '/chat?id=${listing.id}'),
                                builder: (_) => ChatDetailScreen(
                                  listing: listing,
                                  threadId: threadId,
                                  buyerId: currentUserId,
                                  otherUserName: listing.sellerName,
                                ),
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
                          icon: const Icon(Icons.support_agent_rounded, size: 15),
                          label: const Text('Contact Service Provider / Host', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                          onPressed: () => _showProviderContactDialog(context, listing),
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
}

class _ListingPhotoCarousel extends StatefulWidget {
  final ResaleListing listing;

  const _ListingPhotoCarousel({required this.listing});

  @override
  State<_ListingPhotoCarousel> createState() => _ListingPhotoCarouselState();
}

class _ListingPhotoCarouselState extends State<_ListingPhotoCarousel> {
  final PageController _pageController = PageController();
  int _currentIndex = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToPage(int target, int total) {
    if (target < 0 || target >= total) return;
    _pageController.animateToPage(
      target,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final listing = widget.listing;
    final photos = listing.booking.galleryImages;
    final total = photos.length;
    final safeIndex = _currentIndex >= total ? 0 : _currentIndex;

    return SizedBox(
      height: 280,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(
              dragDevices: {
                PointerDeviceKind.touch,
                PointerDeviceKind.mouse,
                PointerDeviceKind.trackpad,
              },
            ),
            child: PageView.builder(
              controller: _pageController,
              itemCount: total,
              onPageChanged: (idx) {
                if (mounted) setState(() => _currentIndex = idx);
              },
              itemBuilder: (context, index) {
                return Image.network(
                  photos[index],
                  height: 280,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    height: 280,
                    color: AppTheme.lightMintBg,
                    child: const Center(
                      child: Icon(Icons.hotel, size: 60, color: AppTheme.primaryGreen),
                    ),
                  ),
                );
              },
            ),
          ),

          // Discount Badge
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
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
          ),

          // Provider Verified Badge
          if (listing.booking.isVerified)
            Positioned(
              top: 16,
              right: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 6),
                  ],
                ),
                child: const Row(
                  children: [
                    Icon(Icons.verified, color: AppTheme.primaryGreen, size: 16),
                    SizedBox(width: 4),
                    Text(
                      'Provider Verified',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: AppTheme.darkForest,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Prev / Next Arrows + Dots + Counter when multiple photos exist
          if (total > 1) ...[
            if (safeIndex > 0)
              Positioned(
                left: 12,
                top: 0,
                bottom: 0,
                child: Center(
                  child: Material(
                    color: Colors.black.withOpacity(0.45),
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => _goToPage(safeIndex - 1, total),
                      child: const Padding(
                        padding: EdgeInsets.all(8),
                        child: Icon(
                          Icons.chevron_left_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (safeIndex < total - 1)
              Positioned(
                right: 12,
                top: 0,
                bottom: 0,
                child: Center(
                  child: Material(
                    color: Colors.black.withOpacity(0.45),
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => _goToPage(safeIndex + 1, total),
                      child: const Padding(
                        padding: EdgeInsets.all(8),
                        child: Icon(
                          Icons.chevron_right_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // Dot Indicators (Bottom Center)
            Positioned(
              bottom: 12,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.45),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(total, (idx) {
                      final isActive = idx == safeIndex;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: isActive ? 18 : 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: isActive
                              ? const Color(0xFF22C55E)
                              : Colors.white.withOpacity(0.65),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      );
                    }),
                  ),
                ),
              ),
            ),

            // Photo Count Badge (e.g. "1/5")
            Positioned(
              bottom: 12,
              right: 14,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.65),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.photo_library_outlined,
                      size: 13,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${safeIndex + 1}/$total',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
