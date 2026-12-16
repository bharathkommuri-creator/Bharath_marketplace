import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../theme/app_theme.dart';

/// Google Maps URL input with a live-highlighted external preview button.
class MapUrlInputField extends StatelessWidget {
  final TextEditingController controller;

  const MapUrlInputField({super.key, required this.controller});

  Future<void> _previewMapUrl(BuildContext context) async {
    final raw = controller.text.trim();
    if (raw.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Paste a Google Maps link first to preview.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final normalized =
        raw.contains(RegExp(r'^[a-zA-Z][a-zA-Z0-9+\-.]*://'))
            ? raw
            : 'https://$raw';
    final uri = Uri.tryParse(normalized);
    final isValid = uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.contains('.');

    if (!isValid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enter a valid Google Maps URL (e.g. https://maps.app.goo.gl/...).',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.location_on_outlined, size: 14, color: Color(0xFF166534)),
            SizedBox(width: 4),
            Text(
              'Google Maps Location Link (Optional)',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: AppTheme.textDark,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, _) {
            final hasText = value.text.trim().isNotEmpty;
            final buttonColor =
                hasText ? AppTheme.primaryGreen : AppTheme.textMuted;

            return TextFormField(
              controller: controller,
              decoration: InputDecoration(
                hintText:
                    'e.g. https://maps.app.goo.gl/... or paste Google Maps link',
                hintStyle:
                    const TextStyle(fontSize: 13, color: AppTheme.textMuted),
                prefixIcon: const Icon(
                  Icons.map_rounded,
                  color: AppTheme.primaryGreen,
                  size: 20,
                ),
                suffixIcon: Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Tooltip(
                    message: 'Preview link in Google Maps',
                    child: TextButton.icon(
                      onPressed: () => _previewMapUrl(context),
                      style: TextButton.styleFrom(
                        foregroundColor: buttonColor,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: Icon(
                        Icons.open_in_new_rounded,
                        size: 16,
                        color: buttonColor,
                      ),
                      label: Text(
                        'Preview',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: buttonColor,
                        ),
                      ),
                    ),
                  ),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
