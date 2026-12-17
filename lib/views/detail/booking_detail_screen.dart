import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/profile.dart';
import '../../models/resale_listing.dart';
import '../../providers/auth_provider.dart';
import '../../providers/block_provider.dart';
import '../../providers/marketplace_provider.dart';
import '../../theme/app_theme.dart';
import '../auth/auth_guard.dart';
import '../chats/chat_detail_screen.dart';
import '../common/block_user_dialog.dart';
import '../common/share_ad_modal.dart';
import '../my_ads/widgets/delete_ad_dialog.dart';
import '../profile/public_profile_screen.dart';
import '../seller/edit_listing_screen.dart';
import 'widgets/report_ad_dialog.dart';

class BookingDetailScreen extends StatefulWidget {
  final ResaleListing listing;

  const BookingDetailScreen({super.key, required this.listing});

  @override
  State<BookingDetailScreen> createState() => _BookingDetailScreenState();
}

class _BookingDetailScreenState extends State<BookingDetailScreen> {
  bool _didTrackViewAttempt = false;

  ResaleListing get listing => widget.listing;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _trackListingViewOnce();
    });
  }

  void _trackListingViewOnce() {
    if (_didTrackViewAttempt) return;
    _didTrackViewAttempt = true;
    try {
      final auth = Provider.of<AuthProvider?>(context, listen: false);
      final marketplace =
          Provider.of<MarketplaceProvider?>(context, listen: false);
      if (marketplace == null) return;
      final currentUserId =
          (auth != null && auth.isLoggedIn) ? auth.currentProfile?.id : null;
      marketplace.recordListingViewIfEligible(
        listingId: listing.id,
        sellerId: listing.sellerId,
        currentUserId: currentUserId,
      );
    } catch (_) {
      // Never block BookingDetailScreen rendering on analytics/view errors.
    }
  }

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

  Future<void> _handleReportListing(
    BuildContext context,
    ResaleListing activeListing,
  ) async {
    final loggedIn = await requireLogin(context);
    if (!loggedIn || !context.mounted) return;

    final profile =
        Provider.of<AuthProvider>(context, listen: false).currentProfile;
    if (profile == null) return;

    if (profile.id == activeListing.sellerId) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You cannot report your own listing.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final blockedSeller = await ReportAdDialog.show(
      context,
      listing: activeListing,
      reporterId: profile.id,
    );
    if (blockedSeller && context.mounted) {
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      } else {
        Navigator.pushReplacementNamed(context, '/');
      }
    }
  }

  Future<void> _handleBlockSeller(
    BuildContext context,
    ResaleListing activeListing,
  ) async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final blockProvider = Provider.of<BlockProvider?>(context, listen: false);
    final currentUserId = auth.currentProfile?.id ?? '';
    if (!auth.isLoggedIn ||
        blockProvider == null ||
        currentUserId.isEmpty ||
        activeListing.sellerId.trim().isEmpty ||
        currentUserId == activeListing.sellerId) {
      return;
    }

    final sellerLabel = activeListing.sellerName.trim().isNotEmpty
        ? activeListing.sellerName.trim()
        : 'Seller';
    final confirmed = await BlockUserDialog.confirm(
      context,
      userName: sellerLabel,
    );
    if (!confirmed || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final ok = await blockProvider.blockUser(
      activeListing.sellerId,
      currentUserId: currentUserId,
    );
    if (!context.mounted) return;

    if (ok) {
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      } else {
        Navigator.pushReplacementNamed(context, '/');
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text('$sellerLabel has been blocked.'),
          backgroundColor: AppTheme.darkForest,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            blockProvider.lastError ?? 'Unable to block seller right now.',
          ),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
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
          content: SelectionArea(
            child: SingleChildScrollView(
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
                        child: Text(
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
                        SelectionContainer.disabled(
                          child: IconButton(
                            icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18, color: Color(0xFF25D366)),
                            tooltip: 'Chat on WhatsApp',
                            splashRadius: 18,
                            onPressed: () => _openWhatsApp(context, phone, listing),
                          ),
                        ),
                        SelectionContainer.disabled(
                          child: IconButton(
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
                        ),
                      ] else
                        SelectionContainer.disabled(
                          child: TextButton(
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
            if (isNumberRevealed)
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
              )
            else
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
    final blockProvider = Provider.of<BlockProvider?>(context);
    final liveListing =
        marketplace.findCachedListingById(this.listing.id) ?? this.listing;
    final listing = liveListing;
    final currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
    final isOwner = authProvider.currentProfile != null && authProvider.currentProfile!.id == listing.sellerId;
    // Guests can read the ad (photo, price, location, description) but seller,
    // host details and contact options require a login.
    final isGuest = !authProvider.isLoggedIn;
    final canBlockSeller = !isGuest &&
        !isOwner &&
        blockProvider != null &&
        listing.sellerId.trim().isNotEmpty;
    final isSellerBlocked =
        canBlockSeller && blockProvider.isBlocked(listing.sellerId);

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
              Navigator.pushReplacementNamed(context, '/');
            }
          },
        ),
        title: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              Navigator.pushReplacementNamed(context, '/');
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
          if (!isOwner)
            Padding(
              padding: EdgeInsets.only(right: canBlockSeller && !isSellerBlocked ? 6.0 : 12.0),
              child: IconButton(
                tooltip: 'Report Listing',
                icon: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Icon(Icons.flag_outlined, color: Colors.red.shade700, size: 18),
                ),
                onPressed: () => _handleReportListing(context, listing),
              ),
            ),
          if (canBlockSeller && !isSellerBlocked)
            Padding(
              padding: const EdgeInsets.only(right: 12.0),
              child: IconButton(
                tooltip: 'Block Seller',
                icon: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Icon(Icons.block_rounded, color: Colors.red.shade700, size: 18),
                ),
                onPressed: () => _handleBlockSeller(context, listing),
              ),
            ),
          if (isOwner) ...[
            if (!listing.isTransferred)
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
                        settings: RouteSettings(name: '/edit-ad?id=${listing.id}'),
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
          child: SelectionArea(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (MediaQuery.sizeOf(context).width >= 768)
                    _buildDesktopBreadcrumbBar(context, listing, marketplace),
                  // Top Photo Carousel with Overlays (multi-photo + legacy single-photo fallback)
                  SelectionContainer.disabled(
                    child: _ListingPhotoCarousel(listing: listing),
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
                        SelectionContainer.disabled(
                          child: GestureDetector(
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                settings: RouteSettings(name: '/seller?id=${listing.sellerId}'),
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
                      _buildPricingSummaryCard(listing, currency),
                      const SizedBox(height: 20),

                      // Description & Inclusions Tab
                      _buildDescriptionCard(listing),
                      const SizedBox(height: 20),

                      // Direct Reachout Contact Box (Seller & Service Provider Phone)
                      // Guests only see a login prompt; blocked sellers show an Unblock state.
                      isGuest
                          ? _buildGuestContactLock(context)
                          : isSellerBlocked
                              ? _buildBlockedSellerSection(
                                  context,
                                  listing,
                                  blockProvider,
                                  authProvider.currentProfile?.id ?? '',
                                )
                              : _buildDirectContactSection(context, listing),
                      const SizedBox(height: 20),

                      // Booking Metadata Info Grid (Calendar-Tile Countdown + Host/Provider)
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final wide = constraints.maxWidth >= 560;
                          if (wide) {
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: _buildCalendarCountdownCard(
                                    listing.booking.eventDate,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                _buildInfoTile(
                                  isGuest
                                      ? Icons.lock_outline_rounded
                                      : Icons.business_rounded,
                                  'Host / Provider',
                                  isGuest
                                      ? 'Log in to view'
                                      : listing.booking.providerName,
                                ),
                              ],
                            );
                          }
                          return Column(
                            children: [
                              _buildCalendarCountdownCard(
                                listing.booking.eventDate,
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  _buildInfoTile(
                                    isGuest
                                        ? Icons.lock_outline_rounded
                                        : Icons.business_rounded,
                                    'Host / Provider',
                                    isGuest
                                        ? 'Log in to view'
                                        : listing.booking.providerName,
                                  ),
                                ],
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 24),

                      // Share Button Box
                      SelectionContainer.disabled(
                        child: SizedBox(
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
                      ),
                      if (!isOwner) ...[
                        const SizedBox(height: 12),
                        Center(
                          child: SelectionContainer.disabled(
                            child: Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 12,
                              runSpacing: 6,
                              children: [
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    foregroundColor: Colors.red.shade700,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 10,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  icon: Icon(
                                    Icons.flag_outlined,
                                    size: 17,
                                    color: Colors.red.shade700,
                                  ),
                                  label: const Text(
                                    'Report Listing',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  onPressed: () =>
                                      _handleReportListing(context, listing),
                                ),
                                if (canBlockSeller && !isSellerBlocked)
                                  TextButton.icon(
                                    style: TextButton.styleFrom(
                                      foregroundColor: Colors.red.shade800,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 10,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    icon: Icon(
                                      Icons.block_rounded,
                                      size: 17,
                                      color: Colors.red.shade800,
                                    ),
                                    label: const Text(
                                      'Block Seller',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    onPressed: () =>
                                        _handleBlockSeller(context, listing),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ],
            ),
          ),
          ),
        ),
      ),
    );
  }

  Widget _buildCalendarCountdownCard(DateTime eventDate) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final localEvent = eventDate.toLocal();
    final eventDay = DateTime(localEvent.year, localEvent.month, localEvent.day);
    final daysAway = eventDay.difference(today).inDays;

    final String countdownLabel;
    final Color pillBg;
    final Color pillFg;
    final Color pillBorder;
    final Color headerBg;

    if (daysAway < 0) {
      countdownLabel = 'Event date passed';
      pillBg = const Color(0xFFF1F5F9);
      pillFg = const Color(0xFF64748B);
      pillBorder = const Color(0xFFCBD5E1);
      headerBg = const Color(0xFF64748B);
    } else if (daysAway == 0) {
      countdownLabel = 'Happening Today';
      pillBg = const Color(0xFFFEE2E2);
      pillFg = const Color(0xFFB91C1C);
      pillBorder = const Color(0xFFFECACA);
      headerBg = const Color(0xFFDC2626);
    } else if (daysAway == 1) {
      countdownLabel = 'Tomorrow';
      pillBg = const Color(0xFFFEE2E2);
      pillFg = const Color(0xFFB91C1C);
      pillBorder = const Color(0xFFFECACA);
      headerBg = const Color(0xFFDC2626);
    } else if (daysAway <= 7) {
      countdownLabel = 'In $daysAway days';
      pillBg = const Color(0xFFFEF3C7);
      pillFg = const Color(0xFFB45309);
      pillBorder = const Color(0xFFFDE68A);
      headerBg = const Color(0xFFD97706);
    } else {
      countdownLabel = 'In $daysAway days';
      pillBg = AppTheme.lightMintBg;
      pillFg = AppTheme.darkForest;
      pillBorder = AppTheme.primaryGreen.withOpacity(0.35);
      headerBg = AppTheme.primaryGreen;
    }

    final monthDayHeader =
        '${DateFormat('MMM').format(localEvent).toUpperCase()} • ${DateFormat('EEE').format(localEvent).toUpperCase()}';
    final dayNumber = DateFormat('dd').format(localEvent);
    final fullDateText = DateFormat('EEEE, MMM dd, yyyy').format(localEvent);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.cardWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 60,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFCBD5E1)),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 3.5),
                  color: headerBg,
                  alignment: Alignment.center,
                  child: Text(
                    monthDayHeader,
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 8.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: Text(
                      dayNumber,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: AppTheme.textDark,
                        height: 1.0,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  'Event Date',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppTheme.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  fullDateText,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textDark,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: pillBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: pillBorder),
                  ),
                  child: Text(
                    countdownLabel,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: pillFg,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPricingSummaryCard(ResaleListing listing, NumberFormat currency) {
    final orig = listing.booking.originalPrice;
    final resale = listing.resalePrice;
    final savings = (orig - resale).clamp(0.0, double.infinity);
    final hasValidSplit = orig > 0 && resale < orig;
    final payRatio = hasValidSplit
        ? (resale / orig).clamp(0.0, 1.0)
        : 1.0;
    final saveRatio = hasValidSplit
        ? (savings / orig).clamp(0.0, 1.0)
        : 0.0;
    final payFlex = (payRatio * 1000).round().clamp(0, 1000);
    final saveFlex = (saveRatio * 1000).round().clamp(0, 1000);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.cardWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.primaryGreen.withOpacity(0.3)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryGreen.withOpacity(0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Original Booking Price:',
                style: TextStyle(color: AppTheme.textMuted),
              ),
              Text(
                currency.format(orig),
                style: const TextStyle(
                  decoration: TextDecoration.lineThrough,
                  color: AppTheme.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Seller Deposit:',
                style: TextStyle(
                  color: AppTheme.badgeRed,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                '-${currency.format(listing.depositLost)}',
                style: const TextStyle(
                  color: AppTheme.badgeRed,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const Divider(height: 24, color: AppTheme.borderLight),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Resale Asking Price:',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textDark,
                      ),
                    ),
                    const Text(
                      '(Settle directly with seller)',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: AppTheme.textMuted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Save ${currency.format(savings)} off original',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.primaryGreen,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (listing.discountPercentage > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.lightMintBg,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: AppTheme.primaryGreen.withOpacity(0.3),
                              ),
                            ),
                            child: Text(
                              '${listing.discountPercentage}% OFF',
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.darkForest,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                currency.format(resale),
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.primaryGreen,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Proportional Price vs Savings Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: SizedBox(
              height: 11,
              child: Row(
                children: [
                  if (payFlex > 0)
                    Expanded(
                      flex: payFlex,
                      child: Container(color: AppTheme.primaryGreen),
                    ),
                  if (hasValidSplit && saveFlex > 0)
                    Expanded(
                      flex: saveFlex,
                      child: Container(color: const Color(0xFFA7F3D0)),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: AppTheme.primaryGreen,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    'You Pay: ${currency.format(resale)}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textDark,
                    ),
                  ),
                ],
              ),
              if (hasValidSplit)
                Flexible(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Color(0xFFA7F3D0),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          'You Save: ${currency.format(savings)} (${listing.discountPercentage}% OFF)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.primaryGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopBreadcrumbBar(
    BuildContext context,
    ResaleListing listing,
    MarketplaceProvider marketplace,
  ) {
    final locationParts = listing.booking.location
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final shortLocation =
        locationParts.isNotEmpty ? locationParts.first : listing.booking.location;

    void navigateToFeedCategory(String category) {
      marketplace.selectCategory(category);
      if (Navigator.canPop(context)) {
        Navigator.popUntil(context, (route) => route.isFirst);
      } else {
        Navigator.pushReplacementNamed(context, '/');
      }
    }

    return SelectionContainer.disabled(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
      child: Row(
        children: [
          InkWell(
            onTap: () => navigateToFeedCategory('All'),
            borderRadius: BorderRadius.circular(6),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Text(
                'Explore',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.primaryGreen,
                ),
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Icon(
              Icons.chevron_right_rounded,
              size: 16,
              color: AppTheme.textMuted,
            ),
          ),
          InkWell(
            onTap: () => navigateToFeedCategory(listing.booking.category),
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Text(
                listing.booking.category,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.primaryGreen,
                ),
              ),
            ),
          ),
          if (shortLocation.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Icon(
                Icons.chevron_right_rounded,
                size: 16,
                color: AppTheme.textMuted,
              ),
            ),
            Flexible(
              flex: 2,
              child: Text(
                shortLocation,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.textMuted,
                ),
              ),
            ),
          ],
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Icon(
              Icons.chevron_right_rounded,
              size: 16,
              color: AppTheme.textMuted,
            ),
          ),
          Flexible(
            flex: 3,
            child: Text(
              listing.booking.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.textDark,
              ),
            ),
          ),
        ],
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
          _ExpandableDescriptionText(text: desc),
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

  Widget _buildBlockedSellerSection(
    BuildContext context,
    ResaleListing listing,
    BlockProvider blockProvider,
    String currentUserId,
  ) {
    final sellerLabel = listing.sellerName.trim().isNotEmpty
        ? listing.sellerName.trim()
        : 'this seller';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.red.shade50.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.block_rounded, color: Colors.red.shade700, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'You blocked $sellerLabel',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: AppTheme.textDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Listings and messages from this seller are hidden. Unblock them if you want to view contact details or start a chat.',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.4,
              color: AppTheme.textMuted,
            ),
          ),
          const SizedBox(height: 14),
          SelectionContainer.disabled(
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  final ok = await blockProvider.unblockUser(
                    listing.sellerId,
                    currentUserId: currentUserId,
                  );
                  if (!context.mounted) return;
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        ok
                            ? '$sellerLabel has been unblocked.'
                            : (blockProvider.lastError ??
                                'Unable to unblock seller.'),
                      ),
                      backgroundColor:
                          ok ? AppTheme.primaryGreen : Colors.red.shade700,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.primaryGreen,
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: AppTheme.primaryGreen),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.lock_open_rounded, size: 17),
                label: const Text(
                  'Unblock',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ),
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
          SelectionContainer.disabled(
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => requireLogin(context),
                icon: const Icon(Icons.login_rounded, size: 18),
                label: const Text('Log In / Sign Up', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDirectContactSection(BuildContext context, ResaleListing listing) {
    if (listing.isTransferred) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF0FDF4),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF86EFAC)),
        ),
        child: const Row(
          children: [
            Icon(
              Icons.check_circle_rounded,
              color: AppTheme.primaryGreen,
              size: 24,
            ),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Booking Transferred',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                      color: Color(0xFF14532D),
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'This reservation has already been marked as transferred. Host contact details are closed for new inquiries.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(0xFF166534),
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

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
                      SelectionContainer.disabled(
                        child: SizedBox(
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
                      SelectionContainer.disabled(
                        child: SizedBox(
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

  Future<void> _openPhotoPopup(
    BuildContext context, {
    required List<String> photos,
    required int initialIndex,
    required String title,
  }) async {
    final lastViewed = await showDialog<int>(
      context: context,
      barrierColor: Colors.black.withOpacity(0.92),
      useSafeArea: false,
      builder: (_) => _OlxPhotoLightboxDialog(
        photos: photos,
        initialIndex: initialIndex,
        title: title,
      ),
    );
    if (lastViewed != null &&
        mounted &&
        lastViewed >= 0 &&
        lastViewed < photos.length &&
        lastViewed != _currentIndex) {
      setState(() => _currentIndex = lastViewed);
      if (_pageController.hasClients) {
        _pageController.jumpToPage(lastViewed);
      }
    }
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
                return MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () => _openPhotoPopup(
                      context,
                      photos: photos,
                      initialIndex: index,
                      title: listing.booking.title,
                    ),
                    child: Image.network(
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
            child: IgnorePointer(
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
          ),

          // Provider Verified Badge
          if (listing.booking.isVerified)
            Positioned(
              top: 16,
              right: 16,
              child: IgnorePointer(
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
            ),

          // Prev / Next Arrows + Dots when multiple photos exist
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
              child: IgnorePointer(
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
            ),
          ],

          // Expandable Photo Count / Zoom Badge (clickable like OLX)
          Positioned(
            bottom: 12,
            right: 14,
            child: Material(
              color: Colors.black.withOpacity(0.65),
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => _openPhotoPopup(
                  context,
                  photos: photos,
                  initialIndex: safeIndex,
                  title: listing.booking.title,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        total > 1
                            ? Icons.photo_library_outlined
                            : Icons.fullscreen_rounded,
                        size: 14,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        total > 1 ? '${safeIndex + 1}/$total' : 'View Photo',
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
            ),
          ),
        ],
      ),
    );
  }
}

/// OLX-style full-screen lightbox popup for viewing, zooming, and browsing
/// all uploaded listing photos with prev/next arrows and a thumbnail strip.
class _OlxPhotoLightboxDialog extends StatefulWidget {
  final List<String> photos;
  final int initialIndex;
  final String title;

  const _OlxPhotoLightboxDialog({
    required this.photos,
    required this.initialIndex,
    required this.title,
  });

  @override
  State<_OlxPhotoLightboxDialog> createState() =>
      _OlxPhotoLightboxDialogState();
}

class _OlxPhotoLightboxDialogState extends State<_OlxPhotoLightboxDialog> {
  late final PageController _controller;
  late final FocusNode _focusNode;
  late int _activeIndex;

  @override
  void initState() {
    super.initState();
    final maxIdx = widget.photos.isEmpty ? 0 : widget.photos.length - 1;
    _activeIndex = widget.initialIndex.clamp(0, maxIdx);
    _controller = PageController(initialPage: _activeIndex);
    _focusNode = FocusNode();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _jumpTo(int index) {
    if (index < 0 || index >= widget.photos.length) return;
    _controller.animateToPage(
      index,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  void _close() {
    Navigator.of(context).pop(_activeIndex);
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      _jumpTo(_activeIndex - 1);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
      _jumpTo(_activeIndex + 1);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      _close();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.photos.length;
    final isWide = MediaQuery.of(context).size.width >= 720;

    return Focus(
      focusNode: _focusNode,
      onKeyEvent: _handleKeyEvent,
      child: Material(
        color: Colors.transparent,
        child: SafeArea(
          child: Column(
            children: [
              // Top Header Bar (Title + Counter + Close X)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${_activeIndex + 1} / $total',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Material(
                      color: Colors.white.withOpacity(0.16),
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: _close,
                        child: const Tooltip(
                          message: 'Close',
                          child: Padding(
                            padding: EdgeInsets.all(10),
                            child: Icon(
                              Icons.close_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Main Zoomable Photo Stage + Left/Right Arrows
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Tapping empty dark margin outside the image closes popup
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _close,
                      child: const SizedBox.expand(),
                    ),
                    ScrollConfiguration(
                      behavior: ScrollConfiguration.of(context).copyWith(
                        dragDevices: {
                          PointerDeviceKind.touch,
                          PointerDeviceKind.mouse,
                          PointerDeviceKind.trackpad,
                        },
                      ),
                      child: PageView.builder(
                        controller: _controller,
                        itemCount: total,
                        onPageChanged: (idx) {
                          if (mounted) setState(() => _activeIndex = idx);
                        },
                        itemBuilder: (context, index) {
                          return Center(
                            child: GestureDetector(
                              // Stop backdrop close when tapping directly on image
                              onTap: () {},
                              child: InteractiveViewer(
                                minScale: 1.0,
                                maxScale: 4.0,
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: isWide ? 72 : 12,
                                    vertical: 12,
                                  ),
                                  child: Image.network(
                                    widget.photos[index],
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, __, ___) => Container(
                                      width: 280,
                                      height: 220,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withOpacity(0.08),
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: const Center(
                                        child: Icon(
                                          Icons.broken_image_outlined,
                                          color: Colors.white70,
                                          size: 52,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),

                    if (total > 1 && _activeIndex > 0)
                      Positioned(
                        left: isWide ? 20 : 8,
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: Material(
                            color: Colors.white.withOpacity(0.18),
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () => _jumpTo(_activeIndex - 1),
                              child: Padding(
                                padding: EdgeInsets.all(isWide ? 12 : 8),
                                child: Icon(
                                  Icons.chevron_left_rounded,
                                  color: Colors.white,
                                  size: isWide ? 30 : 24,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                    if (total > 1 && _activeIndex < total - 1)
                      Positioned(
                        right: isWide ? 20 : 8,
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: Material(
                            color: Colors.white.withOpacity(0.18),
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () => _jumpTo(_activeIndex + 1),
                              child: Padding(
                                padding: EdgeInsets.all(isWide ? 12 : 8),
                                child: Icon(
                                  Icons.chevron_right_rounded,
                                  color: Colors.white,
                                  size: isWide ? 30 : 24,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // OLX-style Bottom Thumbnail Strip
              if (total > 1)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(total, (idx) {
                        final selected = idx == _activeIndex;
                        return GestureDetector(
                          onTap: () => _jumpTo(idx),
                          child: MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              margin: const EdgeInsets.symmetric(horizontal: 5),
                              width: 64,
                              height: 48,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: selected
                                      ? const Color(0xFF22C55E)
                                      : Colors.white.withOpacity(0.28),
                                  width: selected ? 2.5 : 1,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: Opacity(
                                  opacity: selected ? 1.0 : 0.55,
                                  child: Image.network(
                                    widget.photos[idx],
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Container(
                                      color: Colors.white12,
                                      child: const Icon(
                                        Icons.image_outlined,
                                        color: Colors.white54,
                                        size: 18,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                )
              else
                const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExpandableDescriptionText extends StatefulWidget {
  final String text;

  const _ExpandableDescriptionText({required this.text});

  @override
  State<_ExpandableDescriptionText> createState() =>
      _ExpandableDescriptionTextState();
}

class _ExpandableDescriptionTextState
    extends State<_ExpandableDescriptionText> {
  static const TextStyle _textStyle = TextStyle(
    fontSize: 13.5,
    height: 1.55,
    color: AppTheme.textDark,
  );

  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: _textStyle),
          maxLines: 3,
          textDirection: Directionality.of(context),
        )..layout(maxWidth: constraints.maxWidth);

        final exceedsMaxLines = painter.didExceedMaxLines;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeInOut,
              alignment: Alignment.topLeft,
              child: Text(
                widget.text,
                style: _textStyle,
                maxLines: (!exceedsMaxLines || _isExpanded) ? null : 3,
                overflow: (!exceedsMaxLines || _isExpanded)
                    ? TextOverflow.visible
                    : TextOverflow.ellipsis,
              ),
            ),
            if (exceedsMaxLines) ...[
              const SizedBox(height: 6),
              SelectionContainer.disabled(
                child: InkWell(
                  onTap: () => setState(() => _isExpanded = !_isExpanded),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _isExpanded ? 'Show Less' : 'Read More',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.primaryGreen,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          _isExpanded
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          size: 18,
                          color: AppTheme.primaryGreen,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
