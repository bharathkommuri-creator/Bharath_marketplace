import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../models/booking.dart';
import '../models/resale_listing.dart';
import '../services/location_service.dart';
import '../services/storage_service.dart';

const _uuid = Uuid();

/// Page size for feed pagination — keeps initial loads fast at scale.
const _pageSize = 20;

/// Seller traction counters for a single listing in My Ads.
class ListingStats {
  final int views;
  final int chats;

  const ListingStats({this.views = 0, this.chats = 0});

  String get viewsLabel => formatViewsLabel(views);
  String get chatsLabel => formatChatsLabel(chats);

  static String formatViewsLabel(int count) {
    final safe = count < 0 ? 0 : count;
    return safe == 1 ? '1 view' : '$safe views';
  }

  static String formatChatsLabel(int count) {
    final safe = count < 0 ? 0 : count;
    return safe == 1 ? '1 chat' : '$safe chats';
  }
}

/// Anonymized social-proof summary returned by `public.get_recent_transferred_deals`.
class RecentTransferredDeal {
  final String category;
  final String city;
  final double originalPrice;
  final double resalePrice;
  final int discountPercent;
  final double savingsAmount;
  final DateTime? transferredAt;

  const RecentTransferredDeal({
    required this.category,
    required this.city,
    required this.originalPrice,
    required this.resalePrice,
    required this.discountPercent,
    required this.savingsAmount,
    required this.transferredAt,
  });

  static ({double savingsAmount, int discountPercent}) computeSavings({
    required double originalPrice,
    required double resalePrice,
  }) {
    if (originalPrice <= 0 || resalePrice <= 0 || resalePrice >= originalPrice) {
      return (savingsAmount: 0.0, discountPercent: 0);
    }
    final savings = originalPrice - resalePrice;
    final pct = ((savings / originalPrice) * 100).round().clamp(0, 99);
    return (savingsAmount: savings, discountPercent: pct);
  }

  factory RecentTransferredDeal.fromJson(Map<String, dynamic> json) {
    final orig = (json['original_price'] as num?)?.toDouble() ?? 0.0;
    final resale = (json['resale_price'] as num?)?.toDouble() ?? 0.0;
    final computed = computeSavings(originalPrice: orig, resalePrice: resale);
    final dbSavings = (json['savings_amount'] as num?)?.toDouble();
    final dbPct = (json['discount_percent'] as num?)?.toInt();

    final rawCat = (json['category']?.toString() ?? '').trim();
    final rawCity = (json['city']?.toString() ?? '').trim();

    return RecentTransferredDeal(
      category: rawCat.isEmpty ? 'Booking' : rawCat,
      city: rawCity.isEmpty ? 'India' : rawCity,
      originalPrice: orig,
      resalePrice: resale,
      savingsAmount:
          (dbSavings != null && dbSavings > 0) ? dbSavings : computed.savingsAmount,
      discountPercent:
          (dbPct != null && dbPct > 0) ? dbPct : computed.discountPercent,
      transferredAt: DateTime.tryParse(json['transferred_at']?.toString() ?? ''),
    );
  }
}

enum ListingSortOption {
  datePublished,
  relevance,
  priceLowToHigh,
  priceHighToLow,
  discountHighToLow,
  upcomingEventDate,
}

extension ListingSortOptionExtension on ListingSortOption {
  String get label {
    switch (this) {
      case ListingSortOption.datePublished:
        return 'Date Published';
      case ListingSortOption.relevance:
        return 'Relevance';
      case ListingSortOption.priceLowToHigh:
        return 'Price: Low to High';
      case ListingSortOption.priceHighToLow:
        return 'Price: High to Low';
      case ListingSortOption.discountHighToLow:
        return 'Discount: High to Low';
      case ListingSortOption.upcomingEventDate:
        return 'Event Date: Soonest First';
    }
  }
}

class MarketplaceProvider extends ChangeNotifier {
  /// Fixed UTC offset for Indian Standard Time (`Asia/Kolkata`, UTC+5:30).
  static const Duration istUtcOffset = Duration(hours: 5, minutes: 30);

  /// Session-level deduplication tracker so opening the same listing multiple
  /// times in one app session increments `view_count` at most once.
  static final Set<String> _sessionViewedListingIds = <String>{};

  List<ResaleListing> _listings = [];
  List<ResaleListing> _myListings = [];
  List<RecentTransferredDeal> _recentTransferredDeals = const [];
  final Map<String, ResaleListing> _directListingCache = {};
  Map<String, ListingStats> _myListingStats = const {};
  bool _isLoadingMyListings = false;
  String _selectedCategory = 'All';
  String _searchQuery = '';
  ListingSortOption _sortOption = ListingSortOption.datePublished;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  int _currentPage = 0;
  String? _lastError;
  LocationItem _userLocation = LocationService.defaultLocation;
  bool _isAllLocations = true; // By default, show All India across the country
  bool _isDetectingLocation = false;
  Set<String> _blockedSellerIds = const <String>{};

  List<String> get categories =>
      ['All', 'Hotels', 'Venues', 'Photography', 'Catering', 'Gyms', 'Events', 'Others'];

  List<ResaleListing> get allListings => _listings;
  List<RecentTransferredDeal> get recentTransferredDeals =>
      _recentTransferredDeals;
  bool get isLoadingMyListings => _isLoadingMyListings;
  Map<String, ListingStats> get myListingStats => _myListingStats;
  ListingStats statsForListing(String listingId) =>
      _myListingStats[listingId] ?? const ListingStats();

  // ---------------------------------------------------------------------------
  // IST (Asia/Kolkata, UTC+5:30) Date Boundary Helpers
  // ---------------------------------------------------------------------------

  /// Returns today's calendar date in IST (`Asia/Kolkata`, UTC+5:30) as a
  /// midnight UTC date-only object (`DateTime.utc(yyyy, mm, dd)`).
  static DateTime todayIstDate({DateTime? now}) {
    final istNow = (now ?? DateTime.now()).toUtc().add(istUtcOffset);
    return DateTime.utc(istNow.year, istNow.month, istNow.day);
  }

  /// Formats today's IST calendar date as `'YYYY-MM-DD'`.
  static String todayIstDateIso({DateTime? now}) {
    final d = todayIstDate(now: now);
    final mm = d.month.toString().padLeft(2, '0');
    final dd = d.day.toString().padLeft(2, '0');
    return '${d.year}-$mm-$dd';
  }

  /// Formats start-of-day midnight IST (`'YYYY-MM-DDT00:00:00+05:30'`) for
  /// `TIMESTAMPTZ` / `DATE` PostgREST `.gte('event_date', ...)` queries.
  static String todayIstCutoffIso({DateTime? now}) {
    return '${todayIstDateIso(now: now)}T00:00:00+05:30';
  }

  /// Extracts the intended IST calendar date from [eventDate] (`DateTime.utc(y, m, d)`).
  static DateTime eventIstCalendarDate(DateTime eventDate) {
    if (eventDate.isUtc) {
      final ist = eventDate.add(istUtcOffset);
      return DateTime.utc(ist.year, ist.month, ist.day);
    }
    return DateTime.utc(eventDate.year, eventDate.month, eventDate.day);
  }

