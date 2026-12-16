import 'package:flutter/material.dart';
import '../../../theme/app_theme.dart';

/// Animated shimmer skeleton placeholder matching [ListingCard] proportions.
class ListingCardSkeleton extends StatefulWidget {
  const ListingCardSkeleton({super.key});

  @override
  State<ListingCardSkeleton> createState() => _ListingCardSkeletonState();
}

class _ListingCardSkeletonState extends State<ListingCardSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 600;
    final imageHeight = isMobile ? 115.0 : 140.0;

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.cardWhite,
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
      clipBehavior: Clip.antiAlias,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final slide = _controller.value * 2 - 1; // -1.0 -> +1.0
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Cover image placeholder
              _shimmerBox(
                height: imageHeight,
                width: double.infinity,
                radius: 0,
                slide: slide,
              ),

              // Body placeholders matching ListingCard
              Expanded(
                child: Padding(
                  padding: EdgeInsets.all(isMobile ? 8.0 : 12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Price + savings pill row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _shimmerBox(
                            height: isMobile ? 16 : 20,
                            width: isMobile ? 64 : 84,
                            radius: 6,
                            slide: slide,
                          ),
                          _shimmerBox(
                            height: isMobile ? 16 : 20,
                            width: isMobile ? 48 : 64,
                            radius: 6,
                            slide: slide,
                          ),
                        ],
                      ),
                      SizedBox(height: isMobile ? 7 : 10),

                      // Title line
                      _shimmerBox(
                        height: isMobile ? 12 : 14,
                        width: double.infinity,
                        radius: 6,
                        slide: slide,
                      ),
                      SizedBox(height: isMobile ? 6 : 8),

                      // Host / provider line
                      _shimmerBox(
                        height: isMobile ? 10 : 11,
                        width: isMobile ? 96 : 135,
                        radius: 5,
                        slide: slide,
                      ),

                      const Spacer(),
                      const Divider(height: 1, color: Color(0xFFF1F5F9)),
                      SizedBox(height: isMobile ? 6 : 8),

                      // Location & date footer row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _shimmerBox(
                            height: isMobile ? 10 : 11,
                            width: isMobile ? 76 : 110,
                            radius: 5,
                            slide: slide,
                          ),
                          _shimmerBox(
                            height: isMobile ? 10 : 11,
                            width: isMobile ? 34 : 44,
                            radius: 5,
                            slide: slide,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _shimmerBox({
    required double height,
    required double width,
    required double radius,
    required double slide,
  }) {
    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment(slide - 1.0, -0.2),
          end: Alignment(slide + 1.0, 0.2),
          colors: const [
            Color(0xFFE2E8F0),
            Color(0xFFF1F5F9),
            Color(0xFFE2E8F0),
          ],
          stops: const [0.1, 0.5, 0.9],
        ),
      ),
    );
  }
}
