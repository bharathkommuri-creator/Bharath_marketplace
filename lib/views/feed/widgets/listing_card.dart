import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../models/resale_listing.dart';
import '../../../providers/auth_provider.dart';
import '../../../theme/app_theme.dart';
import '../../common/share_ad_modal.dart';
import '../../detail/booking_detail_screen.dart';

class ListingCard extends StatefulWidget {
  final ResaleListing listing;

  const ListingCard({super.key, required this.listing});

  @override
  State<ListingCard> createState() => _ListingCardState();
}

class _ListingCardState extends State<ListingCard> {
  bool _isHovered = false;

  _UrgencyBadgeInfo _resolveUrgency(DateTime eventDate) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final localEvent = eventDate.toLocal();
    final eventDay = DateTime(localEvent.year, localEvent.month, localEvent.day);
    final daysAway = eventDay.difference(today).inDays;

    if (daysAway < 0) {
      return const _UrgencyBadgeInfo(
        label: 'Passed',
        bgColor: Color(0xFFF1F5F9),
        fgColor: Color(0xFF64748B),
        borderColor: Color(0xFFCBD5E1),
        icon: Icons.event_busy_rounded,
      );
    }
    if (daysAway <= 1) {
      return _UrgencyBadgeInfo(
        label: daysAway == 0 ? 'Today' : 'Tomorrow',
        bgColor: const Color(0xFFFEE2E2),
        fgColor: const Color(0xFFB91C1C),
        borderColor: const Color(0xFFFECACA),
        icon: Icons.bolt_rounded,
      );
    }
    if (daysAway <= 7) {
      return _UrgencyBadgeInfo(
        label: 'In $daysAway days',
        bgColor: const Color(0xFFFEF3C7),
        fgColor: const Color(0xFFB45309),
        borderColor: const Color(0xFFFDE68A),
        icon: Icons.schedule_rounded,
      );
    }
    return _UrgencyBadgeInfo(
      label: 'In $daysAway days',
      bgColor: AppTheme.lightMintBg,
      fgColor: AppTheme.darkForest,
      borderColor: const Color(0xFFBBF7D0),
      icon: Icons.schedule_rounded,
    );
  }

  String? _resolveFreshness(DateTime createdAt) {
    final now = DateTime.now();
    final localCreated = createdAt.toLocal();
    final diff = now.difference(localCreated);
    if (diff.isNegative || diff.inMinutes < 60) {
      return 'Just now';
    }
    final today = DateTime(now.year, now.month, now.day);
    final createdDay =
        DateTime(localCreated.year, localCreated.month, localCreated.day);
    final dayDiff = today.difference(createdDay).inDays;

    if (diff.inHours < 24) {
      return '${diff.inHours}h ago';
    }
    if (dayDiff == 0) {
      return 'New Today';
    }
    if (dayDiff <= 7) {
      return '${dayDiff}d ago';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final listing = widget.listing;
    // Guests see the ad itself but not who the host is (login required).
    final isGuest = !Provider.of<AuthProvider>(context).isLoggedIn;
    final currencyFormatter = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
    final isMobile = MediaQuery.of(context).size.width < 600;
    final imageHeight = isMobile ? 115.0 : 140.0;
    final urgency = _resolveUrgency(listing.booking.eventDate);
    final freshness = _resolveFreshness(listing.createdAt);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _isHovered ? -4 : 0, 0),
        decoration: BoxDecoration(
          color: AppTheme.cardWhite,
          borderRadius: BorderRadius.circular(isMobile ? 12 : 16),
          border: Border.all(
            color: _isHovered ? AppTheme.primaryGreen.withOpacity(0.5) : AppTheme.borderLight,
            width: _isHovered ? 1.5 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: _isHovered
                  ? AppTheme.primaryGreen.withOpacity(0.14)
                  : AppTheme.darkForest.withOpacity(0.04),
              blurRadius: _isHovered ? 16 : 8,
              offset: Offset(0, _isHovered ? 6 : 2),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Image Header with Badges
              Stack(
                children: [
                  Image.network(
                    listing.booking.imageUrl,
                    height: imageHeight,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      height: imageHeight,
                      color: AppTheme.lightMintBg,
                      child: Center(
                        child: Icon(Icons.hotel_rounded, color: AppTheme.primaryGreen, size: isMobile ? 30 : 40),
                      ),
                    ),
                  ),

                  // Gradient Dark Overlay on Image Bottom
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withOpacity(0.45),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Discount Badge + Smart Urgency Countdown Badge + Auto Top Deal Ribbon (30%+)
                  Positioned(
                    top: isMobile ? 6 : 10,
                    left: isMobile ? 6 : 10,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: EdgeInsets.symmetric(horizontal: isMobile ? 6 : 9, vertical: isMobile ? 2.5 : 4),
                              decoration: BoxDecoration(
                                color: AppTheme.primaryGreen,
                                borderRadius: BorderRadius.circular(isMobile ? 6 : 8),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.25),
                                    blurRadius: 4,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Text(
                                '-${listing.discountPercentage}%',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: isMobile ? 9.5 : 11,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: isMobile ? 5 : 7,
                                vertical: isMobile ? 2 : 3.5,
                              ),
                              decoration: BoxDecoration(
                                color: urgency.bgColor.withOpacity(0.95),
                                borderRadius: BorderRadius.circular(isMobile ? 6 : 8),
                                border: Border.all(color: urgency.borderColor),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.18),
                                    blurRadius: 4,
                                    offset: const Offset(0, 1.5),
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    urgency.icon,
                                    size: isMobile ? 9.5 : 11,
                                    color: urgency.fgColor,
                                  ),
                                  const SizedBox(width: 2),
                                  Text(
                                    urgency.label,
                                    style: TextStyle(
                                      color: urgency.fgColor,
                                      fontWeight: FontWeight.w800,
                                      fontSize: isMobile ? 8.5 : 10,
                                      letterSpacing: 0.1,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (listing.discountPercentage >= 30) ...[
                          const SizedBox(height: 4),
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: isMobile ? 5.5 : 7,
                              vertical: isMobile ? 2 : 3,
                            ),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
                              ),
                              borderRadius: BorderRadius.circular(isMobile ? 6 : 7),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.22),
                                  blurRadius: 4,
                                  offset: const Offset(0, 1.5),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.local_fire_department_rounded,
                                  size: isMobile ? 9.5 : 11,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 2.5),
                                Text(
                                  'Top Deal',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: isMobile ? 8.5 : 10,
                                    letterSpacing: 0.15,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  // Provider Verified Badge
                  if (listing.booking.isVerified)
                    Positioned(
                      top: isMobile ? 6 : 10,
                      right: isMobile ? 6 : 10,
                      child: Container(
                        padding: EdgeInsets.symmetric(horizontal: isMobile ? 5 : 8, vertical: isMobile ? 2.5 : 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.95),
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.15),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.verified_rounded, color: AppTheme.primaryGreen, size: isMobile ? 11 : 13),
                            if (!isMobile) ...[
                              const SizedBox(width: 3),
                              const Text(
                                'Verified',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.darkForest,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),

                  // Category Chip + Optional Multi-Photo Count Badge
                  Positioned(
                    bottom: isMobile ? 5 : 8,
                    left: isMobile ? 6 : 10,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: isMobile ? 5 : 8, vertical: isMobile ? 2 : 3),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.7),
                            borderRadius: BorderRadius.circular(isMobile ? 4 : 6),
                          ),
                          child: Text(
                            listing.booking.category.toUpperCase(),
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: isMobile ? 8.5 : 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                        if (listing.booking.galleryImages.length > 1) ...[
                          const SizedBox(width: 4),
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: isMobile ? 4.5 : 6, vertical: isMobile ? 2 : 3),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.72),
                              borderRadius: BorderRadius.circular(isMobile ? 4 : 6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.photo_library_outlined,
                                  color: const Color(0xFF22C55E),
                                  size: isMobile ? 9 : 10.5,
                                ),
                                const SizedBox(width: 2.5),
                                Text(
                                  '1/${listing.booking.galleryImages.length}',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: isMobile ? 8.5 : 9.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  // Quick Share Button
                  Positioned(
                    bottom: isMobile ? 5 : 8,
                    right: isMobile ? 6 : 8,
                    child: Tooltip(
                      message: 'Share Ad',
                      child: InkWell(
                        onTap: () => ShareAdModal.show(context, listing: listing),
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          padding: EdgeInsets.all(isMobile ? 4 : 6),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.92),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.12),
                                blurRadius: 4,
                                offset: const Offset(0, 1),
                              ),
                            ],
                          ),
                          child: Icon(
                            Icons.share_rounded,
                            size: isMobile ? 11 : 13,
                            color: AppTheme.darkForest,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              // Card Body
              Padding(
                padding: EdgeInsets.all(isMobile ? 8.0 : 12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Price & Savings Row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                currencyFormatter.format(listing.resalePrice),
                                style: TextStyle(
                                  fontSize: isMobile ? 15 : 18,
                                  fontWeight: FontWeight.w900,
                                  color: const Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  currencyFormatter.format(listing.booking.originalPrice),
                                  style: TextStyle(
                                    fontSize: isMobile ? 10 : 11.5,
                                    color: AppTheme.textMuted,
                                    decoration: TextDecoration.lineThrough,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),

                        // Buyer Savings Tag
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: isMobile ? 5 : 7, vertical: isMobile ? 2 : 3),
                          decoration: BoxDecoration(
                            color: AppTheme.lightMintBg,
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(color: AppTheme.primaryGreen.withOpacity(0.3)),
                          ),
                          child: Text(
                            'Save ${currencyFormatter.format(listing.buyerSavings)}',
                            style: TextStyle(
                              fontSize: isMobile ? 9 : 10.5,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.darkForest,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: isMobile ? 3 : 5),

                    // Title
                    Text(
                      listing.booking.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: isMobile ? 12 : 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textDark,
                      ),
                    ),
                    SizedBox(height: isMobile ? 2 : 4),

                    // Provider / Host + Relative Freshness Pill
                    Row(
                      children: [
                        Icon(isGuest ? Icons.lock_outline_rounded : Icons.business_rounded, size: isMobile ? 11 : 13, color: AppTheme.textMuted),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            isGuest ? 'Log in to see host details' : listing.booking.providerName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: isMobile ? 10 : 11, color: AppTheme.textMuted),
                          ),
                        ),
                        if (freshness != null) ...[
                          const SizedBox(width: 4),
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: isMobile ? 4.5 : 6,
                              vertical: isMobile ? 1 : 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              freshness,
                              style: TextStyle(
                                fontSize: isMobile ? 8.5 : 9.5,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),

                    SizedBox(height: isMobile ? 6 : 10),
                    const Divider(height: 1, color: Color(0xFFF1F5F9)),
                    SizedBox(height: isMobile ? 5 : 8),

                    // OLX Bottom Row: Location on Left & Date on Right
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Location with Pin
                        Expanded(
                          child: Row(
                            children: [
                              Icon(Icons.location_on_rounded, size: isMobile ? 11 : 13, color: const Color(0xFF3B82F6)),
                              const SizedBox(width: 2),
                              Expanded(
                                child: Text(
                                  listing.booking.location,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: isMobile ? 9.5 : 11,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF475569),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),
                        // Event Date
                        Text(
                          DateFormat('MMM dd').format(listing.booking.eventDate),
                          style: TextStyle(
                            fontSize: isMobile ? 9 : 10.5,
                            fontWeight: FontWeight.w500,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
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

class _UrgencyBadgeInfo {
  final String label;
  final Color bgColor;
  final Color fgColor;
  final Color borderColor;
  final IconData icon;

  const _UrgencyBadgeInfo({
    required this.label,
    required this.bgColor,
    required this.fgColor,
    required this.borderColor,
    required this.icon,
  });
}