  /// Returns `true` strictly when [eventDate]'s calendar day is before today's
  /// calendar day in IST — keeping today's bookings live until 11:59:59 PM IST.
  static bool isExpiredInIst(DateTime eventDate, {DateTime? now}) {
    return eventIstCalendarDate(eventDate).isBefore(todayIstDate(now: now));
  }

  // ---------------------------------------------------------------------------
  // Listing View Session Guard & Seller Stats Helpers
  // ---------------------------------------------------------------------------

  @visibleForTesting
  static void resetSessionViewedListingsForTest() {
    _sessionViewedListingIds.clear();
  }

  /// Pure eligibility check for recording a listing view:
  /// - skips blank listing IDs,
  /// - skips self-views when [currentUserId] matches [sellerId],
  /// - skips repeat opens within the same session ([viewedIds]).
  static bool shouldRecordListingView({
    required String listingId,
    required String sellerId,
    String? currentUserId,
    Set<String>? viewedIds,
  }) {
    final cleanListingId = listingId.trim();
    if (cleanListingId.isEmpty) return false;

    final cleanViewer = currentUserId?.trim() ?? '';
    final cleanSeller = sellerId.trim();
    if (cleanViewer.isNotEmpty &&
        cleanSeller.isNotEmpty &&
        cleanViewer == cleanSeller) {
      return false;
    }

    final tracker = viewedIds ?? _sessionViewedListingIds;
    if (tracker.contains(cleanListingId)) {
      return false;
    }
    tracker.add(cleanListingId);
    return true;
  }

  /// Fire-and-forget call to `public.increment_listing_view` (at most once per
  /// listing per app session, skipping seller self-views).
  Future<void> recordListingViewIfEligible({
    required String listingId,
    required String sellerId,
    String? currentUserId,
  }) async {
    final shouldFire = shouldRecordListingView(
      listingId: listingId,
      sellerId: sellerId,
      currentUserId: currentUserId,
    );
    if (!shouldFire) return;

    try {
      await Supabase.instance.client.rpc(
        'increment_listing_view',
        params: {'p_listing_id': listingId.trim()},
      );
    } catch (e) {
      debugPrint('[MarketplaceProvider] increment_listing_view skipped: $e');
    }
  }

  /// Fetches view & distinct chat thread counts for the authenticated seller's
  /// listings via `public.get_my_listing_stats()`.
  Future<void> loadMyListingStats() async {
    if (_isGuestSession()) {
      if (_myListingStats.isNotEmpty) {
        _myListingStats = const {};
        notifyListeners();
      }
      return;
    }

    try {
      final dynamic raw =
          await Supabase.instance.client.rpc('get_my_listing_stats');
      if (raw is List) {
        final next = <String, ListingStats>{};
        for (final item in raw) {
          if (item is Map) {
            final id = item['listing_id']?.toString() ?? '';
            if (id.isEmpty) continue;
            final views = (item['view_count'] as num?)?.toInt() ?? 0;
            final chats = (item['chat_count'] as num?)?.toInt() ?? 0;
            next[id] = ListingStats(views: views, chats: chats);
          }
        }
        _myListingStats = Map<String, ListingStats>.unmodifiable(next);
        notifyListeners();
      }
    } catch (e) {
      debugPrint('[MarketplaceProvider] loadMyListingStats skipped: $e');
    }
  }

  /// Loads ALL listings owned by [sellerId] without any IST expiry cutoff so
  /// sellers continue seeing past-date bookings in My Ads.
  Future<void> loadMyListings(String sellerId) async {
    final cleanSellerId = sellerId.trim();
    if (cleanSellerId.isEmpty || _isGuestSession()) return;

    _isLoadingMyListings = true;
    notifyListeners();

    try {
      List<dynamic> rows;
      try {
        rows = await Supabase.instance.client
            .from('resale_listings')
            .select(_listingSelectColumns)
            .eq('seller_id', cleanSellerId)
            .order('created_at', ascending: false);
      } catch (_) {
        rows = await Supabase.instance.client
            .from('resale_listings')
            .select(_listingSelectFallbackColumns)
            .eq('seller_id', cleanSellerId)
            .order('created_at', ascending: false);
      }
      _myListings = _parseRows(rows);
    } catch (e) {
      debugPrint('[MarketplaceProvider] loadMyListings error: $e');
    } finally {
      _isLoadingMyListings = false;
      notifyListeners();
    }
  }

  /// Clears seller-scoped listings, stats, and unmasked direct caches on logout.
  void clearSellerState() {
    final hadData = _myListings.isNotEmpty ||
        _myListingStats.isNotEmpty ||
        _directListingCache.isNotEmpty;
    _myListings = [];
    _myListingStats = const {};
    _directListingCache.clear();
    if (hadData) {
      notifyListeners();
    }
  }
  String get selectedCategory => _selectedCategory;
  String get searchQuery => _searchQuery;
  ListingSortOption get sortOption => _sortOption;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMore => _hasMore;
  String? get lastError => _lastError;
  LocationItem get userLocation => _userLocation;
  bool get isAllLocations => _isAllLocations;
  bool get isDetectingLocation => _isDetectingLocation;
  Set<String> get blockedSellerIds => _blockedSellerIds;

  /// Updates the active blocked seller IDs for instant feed filtering.
  void setBlockedSellerIds(Set<String> ids) {
    if (setEquals(_blockedSellerIds, ids)) return;
    _blockedSellerIds = Set<String>.unmodifiable(ids);
    notifyListeners();
  }

  MarketplaceProvider() {
    loadListings();
    loadRecentTransferredDeals();
    _loadSavedLocationPreference();
  }

  // ---------------------------------------------------------------------------
  // Exit Reason Normalization & Anonymized Social-Proof Helpers
  // ---------------------------------------------------------------------------

  /// Maps transfer modal radio choices to canonical `listing_exit_analytics` codes.
  static String normalizeTransferExitReason(String rawReason) {
    switch (rawReason.trim().toLowerCase()) {
      case 'transferred_outside':
      case 'sold_outside':
      case 'transferred_elsewhere':
        return 'transferred_outside';
      case 'transferred_on_resalehub':
      case 'sold_on_platform':
      default:
        return 'transferred_on_resalehub';
    }
  }

  /// Maps delete exit-survey choices to canonical `listing_exit_analytics` codes.
  static String normalizeDeleteExitReason(String rawReason) {
    switch (rawReason.trim().toLowerCase()) {
      case 'host_refunded_or_rescheduled':
      case 'provider_refunded':
        return 'host_refunded_or_rescheduled';
      case 'decided_to_use':
      case 'plans_changed':
        return 'decided_to_use';
      case 'transferred_outside':
      case 'transferred_elsewhere':
      case 'sold_outside':
        return 'transferred_outside';
      case 'transferred_on_resalehub':
      case 'sold_on_platform':
        return 'transferred_on_resalehub';
      case 'other':
      case 'relist':
      default:
        return 'other';
    }
  }

  /// Trims optional seller exit feedback notes cleanly (max 200 UI / 300 DB chars).
  static String? sanitizeExitNote(String? rawNote, {int maxChars = 200}) {
    if (rawNote == null) return null;
    final trimmed = rawNote.trim();
    if (trimmed.isEmpty) return null;
    return trimmed.length <= maxChars ? trimmed : trimmed.substring(0, maxChars);
  }

