import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/marketplace_provider.dart';
import '../../services/admin_moderation_service.dart';
import '../../theme/app_theme.dart';
import '../detail/booking_detail_screen.dart';

/// Founder-only moderation console. Renders an "Access Restricted" gate (and
/// performs ZERO admin RPCs) unless the signed-in profile has `is_admin`.
class AdminModerationScreen extends StatelessWidget {
  const AdminModerationScreen({super.key});

  static void leave(BuildContext context) {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).pushReplacementNamed('/');
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    if (auth.isLoading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: AppTheme.primaryGreen),
        ),
      );
    }

    if (!auth.isAdmin) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.lock_outline_rounded,
                      size: 44, color: AppTheme.textMuted),
                  const SizedBox(height: 14),
                  const Text(
                    'Access Restricted',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textDark,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'This page is not available for your account.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.textMuted),
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton(
                    onPressed: () => leave(context),
                    child: const Text('Back to Home'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return const _AdminConsole();
  }
}

class _AdminConsole extends StatefulWidget {
  const _AdminConsole();

  @override
  State<_AdminConsole> createState() => _AdminConsoleState();
}

class _AdminConsoleState extends State<_AdminConsole> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  List<AdminReportItem> _reports = [];
  List<AdminListingItem> _listings = [];
  String _reportFilter = 'open';
  bool _onlyRemoved = false;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        AdminModerationService.getReports(status: ''),
        AdminModerationService.getListings(search: _searchController.text),
      ]);
      if (!mounted) return;
      setState(() {
        _reports = results[0] as List<AdminReportItem>;
        _listings = results[1] as List<AdminListingItem>;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = AdminModerationService.friendlyError(e);
        _loading = false;
      });
    }
  }

  Future<void> _searchListings() async {
    try {
      final rows =
          await AdminModerationService.getListings(search: _searchController.text);
      if (mounted) setState(() => _listings = rows);
    } catch (e) {
      _toast(AdminModerationService.friendlyError(e), error: true);
    }
  }

  void _toast(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      behavior: SnackBarBehavior.floating,
      backgroundColor: error ? Colors.red.shade700 : AppTheme.darkForest,
    ));
  }

  static String _ist(DateTime? d) {
    if (d == null) return '—';
    final ist = d.toUtc().add(MarketplaceProvider.istUtcOffset);
    return '${DateFormat('dd MMM yyyy, hh:mm a').format(ist)} IST';
  }

  static final _inr =
      NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

  Future<String?> _confirm({
    required String title,
    required String body,
    required String confirmLabel,
    bool askNote = false,
    bool danger = true,
  }) {
    final noteCtrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(body),
            if (askNote) ...[
              const SizedBox(height: 12),
              TextField(
                controller: noteCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Admin note (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: danger ? Colors.red.shade600 : AppTheme.primaryGreen,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, noteCtrl.text),
            child: Text(confirmLabel),
          ),
        ],
      ),
    ).whenComplete(noteCtrl.dispose);
  }

  Future<void> _preview(String listingId) async {
    final marketplace = context.read<MarketplaceProvider>();
    final navigator = Navigator.of(context);
    final listing = await marketplace.getOrFetchListing(listingId);
    if (!mounted) return;
    if (listing == null) {
      _toast('Could not load this listing.', error: true);
      return;
    }
    navigator.push(MaterialPageRoute(
      settings: RouteSettings(name: '/ad?id=$listingId'),
      builder: (_) => BookingDetailScreen(listing: listing),
    ));
  }

  Future<void> _moderate(AdminReportItem r, String action) async {
    final isTakedown = action == 'takedown';
    final note = await _confirm(
      title: isTakedown ? 'Take down this listing?' : 'Dismiss this report?',
      body: isTakedown
          ? '"${r.listingTitle}" will be hidden from the feed and search. '
              'All open reports on it will be resolved.'
          : 'The report will be closed and the listing stays live.',
      confirmLabel: isTakedown ? 'Take Down' : 'Dismiss',
      askNote: true,
      danger: isTakedown,
    );
    if (note == null) return;
    try {
      await AdminModerationService.moderateReport(
        reportId: r.reportId,
        action: action,
        adminNotes: note,
      );
      _toast(isTakedown ? 'Listing taken down.' : 'Report dismissed.');
      await _refresh();
    } catch (e) {
      _toast(AdminModerationService.friendlyError(e), error: true);
    }
  }

  Future<void> _toggleVerified(AdminListingItem l, bool value) async {
    try {
      await AdminModerationService.setVerified(l.listingId, value);
      setState(() {
        _listings = [
          for (final x in _listings)
            x.listingId == l.listingId ? x.copyWith(isVerified: value) : x
        ];
      });
      _toast(value ? 'Marked as verified.' : 'Verification removed.');
    } catch (e) {
      _toast(AdminModerationService.friendlyError(e), error: true);
    }
  }

  Future<void> _toggleRemoved(AdminListingItem l) async {
    final restoring = l.isRemoved;
    final note = await _confirm(
      title: restoring ? 'Restore this listing?' : 'Take down this listing?',
      body: restoring
          ? '"${l.title}" will be visible in the feed again.'
          : '"${l.title}" will be hidden from the feed and search.',
      confirmLabel: restoring ? 'Restore' : 'Take Down',
      askNote: !restoring,
      danger: !restoring,
    );
    if (note == null) return;
    try {
      await AdminModerationService.setListingRemoved(
        l.listingId,
        !restoring,
        reason: note,
      );
      _toast(restoring ? 'Listing restored.' : 'Listing taken down.');
      await _refresh();
    } catch (e) {
      _toast(AdminModerationService.friendlyError(e), error: true);
    }
  }

  Widget _pill(String text, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
        child: Text(text,
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
      );

  Widget _kpiStrip() {
    final open = _reports.where((r) => r.status == 'open').length;
    final closed = _reports.length - open;
    final removed = _listings.where((l) => l.isRemoved).length;
    final active = _listings.length - removed;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _pill(
          '$open open report${open == 1 ? '' : 's'}',
          open > 0 ? const Color(0xFFFEE2E2) : const Color(0xFFF1F5F9),
          open > 0 ? const Color(0xFFB91C1C) : const Color(0xFF475569),
        ),
        _pill('$closed resolved / dismissed', const Color(0xFFF1F5F9),
            const Color(0xFF475569)),
        _pill('$active active', AppTheme.lightMintBg, AppTheme.darkForest),
        _pill('$removed taken down', const Color(0xFFFEF3C7),
            const Color(0xFF92400E)),
      ],
    );
  }

  Widget _reportsTab() {
    final shown = _reports.where((r) => r.status == _reportFilter).toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final s in const ['open', 'resolved', 'dismissed'])
              ChoiceChip(
                label: Text(s[0].toUpperCase() + s.substring(1)),
                selected: _reportFilter == s,
                onSelected: (_) => setState(() => _reportFilter = s),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 48),
            child: Center(
              child: Text(
                _reportFilter == 'open'
                    ? 'All clear — no open reports right now.'
                    : 'No $_reportFilter reports.',
                style: const TextStyle(color: AppTheme.textMuted),
              ),
            ),
          ),
        for (final r in shown) _reportCard(r),
      ],
    );
  }

  Widget _reportCard(AdminReportItem r) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppTheme.borderLight),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _pill(r.reason, const Color(0xFFFEE2E2), const Color(0xFFB91C1C)),
                if (r.isRemoved)
                  _pill('Taken down', const Color(0xFFFEF3C7),
                      const Color(0xFF92400E)),
                Text(_ist(r.createdAt),
                    style: const TextStyle(
                        fontSize: 12, color: AppTheme.textMuted)),
              ],
            ),
            const SizedBox(height: 8),
            Text(r.listingTitle,
                style: const TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 15)),
            const SizedBox(height: 2),
            Text(
              '${r.location} • ${_inr.format(r.resalePrice)} • Seller: ${r.sellerName}',
              style: const TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
            ),
            Text('Reported by ${r.reporterName}',
                style:
                    const TextStyle(fontSize: 12.5, color: AppTheme.textMuted)),
            if (r.details.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('"${r.details}"', style: const TextStyle(fontSize: 13)),
            ],
            if (r.adminNotes.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('Admin note: ${r.adminNotes}',
                  style: const TextStyle(
                      fontSize: 12.5, fontStyle: FontStyle.italic)),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _preview(r.listingId),
                  icon: const Icon(Icons.visibility_outlined, size: 16),
                  label: const Text('Preview Listing'),
                ),
                if (r.status == 'open') ...[
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red.shade600,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => _moderate(r, 'takedown'),
                    icon: const Icon(Icons.block_rounded, size: 16),
                    label: const Text('Take Down Listing'),
                  ),
                  OutlinedButton(
                    onPressed: () => _moderate(r, 'dismiss'),
                    child: const Text('Dismiss'),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _listingsTab() {
    final shown =
        _onlyRemoved ? _listings.where((l) => l.isRemoved).toList() : _listings;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _searchController,
          decoration: InputDecoration(
            hintText: 'Search title, city or seller',
            prefixIcon: const Icon(Icons.search_rounded),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            isDense: true,
          ),
          onChanged: (_) {
            _debounce?.cancel();
            _debounce = Timer(const Duration(milliseconds: 350), _searchListings);
          },
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: FilterChip(
            label: const Text('Show Taken Down Only'),
            selected: _onlyRemoved,
            onSelected: (v) => setState(() => _onlyRemoved = v),
          ),
        ),
        const SizedBox(height: 8),
        if (shown.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Text('No listings found.',
                  style: TextStyle(color: AppTheme.textMuted)),
            ),
          ),
        for (final l in shown) _listingCard(l),
      ],
    );
  }

  Widget _listingCard(AdminListingItem l) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppTheme.borderLight),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(l.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 14.5)),
                ),
                if (l.openReportCount > 0) ...[
                  const SizedBox(width: 8),
                  _pill('${l.openReportCount} open', const Color(0xFFFEE2E2),
                      const Color(0xFFB91C1C)),
                ],
                if (l.isRemoved) ...[
                  const SizedBox(width: 6),
                  _pill('Taken down', const Color(0xFFFEF3C7),
                      const Color(0xFF92400E)),
                ],
              ],
            ),
            const SizedBox(height: 3),
            Text(
              '${l.location} • ${l.eventDate == null ? '—' : DateFormat('dd MMM yyyy').format(l.eventDate!.toUtc().add(MarketplaceProvider.istUtcOffset))} • ${_inr.format(l.resalePrice)} • ${l.sellerName}',
              style: const TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Verified', style: TextStyle(fontSize: 13)),
                    Switch(
                      value: l.isVerified,
                      onChanged: (v) => _toggleVerified(l, v),
                    ),
                  ],
                ),
                OutlinedButton.icon(
                  onPressed: () => _preview(l.listingId),
                  icon: const Icon(Icons.visibility_outlined, size: 16),
                  label: const Text('Preview'),
                ),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor:
                        l.isRemoved ? AppTheme.primaryGreen : Colors.red.shade700,
                  ),
                  onPressed: () => _toggleRemoved(l),
                  child: Text(l.isRemoved ? 'Restore' : 'Take Down'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          title: const Text('Founder Moderation Panel',
              style: TextStyle(fontWeight: FontWeight.w800)),
          actions: [
            IconButton(
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _loading ? null : _refresh,
            ),
            TextButton.icon(
              onPressed: () => AdminModerationScreen.leave(context),
              icon: const Icon(Icons.storefront_outlined, size: 18),
              label: const Text('Back to Marketplace'),
            ),
            const SizedBox(width: 8),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Reports Queue'),
              Tab(text: 'Listings & Verification'),
            ],
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(
                        color: AppTheme.primaryGreen))
                : _error != null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_error!, textAlign: TextAlign.center),
                            const SizedBox(height: 10),
                            ElevatedButton(
                                onPressed: _refresh,
                                child: const Text('Retry')),
                          ],
                        ),
                      )
                    : Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                            child: Align(
                                alignment: Alignment.centerLeft,
                                child: _kpiStrip()),
                          ),
                          Expanded(
                            child: TabBarView(
                              children: [_reportsTab(), _listingsTab()],
                            ),
                          ),
                        ],
                      ),
          ),
        ),
      ),
    );
  }
}
