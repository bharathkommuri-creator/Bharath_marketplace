import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../models/resale_listing.dart';
import '../../../providers/auth_provider.dart';
import '../../../theme/app_theme.dart';
import '../../common/share_ad_modal.dart';
import '../../detail/booking_detail_screen.dart';

/// Compact horizontal list tile alternative to [ListingCard].
class ListingCompactTile extends StatefulWidget {
  final ResaleListing listing;

  const ListingCompactTile({super.key, required this.listing});

  @override
  State<ListingCompactTile> createState() => _ListingCompactTileState();
}

class _ListingCompactTileState extends State<ListingCompactTile> {
  bool _isHovered = false;

  _CompactUrgency _resolveUrgency(DateTime eventDate) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final localEvent = eventDate.toLocal();
    final eventDay = DateTime(localEvent.year, localEvent.month, localEvent.day);
    final daysAway = eventDay.difference(today).inDays;

    if (daysAway < 0) {
      return const _CompactUrgency(
        label: 'Passed',
        bgColor: Color(0xFFF1F5F9),
        fgColor: Color(0xFF64748B),
        borderColor: Color(0xFFCBD5E1),
        icon: Icons.event_busy_rounded,
      );
    }
    if (daysAway <= 1) {
      return _CompactUrgency(
        label: daysAway == 0 ? 'Today' : 'Tomorrow',
        bgColor: const Color(0xFFFEE2E2),
        fgColor: const Color(0xFFB91C1C),
        borderColor: const Color(0xFFFECACA),
        icon: Icons.bolt_rounded,
      );
    }
    if (daysAway <= 7) {
      return _CompactUrgency(
        label: 'In $daysAway days',
        bgColor: const Color(0xFFFEF3C7),
        fgColor: const Color(0xFFB45309),
        borderColor: const Color(0xFFFDE68A),
        icon: Icons.schedule_rounded,
      );
    }
    return _CompactUrgency(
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
    if (diff.isNegative || diff.inMinutes < 60) return 'Just now';

    final today = DateTime(now.year, now.month, now.day);
    final createdDay =
        DateTime(localCreated.year, localCreated.month, localCreated.day);
    final dayDiff = today.difference(createdDay).inDays;

    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (dayDiff == 0) return 'New Today';
    if (dayDiff <= 7) return '${dayDiff}d ago';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final listing = widget.listing;
    final isGuest = !Provider.of<AuthProvider>(context).isLoggedIn;
    final currency =
        NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
    final isMobile = MediaQuery.of(context).size.width < 600;
    final thumbWidth = isMobile ? 104.0 : 132.0;
    const thumbHeight = 104.0;
    final urgency = _resolveUrgency(listing.booking.eventDate);
    final freshness = _resolveFreshness(listing.createdAt);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: AppTheme.cardWhite,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: _isHovered
                ? AppTheme.primaryGreen.withOpacity(0.5)
                : AppTheme.borderLight,
            width: _isHovered ? 1.4 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: _isHovered
                  ? AppTheme.primaryGreen.withOpacity(0.1)
                  : AppTheme.darkForest.withOpacity(0.04),
              blurRadius: _isHovered ? 12 : 6,
              offset: const Offset(0, 2),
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
          child: Padding(
            padding: EdgeInsets.all(isMobile ? 10 : 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Thumbnail
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(
                    listing.booking.imageUrl,
                    width: thumbWidth,
                    height: thumbHeight,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      width: thumbWidth,
                      height: thumbHeight,
                      color: AppTheme.lightMintBg,
                      child: const Icon(
                        Icons.hotel_rounded,
                        color: AppTheme.primaryGreen,
                        size: 32,
                      ),
                    ),
                  ),
                ),
                SizedBox(width: isMobile ? 10 : 14),

                // Right metadata + price column
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Category + urgency + freshness + share button
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Wrap(
                              spacing: 5,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.lightMintBg,
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Text(
                                    listing.booking.category.toUpperCase(),
                                    style: const TextStyle(
                                      color: AppTheme.darkForest,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                                ),
                                if (listing.discountPercentage >= 30)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [
                                          Color(0xFFF59E0B),
                                          Color(0xFFD97706),
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.local_fire_department_rounded,
                                          size: 10,
                                          color: Colors.white,
                                        ),
                                        SizedBox(width: 2),
                                        Text(
                                          'Top Deal',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: urgency.bgColor,
                                    borderRadius: BorderRadius.circular(5),
                                    border: Border.all(
                                      color: urgency.borderColor,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        urgency.icon,
                                        size: 10,
                                        color: urgency.fgColor,
                                      ),
                                      const SizedBox(width: 2),
                                      Text(
                                        urgency.label,
                                        style: TextStyle(
                                          color: urgency.fgColor,
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (freshness != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF1F5F9),
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                    child: Text(
                                      freshness,
                                      style: const TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF64748B),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Tooltip(
                            message: 'Share Ad',
                            child: InkWell(
                              onTap: () =>
                                  ShareAdModal.show(context, listing: listing),
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.share_rounded,
                                  size: 14,
                                  color: AppTheme.darkForest,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),

                      // Title (max 2 lines)
                      Text(
                        listing.booking.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: isMobile ? 13.5 : 15,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textDark,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 4),

                      // Host line (guest-masked)
                      Row(
                        children: [
                          Icon(
                            isGuest
                                ? Icons.lock_outline_rounded
                                : Icons.business_rounded,
                            size: 12,
                            color: AppTheme.textMuted,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              isGuest
                                  ? 'Log in to see host details'
                                  : listing.booking.providerName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppTheme.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),

                      // Location + event date + prices row
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 10,
                        runSpacing: 6,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.location_on_rounded,
                                size: 12.5,
                                color: Color(0xFF3B82F6),
                              ),
                              const SizedBox(width: 2),
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: isMobile ? 120 : 220,
                                ),
                                child: Text(
                                  listing.booking.location,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF475569),
                                  ),
                                ),
                              ),
                              const Text(
                                ' · ',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.textMuted,
                                ),
                              ),
                              Text(
                                DateFormat('MMM dd')
                                    .format(listing.booking.eventDate),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: AppTheme.textMuted,
                                ),
                              ),
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                currency.format(listing.resalePrice),
                                style: TextStyle(
                                  fontSize: isMobile ? 15 : 17,
                                  fontWeight: FontWeight.w900,
                                  color: const Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                currency.format(listing.booking.originalPrice),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.textMuted,
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.primaryGreen,
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Text(
                                  '${listing.discountPercentage}% OFF',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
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
      ),
    );
  }
}

class _CompactUrgency {
  final String label;
  final Color bgColor;
  final Color fgColor;
  final Color borderColor;
  final IconData icon;

  const _CompactUrgency({
    required this.label,
    required this.bgColor,
    required this.fgColor,
    required this.borderColor,
    required this.icon,
  });
}
