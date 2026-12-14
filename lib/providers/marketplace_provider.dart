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
  List<ResaleListing> _listings = [];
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

  List<String> get categories =>
      ['All', 'Hotels', 'Venues', 'Photography', 'Catering', 'Gyms', 'Events', 'Others'];

  List<ResaleListing> get allListings => _listings;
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

  MarketplaceProvider() {
    loadListings();
    _loadSavedLocationPreference();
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
    provider_phone, description, map_url
  ''';

  static const String _listingSelectColumns = '''
    id, title, category, location, event_date, original_price,
    deposit_paid, resale_price, provider_name, is_verified,
    image_url, image_urls, cancellation_reason, status, created_at, seller_id,
    provider_phone, description, map_url,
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
  Future<List<dynamic>> _fetchListingRows({
    required int start,
    required int end,
  }) async {
    final isGuest = _isGuestSession();
    if (isGuest) {
      try {
        return await Supabase.instance.client
            .from('public_resale_listings')
            .select(_guestListingSelectColumns)
            .eq('status', 'listed')
            .order('created_at', ascending: false)
            .range(start, end);
      } catch (viewErr) {
        debugPrint('[MarketplaceProvider] Guest view fallback: $viewErr');
      }
    }

    try {
      return await Supabase.instance.client
          .from('resale_listings')
          .select(_listingSelectColumns)
          .eq('status', 'listed')
          .order('created_at', ascending: false)
          .range(start, end);
    } catch (colErr) {
      debugPrint('[MarketplaceProvider] Primary select fallback: $colErr');
      return await Supabase.instance.client
          .from('resale_listings')
          .select(_listingSelectFallbackColumns)
          .eq('status', 'listed')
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
    final filtered = _listings.where((listing) {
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
    final cityLower = _userLocation.city.toLowerCase();
    final stateLower = _userLocation.state.toLowerCase();
    return _listings.where((l) {
      final locLower = l.booking.location.toLowerCase();
      return locLower.contains(cityLower) || locLower.contains(stateLower);
    }).toList();
  }

  /// Listings from other regions (for discovery).
  List<ResaleListing> get otherRegionListings {
    final cityLower = _userLocation.city.toLowerCase();
    final stateLower = _userLocation.state.toLowerCase();
    return _listings.where((l) {
      final locLower = l.booking.location.toLowerCase();
      return !locLower.contains(cityLower) && !locLower.contains(stateLower);
    }).toList();
  }

  List<ResaleListing> get highSavingsDeals {
    return _listings.where((l) => l.discountPercentage >= 35).toList();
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
    final sellerName = idx >= 0 ? _listings[idx].sellerName : 'Verified Seller';
    final createdAt = idx >= 0 ? _listings[idx].createdAt : DateTime.now();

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

    if (idx >= 0) {
      _listings[idx] = updatedListing;
    } else {
      _listings.insert(0, updatedListing);
    }

    notifyListeners();
    return updatedListing;
  }

  // ---------------------------------------------------------------------------
  // DELETE: Remove an existing listing from Supabase & Storage
  // ---------------------------------------------------------------------------

  Future<bool> deleteListing({
    required String listingId,
    required String sellerId,
    String? imageUrl,
    List<String> imageUrls = const [],
  }) async {
    try {
      final existing = _listings.where((l) => l.id == listingId).firstOrNull;
      final urlsToDelete = <String>{
        if (imageUrl != null && imageUrl.isNotEmpty) imageUrl,
        ...imageUrls,
        if (existing != null) ...existing.booking.galleryImages,
      };

      // 1. Delete from Supabase PostgreSQL table (RLS verifies seller_id = auth.uid())
      await Supabase.instance.client
          .from('resale_listings')
          .delete()
          .eq('id', listingId)
          .eq('seller_id', sellerId);

      // 2. Remove from local in-memory listings
      _listings.removeWhere((l) => l.id == listingId);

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

  /// Returns listings created by a specific seller.
  List<ResaleListing> userListings(String userId) {
    return _listings.where((l) => l.sellerId == userId).toList();
  }

  /// Finds a listing in local memory or fetches it directly from Supabase by ID.
  /// If the cached copy was loaded during a guest session (`sellerId` masked)
  /// and the user is now signed in, re-fetches the unmasked row automatically.
  Future<ResaleListing?> getOrFetchListing(String id) async {
    final isGuest = _isGuestSession();
    final local = _listings.where((l) => l.id == id).firstOrNull;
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
        } catch (_) {}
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
      }

      final parsed = _parseRows(rows);
      if (parsed.isNotEmpty) {
        final fetched = parsed.first;
        final existingIdx = _listings.indexWhere((l) => l.id == fetched.id);
        if (existingIdx >= 0) {
          _listings[existingIdx] = fetched;
          notifyListeners();
        } else {
          _listings.add(fetched);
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
            status: ListingStatus.active,
            createdAt: DateTime.tryParse(row['created_at'] ?? '') ??
                DateTime.now(),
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