  /// Fetches up to [limit] anonymized recent ResaleHub transfers for the home
  /// feed social-proof strip. Gracefully leaves the strip hidden if empty or
  /// if the migration has not been applied yet.
  Future<void> loadRecentTransferredDeals({int limit = 6}) async {
    try {
      final dynamic raw = await Supabase.instance.client.rpc(
        'get_recent_transferred_deals',
        params: {'p_limit': limit.clamp(1, 10)},
      );
      if (raw is List) {
        final parsed = <RecentTransferredDeal>[];
        for (final item in raw) {
          if (item is Map) {
            final deal = RecentTransferredDeal.fromJson(
              Map<String, dynamic>.from(item),
            );
            if (deal.savingsAmount > 0 && deal.discountPercent > 0) {
              parsed.add(deal);
            }
          }
        }
        _recentTransferredDeals = List<RecentTransferredDeal>.unmodifiable(parsed);
        notifyListeners();
      }
    } catch (e) {
      debugPrint('[MarketplaceProvider] loadRecentTransferredDeals skipped: $e');
    }
  }

  /// Loads saved user location preference from local storage.
  Future<void> _loadSavedLocationPreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final hasSavedLoc = prefs.containsKey('saved_user_city');
      final isAll = prefs.getBool('saved_is_all_locations');

