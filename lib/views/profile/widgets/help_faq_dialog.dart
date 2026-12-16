import 'package:flutter/material.dart';
import '../../../theme/app_theme.dart';

/// Responsive in-app Help & FAQs modal with live search, single-expand
/// accordion, desktop web text selection, and direct support contact footer.
class HelpFaqDialog extends StatefulWidget {
  final Future<void> Function(String target) onOpenLink;
  final bool isBottomSheet;

  const HelpFaqDialog({
    super.key,
    required this.onOpenLink,
    this.isBottomSheet = false,
  });

  static Future<void> show(
    BuildContext context, {
    required Future<void> Function(String target) onOpenLink,
  }) {
    final isWide = MediaQuery.sizeOf(context).width >= 600;
    if (isWide) {
      return showDialog<void>(
        context: context,
        builder: (_) => Dialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 560,
              maxHeight: MediaQuery.sizeOf(context).height * 0.82,
            ),
            child: HelpFaqDialog(
              onOpenLink: onOpenLink,
              isBottomSheet: false,
            ),
          ),
        ),
      );
    }

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        final viewInsetsBottom = MediaQuery.viewInsetsOf(sheetCtx).bottom;
        final maxSheetHeight = MediaQuery.sizeOf(sheetCtx).height * 0.88;
        return Padding(
          padding: EdgeInsets.only(bottom: viewInsetsBottom),
          child: Container(
            constraints: BoxConstraints(maxHeight: maxSheetHeight),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            clipBehavior: Clip.antiAlias,
            child: HelpFaqDialog(
              onOpenLink: onOpenLink,
              isBottomSheet: true,
            ),
          ),
        );
      },
    );
  }

  @override
  State<HelpFaqDialog> createState() => _HelpFaqDialogState();
}

class _HelpFaqDialogState extends State<HelpFaqDialog> {
  static const List<_FaqItem> _allFaqs = [
    _FaqItem(
      id: 0,
      icon: Icons.swap_horiz_rounded,
      question: 'How does a booking transfer work?',
      answer:
          'ResaleHub connects booking holders with buyers looking for discounted reservations. Chat directly with the seller, call the hotel, venue, or service provider to confirm name-transfer eligibility, and complete the handover directly with them.',
    ),
    _FaqItem(
      id: 1,
      icon: Icons.savings_outlined,
      question: 'Does ResaleHub charge any commission?',
      answer:
          'No — ResaleHub charges 0% commission. Buyers and sellers negotiate and settle directly with each other after verifying the reservation with the host.',
    ),
    _FaqItem(
      id: 2,
      icon: Icons.verified_user_outlined,
      question: 'How do I verify a booking before paying?',
      answer:
          "Tap 'Contact Service Provider / Host' on the listing page and call reception or the venue directly (ideally on a 3-way call with the seller). Confirm the booking dates, inclusions, pending balance, and whether a name transfer is allowed before paying ₹1.",
    ),
    _FaqItem(
      id: 3,
      icon: Icons.shield_outlined,
      question: 'What should I hide on booking proof photos?',
      answer:
          'Always blur or crop out booking PINs, confirmation codes, QR codes, barcodes, payment card digits, and personal phone numbers before uploading screenshots.',
    ),
    _FaqItem(
      id: 4,
      icon: Icons.edit_outlined,
      question: 'Can I edit my asking price, date, or photos later?',
      answer:
          "Yes. Open 'My Ads', tap Edit on your listing, and update your asking price, event date, description, or photo order anytime.",
    ),
    _FaqItem(
      id: 5,
      icon: Icons.lock_outline_rounded,
      question: 'Why are host details hidden on listings?',
      answer:
          'Host contact details are masked for logged-out guests to reduce spam. Sign in to view host information and chat directly with the seller.',
    ),
    _FaqItem(
      id: 6,
      icon: Icons.flag_outlined,
      question: 'How do I report a suspicious listing?',
      answer:
          "Open the listing detail page and tap 'Report Listing'. Provide a short note explaining the issue so our team can review it.",
    ),
  ];

