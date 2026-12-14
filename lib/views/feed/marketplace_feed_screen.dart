import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/marketplace_provider.dart';
import '../../services/location_service.dart';
import '../../theme/app_theme.dart';
import '../auth/auth_guard.dart';
import 'widgets/category_selector.dart';
import 'widgets/how_it_works_banner.dart';
import 'widgets/listing_card.dart';
import 'widgets/location_picker_modal.dart';
import 'widgets/marketplace_footer.dart';

class MarketplaceFeedScreen extends StatefulWidget {
  const MarketplaceFeedScreen({super.key});

  @override
  State<MarketplaceFeedScreen> createState() => _MarketplaceFeedScreenState();
}

class _MarketplaceFeedScreenState extends State<MarketplaceFeedScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final marketplace = Provider.of<MarketplaceProvider>(context);
    final isDesktop = MediaQuery.of(context).size.width >= 768;
    final screenWidth = MediaQuery.of(context).size.width;

    final filteredListings = marketplace.filteredListings;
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
      body: CustomScrollView(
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
                  // Location Pill + Search Bar Row (Desktop & Mobile Adaptive)
                  if (isDesktop)
                    Row(
                      children: [
                        // OLX Location Pill
                        const OlxLocationPill(),
                        const SizedBox(width: 12),
                        // Search Bar
                        Expanded(child: _buildSearchBar(marketplace)),
                      ],
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const OlxLocationPill(),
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
              child: const CategorySelector(),
            ),
          ),

          // How It Works Banner
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding > 16 ? horizontalPadding - 16 : 0),
              child: const HowItWorksBanner(),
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
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppTheme.lightMintBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppTheme.primaryGreen.withOpacity(0.3)),
                        ),
                        child: Text(
                          '${filteredListings.length} Deals',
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
                ],
              ),
            ),
          ),

          // Responsive Listing Grid (4 columns on Desktop, 3 on tablet, 2 side-by-side on mobile)
          filteredListings.isEmpty
              ? SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 30.0),
                    child: Center(
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: const BoxDecoration(
                              color: Color(0xFFEFF6FF),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.location_city_rounded, size: 40, color: Color(0xFF3B82F6)),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            isAll
                                ? 'No resale bookings found matching your search.'
                                : 'No active resale ads in ${userLoc.city} right now.',
                            style: const TextStyle(color: AppTheme.textDark, fontSize: 15, fontWeight: FontWeight.w700),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            isAll
                                ? 'Try clearing your category filter or search keywords.'
                                : 'Switch to "All India" to see all verified hotel, venue & event deals across the country.',
                            style: const TextStyle(color: AppTheme.textMuted, fontSize: 12.5),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          if (!isAll)
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.primaryGreen,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              icon: const Icon(Icons.public_rounded, size: 16),
                              label: const Text('Browse All India Deals', style: TextStyle(fontWeight: FontWeight.bold)),
                              onPressed: () => marketplace.setAllLocations(),
                            ),
                        ],
                      ),
                    ),
                  ),
                )
              : SliverPadding(
                  padding: EdgeInsets.symmetric(
                    horizontal: screenWidth < 600 ? 12 : horizontalPadding,
                    vertical: 6,
                  ),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: screenWidth >= 1100
                          ? 4
                          : screenWidth >= 768
                              ? 3
                              : 2, // 2 side-by-side ads on mobile
                      mainAxisExtent: screenWidth >= 768 ? 320 : 252,
                      crossAxisSpacing: screenWidth >= 768 ? 14 : 10,
                      mainAxisSpacing: screenWidth >= 768 ? 14 : 10,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => ListingCard(listing: filteredListings[index]),
                      childCount: filteredListings.length,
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


