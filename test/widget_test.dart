import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:resale_marketplace/models/booking.dart';
import 'package:resale_marketplace/models/profile.dart';
import 'package:resale_marketplace/models/resale_listing.dart';
import 'package:resale_marketplace/providers/auth_provider.dart';
import 'package:resale_marketplace/providers/block_provider.dart';
import 'package:resale_marketplace/providers/chat_notification_provider.dart';
import 'package:resale_marketplace/providers/marketplace_provider.dart';
import 'package:resale_marketplace/providers/navigation_provider.dart';
import 'package:resale_marketplace/providers/transfer_provider.dart';
import 'package:resale_marketplace/services/mock_data_service.dart';
import 'package:resale_marketplace/views/admin/admin_moderation_screen.dart';
import 'package:resale_marketplace/views/auth/auth_guard.dart';
import 'package:resale_marketplace/views/auth/auth_screen.dart';
import 'package:resale_marketplace/views/auth/widgets/social_sign_in_buttons.dart';
import 'package:resale_marketplace/views/detail/booking_detail_screen.dart';
import 'package:resale_marketplace/views/detail/widgets/report_ad_dialog.dart';
import 'package:resale_marketplace/views/detail/widgets/tri_party_status_stepper.dart';
import 'package:resale_marketplace/views/feed/marketplace_feed_screen.dart';
import 'package:resale_marketplace/views/feed/widgets/category_selector.dart';
import 'package:resale_marketplace/views/feed/widgets/how_it_works_banner.dart';
import 'package:resale_marketplace/views/feed/widgets/recently_transferred_strip.dart';
import 'package:resale_marketplace/views/feed/widgets/listing_card.dart';
import 'package:resale_marketplace/views/navigation/main_navigation_shell.dart';
import 'package:resale_marketplace/views/profile/profile_account_screen.dart';
import 'package:resale_marketplace/views/profile/public_profile_screen.dart';
import 'package:resale_marketplace/views/profile/widgets/blocked_users_dialog.dart';

class _SeededMarketplaceProvider extends MarketplaceProvider {
  final List<ResaleListing> seeded;
  _SeededMarketplaceProvider(this.seeded);

  @override
  List<ResaleListing> userListings(String userId) =>
      seeded.where((l) => l.sellerId == userId).toList();
}

class _FakeAuthProviderWithAvatar extends AuthProvider {
  Profile? fakeProfile;
  _FakeAuthProviderWithAvatar(this.fakeProfile);

  @override
  bool get isLoggedIn => fakeProfile != null;

  @override
  Profile? get currentProfile => fakeProfile;

  @override
  Future<bool> updateProfileDetails({
    required String fullName,
    required String phone,
  }) async {
    final err = AuthProvider.validateFullName(fullName) ??
        AuthProvider.validateMobileNumber(phone);
    if (err != null || fakeProfile == null) return false;
    fakeProfile = fakeProfile!.copyWith(
      fullName: fullName.trim(),
      phone: phone.trim(),
    );
    notifyListeners();
    return true;
  }
}

