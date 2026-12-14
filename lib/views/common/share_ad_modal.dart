import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/resale_listing.dart';
import '../../theme/app_theme.dart';

class ShareAdModal extends StatelessWidget {
  final ResaleListing listing;

  const ShareAdModal({super.key, required this.listing});

  static Future<void> show(BuildContext context, {required ResaleListing listing}) {
    final isDesktop = MediaQuery.of(context).size.width >= 600;
    if (isDesktop) {
      return showDialog(
        context: context,
        builder: (_) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ShareAdModal(listing: listing),
          ),
        ),
      );
    }

    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: ShareAdModal(listing: listing),
      ),
    );
  }

  String _getShareUrl() {
    if (kIsWeb) {
      final origin = Uri.base.origin;
      return '$origin/ad?id=${listing.id}';
    }
    return 'https://resalehub.in/ad?id=${listing.id}';
  }

  static final NumberFormat _currency =
      NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

  String _getShareMessage(String url) {
    final savings = listing.buyerSavings > 0
        ? ' (Save ${_currency.format(listing.buyerSavings)} - ${listing.discountPercentage}% OFF)'
        : '';
    return '🔥 Check out this verified booking deal on ResaleHub!\n\n'
        '📌 ${listing.booking.title}\n'
        '💰 Asking Price: ${_currency.format(listing.resalePrice)}$savings\n'
        '📍 Location: ${listing.booking.location}\n'
        '📅 Date: ${DateFormat('dd MMM yyyy').format(listing.booking.eventDate)}\n\n'
        '👉 View listing details & connect: $url';
  }

  Future<void> _launchExternalUrl(BuildContext context, String urlString) async {
    try {
      final uri = Uri.parse(urlString);
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('[ShareAdModal] launch error: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not launch app: $e'),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final shareUrl = _getShareUrl();
    final shareMessage = _getShareMessage(shareUrl);
    final isSheet = ModalRoute.of(context) is ModalBottomSheetRoute;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, isSheet ? 12 : 20, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isSheet)
            Center(
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.share_rounded, color: AppTheme.primaryGreen, size: 22),
                  SizedBox(width: 8),
                  Text(
                    'Share Resale Ad',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textDark,
                    ),
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 22, color: AppTheme.textMuted),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Ad Summary Card
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.borderLight),
            ),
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
                      child: const Icon(Icons.hotel_rounded, color: AppTheme.primaryGreen),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        listing.booking.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: AppTheme.textDark),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Text(
                            _currency.format(listing.resalePrice),
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: AppTheme.primaryGreen),
                          ),
                          const SizedBox(width: 6),
                          if (listing.discountPercentage > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppTheme.lightMintBg,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '${listing.discountPercentage}% OFF',
                                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppTheme.darkForest),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        listing.booking.location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Social Share Buttons Row
          const Text(
            'SHARE VIA',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: Color(0xFF64748B),
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 12),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              // WhatsApp
              _buildSocialOption(
                icon: Icons.chat_rounded,
                color: const Color(0xFF25D366),
                label: 'WhatsApp',
                onTap: () {
                  final encoded = Uri.encodeComponent(shareMessage);
                  _launchExternalUrl(context, 'https://api.whatsapp.com/send?text=$encoded');
                },
              ),

              // Telegram
              _buildSocialOption(
                icon: Icons.send_rounded,
                color: const Color(0xFF0088CC),
                label: 'Telegram',
                onTap: () {
                  final encodedUrl = Uri.encodeComponent(shareUrl);
                  final encodedText = Uri.encodeComponent(shareMessage);
                  _launchExternalUrl(context, 'https://t.me/share/url?url=$encodedUrl&text=$encodedText');
                },
              ),

              // Facebook
              _buildSocialOption(
                icon: Icons.facebook_rounded,
                color: const Color(0xFF1877F2),
                label: 'Facebook',
                onTap: () {
                  final encodedUrl = Uri.encodeComponent(shareUrl);
                  _launchExternalUrl(context, 'https://www.facebook.com/sharer/sharer.php?u=$encodedUrl');
                },
              ),

              // Twitter / X
              _buildSocialOption(
                icon: Icons.tag_rounded,
                color: const Color(0xFF0F172A),
                label: 'X (Twitter)',
                onTap: () {
                  final encodedText = Uri.encodeComponent(shareMessage);
                  _launchExternalUrl(context, 'https://twitter.com/intent/tweet?text=$encodedText');
                },
              ),

              // Email
              _buildSocialOption(
                icon: Icons.email_rounded,
                color: const Color(0xFFEA4335),
                label: 'Email',
                onTap: () {
                  final subject = Uri.encodeComponent('Resale Booking Deal: ${listing.booking.title}');
                  final body = Uri.encodeComponent(shareMessage);
                  _launchExternalUrl(context, 'mailto:?subject=$subject&body=$body');
                },
              ),
            ],
          ),

          const SizedBox(height: 20),
          const Divider(height: 1, color: AppTheme.borderLight),
          const SizedBox(height: 16),

          // Copy Link Box
          const Text(
            'PAGE LINK',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: Color(0xFF64748B),
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 8),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFCBD5E1)),
            ),
            child: Row(
              children: [
                const Icon(Icons.link_rounded, size: 18, color: Color(0xFF64748B)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    shareUrl,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, color: Color(0xFF334155), fontWeight: FontWeight.w500),
                  ),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryGreen,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 14),
                  label: const Text('Copy', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: shareUrl));
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('✓ Ad link copied to clipboard!'),
                        backgroundColor: AppTheme.primaryGreen,
                        behavior: SnackBarBehavior.floating,
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSocialOption({
    required IconData icon,
    required Color color,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.textDark),
            ),
          ],
        ),
      ),
    );
  }
}
