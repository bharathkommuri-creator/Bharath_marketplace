import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Shared soft-limit validators for Listing Title, Description, and Reason.
class ListingFieldValidators {
  static const int titleMinLength = 10;
  static const int titleMaxLength = 75;
  static const int descriptionMaxLength = 3000;
  static const int reasonMinLength = 10;
  static const int reasonMaxLength = 200;

  static String? validateTitle(String? value) {
    final len = (value ?? '').trim().length;
    if (len == 0) return 'Listing title is required';
    if (len < titleMinLength) {
      return 'Title must be at least $titleMinLength characters';
    }
    if (len > titleMaxLength) {
      return 'Title cannot exceed $titleMaxLength characters';
    }
    return null;
  }

  static String? validateDescription(String? value) {
    final len = (value ?? '').trim().length;
    if (len == 0) return 'Description is required';
    if (len > descriptionMaxLength) {
      return 'Description cannot exceed 3,000 characters';
    }
    return null;
  }

  static String? validateReason(String? value) {
    final len = (value ?? '').trim().length;
    if (len == 0) return 'Reason for reselling is required';
    if (len < reasonMinLength) {
      return 'Reason for reselling must be at least $reasonMinLength characters';
    }
    if (len > reasonMaxLength) {
      return 'Reason for reselling cannot exceed $reasonMaxLength characters';
    }
    return null;
  }
}

/// Live color-coded character counter pill bound to a [TextEditingController].
class CharCounterPill extends StatelessWidget {
  final TextEditingController controller;
  final int maxLength;
  final int? minLength;

  const CharCounterPill({
    super.key,
    required this.controller,
    required this.maxLength,
    this.minLength,
  });

  static final NumberFormat _numberFormat = NumberFormat.decimalPattern('en_US');

  @override
  Widget build(BuildContext context) {
    final amberThreshold = (maxLength * 0.85).ceil();

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final len = value.text.trim().length;
        final isOver = len > maxLength;
        final isApproaching = !isOver && len >= amberThreshold;
        final showMinHint = minLength != null && len > 0 && len < minLength!;

        final Color textColor;
        final Color bgColor;
        final Color? borderColor;

        if (isOver) {
          textColor = const Color(0xFFDC2626);
          bgColor = const Color(0xFFFEE2E2);
          borderColor = const Color(0xFFFCA5A5);
        } else if (isApproaching) {
          textColor = const Color(0xFFB45309);
          bgColor = const Color(0xFFFEF3C7);
          borderColor = const Color(0xFFFDE68A);
        } else {
          textColor = const Color(0xFF64748B);
          bgColor = const Color(0xFFF1F5F9);
          borderColor = null;
        }

        return Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.end,
              children: [
                if (showMinHint)
                  Text(
                    'Min $minLength chars',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF64748B),
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(20),
                    border: borderColor != null
                        ? Border.all(color: borderColor)
                        : null,
                  ),
                  child: Text(
                    '${_numberFormat.format(len)} / ${_numberFormat.format(maxLength)}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
