import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../theme/app_theme.dart';

/// Live buyer savings & seller deposit recovery feedback pill card.
class DepositRecoveryIndicator extends StatelessWidget {
  final double originalPrice;
  final double depositPaid;
  final double resalePrice;

  const DepositRecoveryIndicator({
    super.key,
    required this.originalPrice,
    required this.depositPaid,
    required this.resalePrice,
  });

  @override
  Widget build(BuildContext context) {
    if (originalPrice <= 0 ||
        resalePrice <= 0 ||
        resalePrice >= originalPrice) {
      return const SizedBox.shrink();
    }

    final currency =
        NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
    final savings = originalPrice - resalePrice;
    final discountPct = ((savings / originalPrice) * 100).round();

    final hasDeposit = depositPaid > 0;
    final double progressValue;
    final String recoveryText;
    if (hasDeposit) {
      if (resalePrice <= depositPaid) {
        final recoveryPct = ((resalePrice / depositPaid) * 100).round();
        progressValue = (resalePrice / depositPaid).clamp(0.0, 1.0);
        recoveryText =
            'You recover $recoveryPct% of your ${currency.format(depositPaid)} deposit';
      } else {
        final extra = resalePrice - depositPaid;
        progressValue = 1.0;
        recoveryText =
            'Recovers 100% of your ${currency.format(depositPaid)} deposit (+ ${currency.format(extra)})';
      }
    } else {
      progressValue = 0.0;
      recoveryText = '';
    }

    return Container(
      key: const Key('deposit_recovery_indicator'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: AppTheme.lightMintBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.primaryGreen.withOpacity(0.32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.local_offer_rounded,
                color: AppTheme.primaryGreen,
                size: 17,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Buyers save ${currency.format(savings)} ($discountPct% OFF)',
                  style: const TextStyle(
                    color: AppTheme.darkForest,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          if (hasDeposit) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: progressValue,
                minHeight: 6,
                backgroundColor: const Color(0xFFD1FAE5),
                valueColor: const AlwaysStoppedAnimation<Color>(
                  AppTheme.primaryGreen,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              recoveryText,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.primaryGreen,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Subtle privacy reminder strip shown inside the photo upload section.
class PhotoPrivacyTipStrip extends StatelessWidget {
  const PhotoPrivacyTipStrip({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.shield_outlined,
            size: 15,
            color: Color(0xFFB45309),
          ),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Privacy tip: Blur or hide booking PINs, QR codes, barcodes, or personal phone numbers on receipt screenshots before uploading.',
              style: TextStyle(
                fontSize: 11.5,
                color: Color(0xFF92400E),
                height: 1.35,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
