import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../models/resale_listing.dart';
import '../../../providers/marketplace_provider.dart';
import '../../../theme/app_theme.dart';

class MarkTransferredDialog extends StatefulWidget {
  final ResaleListing listing;
  final MarketplaceProvider marketplace;

  const MarkTransferredDialog({
    super.key,
    required this.listing,
    required this.marketplace,
  });

  static Future<bool?> show(
    BuildContext context, {
    required ResaleListing listing,
    required MarketplaceProvider marketplace,
  }) {
    final isWide = MediaQuery.sizeOf(context).width >= 600;
    if (isWide) {
      return showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: MarkTransferredDialog(
              listing: listing,
              marketplace: marketplace,
            ),
          ),
        ),
      );
    }

    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetCtx).bottom,
        ),
        child: MarkTransferredDialog(
          listing: listing,
          marketplace: marketplace,
        ),
      ),
    );
  }

  @override
  State<MarkTransferredDialog> createState() => _MarkTransferredDialogState();
}

class _MarkTransferredDialogState extends State<MarkTransferredDialog> {
  String _selectedReason = 'transferred_on_resalehub';
  final TextEditingController _noteController = TextEditingController();
  bool _isSubmitting = false;

  static const List<({String id, String label, String subtitle, IconData icon})>
      _options = [
    (
      id: 'transferred_on_resalehub',
      label: 'Transferred on ResaleHub',
      subtitle: 'Found a buyer through ResaleHub chat or call',
      icon: Icons.verified_rounded,
    ),
    (
      id: 'transferred_outside',
      label: 'Transferred outside ResaleHub',
      subtitle: 'Handed over to a friend or another channel',
      icon: Icons.handshake_outlined,
    ),
  ];

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _handleConfirm() async {
    setState(() => _isSubmitting = true);
    try {
      await widget.marketplace.markListingTransferred(
        listingId: widget.listing.id,
        reason: _selectedReason,
        note: _noteController.text,
      );
      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Unable to mark listing transferred: $e'),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final inr =
        NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.lightMintBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.check_circle_outline_rounded,
                  color: AppTheme.primaryGreen,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Mark as Transferred',
                      style: TextStyle(
                        fontSize: 17.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textDark,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Removes your ad from the active feed while keeping chat history intact.',
                      style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(11),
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
                    width: 44,
                    height: 44,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      width: 44,
                      height: 44,
                      color: AppTheme.lightMintBg,
                      child: const Icon(
                        Icons.event_available_rounded,
                        color: AppTheme.primaryGreen,
                        size: 20,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.listing.booking.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: AppTheme.textDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${inr.format(widget.listing.resalePrice)} • ${widget.listing.booking.location}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.primaryGreen,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Where was this booking transferred?',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: AppTheme.textDark,
            ),
          ),
          const SizedBox(height: 10),
          for (final opt in _options)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: _isSubmitting
                    ? null
                    : () => setState(() => _selectedReason = opt.id),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: _selectedReason == opt.id
                        ? AppTheme.lightMintBg.withOpacity(0.75)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _selectedReason == opt.id
                          ? AppTheme.primaryGreen
                          : AppTheme.borderLight,
                      width: _selectedReason == opt.id ? 1.6 : 1.0,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        opt.icon,
                        size: 19,
                        color: _selectedReason == opt.id
                            ? AppTheme.primaryGreen
                            : AppTheme.textMuted,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              opt.label,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: _selectedReason == opt.id
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                color: AppTheme.textDark,
                              ),
                            ),
                            Text(
                              opt.subtitle,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppTheme.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Radio<String>(
                        value: opt.id,
                        groupValue: _selectedReason,
                        activeColor: AppTheme.primaryGreen,
                        onChanged: _isSubmitting
                            ? null
                            : (v) {
                                if (v != null) {
                                  setState(() => _selectedReason = v);
                                }
                              },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 8),
          TextField(
            controller: _noteController,
            enabled: !_isSubmitting,
            maxLength: 200,
            maxLines: 1,
            decoration: InputDecoration(
              labelText: 'Quick feedback note (optional)',
              hintText: 'e.g. Smooth 3-way call with hotel reception!',
              hintStyle:
                  const TextStyle(fontSize: 12, color: AppTheme.textMuted),
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 10,
            runSpacing: 8,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed:
                        _isSubmitting ? null : () => Navigator.pop(context, false),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(
                        color: AppTheme.textMuted,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryGreen,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 11,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: _isSubmitting ? null : _handleConfirm,
                      icon: _isSubmitting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(
                              Icons.check_circle_outline_rounded,
                              size: 17,
                            ),
                      label: const Text(
                        'Confirm Transfer',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
