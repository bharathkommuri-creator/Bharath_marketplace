import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../providers/marketplace_provider.dart';
import '../../../theme/app_theme.dart';

/// Compact horizontal social-proof strip rendered ONLY when anonymized
/// real transfers (`recentTransferredDeals`) exist.
class RecentlyTransferredStrip extends StatelessWidget {
  final List<RecentTransferredDeal> deals;
  final double horizontalPadding;

  const RecentlyTransferredStrip({
    super.key,
    required this.deals,
    this.horizontalPadding = 16.0,
  });

  static String formatRelativeAge(DateTime? transferredAt, {DateTime? now}) {
    if (transferredAt == null) return 'Recently';
    final refNow = (now ?? DateTime.now()).toUtc().add(MarketplaceProvider.istUtcOffset);
    final dealIst = transferredAt.toUtc().add(MarketplaceProvider.istUtcOffset);
    final todayDay = DateTime.utc(refNow.year, refNow.month, refNow.day);
    final dealDay = DateTime.utc(dealIst.year, dealIst.month, dealIst.day);
    final days = todayDay.difference(dealDay).inDays;
    if (days <= 0) return 'Today';
    if (days == 1) return '1d ago';
    if (days < 30) return '${days}d ago';
    final months = (days / 30).floor();
    return months <= 1 ? '1mo ago' : '${months}mo ago';
  }

  @override
  Widget build(BuildContext context) {
    if (deals.isEmpty) {
      return const SizedBox.shrink();
    }

    final inr =
        NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: AppTheme.lightMintBg,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Icon(
                    Icons.verified_rounded,
                    size: 14,
                    color: AppTheme.primaryGreen,
                  ),
                ),
                const SizedBox(width: 7),
                const Flexible(
                  child: Text(
                    'Recently Transferred on ResaleHub',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textDark,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 92,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
              itemCount: deals.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final deal = deals[index];
                final ageLabel = formatRelativeAge(deal.transferredAt);
                return Container(
                  width: 238,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.borderLight),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.darkForest.withOpacity(0.03),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${deal.category} • ${deal.city}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textDark,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Saved ${inr.format(deal.savingsAmount)} (${deal.discountPercent}% OFF)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF15803D),
                          ),
                        ),
                      ),
                      Text(
                        'Transferred on ResaleHub • $ageLabel',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
