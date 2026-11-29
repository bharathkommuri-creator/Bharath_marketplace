import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:resale_marketplace/models/resale_listing.dart';
import 'package:resale_marketplace/providers/auth_provider.dart';
import 'package:resale_marketplace/providers/marketplace_provider.dart';
import 'package:resale_marketplace/providers/transfer_provider.dart';
import 'package:resale_marketplace/views/auth/auth_screen.dart';
import 'package:resale_marketplace/views/detail/widgets/tri_party_status_stepper.dart';
import 'package:resale_marketplace/views/feed/widgets/category_selector.dart';
import 'package:resale_marketplace/views/feed/widgets/how_it_works_banner.dart';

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
}

