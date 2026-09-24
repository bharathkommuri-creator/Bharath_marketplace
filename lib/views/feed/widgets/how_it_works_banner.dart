import 'package:flutter/material.dart';
import '../../../theme/app_theme.dart';

class HowItWorksBanner extends StatelessWidget {
  const HowItWorksBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width >= 768;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: EdgeInsets.symmetric(
        horizontal: isDesktop ? 16 : 10,
        vertical: isDesktop ? 8 : 7,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFBBF7D0), width: 1.0),
        boxShadow: [
          BoxShadow(
            color: AppTheme.darkForest.withOpacity(0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: isDesktop ? _buildDesktopLayout() : _buildMobileLayout(),
    );
  }

  /// Compact single-line ribbon for desktop (height ~38px)
  Widget _buildDesktopLayout() {
    return Row(
      children: [
        // Tag badge
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: AppTheme.primaryGreen.withOpacity(0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.bolt_rounded, size: 14, color: AppTheme.primaryGreen),
              SizedBox(width: 4),
              Text(
                'How It Works',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.darkForest,
                  letterSpacing: 0.1,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 14),

        // Step 1
        _buildDesktopStep(
          '1',
          Icons.list_alt_rounded,
          'Seller Lists',
          'Share booking & host contact',
        ),
        _buildDesktopArrow(),

        // Step 2
        _buildDesktopStep(
          '2',
          Icons.chat_bubble_outline_rounded,
          'Buyer Chats',
          'Talk with seller & host directly',
        ),
        _buildDesktopArrow(),

        // Step 3
        _buildDesktopStep(
          '3',
          Icons.verified_rounded,
          'Booking Confirmed',
          'Host approves & transfers',
        ),
      ],
    );
  }

  Widget _buildDesktopStep(String num, IconData icon, String title, String sub) {
    return Expanded(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 11,
            backgroundColor: AppTheme.primaryGreen,
            child: Text(
              num,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: RichText(
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              text: TextSpan(
                text: '$title ',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textDark,
                ),
                children: [
                  TextSpan(
                    text: '· $sub',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.normal,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopArrow() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 10),
      child: Icon(
        Icons.arrow_forward_ios_rounded,
        size: 11,
        color: AppTheme.textMuted,
      ),
    );
  }

  /// Compact 2-line layout for mobile (height ~56px)
  Widget _buildMobileLayout() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.bolt_rounded, size: 12, color: AppTheme.primaryGreen),
            SizedBox(width: 4),
            Text(
              'HOW RESALEHUB WORKS',
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                color: AppTheme.darkForest,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Row(
          children: [
            _buildMobileStep('1', 'Seller Lists', 'Share booking info'),
            _buildMobileArrow(),
            _buildMobileStep('2', 'Buyer Chats', 'Talk with both'),
            _buildMobileArrow(),
            _buildMobileStep('3', 'Confirmed', 'Host reassigns'),
          ],
        ),
      ],
    );
  }

  Widget _buildMobileStep(String num, String title, String sub) {
    return Expanded(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          CircleAvatar(
            radius: 9,
            backgroundColor: AppTheme.primaryGreen,
            child: Text(
              num,
              style: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textDark,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  sub,
                  style: const TextStyle(
                    fontSize: 9,
                    color: AppTheme.textMuted,
                    height: 1.1,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileArrow() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 4),
      child: Icon(
        Icons.arrow_forward_ios_rounded,
        size: 9,
        color: AppTheme.textMuted,
      ),
    );
  }
}
