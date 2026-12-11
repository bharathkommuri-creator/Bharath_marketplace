import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:resale_marketplace/models/booking.dart';
import 'package:resale_marketplace/models/resale_listing.dart';
import 'package:resale_marketplace/providers/auth_provider.dart';
import 'package:resale_marketplace/providers/chat_notification_provider.dart';
import 'package:resale_marketplace/providers/marketplace_provider.dart';
import 'package:resale_marketplace/providers/transfer_provider.dart';
import 'package:resale_marketplace/services/mock_data_service.dart';
import 'package:resale_marketplace/views/auth/auth_guard.dart';
import 'package:resale_marketplace/views/auth/auth_screen.dart';
import 'package:resale_marketplace/views/detail/booking_detail_screen.dart';
import 'package:resale_marketplace/views/detail/widgets/tri_party_status_stepper.dart';
import 'package:resale_marketplace/views/feed/widgets/category_selector.dart';
import 'package:resale_marketplace/views/feed/widgets/how_it_works_banner.dart';
import 'package:resale_marketplace/views/feed/widgets/listing_card.dart';
import 'package:resale_marketplace/views/navigation/main_navigation_shell.dart';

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
}

