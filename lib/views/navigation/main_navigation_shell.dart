import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/chat_notification_provider.dart';
import '../../providers/marketplace_provider.dart';
import '../../providers/navigation_provider.dart';
import '../../theme/app_theme.dart';
import '../auth/auth_guard.dart';
import '../chats/chats_list_screen.dart';
import '../feed/marketplace_feed_screen.dart';
import '../my_ads/my_ads_screen.dart';
import '../profile/profile_account_screen.dart';
import '../seller/create_listing_screen.dart';

class MainNavigationShell extends StatefulWidget {
  const MainNavigationShell({super.key});

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  int _fallbackIndex = 0;
  String? _dismissedErrorMessage;
  bool _isRetrying = false;

  int _activeIndex(NavigationProvider? nav) =>
      nav?.currentTabIndex ?? _fallbackIndex;

  void _onTabTapped(int index) {
    final nav = Provider.of<NavigationProvider?>(context, listen: false);
    if (nav != null) {
      nav.setTabIndex(index);
    } else {
      setState(() {
        _fallbackIndex = index;
      });
    }
  }

  /// Posting an ad needs an account: guests get the login screen first.
  Future<void> _openPostAd() async {
    final loggedIn = await requireLogin(context);
    if (!loggedIn || !mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        settings: const RouteSettings(name: '/create-ad'),
        builder: (_) => const CreateListingScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width >= 768;
    final authProvider = context.watch<AuthProvider>();
    final marketplace = Provider.of<MarketplaceProvider?>(context);
    final navProvider = Provider.of<NavigationProvider?>(context);
    final currentIndex = _activeIndex(navProvider);
    final loggedIn = authProvider.isLoggedIn;

    final rawError = marketplace?.lastError;
    final hasActiveError = rawError != null && rawError.trim().isNotEmpty;
    if (!hasActiveError) {
      _dismissedErrorMessage = null;
    }
    final showOfflineStrip =
        hasActiveError && rawError != _dismissedErrorMessage;

    // If the user logs out from the Account tab, return cleanly to Explore.
    if (!loggedIn && currentIndex == 3) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (navProvider != null) {
          navProvider.setTabIndex(0);
        } else {
          setState(() => _fallbackIndex = 0);
        }
      });
    }

    // Guests can browse the feed; the account tabs show a login prompt instead.
    final pages = <Widget>[
      const MarketplaceFeedScreen(),
      loggedIn
          ? const ChatsListScreen()
          : const GuestLoginPrompt(
              icon: Icons.chat_bubble_outline_rounded,
              title: 'Log in to see your chats',
              message:
                  'Chat directly with sellers and hosts about the deals you are interested in.',
            ),
      loggedIn
          ? const MyAdsScreen()
          : const GuestLoginPrompt(
              icon: Icons.confirmation_number_outlined,
              title: 'Log in to manage your ads',
              message: 'Post, edit and track your own resale ads.',
            ),
      loggedIn
          ? const ProfileAccountScreen()
          : const GuestLoginPrompt(
              icon: Icons.person_outline_rounded,
              title: 'Log in to your account',
              message:
                  'Create a free account or log in to post ads and chat with sellers and hosts.',
            ),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: isDesktop ? _buildDesktopNavbar(context, authProvider) : null,
      extendBody: true,
      body: Column(
        children: [
          _buildOfflineRetryStrip(
            show: showOfflineStrip,
            isDesktop: isDesktop,
            errorMessage: rawError,
            marketplace: marketplace,
          ),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: showOfflineStrip && !isDesktop,
              child: IndexedStack(
                index: currentIndex,
                children: pages,
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: isDesktop ? null : _buildMobileBottomBar(context, loggedIn),
    );
  }

  Widget _buildOfflineRetryStrip({
    required bool show,
    required bool isDesktop,
    required String? errorMessage,
    required MarketplaceProvider? marketplace,
  }) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeInOut,
      alignment: Alignment.topCenter,
      child: show
          ? Container(
              key: const Key('offline_retry_strip'),
              width: double.infinity,
              color: const Color(0xFF1E293B),
              child: SafeArea(
                top: !isDesktop,
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.wifi_off_rounded,
                        size: 16,
                        color: Colors.amber,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          "Connection issue — couldn't refresh latest data",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      if (_isRetrying)
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 10),
                          child: SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          ),
                        )
                      else
                        TextButton(
                          onPressed: () async {
                            if (_isRetrying || marketplace == null) return;
                            setState(() => _isRetrying = true);
                            try {
                              await marketplace.loadListings();
                            } finally {
                              if (mounted) {
                                setState(() => _isRetrying = false);
                              }
                            }
                          },
                          style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFF4ADE80),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text(
                            'Retry',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      IconButton(
                        tooltip: 'Dismiss',
                        onPressed: () {
                          setState(() => _dismissedErrorMessage = errorMessage);
                        },
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 28,
                          minHeight: 28,
                        ),
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 16,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : const SizedBox(width: double.infinity),
    );
  }

  /// Premium Desktop Top Navigation Bar (>= 768px)
  PreferredSizeWidget _buildDesktopNavbar(BuildContext context, AuthProvider auth) {
    return PreferredSize(
      preferredSize: const Size.fromHeight(74),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: const Border(bottom: BorderSide(color: AppTheme.borderLight, width: 1.2)),
          boxShadow: [
            BoxShadow(
              color: AppTheme.darkForest.withOpacity(0.04),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 1200),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: Row(
              children: [
                // Brand Section
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () => _onTabTapped(0),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.asset(
                            'assets/images/app_icon.png',
                            width: 42,
                            height: 42,
                            fit: BoxFit.contain,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ResaleHub',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.darkForest,
                                letterSpacing: -0.5,
                              ),
                            ),
                            Text(
                              'Booking Transfer Marketplace',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: AppTheme.textMuted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                const Spacer(),

                // Desktop Navigation Links
                _buildDesktopNavButton(0, Icons.explore_rounded, 'Explore Deals'),
                const SizedBox(width: 6),
                _buildDesktopNavButton(1, Icons.chat_bubble_rounded, 'My Chats'),
                const SizedBox(width: 6),
                _buildDesktopNavButton(2, Icons.confirmation_number_rounded, 'My Ads'),
                if (auth.isLoggedIn) ...[
                  const SizedBox(width: 6),
                  _buildDesktopNavButton(3, Icons.person_rounded, 'Account'),
                ],

                const SizedBox(width: 18),

                // "+ Post Free Ad" Action Button
                ElevatedButton.icon(
                  onPressed: _openPostAd,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD97706),
                    foregroundColor: Colors.white,
                    elevation: 2,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                  label: const Text(
                    '+ Post Free Ad',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                ),

                const SizedBox(width: 14),

                // User Profile & Logout Pill (guests see a Log In button instead)
                if (!auth.isLoggedIn)
                  _buildGuestLoginButton(context)
                else
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppTheme.lightMintBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppTheme.primaryGreen.withOpacity(0.25)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.account_circle, size: 18, color: AppTheme.darkForest),
                      const SizedBox(width: 6),
                      Text(
                        auth.currentProfile?.fullName ?? 'User',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.darkForest,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(width: 8),
                      MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () async {
                            await auth.logout();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.red.shade600,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.logout_rounded, size: 12, color: Colors.white),
                                SizedBox(width: 3),
                                Text(
                                  'Logout',
                                  style: TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Top-right "Log In" button shown to guests on desktop.
  Widget _buildGuestLoginButton(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: () => requireLogin(context),
      style: ElevatedButton.styleFrom(
        backgroundColor: AppTheme.primaryGreen,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: const Icon(Icons.login_rounded, size: 18),
      label: const Text(
        'Log In',
        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
      ),
    );
  }

  Widget _buildDesktopNavButton(int index, IconData icon, String label) {
    final navProvider = Provider.of<NavigationProvider?>(context);
    final isSelected = _activeIndex(navProvider) == index;
    final int unread = index == 1
        ? context.watch<ChatNotificationProvider>().totalUnread
        : 0;
    return InkWell(
      onTap: () => _onTabTapped(index),
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primaryGreen.withOpacity(0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 17,
              color: isSelected ? AppTheme.primaryGreen : AppTheme.textMuted,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                color: isSelected ? AppTheme.darkForest : AppTheme.textMuted,
              ),
            ),
            if (unread > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.red,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  unread > 99 ? '99+' : '$unread',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }



  /// Mobile Floating Capsule Dock Navigation Bar (< 768px)
  Widget _buildMobileBottomBar(BuildContext context, bool isLoggedIn) {
    return SafeArea(
      child: Container(
        height: 68,
        margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.96),
          borderRadius: BorderRadius.circular(34),
          border: Border.all(color: AppTheme.borderLight.withOpacity(0.8), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: AppTheme.darkForest.withOpacity(0.12),
              blurRadius: 20,
              spreadRadius: 1,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildCapsuleNavItem(0, Icons.explore_rounded, Icons.explore_outlined, 'Explore'),
              _buildCapsuleNavItem(1, Icons.chat_bubble_rounded, Icons.chat_bubble_outline_rounded, 'Chats'),
              _buildPostAdCapsule(context),
              _buildCapsuleNavItem(2, Icons.confirmation_number_rounded, Icons.confirmation_number_outlined, 'My Ads'),
              if (isLoggedIn)
                _buildCapsuleNavItem(3, Icons.person_rounded, Icons.person_outline_rounded, 'Account')
              else
                _buildGuestLoginCapsule(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGuestLoginCapsule(BuildContext context) {
    return InkWell(
      onTap: () => requireLogin(context),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.login_rounded, color: AppTheme.primaryGreen, size: 18),
            SizedBox(height: 2),
            Text(
              'Log In',
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryGreen,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPostAdCapsule(BuildContext context) {
    return InkWell(
      onTap: _openPostAd,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppTheme.darkForest, AppTheme.primaryGreen],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: AppTheme.primaryGreen.withOpacity(0.35),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.add_circle_rounded, color: Colors.white, size: 15),
            SizedBox(width: 4),
            Text(
              'Post Ad',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCapsuleNavItem(int index, IconData activeIcon, IconData inactiveIcon, String label) {
    final navProvider = Provider.of<NavigationProvider?>(context);
    final bool isSelected = _activeIndex(navProvider) == index;
    final int unread = index == 1
        ? context.watch<ChatNotificationProvider>().totalUnread
        : 0;
    return InkWell(
      onTap: () => _onTabTapped(index),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primaryGreen.withOpacity(0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  isSelected ? activeIcon : inactiveIcon,
                  color: isSelected ? AppTheme.darkForest : AppTheme.textMuted,
                  size: 18,
                ),
                if (unread > 0)
                  Positioned(
                    top: -5,
                    right: -7,
                    child: AnimatedScale(
                      scale: 1.0,
                      duration: const Duration(milliseconds: 200),
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                        decoration: const BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          unread > 99 ? '99+' : '$unread',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 8,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            height: 1.2,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 9,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? AppTheme.darkForest : AppTheme.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
