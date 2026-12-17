import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/resale_listing.dart';
import '../../providers/auth_provider.dart';
import '../../providers/marketplace_provider.dart';
import '../../theme/app_theme.dart';
import '../chats/chat_detail_screen.dart';
import '../detail/booking_detail_screen.dart';

/// Resolves an ad listing by ID when refreshed or loaded via direct URL (e.g. /#/ad?id=...)
class AdPageResolver extends StatefulWidget {
  final String listingId;

  const AdPageResolver({super.key, required this.listingId});

  @override
  State<AdPageResolver> createState() => _AdPageResolverState();
}

class _AdPageResolverState extends State<AdPageResolver> {
  ResaleListing? _listing;
  bool _isLoading = true;
  bool _notFound = false;
  bool _wasLoggedIn = false;

  @override
  void initState() {
    super.initState();
    _wasLoggedIn = context.read<AuthProvider>().isLoggedIn;
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isLoggedIn = Provider.of<AuthProvider>(context).isLoggedIn;
    if (isLoggedIn && !_wasLoggedIn) {
      _wasLoggedIn = true;
      _load();
    } else if (!isLoggedIn && _wasLoggedIn) {
      _wasLoggedIn = false;
    }
  }

  Future<void> _load() async {
    final marketplace = context.read<MarketplaceProvider>();
    final listing = await marketplace.getOrFetchListing(widget.listingId);
    if (!mounted) return;

    if (listing != null) {
      setState(() {
        _listing = listing;
        _isLoading = false;
      });
    } else {
      setState(() {
        _notFound = true;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset('assets/images/logo.png', width: 44, height: 44),
              const SizedBox(height: 18),
              const CircularProgressIndicator(
                color: AppTheme.primaryGreen,
                strokeWidth: 2.5,
              ),
              const SizedBox(height: 12),
              const Text(
                'Loading Ad Details...',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textMuted,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_notFound || _listing == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Ad Not Found')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.search_off_rounded,
                  size: 64,
                  color: AppTheme.textMuted,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Listing Not Found or Removed',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: AppTheme.textDark,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'This resale ad may have expired or been deleted by the seller.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: const Text(
                    'Return to Marketplace',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  onPressed: () {
                    if (Navigator.canPop(context)) {
                      Navigator.pop(context);
                    } else {
                      Navigator.pushReplacementNamed(context, '/');
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      );
    }

    return BookingDetailScreen(listing: _listing!);
  }
}

/// Resolves a chat by listing ID (and optional `threadId` / `buyerId` for
/// seller notification taps) when refreshed or opened via deep link / push tap.
class ChatPageResolver extends StatefulWidget {
  final String listingId;
  final String? threadId;
  final String? buyerId;
  final String? otherUserName;

  const ChatPageResolver({
    super.key,
    required this.listingId,
    this.threadId,
    this.buyerId,
    this.otherUserName,
  });

  @override
  State<ChatPageResolver> createState() => _ChatPageResolverState();
}

class _ChatPageResolverState extends State<ChatPageResolver> {
  ResaleListing? _listing;
  String? _resolvedBuyerName;
  bool _isLoading = true;
  bool _notFound = false;
  bool _wasLoggedIn = false;

  @override
  void initState() {
    super.initState();
    _wasLoggedIn = context.read<AuthProvider>().isLoggedIn;
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isLoggedIn = Provider.of<AuthProvider>(context).isLoggedIn;
    if (isLoggedIn && !_wasLoggedIn) {
      _wasLoggedIn = true;
      _load();
    } else if (!isLoggedIn && _wasLoggedIn) {
      _wasLoggedIn = false;
    }
  }

  String _extractExplicitBuyerId() {
    final direct = (widget.buyerId ?? '').trim();
    if (direct.isNotEmpty) return direct;
    final tid = (widget.threadId ?? '').trim();
    if (tid.contains('_')) {
      return tid.substring(tid.indexOf('_') + 1).trim();
    }
    return '';
  }

  Future<void> _load() async {
    final marketplace = context.read<MarketplaceProvider>();
    final listing = await marketplace.getOrFetchListing(widget.listingId);
    if (!mounted) return;

    if (listing != null) {
      String? buyerDisplayName;
      final explicitBuyer = _extractExplicitBuyerId();
      String currentUid = '';
      try {
        currentUid = Supabase.instance.client.auth.currentUser?.id ?? '';
      } catch (_) {}

      if (currentUid.isNotEmpty &&
          currentUid == listing.sellerId &&
          explicitBuyer.isNotEmpty &&
          (widget.otherUserName == null ||
              widget.otherUserName!.trim().isEmpty)) {
        try {
          final row = await Supabase.instance.client
              .from('profiles')
              .select('full_name')
              .eq('id', explicitBuyer)
              .maybeSingle();
          final fetchedName = (row?['full_name'] as String?)?.trim();
          if (fetchedName != null && fetchedName.isNotEmpty) {
            buyerDisplayName = fetchedName;
          }
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _listing = listing;
        _resolvedBuyerName = buyerDisplayName;
        _isLoading = false;
      });
    } else {
      setState(() {
        _notFound = true;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset('assets/images/logo.png', width: 44, height: 44),
              const SizedBox(height: 18),
              const CircularProgressIndicator(
                color: AppTheme.primaryGreen,
                strokeWidth: 2.5,
              ),
              const SizedBox(height: 12),
              const Text(
                'Connecting to Private Chat...',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textMuted,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_notFound || _listing == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Chat Room Not Found')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.comments_disabled_outlined,
                  size: 64,
                  color: AppTheme.textMuted,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Chat Room Not Found',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: AppTheme.textDark,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'The ad associated with this chat could not be located.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: const Text(
                    'Return to Marketplace',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  onPressed: () {
                    if (Navigator.canPop(context)) {
                      Navigator.pop(context);
                    } else {
                      Navigator.pushReplacementNamed(context, '/');
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      );
    }

    String currentUid = '';
    try {
      currentUid = Supabase.instance.client.auth.currentUser?.id ?? '';
    } catch (_) {}

    final explicitBuyer = _extractExplicitBuyerId();
    final isSeller = currentUid.isNotEmpty && currentUid == _listing!.sellerId;
    final resolvedBuyerId = explicitBuyer.isNotEmpty
        ? explicitBuyer
        : (!isSeller ? currentUid : '');
    final explicitThread = (widget.threadId ?? '').trim();
    final resolvedThreadId = explicitThread.isNotEmpty
        ? explicitThread
        : '${_listing!.id}_$resolvedBuyerId';
    final resolvedOtherName = (widget.otherUserName?.trim().isNotEmpty == true)
        ? widget.otherUserName!.trim()
        : (isSeller ? (_resolvedBuyerName ?? 'Buyer') : _listing!.sellerName);

    return ChatDetailScreen(
      listing: _listing!,
      threadId: resolvedThreadId,
      buyerId: resolvedBuyerId,
      otherUserName: resolvedOtherName,
    );
  }
}
