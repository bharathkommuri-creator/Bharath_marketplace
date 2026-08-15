import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/marketplace_provider.dart';
import '../../theme/app_theme.dart';
import 'widgets/category_selector.dart';
import 'widgets/how_it_works_banner.dart';
import 'widgets/listing_card.dart';
import 'widgets/marketplace_footer.dart';

class MarketplaceFeedScreen extends StatefulWidget {
  const MarketplaceFeedScreen({super.key});

  @override
  State<MarketplaceFeedScreen> createState() => _MarketplaceFeedScreenState();
}

class _MarketplaceFeedScreenState extends State<MarketplaceFeedScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedCity = 'All Cities';

  final List<String> _cities = const [
    'All Cities',
    'Hyderabad',
    'Goa',
    'Jaipur',
    'Munnar',
    'Vijayawada',
    'Warangal',
    'Bangalore',
    'Mumbai',
  ];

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

    var filteredListings = marketplace.filteredListings;
    if (_selectedCity != 'All Cities') {
      filteredListings = filteredListings
          .where((l) =>
              l.booking.location.toLowerCase().contains(_selectedCity.toLowerCase()))
          .toList();
    }

    final double horizontalPadding = screenWidth > 1200 ? (screenWidth - 1200) / 2 : 16.0;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      // On mobile, show a lightweight clean app bar
      appBar: isDesktop
          ? null
          : AppBar(
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppTheme.lightMintBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Image.asset(
                      'assets/images/logo.png',
                      width: 26,
                      height: 26,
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
                InkWell(
                  onTap: () => authProvider.logout(),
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
                      'Available Deals',
                      style: TextStyle(
                        fontSize: isDesktop ? 28 : 20,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Connect with Service Providers & Original Buyers to claim hotel, venue & event.',
                      style: TextStyle(
                        fontSize: isDesktop ? 14 : 12.5,
                        color: Colors.white.withOpacity(0.9),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 3 Stat Pills (Glassmorphic)
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        _buildHeroStatPill('✓ 100% Host Verified'),
                        _buildHeroStatPill('⚡ 3-Party Escrow Transfer'),
                        _buildHeroStatPill('💰 ₹35,000 Avg. Saved'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          // City Selector + Search Bar Row
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 6.0),
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.borderLight, width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.darkForest.withOpacity(0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    // City Dropdown Pill
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _selectedCity,
                          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: AppTheme.textDark),
                          items: _cities.map((city) {
                            return DropdownMenuItem(
                              value: city,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.location_on, size: 15, color: Colors.redAccent),
                                  const SizedBox(width: 5),
                                  Text(
                                    city,
                                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppTheme.textDark),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) setState(() => _selectedCity = val);
                          },
                        ),
                      ),
                    ),

                    const SizedBox(width: 8),

                    // Search Input Field
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onChanged: (val) => marketplace.setSearchQuery(val),
                        decoration: InputDecoration(
                          hintText: 'Search hotels, venues, photography, catering, or locations...',
                          hintStyle: const TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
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
                    ),
                  ],
                ),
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

          // Section Header: Available Resale Listings
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(horizontalPadding, 14, horizontalPadding, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Available Resale Listings Across Categories',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textDark,
                      letterSpacing: -0.3,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.lightMintBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.primaryGreen.withOpacity(0.3)),
                    ),
                    child: Text(
                      '${filteredListings.length} Deals Available',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryGreen,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Responsive Listing Grid (4 columns on Desktop, 2-3 on tablet/mobile)
          filteredListings.isEmpty
              ? SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 40.0),
                    child: const Center(
                      child: Column(
                        children: [
                          Icon(Icons.search_off_rounded, size: 48, color: AppTheme.textMuted),
                          SizedBox(height: 12),
                          Text(
                            'No resale bookings found matching your search.',
                            style: TextStyle(color: AppTheme.textDark, fontSize: 15, fontWeight: FontWeight.w700),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Try clearing your category or city filters to see all available deals.',
                            style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 6),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: screenWidth >= 1100
                          ? 4
                          : screenWidth >= 800
                              ? 3
                              : screenWidth >= 520
                                  ? 2
                                  : 1,
                      mainAxisExtent: 330,
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 14,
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
                setState(() => _selectedCity = city);
              },
            ),
          ),
        ],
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


