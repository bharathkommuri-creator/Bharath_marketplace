import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
 import 'package:shared_preferences/shared_preferences.dart';
import '../../models/resale_listing.dart';
import '../../providers/auth_provider.dart';
import '../../providers/block_provider.dart';
import '../../providers/marketplace_provider.dart';
import '../../services/location_service.dart';
import '../../theme/app_theme.dart';
import '../auth/auth_guard.dart';
import '../common/empty_state_card.dart';
import 'widgets/category_selector.dart';
import 'widgets/feed_filter_modal.dart';
import 'widgets/how_it_works_banner.dart';
import 'widgets/listing_card.dart';
import 'widgets/listing_card_skeleton.dart';
import 'widgets/listing_compact_tile.dart';
import 'widgets/location_picker_modal.dart';
import 'widgets/marketplace_footer.dart';
import 'widgets/recently_transferred_strip.dart';

class MarketplaceFeedScreen extends StatefulWidget {
  const MarketplaceFeedScreen({super.key});

  @override
  State<MarketplaceFeedScreen> createState() => _MarketplaceFeedScreenState();
}

class _MarketplaceFeedScreenState extends State<MarketplaceFeedScreen> {
  static const String _viewModePrefKey = 'feed_view_mode';

  final TextEditingController _searchController = TextEditingController();
  String _viewMode = 'grid';
  FeedFilterState _filterState = const FeedFilterState();

  @override
  void initState() {
    super.initState();
    _loadViewMode();
  }