  final TextEditingController _searchController = TextEditingController();
  int? _expandedId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<_FaqItem> get _filteredFaqs {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return _allFaqs;
    return _allFaqs
        .where(
          (item) =>
              item.question.toLowerCase().contains(query) ||
              item.answer.toLowerCase().contains(query),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredFaqs;
    final hasQuery = _searchController.text.trim().isNotEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.isBottomSheet)
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.only(top: 10, bottom: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFCBD5E1),
              borderRadius: BorderRadius.circular(2),
            ),
          ),

        // Header (outside SelectionArea)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: const BoxDecoration(
                  color: AppTheme.lightMintBg,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.help_outline_rounded,
                  color: AppTheme.primaryGreen,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Help & FAQs',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textDark,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Quick answers about transferring bookings on ResaleHub',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textMuted,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(
                  Icons.close_rounded,
                  color: AppTheme.textMuted,
                  size: 20,
                ),
              ),
            ],
          ),
        ),

        // Compact Search Box (outside SelectionArea)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(fontSize: 13.5, color: AppTheme.textDark),
            decoration: InputDecoration(
              hintText: 'Search help topics...',
              hintStyle:
                  const TextStyle(fontSize: 13, color: AppTheme.textMuted),
              prefixIcon: const Icon(
                Icons.search_rounded,
                size: 19,
                color: AppTheme.textMuted,
              ),
              suffixIcon: hasQuery
                  ? IconButton(
                      tooltip: 'Clear search',
                      onPressed: () {
                        _searchController.clear();
                        setState(() {});
                      },
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: AppTheme.textMuted,
                      ),
                    )
                  : null,
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: AppTheme.primaryGreen,
                  width: 1.4,
                ),
              ),
            ),
          ),
        ),

        const Divider(height: 1, color: Color(0xFFE2E8F0)),

        // Scrollable Accordion + Support Contact Footer inside a single SelectionArea
        Flexible(
          child: SelectionArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (filtered.isEmpty)
                    _buildNoMatchState()
                  else
                    ...filtered.map(_buildFaqCard),

                  const SizedBox(height: 14),
                  _buildSupportFooter(context),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNoMatchState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.search_off_rounded,
            size: 30,
            color: AppTheme.textMuted,
          ),
          const SizedBox(height: 8),
          const Text(
            'No matching help topics found.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.textMuted,
            ),
          ),
          const SizedBox(height: 8),
          SelectionContainer.disabled(
            child: TextButton(
              onPressed: () {
                _searchController.clear();
                setState(() {});
              },
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.primaryGreen,
              ),
              child: const Text(
                'Clear search',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFaqCard(_FaqItem item) {
    final isExpanded = _expandedId == item.id;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: isExpanded ? const Color(0xFFF0FDF4) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isExpanded
                ? AppTheme.primaryGreen.withValues(alpha: 0.45)
                : const Color(0xFFE2E8F0),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectionContainer.disabled(
              child: InkWell(
                onTap: () {
                  setState(() {
                    _expandedId = isExpanded ? null : item.id;
                  });
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        item.icon,
                        size: 18,
                        color: isExpanded
                            ? AppTheme.primaryGreen
                            : AppTheme.textMuted,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          item.question,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: isExpanded
                                ? AppTheme.darkForest
                                : AppTheme.textDark,
                            height: 1.3,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      AnimatedRotation(
                        turns: isExpanded ? 0.5 : 0.0,
                        duration: const Duration(milliseconds: 200),
                        child: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 20,
                          color: isExpanded
                              ? AppTheme.primaryGreen
                              : AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            AnimatedCrossFade(
              firstChild: const SizedBox(width: double.infinity, height: 0),
              secondChild: Padding(
                padding: const EdgeInsets.fromLTRB(42, 0, 16, 14),
                child: Text(
                  item.answer,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.textDark,
                    height: 1.5,
                  ),
                ),
              ),
              crossFadeState: isExpanded
                  ? CrossFadeState.showSecond
                  : CrossFadeState.showFirst,
              duration: const Duration(milliseconds: 200),
              sizeCurve: Curves.easeInOut,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSupportFooter(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Still need help?',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: AppTheme.textDark,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Support Email: support@resalehub.in\nWebsite: https://resalehub.in',
            style: TextStyle(
              fontSize: 12.5,
              color: AppTheme.textMuted,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 10),
          SelectionContainer.disabled(
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    widget.onOpenLink(
                      'mailto:support@resalehub.in?subject=ResaleHub%20Support%20Request',
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryGreen,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.mail_outline_rounded, size: 16),
                  label: const Text(
                    'Email Support',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ),
                OutlinedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    widget.onOpenLink('/privacy.html');
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.primaryGreen,
                    side: BorderSide(
                      color: AppTheme.primaryGreen.withValues(alpha: 0.45),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text(
                    'Privacy Policy',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FaqItem {
  final int id;
  final IconData icon;
  final String question;
  final String answer;

  const _FaqItem({
    required this.id,
    required this.icon,
    required this.question,
    required this.answer,
  });
}