void main() {
  testWidgets('TC-AUTH-002: AuthGate shows AuthScreen when logged out',
      (WidgetTester tester) async {
    final authProvider = AuthProvider();
    // Not logged in — should show auth screen

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authProvider),
          ChangeNotifierProvider(create: (_) => MarketplaceProvider()),
          ChangeNotifierProvider(create: (_) => TransferProvider()),
        ],
        child: const MaterialApp(
          home: AuthScreen(),
        ),
      ),
    );

    await tester.pump();

    // Auth screen should show login/signup tabs
    expect(find.text('Log In'), findsWidgets);
    expect(find.text('Sign Up'), findsWidgets);
  });

  testWidgets('TC-WIDGET-001: HowItWorksBanner renders all 3 transfer steps',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: HowItWorksBanner(),
        ),
      ),
    );

    expect(find.text('How It Works'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText().contains('Seller Lists'),
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText().contains('Buyer Chats'),
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is RichText && w.text.toPlainText().contains('Booking Confirmed'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('TC-WIDGET-002: CategorySelector renders category items',
      (WidgetTester tester) async {
    final marketplaceProvider = MarketplaceProvider();

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: marketplaceProvider,
        child: const MaterialApp(
          home: Scaffold(
            body: CategorySelector(),
          ),
        ),
      ),
    );

    expect(find.text('All'), findsOneWidget);
    expect(find.text('Hotels'), findsOneWidget);
    expect(find.text('Venues'), findsOneWidget);
  });

  testWidgets('TC-WIDGET-003: TriPartyStatusStepper renders progress states',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: TriPartyStatusStepper(currentStep: TransferStep.claimed),
        ),
      ),
    );

    expect(find.text('3-Party Connection & Verification'), findsOneWidget);
    expect(find.text('1. Ad Listed'), findsOneWidget);
    expect(find.text('2. Buyer Connected'), findsOneWidget);
    expect(find.text('3. Host Verified'), findsOneWidget);
    expect(find.text('4. Handover Done'), findsOneWidget);
  });

  // ---------------------------------------------------------------------------
  // Guest browsing (not logged in)
  // ---------------------------------------------------------------------------

  testWidgets('TC-GUEST-001: GuestLoginPrompt shows a Log In / Sign Up button',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [ChangeNotifierProvider(create: (_) => AuthProvider())],
        child: const MaterialApp(
          home: GuestLoginPrompt(
            icon: Icons.chat_bubble_outline_rounded,
            title: 'Log in to see your chats',
            message: 'Chat with sellers and hosts.',
          ),
        ),
      ),
    );

    expect(find.text('Log in to see your chats'), findsOneWidget);
    expect(find.text('Log In / Sign Up'), findsOneWidget);
  });

  testWidgets('TC-GUEST-002: guest ListingCard hides the host name',
      (WidgetTester tester) async {
    final listing = MockDataService.getInitialListings().first;

    await tester.pumpWidget(
      MultiProvider(
        providers: [ChangeNotifierProvider(create: (_) => AuthProvider())],
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(width: 320, height: 330, child: ListingCard(listing: listing)),
          ),
        ),
      ),
    );

    // Ad itself is visible...
    expect(find.text(listing.booking.title), findsOneWidget);
    // ...but who the host is, is not.
    expect(find.text(listing.booking.providerName), findsNothing);
    expect(find.text('Log in to see host details'), findsOneWidget);
  });

  testWidgets('TC-GUEST-003: guest ad page hides seller/host/contact details',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final listing = MockDataService.getInitialListings().first;

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider()),
          ChangeNotifierProvider(create: (_) => MarketplaceProvider()),
        ],
        child: MaterialApp(home: BookingDetailScreen(listing: listing)),
      ),
    );

    // Ad content is visible to guests.
    expect(find.text(listing.booking.title), findsWidgets);
    expect(find.text('Description & Booking Inclusions'), findsOneWidget);

    // Seller / host identity and contact options are not.
    expect(find.text('Log in to contact the seller & host'), findsOneWidget);
    expect(find.text('Log In / Sign Up'), findsOneWidget);
    expect(find.text('Chat with Seller'), findsNothing);
    expect(find.text('Contact Service Provider / Host'), findsNothing);
    expect(find.textContaining(listing.sellerName), findsNothing);
    expect(find.text(listing.booking.providerName), findsNothing);
  });

  testWidgets('TC-GUEST-004: guest navigation shows Log In and hides Account tab',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(450, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider()),
          ChangeNotifierProvider(create: (_) => MarketplaceProvider()),
          ChangeNotifierProvider(create: (_) => TransferProvider()),
          ChangeNotifierProvider(create: (_) => ChatNotificationProvider()),
        ],
        child: const MaterialApp(home: MainNavigationShell()),
      ),
    );
    await tester.pump();

    expect(find.text('Log In'), findsWidgets);
    expect(find.text('Account'), findsNothing);
  });

  testWidgets('TC-MULTI-001: BookingDetailScreen renders multi-photo carousel counter',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final base = MockDataService.getInitialListings().first;
    final multiListing = ResaleListing(
      id: 'multi-1',
      booking: Booking(
        id: 'b-multi-1',
        title: base.booking.title,
        category: base.booking.category,
        providerId: base.booking.providerId,
        providerName: base.booking.providerName,
        originalBuyerId: base.booking.originalBuyerId,
        originalPrice: base.booking.originalPrice,
        depositPaid: base.booking.depositPaid,
        eventDate: base.booking.eventDate,
        location: base.booking.location,
        imageUrl: 'https://example.com/photo1.jpg',
        imageUrls: const [
          'https://example.com/photo1.jpg',
          'https://example.com/photo2.jpg',
          'https://example.com/photo3.jpg',
        ],
      ),
      sellerId: base.sellerId,
      sellerName: base.sellerName,
      resalePrice: base.resalePrice,
      discountPercentage: base.discountPercentage,
      createdAt: base.createdAt,
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider()),
          ChangeNotifierProvider(create: (_) => MarketplaceProvider()),
        ],
        child: MaterialApp(home: BookingDetailScreen(listing: multiListing)),
      ),
    );

    expect(find.text('1/3'), findsOneWidget);

    // Tapping the photo/counter opens the OLX-style lightbox popup
    await tester.tap(find.text('1/3'));
    await tester.pumpAndSettle();
    expect(find.text('1 / 3'), findsOneWidget);
    expect(find.byTooltip('Close'), findsOneWidget);

    // Tapping Close dismisses the lightbox popup cleanly
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('1 / 3'), findsNothing);
  });

  testWidgets('TC-AUTH-003: AuthScreen shows Password label, Show toggle, clean hints, and no Magic Link button',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider()),
          ChangeNotifierProvider(create: (_) => MarketplaceProvider()),
          ChangeNotifierProvider(create: (_) => TransferProvider()),
        ],
        child: const MaterialApp(home: AuthScreen()),
      ),
    );
    await tester.pump();

    // Login view checks
    expect(find.text('Mobile Number or Email Address:'), findsNothing);
    expect(find.text('Email Address:'), findsOneWidget);
    expect(find.text('name@example.com'), findsOneWidget);
    expect(find.text('Password / OTP:'), findsNothing);
    expect(find.text('Email Me a Magic Login Link'), findsNothing);
    expect(find.text('Password'), findsWidgets);
    expect(find.text('Show'), findsOneWidget);

    // Tap Show -> toggles to Hide and unmasks password TextField
    await tester.tap(find.text('Show'));
    await tester.pump();
    expect(find.text('Hide'), findsOneWidget);

    // Switch to Sign Up tab -> verify Name and Enter number hints
    await tester.tap(find.text('Sign Up').first);
    await tester.pumpAndSettle();
    expect(find.text('e.g. Ramesh Kumar'), findsNothing);
    expect(find.text('+91 98765 43210'), findsNothing);
    expect(find.text('Name'), findsOneWidget);
    expect(find.text('Enter number'), findsOneWidget);
    expect(find.text('Show'), findsOneWidget);
  });

  testWidgets('TC-NAV-001: Back navigation from tabs and pushed pages returns to Explore Deals without exiting',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(450, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final navKey = GlobalKey<NavigatorState>();
    final navProvider = NavigationProvider(navigatorKey: navKey);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: navProvider),
          ChangeNotifierProvider(create: (_) => AuthProvider()),
          ChangeNotifierProvider(create: (_) => MarketplaceProvider()),
          ChangeNotifierProvider(create: (_) => TransferProvider()),
          ChangeNotifierProvider(create: (_) => ChatNotificationProvider()),
        ],
        child: MaterialApp(
          builder: (context, _) => Navigator(
            key: navKey,
            observers: [navProvider.navigatorObserver],
            onGenerateRoute: (settings) => MaterialPageRoute(
              settings: settings,
              builder: (_) => const MainNavigationShell(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // 1. Switch across tabs: Home (0) -> Chats (1) -> My Ads (2)
    await tester.tap(find.text('Chats'));
    await tester.pump();
    expect(navProvider.currentTabIndex, equals(1));

    await tester.tap(find.text('My Ads'));
    await tester.pump();
    expect(navProvider.currentTabIndex, equals(2));
    // Desired browser depth stays 1 (OLX/Flipkart single back step to Home)
    expect(navProvider.desiredBrowserDepth, equals(1));

    // Back press returns directly to Explore (0) without exiting
    final handledTabBack = await navProvider.handleSystemPopRoute();
    await tester.pump();
    expect(handledTabBack, isTrue);
    expect(navProvider.currentTabIndex, equals(0));
    expect(navProvider.desiredBrowserDepth, equals(0));

    // 2. Guest taps Log In -> pushes /login -> Back pops Log In back to Explore
    await tester.tap(find.text('Log In').last);
    await tester.pumpAndSettle();
    expect(find.text('ResaleHub Login Portal'), findsOneWidget);
    expect(navProvider.pushedPageCount, equals(1));
    expect(navProvider.currentLocation, equals('/login'));

    final handledLoginBack = await navProvider.handleSystemPopRoute();
    await tester.pumpAndSettle();
    expect(handledLoginBack, isTrue);
    expect(find.text('ResaleHub Login Portal'), findsNothing);
    expect(navProvider.pushedPageCount, equals(0));
    expect(navProvider.currentTabIndex, equals(0));
  });

  testWidgets('TC-NAV-002: Selecting categories adds back history and Back returns to All',
      (WidgetTester tester) async {
    final navKey = GlobalKey<NavigatorState>();
    final navProvider = NavigationProvider(navigatorKey: navKey);
    final marketplace = MarketplaceProvider();
    marketplace.onUserCategoryChanged = navProvider.onUserSelectedCategory;
    navProvider.onSyncCategory = marketplace.syncCategoryFromHistory;

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: marketplace,
        child: MaterialApp(
          builder: (context, _) => Navigator(
            key: navKey,
            observers: [navProvider.navigatorObserver],
            onGenerateRoute: (settings) => MaterialPageRoute(
              settings: settings,
              builder: (_) => const Scaffold(body: CategorySelector()),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(marketplace.selectedCategory, equals('All'));
    expect(navProvider.desiredBrowserDepth, equals(0));

    // User clicks Hotels -> Venues
    await tester.tap(find.text('Hotels'));
    await tester.pump();
    expect(marketplace.selectedCategory, equals('Hotels'));
    expect(navProvider.desiredBrowserDepth, equals(1));
    expect(navProvider.currentLocation, equals('/?category=Hotels'));

    await tester.tap(find.text('Venues'));
    await tester.pump();
    expect(marketplace.selectedCategory, equals('Venues'));
    expect(navProvider.desiredBrowserDepth, equals(1));
    expect(navProvider.currentLocation, equals('/?category=Venues'));

    // Pressing Back resets category directly to All without exiting
    final handledBack = await navProvider.handleSystemPopRoute();
    await tester.pump();
    expect(handledBack, isTrue);
    expect(marketplace.selectedCategory, equals('All'));
    expect(navProvider.desiredBrowserDepth, equals(0));
    expect(navProvider.currentLocation, equals('/'));
  });

  testWidgets('TC-FIX-001: PublicProfileScreen displays non-custodial badges and INR (₹)',
      (WidgetTester tester) async {
    final sample = MockDataService.getInitialListings().first;
    final marketplace = _SeededMarketplaceProvider([sample]);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<MarketplaceProvider>.value(value: marketplace),
        ],
        child: MaterialApp(
          home: PublicProfileScreen(
            userId: sample.sellerId,
            userName: sample.sellerName,
            role: UserRole.seller,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('ID Verified'), findsNothing);
    expect(find.text('Escrow Protected'), findsNothing);
    expect(find.text('Direct P2P Member'), findsOneWidget);
    expect(find.text('Verify with Host Directly'), findsOneWidget);
    expect(find.textContaining('₹'), findsWidgets);
  });

  testWidgets('TC-FIX-002: ProfileAccountScreen opens Direct Handover & Safety Guide dialog',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider()),
          ChangeNotifierProvider(create: (_) => MarketplaceProvider()),
          ChangeNotifierProvider(create: (_) => ChatNotificationProvider()),
        ],
        child: const MaterialApp(home: ProfileAccountScreen()),
      ),
    );
    await tester.pump();

    expect(find.text('Buyer Protection & Escrow Guarantee'), findsNothing);
    expect(find.text('Direct Handover & Safety Guide'), findsOneWidget);

    await tester.tap(find.text('Direct Handover & Safety Guide'));
    await tester.pumpAndSettle();
    expect(find.text('Got It'), findsOneWidget);
    expect(find.textContaining('non-custodial'), findsOneWidget);
  });

  testWidgets('TC-FIX-003: ReportAdDialog renders 6 reasons and handles duplicate report cleanly',
      (WidgetTester tester) async {
    final listing = MockDataService.getInitialListings().first;
    bool throwDuplicate = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => ReportAdDialog.show(
                context,
                listing: listing,
                reporterId: 'buyer-999',
                onSubmit: ({
                  required listingId,
                  required reporterId,
                  required reason,
                  details,
                }) async {
                  if (throwDuplicate) {
                    throw Exception('duplicate key value (23505)');
                  }
                },
              ),
              child: const Text('Open Report'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Report'));
    await tester.pumpAndSettle();

    for (final reason in ReportAdDialog.reasons) {
      expect(find.text(reason), findsOneWidget);
    }

    await tester.tap(find.text('Submit Report'));
    await tester.pumpAndSettle();
    expect(
      find.text('Thank you. Your report has been submitted for review.'),
      findsOneWidget,
    );

    // Re-open and simulate duplicate report constraint
    ScaffoldMessenger.of(tester.element(find.text('Open Report'))).clearSnackBars();
    throwDuplicate = true;
    await tester.tap(find.text('Open Report'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit Report'));
    await tester.pumpAndSettle();
    expect(
      find.text('You have already reported this listing.'),
      findsOneWidget,
    );
  });

  testWidgets('TC-SORT-001: Sort By dropdown is hidden on All and shown when a category is selected',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final marketplace = MarketplaceProvider();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider()),
          ChangeNotifierProvider<MarketplaceProvider>.value(value: marketplace),
        ],
        child: const MaterialApp(home: MarketplaceFeedScreen()),
      ),
    );
    await tester.pump();

    // Hidden on "All"
    expect(find.byKey(const Key('category_sort_dropdown')), findsNothing);
    expect(find.text('Sort by:'), findsNothing);

    // Selecting a category reveals the Sort By dropdown with default Date Published
    await tester.tap(find.text('Hotels'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('category_sort_dropdown')), findsOneWidget);
    expect(find.text('Sort by:'), findsOneWidget);
    expect(find.text('Date Published'), findsOneWidget);

    // Open dropdown and select "Event Date: Soonest First"
    await tester.tap(find.byKey(const Key('category_sort_dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Event Date: Soonest First').last);
    await tester.pumpAndSettle();
    expect(marketplace.sortOption, equals(ListingSortOption.upcomingEventDate));

    // Returning to "All" hides dropdown and resets sort to Date Published
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('category_sort_dropdown')), findsNothing);
    expect(marketplace.sortOption, equals(ListingSortOption.datePublished));
  });

  testWidgets('TC-AVATAR-001: Tapping profile avatar circle opens photo menu with Remove option when avatar exists',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final auth = _FakeAuthProviderWithAvatar(
      Profile(
        id: 'u-avatar',
        email: 'user@resalehub.in',
        fullName: 'Bharath',
        role: UserRole.buyer,
        avatarUrl: 'https://example.com/avatar.jpg',
      ),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider(create: (_) => MarketplaceProvider()),
          ChangeNotifierProvider(create: (_) => ChatNotificationProvider()),
        ],
        child: const MaterialApp(home: ProfileAccountScreen()),
      ),
    );
    await tester.pump();

    expect(find.byKey(const Key('profile_avatar_tap_target')), findsOneWidget);
    expect(find.byKey(const Key('edit_profile_button')), findsOneWidget);

    // Tap directly on the 64x64 profile picture circle to open photo actions
    await tester.tap(find.byKey(const Key('profile_avatar_tap_target')));
    await tester.pumpAndSettle();

    expect(find.text('Profile Photo'), findsOneWidget);
    expect(find.text('Choose from Gallery'), findsOneWidget);
    expect(find.text('Remove Current Photo'), findsOneWidget);
  });

  testWidgets(
      'TC-PROFILE-001: Edit Profile toggles inline form, validates required phone/name, and saves updated details',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final auth = _FakeAuthProviderWithAvatar(
      Profile(
        id: 'u-edit',
        email: 'user@resalehub.in',
        fullName: 'Bharath',
        role: UserRole.buyer,
        phone: '9876543210',
      ),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider(create: (_) => MarketplaceProvider()),
          ChangeNotifierProvider(create: (_) => ChatNotificationProvider()),
        ],
        child: const MaterialApp(home: ProfileAccountScreen()),
      ),
    );
    await tester.pump();

    expect(find.byKey(const Key('edit_profile_button')), findsOneWidget);
    await tester.tap(find.byKey(const Key('edit_profile_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('edit_profile_name_field')), findsOneWidget);
    expect(find.byKey(const Key('edit_profile_phone_field')), findsOneWidget);

    // Invalid phone should fail inline validation and keep edit mode open
    await tester.enterText(
      find.byKey(const Key('edit_profile_phone_field')),
      '123',
    );
    await tester.tap(find.byKey(const Key('save_edit_profile_button')));
    await tester.pumpAndSettle();
    expect(
      find.text('Please enter a valid mobile number (7–15 digits).'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('edit_profile_name_field')), findsOneWidget);

    // Valid name and phone should save and close inline edit mode
    await tester.enterText(
      find.byKey(const Key('edit_profile_name_field')),
      'Bharath Kommuri',
    );
    await tester.enterText(
      find.byKey(const Key('edit_profile_phone_field')),
      '+91 98765 43210',
    );
    await tester.tap(find.byKey(const Key('save_edit_profile_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('edit_profile_name_field')), findsNothing);
    expect(find.text('Bharath Kommuri'), findsOneWidget);
    expect(find.text('+91 98765 43210'), findsOneWidget);
    expect(find.text('Profile updated successfully!'), findsOneWidget);
  });

  testWidgets(
      'TC-BLOCK-004: BlockedUsersDialog lists blocked members and unblocks in 1 tap',
      (WidgetTester tester) async {
    final blockProvider = BlockProvider(
      currentUserIdFn: () => 'buyer-1',
      insertBlockFn: (_, __) async {},
      deleteBlockFn: (_, __) async {},
      fetchProfilesFn: (ids) async => ids
          .map(
            (id) => BlockedUserProfile(
              userId: id,
              fullName: 'Spam Seller',
            ),
          )
          .toList(),
    );
    await blockProvider.blockUser('seller-spam');

    await tester.pumpWidget(
      ChangeNotifierProvider<BlockProvider>.value(
        value: blockProvider,
        child: const MaterialApp(
          home: Scaffold(
            body: BlockedUsersDialog(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Spam Seller'), findsOneWidget);
    expect(find.text('Unblock'), findsOneWidget);

    await tester.tap(find.text('Unblock'));
    await tester.pumpAndSettle();

    expect(blockProvider.isBlocked('seller-spam'), isFalse);
    expect(find.text("You haven't blocked anyone."), findsOneWidget);
  });

  testWidgets(
      'TC-BLOCK-005: BookingDetailScreen hides Block Seller for guests/owners and shows Unblock banner when seller is blocked',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final listing = MockDataService.getInitialListings().first;
    final blockProvider = BlockProvider(
      currentUserIdFn: () => 'buyer-77',
      insertBlockFn: (_, __) async {},
      deleteBlockFn: (_, __) async {},
    );

    // 1. Guest never sees Block Seller
    final guestAuth = AuthProvider();
    final marketplace = MarketplaceProvider();
    addTearDown(guestAuth.dispose);
    addTearDown(marketplace.dispose);

    await tester.pumpWidget(
      MultiProvider(
        key: const ValueKey('guest_tree'),
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: guestAuth),
          ChangeNotifierProvider<BlockProvider>.value(value: blockProvider),
          ChangeNotifierProvider<MarketplaceProvider>.value(value: marketplace),
        ],
        child: MaterialApp(home: BookingDetailScreen(listing: listing)),
      ),
    );
    await tester.pump();
    expect(find.text('Block Seller'), findsNothing);

    // 2. Logged-in buyer sees Block Seller, and once blocked sees Unblock state
    final loggedInBuyer = _FakeAuthProviderWithAvatar(
      Profile(
        id: 'buyer-77',
        email: 'buyer77@resalehub.in',
        fullName: 'Buyer 77',
        role: UserRole.buyer,
      ),
    );
    addTearDown(loggedInBuyer.dispose);

    await tester.pumpWidget(
      MultiProvider(
        key: const ValueKey('buyer_tree'),
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: loggedInBuyer),
          ChangeNotifierProvider<BlockProvider>.value(value: blockProvider),
          ChangeNotifierProvider<MarketplaceProvider>.value(value: marketplace),
        ],
        child: MaterialApp(home: BookingDetailScreen(listing: listing)),
      ),
    );
    await tester.pump();
    expect(find.text('Block Seller'), findsOneWidget);
    expect(find.text('Chat with Seller'), findsOneWidget);

    await blockProvider.blockUser(listing.sellerId);
    await tester.pump();

    expect(find.text('Chat with Seller'), findsNothing);
    expect(find.text('Unblock'), findsOneWidget);
  });

  testWidgets('TC-ADMIN-001: Guests and non-admins see Access Restricted and no admin tile',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // Guest
    final guest = AuthProvider();
    addTearDown(guest.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        key: const ValueKey('guest'),
        value: guest,
        child: const MaterialApp(home: AdminModerationScreen()),
      ),
    );
    await tester.pump();
    expect(find.text('Access Restricted'), findsOneWidget);
    expect(find.text('Back to Home'), findsOneWidget);
    expect(find.text('Founder Moderation Panel'), findsNothing);

    // Logged-in regular user
    final regular = _FakeAuthProviderWithAvatar(
      Profile(
        id: 'u-regular',
        email: 'regular@resalehub.in',
        fullName: 'Regular User',
        role: UserRole.buyer,
      ),
    );
    addTearDown(regular.dispose);
    final marketplace = MarketplaceProvider();
    addTearDown(marketplace.dispose);

    await tester.pumpWidget(
      MultiProvider(
        key: const ValueKey('regular'),
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: regular),
          ChangeNotifierProvider<MarketplaceProvider>.value(value: marketplace),
          ChangeNotifierProvider(create: (_) => ChatNotificationProvider()),
        ],
        child: const MaterialApp(home: AdminModerationScreen()),
      ),
    );
    await tester.pump();
    expect(find.text('Access Restricted'), findsOneWidget);

    await tester.pumpWidget(
      MultiProvider(
        key: const ValueKey('regular_profile'),
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: regular),
          ChangeNotifierProvider<MarketplaceProvider>.value(value: marketplace),
          ChangeNotifierProvider(create: (_) => ChatNotificationProvider()),
        ],
        child: const MaterialApp(home: ProfileAccountScreen()),
      ),
    );
    await tester.pump();
    expect(find.text('Founder Moderation Panel'), findsNothing);
  });

  testWidgets('TC-ADMIN-002: Admin tile appears on My Account only for admins',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final admin = _FakeAdminAuthProvider(
      Profile(
        id: 'u-admin',
        email: 'founder@resalehub.in',
        fullName: 'Founder',
        role: UserRole.buyer,
        isAdmin: true,
      ),
    );
    addTearDown(admin.dispose);
    final marketplace = MarketplaceProvider();
    addTearDown(marketplace.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: admin),
          ChangeNotifierProvider<MarketplaceProvider>.value(value: marketplace),
          ChangeNotifierProvider(create: (_) => ChatNotificationProvider()),
        ],
        child: const MaterialApp(home: ProfileAccountScreen()),
      ),
    );
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Founder Moderation Panel'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Founder Moderation Panel'), findsOneWidget);
  });

  testWidgets('TC-EXIT-004: RecentlyTransferredStrip hides when empty and renders anonymized savings cards',
      (WidgetTester tester) async {
    // 1. Empty list -> hidden completely
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: RecentlyTransferredStrip(deals: []),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Recently Transferred on ResaleHub'), findsNothing);

    // 2. Populated -> renders anonymized category, city, and INR savings pill
    final sampleDeal = RecentTransferredDeal.fromJson({
      'category': 'Hotels & Resorts',
      'city': 'Goa',
      'original_price': 33000,
      'resale_price': 19000,
      'discount_percent': 42,
      'savings_amount': 14000,
      'transferred_at': DateTime.now().toUtc().toIso8601String(),
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RecentlyTransferredStrip(deals: [sampleDeal]),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Recently Transferred on ResaleHub'), findsOneWidget);
    expect(find.text('Hotels & Resorts \u2022 Goa'), findsOneWidget);
    expect(find.text('Saved \u20b914,000 (42% OFF)'), findsOneWidget);
  });

  testWidgets('TC-SOCIAL-004: Social buttons show Google always, Apple only when allowed, at equal size, no overflow on narrow screens',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(340, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final auth = AuthProvider();
    addTearDown(auth.dispose);

    Future<void> pumpButtons({required bool apple}) async {
      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          key: ValueKey('social_$apple'),
          value: auth,
          child: MaterialApp(
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: SocialSignInButtons(showApple: apple),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    // Android / Web style: Google only
    await pumpButtons(apple: false);
    expect(find.text('or continue with'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Continue with Apple'), findsNothing);
    expect(tester.takeException(), isNull);

    // iOS style: Google + Apple with equal width/height
    await pumpButtons(apple: true);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Continue with Apple'), findsOneWidget);
    final googleSize = tester.getSize(find.byKey(const Key('google_sign_in_button')));
    final appleSize = tester.getSize(find.byKey(const Key('apple_sign_in_button')));
    expect(googleSize, equals(appleSize));
    expect(googleSize.height, equals(48));
    expect(tester.takeException(), isNull);
  });
}

class _FakeAdminAuthProvider extends _FakeAuthProviderWithAvatar {
  _FakeAdminAuthProvider(super.profile);

  @override
  bool get isAdmin => fakeProfile?.isAdmin ?? false;
}