      if (isAll == true) {
        _isAllLocations = true;
      } else if (hasSavedLoc) {
        final city = prefs.getString('saved_user_city') ?? '';
        final state = prefs.getString('saved_user_state') ?? '';
        if (city.isNotEmpty) {
          _userLocation = LocationItem(city: city, state: state);
          _isAllLocations = false;
        } else {
          _isAllLocations = true;
        }
      } else {
        // First visit / default: Show All India!
        _isAllLocations = true;
      }
      notifyListeners();
    } catch (e) {
      debugPrint('[MarketplaceProvider] Error loading saved location: $e');
      _isAllLocations = true;
    }
  }

  /// Auto-detects the user's location via IP Geolocation and saves it as default.
  Future<void> autoDetectUserLocation() async {
    _isDetectingLocation = true;
    notifyListeners();
    try {
      final loc = await LocationService.detectUserLocation();
      _userLocation = loc;
      _isAllLocations = false;
      _saveLocationPreference(loc, isAll: false);
    } catch (e) {
      debugPrint('[MarketplaceProvider] autoDetectUserLocation error: $e');
    } finally {
      _isDetectingLocation = false;
      notifyListeners();
    }
  }

  /// Manually sets the user's selected location and saves it as the person's default location.
  void setUserLocation(LocationItem location) {
    _userLocation = location;
    _isAllLocations = false;
    _saveLocationPreference(location, isAll: false);
    notifyListeners();
  }

  /// Selects All Locations / All India and saves it.
  void setAllLocations() {
    _isAllLocations = true;
    _saveLocationPreference(_userLocation, isAll: true);
    notifyListeners();
  }

  Future<void> _saveLocationPreference(LocationItem location, {required bool isAll}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('saved_is_all_locations', isAll);
      if (!isAll) {
        await prefs.setString('saved_user_city', location.city);
        await prefs.setString('saved_user_state', location.state);
      }
    } catch (e) {
      debugPrint('[MarketplaceProvider] Error saving location preference: $e');
    }
  }

  static const String _guestListingSelectColumns = '''
    id, title, category, location, event_date, original_price,
    deposit_paid, resale_price, provider_name, is_verified,
    image_url, image_urls, cancellation_reason, status, created_at, seller_id,
    provider_phone, description, map_url, is_transferred, transferred_at
  ''';

  static const String _guestListingSelectFallbackColumns = '''
    id, title, category, location, event_date, original_price,
    deposit_paid, resale_price, provider_name, is_verified,
    image_url, image_urls, cancellation_reason, status, created_at, seller_id,
    provider_phone, description, map_url
  ''';

  static const String _listingSelectColumns = '''
    id, title, category, location, event_date, original_price,
    deposit_paid, resale_price, provider_name, is_verified,
    image_url, image_urls, cancellation_reason, status, created_at, seller_id,
    provider_phone, description, map_url, is_transferred, transferred_at,
    profiles!resale_listings_seller_id_fkey(full_name)
  ''';

  static const String _listingSelectFallbackColumns = '''
    id, title, category, location, event_date, original_price,
    deposit_paid, resale_price, provider_name, is_verified,
    image_url, cancellation_reason, status, created_at, seller_id,
    provider_phone, description,
    profiles!resale_listings_seller_id_fkey(full_name)
  ''';

  bool _isGuestSession() {
    try {
      return Supabase.instance.client.auth.currentUser == null;
    } catch (_) {
      return true;
    }
  }

  /// Queries guest-safe `public_resale_listings` when logged out (falling back
  /// to `resale_listings` if the view has not been created yet), and queries
  /// `resale_listings` with seller profile join when authenticated.
  /// Filters out listings whose `event_date` is before today in IST.
  Future<List<dynamic>> _fetchListingRows({
    required int start,
    required int end,
  }) async {
    final isGuest = _isGuestSession();
    final todayIstCutoff = todayIstCutoffIso();
    if (isGuest) {
      try {
        return await Supabase.instance.client
            .from('public_resale_listings')
            .select(_guestListingSelectColumns)
            .eq('status', 'listed')
            .eq('is_transferred', false)
            .gte('event_date', todayIstCutoff)
            .order('created_at', ascending: false)
            .range(start, end);
      } catch (_) {
        try {
          return await Supabase.instance.client
              .from('public_resale_listings')
              .select(_guestListingSelectFallbackColumns)
              .eq('status', 'listed')
              .gte('event_date', todayIstCutoff)
              .order('created_at', ascending: false)
              .range(start, end);
        } catch (viewErr) {
          debugPrint('[MarketplaceProvider] Guest view fallback: $viewErr');
        }
      }
    }

    try {
      return await Supabase.instance.client
          .from('resale_listings')
          .select(_listingSelectColumns)
          .eq('status', 'listed')
          .eq('is_transferred', false)
          .eq('is_removed', false)
          .gte('event_date', todayIstCutoff)
          .order('created_at', ascending: false)
          .range(start, end);
    } catch (colErr) {
      debugPrint('[MarketplaceProvider] Primary select fallback: $colErr');
      return await Supabase.instance.client
          .from('resale_listings')
          .select(_listingSelectFallbackColumns)
          .eq('status', 'listed')
          .gte('event_date', todayIstCutoff)
          .order('created_at', ascending: false)
          .range(start, end);
    }
  }

  // ---------------------------------------------------------------------------
  // LOAD: Initial feed — first page from Supabase, JOINed with profiles
  // ---------------------------------------------------------------------------

  /// Loads the first page of live listings from Supabase.
  /// Resets pagination state and clears any previous listings.
  Future<void> loadListings() async {
    _isLoading = true;
    _currentPage = 0;
    _hasMore = true;
    _lastError = null;
    notifyListeners();

    try {
      final rows = await _fetchListingRows(start: 0, end: _pageSize - 1);

      _listings = _parseRows(rows);
      _hasMore = rows.length == _pageSize;
      _currentPage = 1;
    } catch (e) {
      debugPrint('[MarketplaceProvider] loadListings error: $e');
      _lastError = 'Failed to load listings. Please check your connection.';
      _listings = [];
    }

    _isLoading = false;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // PAGINATION: Load more listings (infinite scroll)
  // ---------------------------------------------------------------------------

  /// Fetches the next page of listings and appends to the existing list.
  Future<void> loadMore() async {
    if (_isLoadingMore || !_hasMore) return;

    _isLoadingMore = true;
    notifyListeners();

    try {
      final start = _currentPage * _pageSize;
      final end = start + _pageSize - 1;

      final rows = await _fetchListingRows(start: start, end: end);

      _listings.addAll(_parseRows(rows));
      _hasMore = rows.length == _pageSize;
      _currentPage++;
    } catch (e) {
      debugPrint('[MarketplaceProvider] loadMore error: $e');
    }

    _isLoadingMore = false;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // FILTER & SEARCH (client-side on cached page)
  // ---------------------------------------------------------------------------

  /// Optional hook notified when the user explicitly selects a category in UI,
  /// allowing [NavigationProvider] to sync browser/system back history.
  ValueChanged<String>? onUserCategoryChanged;

  void selectCategory(String category) {
    if (_selectedCategory == category) return;
    _selectedCategory = category;
    if (_selectedCategory == 'All') {
      _sortOption = ListingSortOption.datePublished;
    }
    notifyListeners();
    onUserCategoryChanged?.call(_selectedCategory);
  }

  /// Updates the active category from browser Back/Forward history without
  /// re-emitting a new user history push.
  void syncCategoryFromHistory(String category) {
    final normalized = categories.contains(category) ? category : 'All';
    if (_selectedCategory == normalized) return;
    _selectedCategory = normalized;
    if (_selectedCategory == 'All') {
      _sortOption = ListingSortOption.datePublished;
    }
    notifyListeners();
  }

  void setSortOption(ListingSortOption option) {
    if (_sortOption == option) return;
    _sortOption = option;
    notifyListeners();
  }

  /// Updates cached listings after a seller renames their profile.
  void syncSellerName(String sellerId, String newSellerName) {
    final name = newSellerName.trim();
    if (sellerId.isEmpty || name.isEmpty) return;
    var changed = false;
    _listings = _listings.map((l) {
      if (l.sellerId == sellerId && l.sellerName != name) {
        changed = true;
        return l.copyWith(sellerName: name);
      }
      return l;
    }).toList();
    _myListings = _myListings.map((l) {
      if (l.sellerId == sellerId && l.sellerName != name) {
        changed = true;
        return l.copyWith(sellerName: name);
      }
      return l;
    }).toList();
    for (final entry in _directListingCache.entries.toList()) {
      if (entry.value.sellerId == sellerId && entry.value.sellerName != name) {
        changed = true;
        _directListingCache[entry.key] = entry.value.copyWith(sellerName: name);
      }
    }
    if (changed) notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query.toLowerCase();
    notifyListeners();
  }

  /// Pure sorting helper for listing feeds (also used by unit tests).
  static List<ResaleListing> sortListings(
    List<ResaleListing> input,
    ListingSortOption sortOption, {
    String searchQuery = '',
    LocationItem? userLocation,
    DateTime? now,
  }) {
    final items = List<ResaleListing>.from(input);
    final refNow = now ?? DateTime.now();
    final todayStart = DateTime(refNow.year, refNow.month, refNow.day);

    switch (sortOption) {
      case ListingSortOption.datePublished:
        items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        break;
      case ListingSortOption.relevance:
        final q = searchQuery.trim().toLowerCase();
        final cityLower = userLocation?.city.toLowerCase() ?? '';
        final stateLower = userLocation?.state.toLowerCase() ?? '';

        double score(ResaleListing l) {
          double s = 0;
          if (q.isNotEmpty) {
            final titleLower = l.booking.title.toLowerCase();
            final locLower = l.booking.location.toLowerCase();
            final provLower = l.booking.providerName.toLowerCase();
            if (titleLower.startsWith(q)) {
              s += 60;
            } else if (titleLower.contains(q)) {
              s += 40;
            }
            if (locLower.contains(q)) s += 20;
            if (provLower.contains(q)) s += 15;
          }
          if (cityLower.isNotEmpty &&
              l.booking.location.toLowerCase().contains(cityLower)) {
            s += 25;
          } else if (stateLower.isNotEmpty &&
              l.booking.location.toLowerCase().contains(stateLower)) {
            s += 10;
          }
          // Reward higher discount & upcoming dates
          s += l.discountPercentage * 0.5;
          if (!l.booking.eventDate.isBefore(todayStart)) {
            s += 15;
          }
          // Small freshness boost (up to +10 for listings posted within 10 days)
          final ageDays = refNow.difference(l.createdAt).inHours / 24.0;
          if (ageDays < 10) {
            s += (10 - ageDays).clamp(0, 10);
          }
          return s;
        }

        items.sort((a, b) {
          final cmp = score(b).compareTo(score(a));
          if (cmp != 0) return cmp;
          return b.createdAt.compareTo(a.createdAt);
        });
        break;
      case ListingSortOption.priceLowToHigh:
        items.sort((a, b) {
          final cmp = a.resalePrice.compareTo(b.resalePrice);
          return cmp != 0 ? cmp : b.createdAt.compareTo(a.createdAt);
        });
        break;
      case ListingSortOption.priceHighToLow:
        items.sort((a, b) {
          final cmp = b.resalePrice.compareTo(a.resalePrice);
          return cmp != 0 ? cmp : b.createdAt.compareTo(a.createdAt);
        });
        break;
      case ListingSortOption.discountHighToLow:
        items.sort((a, b) {
          final cmp = b.discountPercentage.compareTo(a.discountPercentage);
          if (cmp != 0) return cmp;
          final saveCmp = b.buyerSavings.compareTo(a.buyerSavings);
          return saveCmp != 0 ? saveCmp : b.createdAt.compareTo(a.createdAt);
        });
        break;
      case ListingSortOption.upcomingEventDate:
        items.sort((a, b) {
          final aPast = a.booking.eventDate.isBefore(todayStart);
          final bPast = b.booking.eventDate.isBefore(todayStart);
          if (aPast != bPast) return aPast ? 1 : -1;
          if (!aPast) {
            final cmp = a.booking.eventDate.compareTo(b.booking.eventDate);
            return cmp != 0 ? cmp : b.createdAt.compareTo(a.createdAt);
          }
          // Both past: most recently past first
          return b.booking.eventDate.compareTo(a.booking.eventDate);
        });
        break;
    }
    return items;
  }

  List<ResaleListing> get filteredListings {
    final nowUtc = DateTime.now().toUtc();
    final filtered = _listings.where((listing) {
      if (listing.isTransferred || listing.status == ListingStatus.sold) {
        return false;
      }
      if (isExpiredInIst(listing.booking.eventDate, now: nowUtc)) {
        return false;
      }
      if (_blockedSellerIds.isNotEmpty &&
          listing.sellerId.isNotEmpty &&
          _blockedSellerIds.contains(listing.sellerId)) {
        return false;
      }
      final matchesCategory = _selectedCategory == 'All' ||
          listing.booking.category == _selectedCategory;
      final matchesSearch = _searchQuery.isEmpty ||
          listing.booking.title.toLowerCase().contains(_searchQuery) ||
          listing.booking.location.toLowerCase().contains(_searchQuery) ||
          listing.booking.providerName.toLowerCase().contains(_searchQuery);
      final matchesLocation = _isAllLocations ||
          listing.booking.location
              .toLowerCase()
              .contains(_userLocation.city.toLowerCase()) ||
          listing.booking.location
              .toLowerCase()
              .contains(_userLocation.state.toLowerCase());
      return matchesCategory && matchesSearch && matchesLocation;
    }).toList();

    final effectiveSort = _selectedCategory == 'All'
        ? ListingSortOption.datePublished
        : _sortOption;

    return sortListings(
      filtered,
      effectiveSort,
      searchQuery: _searchQuery,
      userLocation: _userLocation,
    );
  }

  /// Recommended listings matching user location.
  List<ResaleListing> get locationRecommendedListings {
    final nowUtc = DateTime.now().toUtc();
    final cityLower = _userLocation.city.toLowerCase();
    final stateLower = _userLocation.state.toLowerCase();
    return _listings.where((l) {
      if (l.isTransferred || l.status == ListingStatus.sold) return false;
      if (isExpiredInIst(l.booking.eventDate, now: nowUtc)) return false;
      if (_blockedSellerIds.contains(l.sellerId)) return false;
      final locLower = l.booking.location.toLowerCase();
      return locLower.contains(cityLower) || locLower.contains(stateLower);
    }).toList();
  }

  /// Listings from other regions (for discovery).
  List<ResaleListing> get otherRegionListings {
    final nowUtc = DateTime.now().toUtc();
    final cityLower = _userLocation.city.toLowerCase();
    final stateLower = _userLocation.state.toLowerCase();
    return _listings.where((l) {
      if (l.isTransferred || l.status == ListingStatus.sold) return false;
      if (isExpiredInIst(l.booking.eventDate, now: nowUtc)) return false;
      if (_blockedSellerIds.contains(l.sellerId)) return false;
      final locLower = l.booking.location.toLowerCase();
      return !locLower.contains(cityLower) && !locLower.contains(stateLower);
    }).toList();
  }

  List<ResaleListing> get highSavingsDeals {
    final nowUtc = DateTime.now().toUtc();
    return _listings
        .where((l) =>
            !l.isTransferred &&
            l.status != ListingStatus.sold &&
            !isExpiredInIst(l.booking.eventDate, now: nowUtc) &&
            !_blockedSellerIds.contains(l.sellerId) &&
            l.discountPercentage >= 35)
        .toList();
  }

  // ---------------------------------------------------------------------------
  // CREATE: Publish a new listing to Supabase
  // ---------------------------------------------------------------------------

  Future<ResaleListing> createListing({
    required String sellerId,
    required String sellerName,
    required String title,
    required String category,
    required String location,
    required DateTime eventDate,
    required double originalPrice,
    required double depositPaid,
    required double resalePrice,
    required String providerName,
    required String cancellationReason,
    String providerPhone = '',
    String description = '',
    String imageUrl = '',
    List<String> imageUrls = const [],
    String mapUrl = '',
  }) async {
    _requireNonBlank(sellerId, 'Seller ID');
    _requireNonBlank(sellerName, 'Seller name');
    _requireNonBlank(title, 'Title');
    _requireNonBlank(category, 'Category');
    _requireNonBlank(location, 'Location');
    _requireNonBlank(providerName, 'Provider Name');
    _requireNonBlank(cancellationReason, 'Cancellation Reason');

    if (originalPrice <= 0) {
      throw ArgumentError('Original price must be greater than 0.');
    }
    if (depositPaid < 0 || depositPaid > originalPrice) {
      throw ArgumentError(
          'Deposit paid must be between 0 and the original price.');
    }
    if (resalePrice <= 0) {
      throw ArgumentError('Resale price must be greater than 0.');
    }
    if (resalePrice >= originalPrice) {
      throw ArgumentError(
          'Resale price must be lower than original price to provide discount.');
    }
    if (!eventDate.isAfter(DateTime.now())) {
      throw ArgumentError('Event date must be in the future.');
    }
    if (!categories.contains(category) || category == 'All') {
      throw ArgumentError('Choose a valid listing category.');
    }

    final normalizedUrls = _normalizeImageUrls(imageUrls);
    final coverCandidate =
        normalizedUrls.isNotEmpty ? normalizedUrls.first : imageUrl;
    final resolvedImageUrl = _resolveImageUrl(coverCandidate);
    final persistedImageUrls = normalizedUrls.isNotEmpty
        ? normalizedUrls
        : (imageUrl.trim().isNotEmpty ? <String>[resolvedImageUrl] : <String>[]);
    final listingId = _uuid.v4();
    final discount =
        (((originalPrice - resalePrice) / originalPrice) * 100).round();

    // RLS independently verifies seller_id = auth.uid() server-side.
    try {
      try {
        await Supabase.instance.client.from('resale_listings').insert({
          'id': listingId,
          'seller_id': sellerId,
          'title': title.trim(),
          'category': category,
          'location': location.trim(),
          'event_date': eventDate.toIso8601String(),
          'original_price': originalPrice,
          'deposit_paid': depositPaid,
          'resale_price': resalePrice,
          'discount_percentage': discount > 0 ? discount : 0,
          'provider_name': providerName.trim(),
          'provider_phone': providerPhone.trim(),
          'description': description.trim(),
          'image_url': resolvedImageUrl,
          'image_urls': persistedImageUrls,
          'map_url': mapUrl.trim(),
          'cancellation_reason': cancellationReason.trim(),
          'status': 'listed',
          'is_verified': false,
        });
      } catch (insertErr) {
        // Fallback if image_urls or map_url column is not yet in Supabase schema
        debugPrint('[MarketplaceProvider] Primary insert fallback: $insertErr');
        await Supabase.instance.client.from('resale_listings').insert({
          'id': listingId,
          'seller_id': sellerId,
          'title': title.trim(),
          'category': category,
          'location': location.trim(),
          'event_date': eventDate.toIso8601String(),
          'original_price': originalPrice,
          'deposit_paid': depositPaid,
          'resale_price': resalePrice,
          'discount_percentage': discount > 0 ? discount : 0,
          'provider_name': providerName.trim(),
          'provider_phone': providerPhone.trim(),
          'description': description.trim(),
          'image_url': resolvedImageUrl,
          'cancellation_reason': cancellationReason.trim(),
          'status': 'listed',
          'is_verified': false,
        });
      }
    } catch (dbErr) {
      debugPrint('[MarketplaceProvider] DB listing insert error: $dbErr');
      String msg = dbErr.toString();
      if (dbErr is PostgrestException) {
        msg = dbErr.message;
      }
      throw StateError('Unable to publish listing: $msg');
    }

    final newBooking = Booking(
      id: 'b-$listingId',
      title: title.trim(),
      category: category,
      providerId: '',
      providerName: providerName.trim(),
      originalBuyerId: sellerId,
      originalPrice: originalPrice,
      depositPaid: depositPaid,
      eventDate: eventDate,
      location: location.trim(),
      imageUrl: resolvedImageUrl,
      imageUrls: persistedImageUrls,
      isVerified: false,
      providerPhone: providerPhone.trim(),
      description: description.trim(),
      mapUrl: mapUrl.trim(),
    );

    final newListing = ResaleListing(
      id: listingId,
      booking: newBooking,
      sellerId: sellerId,
      sellerName: sellerName.trim(),
      resalePrice: resalePrice,
      discountPercentage: discount > 0 ? discount : 0,
      cancellationReason: cancellationReason.trim(),
      status: ListingStatus.active,
      createdAt: DateTime.now(),
    );

    _listings.insert(0, newListing);
    _myListings.removeWhere((l) => l.id == newListing.id);
    _myListings.insert(0, newListing);
    notifyListeners();
    return newListing;
  }

  /// Backward-compatible alias for createListing.
  Future<ResaleListing> addListing({
    required String sellerId,
    required String sellerName,
    required String title,
    required String category,
    required String location,
    required DateTime eventDate,
    required double originalPrice,
    required double resalePrice,
    required String providerName,
    required String cancellationReason,
    required double depositPaid,
    String providerPhone = '',
    String description = '',
    String imageUrl = '',
    List<String> imageUrls = const [],
    String mapUrl = '',
  }) =>
      createListing(
        sellerId: sellerId,
        sellerName: sellerName,
        title: title,
        category: category,
        location: location,
        eventDate: eventDate,
        originalPrice: originalPrice,
        depositPaid: depositPaid,
        resalePrice: resalePrice,
        providerName: providerName,
        providerPhone: providerPhone,
        description: description,
        cancellationReason: cancellationReason,
        imageUrl: imageUrl,
        imageUrls: imageUrls,
        mapUrl: mapUrl,
      );

  // ---------------------------------------------------------------------------
  // UPDATE: Edit an existing listing in Supabase
  // ---------------------------------------------------------------------------

  Future<ResaleListing> updateListing({
    required String listingId,
    required String sellerId,
    required String title,
    required String category,
    required String location,
    required DateTime eventDate,
    required double originalPrice,
    required double depositPaid,
    required double resalePrice,
    required String providerName,
    required String cancellationReason,
    String providerPhone = '',
    String description = '',
    String imageUrl = '',
    List<String> imageUrls = const [],
    String mapUrl = '',
  }) async {
    _requireNonBlank(sellerId, 'Seller ID');
    _requireNonBlank(title, 'Title');
    _requireNonBlank(category, 'Category');
    _requireNonBlank(location, 'Location');
    _requireNonBlank(providerName, 'Provider Name');
    _requireNonBlank(cancellationReason, 'Cancellation Reason');

    if (originalPrice <= 0) {
      throw ArgumentError('Original price must be greater than 0.');
    }
    if (depositPaid < 0 || depositPaid > originalPrice) {
      throw ArgumentError(
          'Deposit paid must be between 0 and the original price.');
    }
    if (resalePrice <= 0) {
      throw ArgumentError('Resale price must be greater than 0.');
    }
    if (resalePrice >= originalPrice) {
      throw ArgumentError(
          'Resale price must be lower than original price to provide discount.');
    }
    if (!categories.contains(category) || category == 'All') {
      throw ArgumentError('Choose a valid listing category.');
    }

    final normalizedUrls = _normalizeImageUrls(imageUrls);
    final coverCandidate =
        normalizedUrls.isNotEmpty ? normalizedUrls.first : imageUrl;
    final resolvedImageUrl = _resolveImageUrl(coverCandidate);
    final persistedImageUrls = normalizedUrls.isNotEmpty
        ? normalizedUrls
        : (imageUrl.trim().isNotEmpty ? <String>[resolvedImageUrl] : <String>[]);
    final discount =
        (((originalPrice - resalePrice) / originalPrice) * 100).round();

    final updatePayload = {
      'title': title.trim(),
      'category': category,
      'location': location.trim(),
      'event_date': eventDate.toIso8601String(),
      'original_price': originalPrice,
      'deposit_paid': depositPaid,
      'resale_price': resalePrice,
      'discount_percentage': discount > 0 ? discount : 0,
      'provider_name': providerName.trim(),
      'provider_phone': providerPhone.trim(),
      'description': description.trim(),
      'image_url': resolvedImageUrl,
      'image_urls': persistedImageUrls,
      'map_url': mapUrl.trim(),
      'cancellation_reason': cancellationReason.trim(),
    };

    try {
      try {
        await Supabase.instance.client
            .from('resale_listings')
            .update(updatePayload)
            .eq('id', listingId)
            .eq('seller_id', sellerId);
      } catch (err) {
        debugPrint('[MarketplaceProvider] Primary update failed, fallback: $err');
        await Supabase.instance.client
            .from('resale_listings')
            .update({
              'title': title.trim(),
              'category': category,
              'location': location.trim(),
              'event_date': eventDate.toIso8601String(),
              'original_price': originalPrice,
              'deposit_paid': depositPaid,
              'resale_price': resalePrice,
              'discount_percentage': discount > 0 ? discount : 0,
              'provider_name': providerName.trim(),
              'provider_phone': providerPhone.trim(),
              'description': description.trim(),
              'image_url': resolvedImageUrl,
              'cancellation_reason': cancellationReason.trim(),
            })
            .eq('id', listingId)
            .eq('seller_id', sellerId);
      }
    } catch (dbErr) {
      debugPrint('[MarketplaceProvider] DB listing update error: $dbErr');
      String msg = dbErr.toString();
      if (dbErr is PostgrestException) {
        msg = dbErr.message;
      }
      throw StateError('Unable to update listing: $msg');
    }

    // Update in local in-memory listings
    final idx = _listings.indexWhere((l) => l.id == listingId);
    final myIdx = _myListings.indexWhere((l) => l.id == listingId);
    final existingRef = idx >= 0
        ? _listings[idx]
        : (myIdx >= 0 ? _myListings[myIdx] : _directListingCache[listingId]);
    final sellerName = existingRef?.sellerName ?? 'Verified Seller';
    final createdAt = existingRef?.createdAt ?? DateTime.now();

    final updatedBooking = Booking(
      id: 'b-$listingId',
      title: title.trim(),
      category: category,
      providerId: '',
      providerName: providerName.trim(),
      originalBuyerId: sellerId,
      originalPrice: originalPrice,
      depositPaid: depositPaid,
      eventDate: eventDate,
      location: location.trim(),
      imageUrl: resolvedImageUrl,
      imageUrls: persistedImageUrls,
      isVerified: false,
      providerPhone: providerPhone.trim(),
      description: description.trim(),
      mapUrl: mapUrl.trim(),
    );

    final updatedListing = ResaleListing(
      id: listingId,
      booking: updatedBooking,
      sellerId: sellerId,
      sellerName: sellerName,
      resalePrice: resalePrice,
      discountPercentage: discount > 0 ? discount : 0,
      cancellationReason: cancellationReason.trim(),
      status: ListingStatus.active,
      createdAt: createdAt,
    );

    if (isExpiredInIst(updatedBooking.eventDate)) {
      _listings.removeWhere((l) => l.id == listingId);
    } else if (idx >= 0) {
      _listings[idx] = updatedListing;
    } else {
      _listings.insert(0, updatedListing);
    }

    if (myIdx >= 0) {
      _myListings[myIdx] = updatedListing;
    } else {
      _myListings.insert(0, updatedListing);
    }
    if (_directListingCache.containsKey(listingId)) {
      _directListingCache[listingId] = updatedListing;
    }

    notifyListeners();
    return updatedListing;
  }

  // ---------------------------------------------------------------------------
  // CLOSE / TRANSFER / DELETE: Persist exit analytics via `close_my_listing`
  // ---------------------------------------------------------------------------

  /// Soft-closes [listingId] as transferred (`close_my_listing(..., 'transferred', ...)`),
  /// removing it from the active public feed while keeping it in `My Ads` in a
  /// muted Transferred state and preserving existing chat thread lookups.
  Future<void> markListingTransferred({
    required String listingId,
    required String reason,
    String? note,
  }) async {
    final cleanId = listingId.trim();
    _requireNonBlank(cleanId, 'Listing ID');
    final canonicalReason = normalizeTransferExitReason(reason);
    final cleanNote = sanitizeExitNote(note);

    await Supabase.instance.client.rpc(
      'close_my_listing',
      params: {
        'p_listing_id': cleanId,
        'p_exit_type': 'transferred',
        'p_exit_reason': canonicalReason,
        'p_exit_note': cleanNote,
      },
    );

    final now = DateTime.now();
    final existing = findCachedListingById(cleanId);
    _listings.removeWhere((l) => l.id == cleanId);

    if (existing != null) {
      final transferredCopy = existing.copyWith(
        isTransferred: true,
        transferredAt: now,
      );
      final myIdx = _myListings.indexWhere((l) => l.id == cleanId);
      if (myIdx >= 0) {
        _myListings[myIdx] = transferredCopy;
      } else {
        _myListings.insert(0, transferredCopy);
      }
      if (_directListingCache.containsKey(cleanId)) {
        _directListingCache[cleanId] = transferredCopy;
      }
    }

    notifyListeners();

    if (canonicalReason == 'transferred_on_resalehub') {
      loadRecentTransferredDeals();
    }
  }

  Future<bool> deleteListing({
    required String listingId,
    required String sellerId,
    String? imageUrl,
    List<String> imageUrls = const [],
    String exitReason = 'other',
    String? exitNote,
  }) async {
    try {
      final existing = _listings.where((l) => l.id == listingId).firstOrNull ??
          _myListings.where((l) => l.id == listingId).firstOrNull ??
          _directListingCache[listingId];
      final urlsToDelete = <String>{
        if (imageUrl != null && imageUrl.isNotEmpty) imageUrl,
        ...imageUrls,
        if (existing != null) ...existing.booking.galleryImages,
      };

      final canonicalReason = normalizeDeleteExitReason(exitReason);
      final cleanNote = sanitizeExitNote(exitNote);

      // 1. Snapshot exit analytics & delete via `close_my_listing` RPC
      //    (gracefully falls back to direct DELETE only if migration not yet run).
      try {
        await Supabase.instance.client.rpc(
          'close_my_listing',
          params: {
            'p_listing_id': listingId,
            'p_exit_type': 'deleted',
            'p_exit_reason': canonicalReason,
            'p_exit_note': cleanNote,
          },
        );
      } on PostgrestException catch (rpcErr) {
        final msg = rpcErr.message;
        if (msg.contains('close_my_listing') || rpcErr.code == 'PGRST202') {
          await Supabase.instance.client
              .from('resale_listings')
              .delete()
              .eq('id', listingId)
              .eq('seller_id', sellerId);
        } else {
          rethrow;
        }
      }

      // 2. Remove from local in-memory listings
      _listings.removeWhere((l) => l.id == listingId);
      _myListings.removeWhere((l) => l.id == listingId);
      _directListingCache.remove(listingId);
      if (_myListingStats.containsKey(listingId)) {
        final nextStats = Map<String, ListingStats>.from(_myListingStats)
          ..remove(listingId);
        _myListingStats = Map<String, ListingStats>.unmodifiable(nextStats);
      }

      // 3. Remove all listing photos from storage bucket
      if (urlsToDelete.isNotEmpty) {
        await StorageService.deleteListingImages(urlsToDelete);
      }

      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('[MarketplaceProvider] deleteListing error: $e');
      rethrow;
    }
  }

  // ---------------------------------------------------------------------------
  // SOLD: Mark a listing as sold (from chat screen)
  // ---------------------------------------------------------------------------

  /// Marks [listingId] as sold — called by the Seller after confirming the buyer.
  Future<void> markAsSold({
    required String listingId,
    required String sellerId,
    String buyerName = '',
    String buyerId = '',
  }) async {
    try {
      await Supabase.instance.client.from('resale_listings').update({
        'status': 'sold',
        if (buyerName.isNotEmpty) 'current_buyer_name': buyerName,
        if (buyerId.isNotEmpty) 'current_buyer_id': buyerId,
      }).eq('id', listingId).eq('seller_id', sellerId);

      final idx = _listings.indexWhere((l) => l.id == listingId);
      if (idx >= 0) {
        final old = _listings[idx];
        _listings[idx] = ResaleListing(
          id: old.id, booking: old.booking, sellerId: old.sellerId,
          sellerName: old.sellerName, resalePrice: old.resalePrice,
          discountPercentage: old.discountPercentage,
          cancellationReason: old.cancellationReason,
          status: ListingStatus.sold,
          currentBuyerId: buyerId.isNotEmpty ? buyerId : old.currentBuyerId,
          currentBuyerName: buyerName.isNotEmpty ? buyerName : old.currentBuyerName,
          transferStep: old.transferStep, createdAt: old.createdAt,
        );
        notifyListeners();
      }
    } catch (e) {
      debugPrint('[MarketplaceProvider] markAsSold error: $e');
      rethrow;
    }
  }

  /// Marks [listingId] as bought — called by the Buyer.
  Future<void> markAsBought({
    required String listingId,
    required String buyerId,
    required String buyerName,
  }) async {
    try {
      await Supabase.instance.client.from('resale_listings').update({
        'status': 'sold',
        'current_buyer_id': buyerId,
        'current_buyer_name': buyerName,
      }).eq('id', listingId);

      final idx = _listings.indexWhere((l) => l.id == listingId);
      if (idx >= 0) {
        final old = _listings[idx];
        _listings[idx] = ResaleListing(
          id: old.id, booking: old.booking, sellerId: old.sellerId,
          sellerName: old.sellerName, resalePrice: old.resalePrice,
          discountPercentage: old.discountPercentage,
          cancellationReason: old.cancellationReason,
          status: ListingStatus.sold, currentBuyerId: buyerId,
          currentBuyerName: buyerName, transferStep: old.transferStep,
          createdAt: old.createdAt,
        );
        notifyListeners();
      }
    } catch (e) {
      debugPrint('[MarketplaceProvider] markAsBought error: $e');
      rethrow;
    }
  }

  /// Returns all listings created by [userId], including past-date/expired
  /// listings loaded via [loadMyListings] that are hidden from the public feed.
  List<ResaleListing> userListings(String userId) {
    final byId = <String, ResaleListing>{};
    for (final l in _myListings) {
      if (l.sellerId == userId) {
        byId[l.id] = l;
      }
    }
    for (final l in _listings) {
      if (l.sellerId == userId) {
        byId[l.id] = l;
      }
    }
    final combined = byId.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return combined;
  }

  /// Looks up a listing in any in-memory cache (feed, My Ads, or direct fetch).
  ResaleListing? findCachedListingById(String id) {
    return _listings.where((l) => l.id == id).firstOrNull ??
        _myListings.where((l) => l.id == id).firstOrNull ??
        _directListingCache[id];
  }

  /// Finds a listing in local memory or fetches it directly from Supabase by ID.
  /// Unfiltered by expiry so deep links and ChatDetailScreen (Pinned Listing
  /// Mini-Card & Past-Date Notice Pill) continue working for past-date bookings.
  /// If the cached copy was loaded during a guest session (`sellerId` masked)
  /// and the user is now signed in, re-fetches the unmasked row automatically.
  Future<ResaleListing?> getOrFetchListing(String id) async {
    final isGuest = _isGuestSession();
    final local = findCachedListingById(id);
    if (local != null && (isGuest || local.sellerId.isNotEmpty)) {
      return local;
    }

    try {
      List<dynamic>? rows;
      if (isGuest) {
        try {
          rows = await Supabase.instance.client
              .from('public_resale_listings')
              .select(_guestListingSelectColumns)
              .eq('id', id);
        } catch (_) {
          try {
            rows = await Supabase.instance.client
                .from('public_resale_listings')
                .select(_guestListingSelectFallbackColumns)
                .eq('id', id);
          } catch (_) {}
        }
      }
      if (rows == null) {
        try {
          rows = await Supabase.instance.client
              .from('resale_listings')
              .select(_listingSelectColumns)
              .eq('id', id);
        } catch (_) {
          rows = await Supabase.instance.client
              .from('resale_listings')
              .select(_listingSelectFallbackColumns)
              .eq('id', id);
        }
        // If a non-owner buyer opens an existing chat on a transferred listing,
        // base-table RLS hides unmasked contact details — resolve safely from
        // the contact-masked `public_resale_listings` view.
        if (rows.isEmpty) {
          try {
            rows = await Supabase.instance.client
                .from('public_resale_listings')
                .select(_guestListingSelectColumns)
                .eq('id', id);
          } catch (_) {
            try {
              rows = await Supabase.instance.client
                  .from('public_resale_listings')
                  .select(_guestListingSelectFallbackColumns)
                  .eq('id', id);
            } catch (_) {}
          }
        }
      }

      final parsed = _parseRows(rows ?? const []);
      if (parsed.isNotEmpty) {
        final fetched = parsed.first;
        _directListingCache[fetched.id] = fetched;
        final existingIdx = _listings.indexWhere((l) => l.id == fetched.id);
        if (fetched.isTransferred) {
          if (existingIdx >= 0) {
            _listings.removeAt(existingIdx);
            notifyListeners();
          }
        } else if (existingIdx >= 0) {
          _listings[existingIdx] = fetched;
          notifyListeners();
        } else if (!isExpiredInIst(fetched.booking.eventDate)) {
          _listings.add(fetched);
          notifyListeners();
        }
        return fetched;
      }
    } catch (e) {
      debugPrint('[MarketplaceProvider] getOrFetchListing error: $e');
    }
    return local;
  }

  // ---------------------------------------------------------------------------
  // Private helpers
  // ---------------------------------------------------------------------------

  List<ResaleListing> _parseRows(List<dynamic> rows) {
    final result = <ResaleListing>[];
    for (final row in rows) {
      try {
        final origPrice = (row['original_price'] as num).toDouble();
        final resalePrice = (row['resale_price'] as num).toDouble();
        final discount = origPrice > 0
            ? (((origPrice - resalePrice) / origPrice) * 100).round()
            : 0;

        // Resolve seller name from the JOINed profiles row.
        final profileMap = row['profiles'] as Map<String, dynamic>?;
        final sellerName =
            profileMap?['full_name'] as String? ?? 'Verified Seller';

        final parsedUrls = _extractRowImageUrls(row['image_urls']);
        final coverRaw = (row['image_url'] as String?) ?? '';
        final resolvedCover = _resolveImageUrl(
          coverRaw.trim().isNotEmpty
              ? coverRaw
              : (parsedUrls.isNotEmpty ? parsedUrls.first : ''),
        );

        final booking = Booking(
          id: 'b-${row['id']}',
          title: row['title'] ?? 'Resale Slot',
          category: row['category'] ?? 'Events',
          providerId: '',
          providerName: row['provider_name'] ?? 'Verified Provider',
          originalBuyerId: row['seller_id'] ?? '',
          originalPrice: origPrice,
          depositPaid:
              (row['deposit_paid'] as num?)?.toDouble() ?? origPrice * 0.5,
          eventDate: DateTime.tryParse(row['event_date'] ?? '') ??
              DateTime.now().add(const Duration(days: 30)),
          location: row['location'] ?? 'Location TBD',
          imageUrl: resolvedCover,
          imageUrls: parsedUrls,
          isVerified: row['is_verified'] ?? false,
          providerPhone: row['provider_phone'] ?? '',
          description: row['description'] ?? '',
          mapUrl: row['map_url'] ?? row['proof_document_url'] ?? '',
        );

        final isRowTransferred = row['is_transferred'] == true ||
            row['status']?.toString() == 'sold' ||
            row['status']?.toString() == 'transferred';

        result.add(
          ResaleListing(
            id: row['id'].toString(),
            booking: booking,
            sellerId: row['seller_id'] ?? '',
            sellerName: sellerName,
            resalePrice: resalePrice,
            discountPercentage: discount > 0 ? discount : 0,
            cancellationReason:
                row['cancellation_reason'] ?? 'Schedule conflict',
            status:
                isRowTransferred ? ListingStatus.sold : ListingStatus.active,
            createdAt: DateTime.tryParse(row['created_at'] ?? '') ??
                DateTime.now(),
            isTransferred: isRowTransferred,
            transferredAt:
                DateTime.tryParse(row['transferred_at']?.toString() ?? ''),
          ),
        );
      } catch (parseErr) {
        debugPrint('[MarketplaceProvider] Row parse error: $parseErr');
      }
    }
    return result;
  }

  void _requireNonBlank(String value, String fieldName) {
    if (value.trim().isEmpty) {
      throw ArgumentError('$fieldName cannot be empty or blank.');
    }
  }

  List<String> _normalizeImageUrls(List<String> rawUrls) {
    final valid = <String>[];
    for (final raw in rawUrls) {
      if (valid.length >= 5) break;
      final trimmed = raw.trim();
      if (trimmed.isEmpty) continue;
      final uri = Uri.tryParse(trimmed);
      if (uri != null && uri.hasAbsolutePath && uri.scheme == 'https') {
        valid.add(trimmed);
      }
    }
    return valid;
  }

  List<String> _extractRowImageUrls(dynamic raw) {
    if (raw is! List) return const [];
    return _normalizeImageUrls(
      raw.map((e) => e?.toString() ?? '').toList(growable: false),
    );
  }

  String _resolveImageUrl(String imageUrl) {
    if (imageUrl.trim().isEmpty) return _defaultImageUrl;

    final uri = Uri.tryParse(imageUrl.trim());
    if (uri == null || !uri.hasAbsolutePath || uri.scheme != 'https') {
      return _defaultImageUrl;
    }

    return imageUrl.trim();
  }

  static const _defaultImageUrl =
      'https://images.unsplash.com/photo-1566073771259-6a8506099945?w=800&auto=format&fit=crop&q=80';
}