  Future<void> _loadViewMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_viewModePrefKey);
      if (saved == 'list' || saved == 'grid') {
        if (mounted) setState(() => _viewMode = saved!);
      }
    } catch (_) {}
  }

  Future<void> _setViewMode(String mode) async {
    if (_viewMode == mode) return;
    setState(() => _viewMode = mode);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_viewModePrefKey, mode);
    } catch (_) {}
  }

  Future<void> _openFilterModal() async {
    final result = await FeedFilterModal.show(
      context,
      initialState: _filterState,
    );
    if (result != null && mounted) {
      setState(() => _filterState = result);
    }
  }

  void _clearDateAndBudgetFilters() {
    setState(() => _filterState = const FeedFilterState());
  }

  List<ResaleListing> _applyLocalFilters(
    List<ResaleListing> base,
    Set<String> blockedIds,
  ) {
    final unblocked = blockedIds.isEmpty
        ? base
        : base
            .where(
              (l) => l.sellerId.isEmpty || !blockedIds.contains(l.sellerId),
            )
            .toList();
    if (_filterState.activeCount == 0) return unblocked;
    return unblocked
        .where(
          (l) =>
              _filterState.matchesEventDate(l.booking.eventDate) &&
              _filterState.matchesBudget(l.resalePrice),
        )
        .toList();
  }

  Map<String, int> _computeCategoryCounts(
    MarketplaceProvider marketplace,
    Set<String> blockedIds,
  ) {
    final counts = <String, int>{
      for (final cat in marketplace.categories) cat: 0,
    };
    final q = marketplace.searchQuery;
    final isAllLoc = marketplace.isAllLocations;
    final cityLower = marketplace.userLocation.city.toLowerCase();
    final stateLower = marketplace.userLocation.state.toLowerCase();

    final nowUtc = DateTime.now().toUtc();
    for (final listing in marketplace.allListings) {
      if (listing.isTransferred || listing.status == ListingStatus.sold) {
        continue;
      }
      if (MarketplaceProvider.isExpiredInIst(
        listing.booking.eventDate,
        now: nowUtc,
      )) {
        continue;
      }
      if (blockedIds.isNotEmpty &&
          listing.sellerId.isNotEmpty &&
          blockedIds.contains(listing.sellerId)) {
        continue;
      }
      final matchesSearch = q.isEmpty ||
          listing.booking.title.toLowerCase().contains(q) ||
          listing.booking.location.toLowerCase().contains(q) ||
          listing.booking.providerName.toLowerCase().contains(q);
      if (!matchesSearch) continue;

      final matchesLoc = isAllLoc ||
          listing.booking.location.toLowerCase().contains(cityLower) ||
          listing.booking.location.toLowerCase().contains(stateLower);
      if (!matchesLoc) continue;

      if (_filterState.activeCount > 0 &&
          (!_filterState.matchesEventDate(listing.booking.eventDate) ||
              !_filterState.matchesBudget(listing.resalePrice))) {
        continue;
      }

      counts['All'] = (counts['All'] ?? 0) + 1;
      final cat = listing.booking.category;
      if (counts.containsKey(cat)) {
        counts[cat] = (counts[cat] ?? 0) + 1;
      }
    }
    return counts;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final marketplace = Provider.of<MarketplaceProvider>(context);
    final blockProvider = Provider.of<BlockProvider?>(context);
    final blockedIds = authProvider.isLoggedIn
        ? (blockProvider?.blockedUserIds ?? const <String>{})
        : const <String>{};
    final isDesktop = MediaQuery.of(context).size.width >= 768;
    final screenWidth = MediaQuery.of(context).size.width;

    final baseFilteredListings = marketplace.filteredListings;
    final visibleListings = _applyLocalFilters(baseFilteredListings, blockedIds);
    final userLoc = marketplace.userLocation;
    final isAll = marketplace.isAllLocations;

    final double horizontalPadding = screenWidth > 1200 ? (screenWidth - 1200) / 2 : 16.0;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      // On mobile, show a lightweight clean app bar
      appBar: isDesktop
          ? null
          : AppBar(
              title: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.asset(
                      'assets/images/app_icon.png',
                      width: 32,
                      height: 32,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'ResaleHub',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.darkForest),
                  ),
                ],
              ),
              actions: [
                // Guests get a Log In button (top-right); logged-in users get Logout.
                if (!authProvider.isLoggedIn)
                  _buildLoginPill(context)
                else
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () async {
                      await authProvider.logout();
                    },
                    child: Container(
                      margin: const EdgeInsets.only(right: 14),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.red.shade600,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.logout_rounded, size: 14, color: Colors.white),
                          SizedBox(width: 4),
                          Text('Logout', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
      body: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          if (notification.metrics.pixels >=
              notification.metrics.maxScrollExtent - 300) {
            marketplace.loadMore();
          }
          return false;
        },
        child: CustomScrollView(
        slivers: [
          // Hero Banner: "Available Deals" (Exact match with Desktop Web Prototype)
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(horizontalPadding, isDesktop ? 20 : 12, horizontalPadding, 12),
              child: Container(
                padding: EdgeInsets.all(isDesktop ? 28 : 18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0F9D58), Color(0xFF064E3B)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0F9D58).withOpacity(0.2),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Explore Booking Resales with Big Discounts',
                      style: TextStyle(
                        fontSize: isDesktop ? 26 : 19,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Grab non-refundable hotel & venue reservations and pre-paid services from genuine sellers across India.',
                      style: TextStyle(
                        fontSize: isDesktop ? 13.5 : 12,
                        color: Colors.white.withOpacity(0.92),
                        fontWeight: FontWeight.w500,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 3 Stat Pills (Glassmorphic)
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        _buildHeroStatPill('🏨 Call Property / Host Directly'),
                        _buildHeroStatPill('💬 Chat & Negotiate Directly'),
                        _buildHeroStatPill('🎉 Big Savings on Every Deal'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          // OLX-style Location Bar (Pill + Search)
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 6.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Location Pill + Search Bar + Filters Row (Desktop & Mobile Adaptive)
                  if (isDesktop)
                    Row(
                      children: [
                        // OLX Location Pill
                        const OlxLocationPill(),
                        const SizedBox(width: 12),
                        // Search Bar
                        Expanded(child: _buildSearchBar(marketplace)),
                        const SizedBox(width: 10),
                        _buildFiltersButton(),
                      ],
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: OlxLocationPill(),
                              ),
                            ),
                            const SizedBox(width: 8),
                            _buildFiltersButton(),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _buildSearchBar(marketplace),
                      ],
                    ),

                ],
              ),
            ),
          ),

          // Category Pills Selector
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding > 16 ? horizontalPadding - 16 : 0, vertical: 6.0),
              child: CategorySelector(
                categoryCounts:
                    _computeCategoryCounts(marketplace, blockedIds),
              ),
            ),
          ),

          // How It Works Banner
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding > 16 ? horizontalPadding - 16 : 0),
              child: const HowItWorksBanner(),
            ),
          ),

          // Anonymized "Recently Transferred on ResaleHub" Strip (hidden when 0 deals)
          if (marketplace.recentTransferredDeals.isNotEmpty)
            SliverToBoxAdapter(
              child: RecentlyTransferredStrip(
                deals: marketplace.recentTransferredDeals,
                horizontalPadding: horizontalPadding,
              ),
            ),

          // Section Header: Location-based Recommendations & Category Sort By
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(horizontalPadding, 14, horizontalPadding, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Icon(
                              isAll ? Icons.recommend_rounded : Icons.location_on_rounded,
                              color: isAll ? AppTheme.primaryGreen : const Color(0xFF3B82F6),
                              size: 20,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                isAll
                                    ? (marketplace.selectedCategory == 'All'
                                        ? 'Fresh Recommendations Across India'
                                        : '${marketplace.selectedCategory} Across India')
                                    : (marketplace.selectedCategory == 'All'
                                        ? 'Recommended in ${userLoc.displayName}'
                                        : '${marketplace.selectedCategory} in ${userLoc.displayName}'),
                                style: const TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.textDark,
                                  letterSpacing: -0.3,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (isDesktop && marketplace.selectedCategory != 'All') ...[
                        _buildSortByDropdown(marketplace),
                        const SizedBox(width: 10),
                      ],
                      _buildViewModeToggle(),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppTheme.lightMintBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppTheme.primaryGreen.withOpacity(0.3)),
                        ),
                        child: Text(
                          '${visibleListings.length} Deals',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (!isDesktop && marketplace.selectedCategory != 'All') ...[
                    const SizedBox(height: 10),
                    _buildSortByDropdown(marketplace),
                  ],
                  if (_filterState.activeCount > 0) ...[
                    const SizedBox(height: 10),
                    _buildActiveFilterChips(),
                  ],
                ],
              ),
            ),
          ),

          // Responsive Listing Grid / Compact List View
          if (marketplace.isLoading && visibleListings.isEmpty)
            SliverPadding(
              padding: EdgeInsets.symmetric(
                horizontal: screenWidth < 600 ? 12 : horizontalPadding,
                vertical: 6,
              ),
              sliver: SliverGrid(
                gridDelegate: _gridDelegate(screenWidth),
                delegate: SliverChildBuilderDelegate(
                  (context, index) => const ListingCardSkeleton(),
                  childCount: screenWidth >= 768 ? 8 : 6,
                ),
              ),
            )
          else if (visibleListings.isEmpty && baseFilteredListings.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 16.0),
                child: EmptyStateCard(
                  icon: Icons.filter_alt_off_rounded,
                  title: 'No deals match your Date & Budget filters.',
                  subtitle:
                      'Try widening your event date window or increasing your max budget.',
                  primaryLabel: 'Clear Date & Budget Filters',
                  primaryIcon: Icons.refresh_rounded,
                  primaryButtonKey: const Key('clear_date_budget_filters_button'),
                  onPrimary: _clearDateAndBudgetFilters,
                ),
              ),
            )
          else if (visibleListings.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 16.0),
                child: EmptyStateCard(
                  icon: Icons.location_city_rounded,
                  title: isAll
                      ? 'No resale bookings found matching your search.'
                      : 'No active resale ads in ${userLoc.city} right now.',
                  subtitle: isAll
                      ? 'Try clearing your category filter or search keywords.'
                      : 'Switch to "All India" to see all verified hotel, venue & event deals across the country.',
                  primaryLabel: isAll ? null : 'Browse All India Deals',
                  primaryIcon: Icons.public_rounded,
                  onPrimary: isAll ? null : () => marketplace.setAllLocations(),
                ),
              ),
            )
          else if (_viewMode == 'list')
            SliverPadding(
              padding: EdgeInsets.symmetric(
                horizontal: screenWidth < 600 ? 12 : horizontalPadding,
                vertical: 6,
              ),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: isDesktop ? 880 : double.infinity,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: ListingCompactTile(listing: visibleListings[index]),
                      ),
                    ),
                  ),
                  childCount: visibleListings.length,
                ),
              ),
            )
          else
            SliverPadding(
                  padding: EdgeInsets.symmetric(
                    horizontal: screenWidth < 600 ? 12 : horizontalPadding,
                    vertical: 6,
                  ),
                  sliver: SliverGrid(
                    gridDelegate: _gridDelegate(screenWidth),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => ListingCard(listing: visibleListings[index]),
                      childCount: visibleListings.length,
                    ),
                  ),
                ),

          if (marketplace.isLoadingMore)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: AppTheme.primaryGreen,
                    ),
                  ),
                ),
              ),
            ),

          // Sleek, Edge-to-Edge Dark Marketplace Footer (OLX / Airbnb inspired)
          SliverToBoxAdapter(
            child: MarketplaceFooter(
              onCitySelected: (city) {
                final loc = LocationService.popularLocations
                    .where((l) => l.city.toLowerCase() == city.toLowerCase())
                    .firstOrNull;
                if (loc != null) {
                  marketplace.setUserLocation(loc);
                } else {
                  marketplace.setUserLocation(LocationItem(city: city, state: 'India'));
                }
              },
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildFiltersButton() {
    final activeCount = _filterState.activeCount;
    final hasFilters = activeCount > 0;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        key: const Key('feed_filters_button'),
        onTap: _openFilterModal,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          decoration: BoxDecoration(
            color: hasFilters ? AppTheme.lightMintBg : Colors.white,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: hasFilters ? AppTheme.primaryGreen : const Color(0xFFE2E8F0),
              width: 1.3,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.tune_rounded,
                size: 16,
                color: hasFilters ? AppTheme.primaryGreen : AppTheme.textDark,
              ),
              const SizedBox(width: 6),
              Text(
                hasFilters ? 'Filters ($activeCount)' : 'Filters',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: hasFilters ? AppTheme.darkForest : AppTheme.textDark,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildViewModeToggle() {
    return Container(
      key: const Key('feed_view_mode_toggle'),
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildToggleIcon(
            key: const Key('view_mode_grid_button'),
            icon: Icons.grid_view_rounded,
            tooltip: 'Grid View',
            selected: _viewMode == 'grid',
            onTap: () => _setViewMode('grid'),
          ),
          _buildToggleIcon(
            key: const Key('view_mode_list_button'),
            icon: Icons.view_list_rounded,
            tooltip: 'Compact List View',
            selected: _viewMode == 'list',
            onTap: () => _setViewMode('list'),
          ),
        ],
      ),
    );
  }

  Widget _buildToggleIcon({
    required Key key,
    required IconData icon,
    required String tooltip,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(7),
        child: Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: selected ? AppTheme.primaryGreen : Colors.transparent,
            borderRadius: BorderRadius.circular(7),
          ),
          child: Icon(
            icon,
            size: 16,
            color: selected ? Colors.white : AppTheme.textMuted,
          ),
        ),
      ),
    );
  }

  Widget _buildActiveFilterChips() {
    final dateLabel = _filterState.dateChipLabel;
    final budgetLabel = _filterState.budgetChipLabel;

    return Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (dateLabel != null)
          InputChip(
            label: Text(
              dateLabel,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.darkForest,
              ),
            ),
            backgroundColor: AppTheme.lightMintBg,
            side: BorderSide(color: AppTheme.primaryGreen.withOpacity(0.4)),
            deleteIcon: const Icon(
              Icons.close_rounded,
              size: 15,
              color: AppTheme.darkForest,
            ),
            onDeleted: () => setState(() {
              _filterState = _filterState.copyWith(
                dateOption: EventDateFilterOption.any,
                clearCustomRange: true,
              );
            }),
          ),
        if (budgetLabel != null)
          InputChip(
            label: Text(
              budgetLabel,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.darkForest,
              ),
            ),
            backgroundColor: AppTheme.lightMintBg,
            side: BorderSide(color: AppTheme.primaryGreen.withOpacity(0.4)),
            deleteIcon: const Icon(
              Icons.close_rounded,
              size: 15,
              color: AppTheme.darkForest,
            ),
            onDeleted: () => setState(() {
              _filterState = _filterState.copyWith(clearBudget: true);
            }),
          ),
        TextButton(
          onPressed: _clearDateAndBudgetFilters,
          style: TextButton.styleFrom(
            foregroundColor: AppTheme.primaryGreen,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: const Text(
            'Clear filters',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  SliverGridDelegateWithFixedCrossAxisCount _gridDelegate(double screenWidth) {
    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: screenWidth >= 1100
          ? 4
          : screenWidth >= 768
              ? 3
              : 2, // 2 side-by-side ads on mobile
      mainAxisExtent: screenWidth >= 768 ? 320 : 252,
      crossAxisSpacing: screenWidth >= 768 ? 14 : 10,
      mainAxisSpacing: screenWidth >= 768 ? 14 : 10,
    );
  }

  Widget _buildLoginPill(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 14),
      child: Center(
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => requireLogin(context),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: AppTheme.primaryGreen,
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.login_rounded, size: 15, color: Colors.white),
                  SizedBox(width: 5),
                  Text(
                    'Log In',
                    style: TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSortByDropdown(MarketplaceProvider marketplace) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFCBD5E1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.sort_rounded, size: 16, color: AppTheme.primaryGreen),
          const SizedBox(width: 6),
          const Text(
            'Sort by:',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.textMuted,
            ),
          ),
          const SizedBox(width: 4),
          DropdownButtonHideUnderline(
            child: DropdownButton<ListingSortOption>(
              key: const Key('category_sort_dropdown'),
              value: marketplace.sortOption,
              isDense: true,
              borderRadius: BorderRadius.circular(12),
              dropdownColor: Colors.white,
              icon: const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: AppTheme.darkForest,
              ),
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.textDark,
              ),
              items: ListingSortOption.values
                  .map(
                    (option) => DropdownMenuItem<ListingSortOption>(
                      value: option,
                      child: Text(option.label),
                    ),
                  )
                  .toList(),
              onChanged: (selected) {
                if (selected != null) {
                  marketplace.setSortOption(selected);
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar(MarketplaceProvider marketplace) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.3),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (val) => marketplace.setSearchQuery(val),
        decoration: InputDecoration(
          hintText: 'Search hotels, venues, events, catering or keywords...',
          hintStyle: const TextStyle(fontSize: 13, color: AppTheme.textMuted),
          prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.primaryGreen, size: 20),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear, size: 16),
                  onPressed: () {
                    _searchController.clear();
                    marketplace.setSearchQuery('');
                  },
                )
              : null,
        ),
      ),
    );
  }

  Widget _buildHeroStatPill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.18),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.25)),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}


