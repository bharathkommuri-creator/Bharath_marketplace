import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:provider/provider.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'providers/auth_provider.dart';
import 'providers/chat_notification_provider.dart';
import 'providers/marketplace_provider.dart';
import 'providers/transfer_provider.dart';
import 'services/in_app_notification_service.dart';
import 'theme/app_theme.dart';
import 'views/auth/auth_guard.dart';
import 'views/navigation/main_navigation_shell.dart';
import 'views/navigation/page_route_resolvers.dart';
import 'views/seller/create_listing_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Prefer compile-time --dart-define-from-file=.env (avoids Netlify Drop skipping dotfiles)
  String supabaseUrl = const String.fromEnvironment('SUPABASE_URL');
  String supabaseAnonKey = const String.fromEnvironment('SUPABASE_ANON_KEY');
  String sentryDsn = const String.fromEnvironment('SENTRY_DSN');

  if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
    try {
      await dotenv.load(fileName: '.env');
      if (supabaseUrl.isEmpty) {
        supabaseUrl = dotenv.env['SUPABASE_URL'] ?? '';
      }
      if (supabaseAnonKey.isEmpty) {
        supabaseAnonKey = dotenv.env['SUPABASE_ANON_KEY'] ?? '';
      }
      if (sentryDsn.isEmpty) {
        sentryDsn = dotenv.env['SENTRY_DSN'] ?? '';
      }
    } catch (e) {
      debugPrint('[main] dotenv load skipped: $e');
    }
  }

  if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
    runApp(
      const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Configuration error: SUPABASE_URL / SUPABASE_ANON_KEY missing.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    );
    return;
  }

  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabaseAnonKey,
  );

  await SentryFlutter.init(
    (options) {
      options.dsn = sentryDsn;
      options.tracesSampleRate = 0.2;  // 20% of transactions for performance
      options.profilesSampleRate = 0.1;
      options.environment = sentryDsn.isEmpty ? 'development' : 'production';
    },
    appRunner: () => runApp(const ResaleMarketplaceApp()),
  );
}

class ResaleMarketplaceApp extends StatelessWidget {
  const ResaleMarketplaceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => MarketplaceProvider()),
        ChangeNotifierProvider(create: (_) => TransferProvider()),
        ChangeNotifierProvider(create: (_) => ChatNotificationProvider()),
      ],
      // V-02 FIX: AuthGate decides whether to show auth screen or the feed.
      // The home is no longer hardcoded to MarketplaceFeedScreen.
      child: MaterialApp(
        title: 'ResaleHub - Booking Resale Marketplace',
        navigatorKey: InAppNotificationService.navigatorKey,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        initialRoute: '/',
        onGenerateRoute: (settings) {
          final uri = Uri.parse(settings.name ?? '/');
          final path = uri.path;
          final id = uri.queryParameters['id'] ?? (settings.arguments is String ? settings.arguments as String : null);

          Widget page;
          if (path == '/ad' && id != null && id.isNotEmpty) {
            page = AdPageResolver(listingId: id);
          } else if (path == '/chat' && id != null && id.isNotEmpty) {
            // Chatting needs an account; guests are sent to the login screen.
            page = AuthGuard(child: ChatPageResolver(listingId: id));
          } else if (path == '/create-ad') {
            page = const AuthGuard(child: CreateListingScreen());
          } else {
            page = const AuthGate();
          }

          return MaterialPageRoute(
            settings: settings,
            builder: (_) => page,
          );
        },
      ),
    );
  }
}

/// AuthGate is the app's home. Anyone (including guests) lands on the
/// marketplace feed and can browse ads; account-only actions (posting, chats,
/// seller/host contact details) ask the user to log in on demand via
/// [requireLogin]. It also starts/stops chat notifications as the user logs
/// in and out.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _wasLoggedIn = false;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (!auth.isLoggedIn && _wasLoggedIn) {
      // User just logged out: stop polling/realtime for the previous account.
      _wasLoggedIn = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.read<ChatNotificationProvider>().reset();
      });
    }
    if (auth.isLoggedIn) {
      _wasLoggedIn = true;
      // Initialize chat notifications once we have a logged-in user
      final profile = auth.currentProfile;
      final userId = profile?.id ?? '';
      if (userId.isNotEmpty) {
        final marketplace = context.read<MarketplaceProvider>();
        final ownedIds = marketplace.userListings(userId).map((l) => l.id).toList();
        context.read<ChatNotificationProvider>().init(
          userId,
          currentUserName: profile?.fullName ?? '',
          userOwnedListingIds: ownedIds,
        );
      }
    }
    return const MainNavigationShell();
  }
}

