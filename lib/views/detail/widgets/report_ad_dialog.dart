import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../models/resale_listing.dart';
import '../../../providers/block_provider.dart';
import '../../../theme/app_theme.dart';

typedef ReportSubmitCallback = Future<void> Function({
  required String listingId,
  required String reporterId,
  required String reason,
  String? details,
});

enum _ReportOutcome { submitted, duplicate }

class _ReportDialogResult {
  final _ReportOutcome outcome;
  final bool alsoBlockSeller;

  const _ReportDialogResult({
    required this.outcome,
    required this.alsoBlockSeller,
  });
}

class ReportAdDialog extends StatefulWidget {
  final ResaleListing listing;
  final String reporterId;
  final ReportSubmitCallback? onSubmit;

  const ReportAdDialog({
    super.key,
    required this.listing,
    required this.reporterId,
    this.onSubmit,
  });

  static const List<String> reasons = [
    'Fake or already-used booking',
    "Host phone number doesn't match official venue",
    'Seller demanding advance payment before host verification',
    'Spam, duplicate, or expired listing',
    'Inappropriate content',
    'Other',
  ];

  /// Shows the Report Listing dialog. Returns `true` if the seller was also
  /// blocked during report submission so the caller can pop the detail screen.
  static Future<bool> show(
    BuildContext context, {
    required ResaleListing listing,
    required String reporterId,
    ReportSubmitCallback? onSubmit,
  }) async {
    final result = await showDialog<_ReportDialogResult>(
      context: context,
      builder: (_) => ReportAdDialog(
        listing: listing,
        reporterId: reporterId,
        onSubmit: onSubmit,
      ),
    );

    if (!context.mounted || result == null) return false;

    bool blockedSeller = false;
    if (result.alsoBlockSeller &&
        listing.sellerId.trim().isNotEmpty &&
        listing.sellerId != reporterId) {
      final blockProvider = Provider.of<BlockProvider?>(context, listen: false);
      if (blockProvider != null) {
        blockedSeller = await blockProvider.blockUser(
          listing.sellerId,
          currentUserId: reporterId,
        );
      }
    }

    if (!context.mounted) return blockedSeller;

    final sellerLabel = listing.sellerName.trim().isNotEmpty
        ? listing.sellerName.trim()
        : 'the seller';

    if (result.outcome == _ReportOutcome.submitted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            blockedSeller
                ? 'Report submitted and $sellerLabel has been blocked.'
                : 'Thank you. Your report has been submitted for review.',
          ),
          backgroundColor: AppTheme.primaryGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else if (result.outcome == _ReportOutcome.duplicate) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            blockedSeller
                ? 'You already reported this listing. $sellerLabel has now been blocked.'
                : 'You have already reported this listing.',
          ),
          backgroundColor:
              blockedSeller ? AppTheme.primaryGreen : Colors.orange.shade800,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }

    return blockedSeller;
  }

  static bool isDuplicateReportError(Object error) {
    if (error is PostgrestException) {
      if (error.code == '23505') return true;
      final lower = error.message.toLowerCase();
      if (lower.contains('duplicate key') || lower.contains('unique')) {
        return true;
      }
    }
    final text = error.toString().toLowerCase();
    return text.contains('23505') ||
        text.contains('duplicate key') ||
        text.contains('listing_reports_listing_id_reporter_id_key');
  }

  @override
  State<ReportAdDialog> createState() => _ReportAdDialogState();
}

class _ReportAdDialogState extends State<ReportAdDialog> {
  String _selectedReason = ReportAdDialog.reasons.first;
  final TextEditingController _detailsController = TextEditingController();
  bool _alsoBlockSeller = false;
  bool _isSubmitting = false;
  String? _errorText;

  @override
  void dispose() {
    _detailsController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });

    final trimmedDetails = _detailsController.text.trim();
    final details = trimmedDetails.isEmpty ? null : trimmedDetails;

    try {
      if (widget.onSubmit != null) {
        await widget.onSubmit!(
          listingId: widget.listing.id,
          reporterId: widget.reporterId,
          reason: _selectedReason,
          details: details,
        );
      } else {
        await Supabase.instance.client.from('listing_reports').insert({
          'listing_id': widget.listing.id,
          'reporter_id': widget.reporterId,
          'reason': _selectedReason,
          if (details != null) 'details': details,
        });
      }

      if (mounted) {
        Navigator.of(context).pop(
          _ReportDialogResult(
            outcome: _ReportOutcome.submitted,
            alsoBlockSeller: _alsoBlockSeller,
          ),
        );
      }
    } catch (e) {
      if (ReportAdDialog.isDuplicateReportError(e)) {
        if (mounted) {
          Navigator.of(context).pop(
            _ReportDialogResult(
              outcome: _ReportOutcome.duplicate,
              alsoBlockSeller: _alsoBlockSeller,
            ),
          );
        }
        return;
      }
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _errorText =
              'Unable to submit your report right now. Please try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titlePadding: const EdgeInsets.fromLTRB(20, 18, 12, 8),
      contentPadding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.flag_outlined,
              color: Colors.red.shade700,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Report Listing',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppTheme.textDark,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Close',
            icon: const Icon(
              Icons.close_rounded,
              size: 20,
              color: AppTheme.textMuted,
            ),
            onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Why are you reporting "${widget.listing.booking.title}"?',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppTheme.textMuted,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 10),
              ...ReportAdDialog.reasons.map(
                (reason) => RadioListTile<String>(
                  value: reason,
                  groupValue: _selectedReason,
                  activeColor: AppTheme.primaryGreen,
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  title: Text(
                    reason,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textDark,
                    ),
                  ),
                  onChanged: _isSubmitting
                      ? null
                      : (val) {
                          if (val != null) {
                            setState(() => _selectedReason = val);
                          }
                        },
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _detailsController,
                enabled: !_isSubmitting,
                maxLines: 3,
                maxLength: 300,
                decoration: InputDecoration(
                  labelText: _selectedReason == 'Other'
                      ? 'Additional details (optional)'
                      : 'Optional note for our review team',
                  hintText:
                      'Share any helpful context (up to 300 characters)...',
                  hintStyle: const TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.textMuted,
                  ),
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              if (widget.listing.sellerId.trim().isNotEmpty &&
                  widget.listing.sellerId != widget.reporterId) ...[
                const SizedBox(height: 8),
                Material(
                  color: const Color(0xFFF8FAFC),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: CheckboxListTile(
                    value: _alsoBlockSeller,
                    activeColor: Colors.red.shade700,
                    dense: true,
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    title: const Text(
                      'Also block this seller?',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textDark,
                      ),
                    ),
                    subtitle: const Text(
                      'Hide their listings and prevent them from messaging you',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.textMuted,
                      ),
                    ),
                    onChanged: _isSubmitting
                        ? null
                        : (val) => setState(
                              () => _alsoBlockSeller = val ?? false,
                            ),
                  ),
                ),
              ],
              if (_errorText != null) ...[
                const SizedBox(height: 6),
                Text(
                  _errorText!,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Colors.red.shade700,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          child: const Text(
            'Cancel',
            style: TextStyle(color: AppTheme.textMuted),
          ),
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.red.shade700,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: _isSubmitting ? null : _submit,
          icon: _isSubmitting
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.flag_rounded, size: 16),
          label: Text(
            _isSubmitting ? 'Submitting...' : 'Submit Report',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}
