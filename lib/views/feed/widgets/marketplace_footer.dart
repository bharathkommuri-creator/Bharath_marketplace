import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../providers/marketplace_provider.dart';
import '../../../theme/app_theme.dart';

/// Sleek, compact marketplace footer inspired by OLX, Airbnb & Amazon
class MarketplaceFooter extends StatelessWidget {
  final Function(String)? onCitySelected;

  const MarketplaceFooter({super.key, this.onCitySelected});

  void _showInfoModal(BuildContext context, String title, String content) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: Colors.white,
        titlePadding: const EdgeInsets.fromLTRB(20, 18, 12, 10),
        contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        title: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppTheme.darkForest),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close_rounded, size: 20, color: AppTheme.textMuted),
              onPressed: () => Navigator.pop(ctx),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Text(
              content,
              style: const TextStyle(fontSize: 13, height: 1.55, color: AppTheme.textDark),
            ),
          ),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryGreen,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final marketplace = Provider.of<MarketplaceProvider>(context, listen: false);
    final isDesktop = MediaQuery.of(context).size.width >= 900;
    final isTablet = MediaQuery.of(context).size.width >= 600 && !isDesktop;

    return Container(
      width: double.infinity,
      color: const Color(0xFF0F172A),
      margin: const EdgeInsets.only(top: 32),
      child: Column(
        children: [
          // Main 5-Column Grid (Compact & Sleek)
          Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 1200),
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? 24 : 16,
                vertical: isDesktop ? 28 : 20,
              ),
              child: isDesktop
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Col 1: Brand
                        Expanded(flex: 22, child: _buildBrandCol(context)),
                        const SizedBox(width: 20),
                        // Col 2: Categories
                        Expanded(flex: 19, child: _buildCategoriesCol(marketplace)),
                        const SizedBox(width: 16),
                        // Col 3: Cities
                        Expanded(flex: 17, child: _buildCitiesCol()),
                        const SizedBox(width: 16),
                        // Col 4: Help & Support
                        Expanded(flex: 21, child: _buildHelpCol(context)),
                        const SizedBox(width: 16),
                        // Col 5: App Download & Social
                        Expanded(flex: 21, child: _buildAppCol(context)),
                      ],
                    )
                  : isTablet
                      ? Wrap(
                          spacing: 24,
                          runSpacing: 20,
                          children: [
                            SizedBox(width: 240, child: _buildBrandCol(context)),
                            SizedBox(width: 160, child: _buildCategoriesCol(marketplace)),
                            SizedBox(width: 140, child: _buildCitiesCol()),
                            SizedBox(width: 170, child: _buildHelpCol(context)),
                            SizedBox(width: 200, child: _buildAppCol(context)),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildBrandCol(context),
                            const SizedBox(height: 18),
                            _buildCategoriesCol(marketplace),
                            const SizedBox(height: 18),
                            _buildCitiesCol(),
                            const SizedBox(height: 18),
                            _buildHelpCol(context),
                            const SizedBox(height: 18),
                            _buildAppCol(context),
                          ],
                        ),
            ),
          ),

          // Trust Badges Bar (Single compact line)
          Container(
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Color(0xFF1E293B), width: 1)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Center(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 1200),
                child: Wrap(
                  spacing: 20,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    _buildTrustBadge('🔒', '256-bit Secure Platform'),
                    _buildTrustBadge('✅', 'Verified Direct Connection'),
                    _buildTrustBadge('🏆', '10,000+ Verified Listings'),
                    _buildTrustBadge('⭐', '4.8/5 User Rating'),
                    _buildTrustBadge('💬', 'Direct Chat & Phone Connect'),
                  ],
                ),
              ),
            ),
          ),

          // Bottom Bar (Compact Copyright & Legal Links)
          Container(
            color: const Color(0xFF0A0F1A),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Center(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 1200),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      '© 2026 ResaleHub Technologies Pvt. Ltd. · All rights reserved · Made with ❤️ in India 🇮🇳',
                      style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                    ),
                    Wrap(
                      spacing: 14,
                      children: [
                        _buildLegalLink('Privacy Policy', () => _showInfoModal(context, 'Privacy Policy', 'ResaleHub adheres to the Digital Personal Data Protection (DPDP) Act. We never sell personal data.')),
                        _buildLegalLink('Terms of Use', () => _showInfoModal(context, 'Terms of Use', 'By using ResaleHub, you agree to direct buyer-seller transfer terms and host re-issuance guidelines.')),
                        _buildLegalLink('Cookie Policy', () => _showInfoModal(context, 'Cookie Policy', 'We use essential session cookies to keep you logged in and preserve search filters.')),
                        _buildLegalLink('Grievance Officer', () => _showInfoModal(context, 'Grievance Officer', 'Grievance Officer: Mr. Rajesh Kumar\nEmail: grievance@resalehub.in\nAddress: Hitec City, Hyderabad, 500081')),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- Column 1: Brand ---
  Widget _buildBrandCol(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: AppTheme.primaryGreen,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Center(
                child: Text('⇄', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              'ResaleHub',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: -0.4),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          "India's premier verified marketplace connecting booking sellers directly with buyers and host properties safely.",
          style: TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8), height: 1.45),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _buildSocialBtn('f', () => _showInfoModal(context, 'Facebook Community', 'Join our Facebook community with over 45,000 members.')),
            const SizedBox(width: 6),
            _buildSocialBtn('in', () => _showInfoModal(context, 'LinkedIn Network', 'Connect with verified hospitality partners on LinkedIn.')),
            const SizedBox(width: 6),
            _buildSocialBtn('𝕏', () => _showInfoModal(context, 'Twitter / X Deals', 'Follow @ResaleHubIndia on X for flash resale discounts!')),
            const SizedBox(width: 6),
            _buildSocialBtn('▶', () => _showInfoModal(context, 'YouTube Channel', 'Watch video guides on how to transfer hotel and venue bookings safely.')),
          ],
        ),
      ],
    );
  }

  // --- Column 2: Categories ---
  Widget _buildCategoriesCol(MarketplaceProvider marketplace) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader('CATEGORIES'),
        _buildFooterLink('🏨 Hotels & Resorts', () => marketplace.selectCategory('Hotels')),
        _buildFooterLink('🏛️ Banquet & Halls', () => marketplace.selectCategory('Venues')),
        _buildFooterLink('🎉 Events & Shows', () => marketplace.selectCategory('Events')),
        _buildFooterLink('🍽️ Catering Services', () => marketplace.selectCategory('Catering')),
        _buildFooterLink('📸 Photography', () => marketplace.selectCategory('Photography')),
        _buildFooterLink('💪 Gym Memberships', () => marketplace.selectCategory('Gyms')),
        _buildFooterLink('🌿 Spa & Wellness', () => marketplace.selectCategory('Hotels')),
        _buildFooterLink('✈️ Travel Packages', () => marketplace.selectCategory('Events')),
        _buildFooterLink('✨ Others & More', () => marketplace.selectCategory('Others')),
      ],
    );
  }

  // --- Column 3: Cities ---
  Widget _buildCitiesCol() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader('POPULAR CITIES'),
        _buildFooterLink('📍 Hyderabad', () => onCitySelected?.call('Hyderabad')),
        _buildFooterLink('📍 Bangalore', () => onCitySelected?.call('Bangalore')),
        _buildFooterLink('📍 Mumbai', () => onCitySelected?.call('Mumbai')),
        _buildFooterLink('📍 Delhi NCR', () => onCitySelected?.call('Delhi')),
        _buildFooterLink('📍 Chennai', () => onCitySelected?.call('Chennai')),
        _buildFooterLink('📍 Pune', () => onCitySelected?.call('Pune')),
        _buildFooterLink('📍 Jaipur', () => onCitySelected?.call('Jaipur')),
        _buildFooterLink('📍 Goa', () => onCitySelected?.call('Goa')),
      ],
    );
  }

  // --- Column 4: Help & Support ---
  Widget _buildHelpCol(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader('HELP & SUPPORT'),
        _buildFooterLink('❓ How It Works', () => _showInfoModal(
          context,
          '❓ How ResaleHub Works',
          '1. Seller Lists: Original buyers list non-refundable bookings with verified host details.\n2. Private Chat: Buyers message the seller directly in a private 1-to-1 conversation.\n3. Direct Handover: Contact the host/provider to verify and finalize the transfer.',
        )),
        _buildFooterLink('🛡️ Safety Tips', () => _showInfoModal(
          context,
          '🛡️ Safety & Fraud Prevention Tips',
          '• Communicate directly with the verified seller.\n• Verify Booking ID directly with the host/service provider desk.\n• Confirm reassignment terms before making payment.',
        )),
        _buildFooterLink('📋 Posting Rules', () => _showInfoModal(
          context,
          '📋 Seller Posting Guidelines',
          '• Genuine Bookings Only: Hold a valid paid booking voucher.\n• Accurate Pricing: State the original price and genuine resale discount.\n• Attach Proof: Legitimate invoice screenshot required.',
        )),
        _buildFooterLink('💸 Platform Info', () => _showInfoModal(
          context,
          '💸 Platform Info & Free Connection',
          '• Ad Posting Fee: FREE (₹0)\n• Seller Commission: 0% — 100% Free connection platform for buyers, sellers & providers.',
        )),
        _buildFooterLink('📞 Contact Support', () => _showInfoModal(
          context,
          '📞 Contact Support & Help Desk',
          '• Helpline: 1800-123-RESALE (737253)\n• Email: support@resalehub.in\n• WhatsApp: +91 98765 43210\n• Office: Hitec City, Hyderabad 500081',
        )),
        _buildFooterLink('📝 Report Problem', () => _showInfoModal(
          context,
          '📝 Report a Listing or Dispute',
          'Email moderation@resalehub.in with the listing title and screenshot proof. Responds within 2 hours.',
        )),
        _buildFooterLink('💬 Community Forum', () => _showInfoModal(
          context,
          '💬 ResaleHub Community',
          'Join over 50,000+ members discussing hotel deals and venue transfers.',
        )),
      ],
    );
  }

  // --- Column 5: App Download ---
  Widget _buildAppCol(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader('DOWNLOAD OUR APP'),
        const Text(
          'Get real-time deal alerts & chat on the go.',
          style: TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8), height: 1.4),
        ),
        const SizedBox(height: 10),
        _buildAppDownloadBtn(
          iconText: '🍎',
          topText: 'Download on the',
          title: 'App Store',
          onTap: () => _showInfoModal(context, 'iOS App Store', 'ResaleHub iOS App will be available on the Apple App Store soon!'),
        ),
        const SizedBox(height: 8),
        _buildAppDownloadBtn(
          iconText: '▶',
          topText: 'Get it on',
          title: 'Google Play',
          onTap: () => _showInfoModal(context, 'Google Play Store', 'ResaleHub Android APK & Google Play App is coming soon!'),
        ),
      ],
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10.0),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: Colors.white,
          letterSpacing: 0.6,
        ),
      ),
    );
  }

  Widget _buildFooterLink(String label, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5.5),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              color: Color(0xFF94A3B8),
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSocialBtn(String symbol, VoidCallback onTap) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Center(
            child: Text(
              symbol,
              style: const TextStyle(
                color: Color(0xFFCBD5E1),
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAppDownloadBtn({
    required String iconText,
    required String topText,
    required String title,
    required VoidCallback onTap,
  }) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFF334155)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(iconText, style: const TextStyle(fontSize: 16)),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(topText, style: const TextStyle(fontSize: 8.5, color: Color(0xFF94A3B8))),
                  Text(title, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.white)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTrustBadge(String icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(icon, style: const TextStyle(fontSize: 14)),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8), fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _buildLegalLink(String label, VoidCallback onTap) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Text(
          label,
          style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
        ),
      ),
    );
  }
}
