import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../models/resale_listing.dart';
import '../../../providers/marketplace_provider.dart';
import '../../../theme/app_theme.dart';

class DeleteAdDialog extends StatefulWidget {
  final ResaleListing listing;
  final String sellerId;
  final MarketplaceProvider marketplace;

  const DeleteAdDialog({
    super.key,
    required this.listing,
    required this.sellerId,
    required this.marketplace,
  });

  static Future<bool?> show(
    BuildContext context, {
    required ResaleListing listing,
    required String sellerId,
    required MarketplaceProvider marketplace,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => DeleteAdDialog(
        listing: listing,
        sellerId: sellerId,
        marketplace: marketplace,
      ),
    );
  }

  @override
  State<DeleteAdDialog> createState() => _DeleteAdDialogState();
}

class _DeleteAdDialogState extends State<DeleteAdDialog> {
  String? _selectedReason;
  final TextEditingController _otherReasonController = TextEditingController();
  bool _isDeleting = false;

  final List<Map<String, dynamic>> _reasons = const [
    {
      'id': 'sold_on_platform',
      'label': 'Sold / Transferred on ResaleHub',
      'icon': Icons.check_circle_outline_rounded,
      'color': Color(0xFF0F9D58),
    },
    {
      'id': 'sold_outside',
      'label': 'Sold / Transferred outside ResaleHub',
      'icon': Icons.handshake_outlined,
      'color': Color(0xFF2563EB),
    },
    {
      'id': 'plans_changed',
      'label': 'Plans changed — using booking myself',
      'icon': Icons.event_available_outlined,
      'color': Color(0xFFD97706),
    },
    {
      'id': 'provider_refunded',
      'label': 'Cancelled / Refunded by hotel or provider',
      'icon': Icons.domain_disabled_rounded,
      'color': Color(0xFF7C3AED),
    },
    {
      'id': 'relist',
      'label': 'Mistake in listing / Want to modify & re-post',
      'icon': Icons.edit_note_rounded,
      'color': Color(0xFF0891B2),
    },
    {
      'id': 'other',
      'label': 'Other reason',
      'icon': Icons.help_outline_rounded,
      'color': Color(0xFF64748B),
    },
  ];

  @override
  void dispose() {
    _otherReasonController.dispose();
    super.dispose();
  }

  Future<void> _handleConfirmDelete() async {
    if (_selectedReason == null) return;

    setState(() => _isDeleting = true);

    try {
      final finalReason = _selectedReason == 'other' && _otherReasonController.text.trim().isNotEmpty
          ? 'Other: ${_otherReasonController.text.trim()}'
          : (_reasons.firstWhere((r) => r['id'] == _selectedReason)['label'] as String);

      debugPrint('[DeleteAdDialog] Deleting listing ${widget.listing.id} with reason: $finalReason');

      await widget.marketplace.deleteListing(
        listingId: widget.listing.id,
        sellerId: widget.sellerId,
        imageUrl: widget.listing.booking.imageUrl,
        imageUrls: widget.listing.booking.imageUrls,
      );

      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isDeleting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to delete ad: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header with Warning Icon
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.delete_forever_rounded, color: Colors.red.shade600, size: 26),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Delete Listing',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textDark,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'This ad will be removed from the marketplace immediately.',
                          style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              // Item Preview Card
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.borderLight),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        widget.listing.booking.imageUrl,
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          width: 48,
                          height: 48,
                          color: AppTheme.lightMintBg,
                          child: const Icon(Icons.hotel, color: AppTheme.primaryGreen, size: 22),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.listing.booking.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textDark),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Resale Price: ${NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0).format(widget.listing.resalePrice)} • ${widget.listing.booking.location}',
                            style: const TextStyle(fontSize: 11, color: AppTheme.primaryGreen, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Reason Prompt Title (OLX Style)
              const Text(
                'Why are you deleting this advertisement?',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textDark,
                ),
              ),
              const SizedBox(height: 12),

              // Selectable Reason Cards
              ..._reasons.map((reason) {
                final bool isSelected = _selectedReason == reason['id'];
                final Color color = reason['color'] as Color;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 8.0),
                  child: InkWell(
                    onTap: _isDeleting ? null : () => setState(() => _selectedReason = reason['id']),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: isSelected ? color.withOpacity(0.08) : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected ? color : AppTheme.borderLight,
                          width: isSelected ? 1.8 : 1.0,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            reason['icon'] as IconData,
                            size: 18,
                            color: isSelected ? color : AppTheme.textMuted,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              reason['label'] as String,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                color: isSelected ? AppTheme.textDark : AppTheme.textMuted,
                              ),
                            ),
                          ),
                          Radio<String>(
                            value: reason['id'] as String,
                            groupValue: _selectedReason,
                            activeColor: color,
                            onChanged: _isDeleting ? null : (val) => setState(() => _selectedReason = val),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),

              // If 'other' is selected, show custom textfield
              if (_selectedReason == 'other') ...[
                const SizedBox(height: 6),
                TextField(
                  controller: _otherReasonController,
                  enabled: !_isDeleting,
                  decoration: InputDecoration(
                    hintText: 'Please specify the reason...',
                    hintStyle: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],

              const SizedBox(height: 24),

              // Action Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isDeleting ? null : () => Navigator.pop(context, false),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                    child: const Text('Cancel', style: TextStyle(color: AppTheme.textMuted, fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    onPressed: (_selectedReason == null || _isDeleting) ? null : _handleConfirmDelete,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red.shade600,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: Colors.red.shade200,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: _isDeleting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : const Text('Confirm & Delete Ad', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
