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
      // User just logged out: stop polling/realtime and refresh guest-safe feed.
      _wasLoggedIn = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<ChatNotificationProvider>().reset();
        context.read<MarketplaceProvider>().loadListings();
      });
    }
    if (auth.isLoggedIn) {
      final justLoggedIn = !_wasLoggedIn;
      _wasLoggedIn = true;
      // Initialize chat notifications once we have a logged-in user
      final profile = auth.currentProfile;
      final userId = profile?.id ?? '';
      if (justLoggedIn) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) context.read<MarketplaceProvider>().loadListings();
        });
      }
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

    if (auth.isPasswordRecovery) {
      return const _PasswordRecoveryScreen();
    }

    return const MainNavigationShell();
  }
}

/// Displayed automatically when a user opens a Supabase password recovery link.
class _PasswordRecoveryScreen extends StatefulWidget {
  const _PasswordRecoveryScreen();

  @override
  State<_PasswordRecoveryScreen> createState() =>
      _PasswordRecoveryScreenState();
}

class _PasswordRecoveryScreenState extends State<_PasswordRecoveryScreen> {
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final password = _passwordController.text;
    final confirm = _confirmController.text;
    if (password.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Password must be at least 6 characters long.'),
          backgroundColor: Colors.red.shade700,
        ),
      );
      return;
    }
    if (password != confirm) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Passwords do not match.'),
          backgroundColor: Colors.red.shade700,
        ),
      );
      return;
    }

    final auth = context.read<AuthProvider>();
    final updated = await auth.updatePassword(password);
    if (!mounted) return;
    if (updated) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password updated successfully!'),
          backgroundColor: AppTheme.primaryGreen,
        ),
      );
    } else if (auth.lastError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(auth.lastError!),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Set New Password',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 18,
            color: AppTheme.darkForest,
          ),
        ),
        actions: [
          TextButton(
            onPressed: auth.isLoading ? null : auth.clearPasswordRecovery,
            child: const Text('Cancel',
                style: TextStyle(color: AppTheme.textMuted)),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 420),
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppTheme.borderLight),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Row(
                  children: [
                    Icon(Icons.lock_reset_rounded,
                        color: AppTheme.primaryGreen, size: 28),
                    SizedBox(width: 10),
                    Text(
                      'Choose a New Password',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.darkForest,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Enter a new password for your ResaleHub account.',
                  style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _passwordController,
                  obscureText: _obscure,
                  decoration: InputDecoration(
                    labelText: 'New Password',
                    hintText: 'Minimum 6 characters',
                    prefixIcon: const Icon(Icons.lock_outline, size: 20),
                    suffixIcon: IconButton(
                      icon: Icon(_obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _confirmController,
                  obscureText: _obscure,
                  decoration: const InputDecoration(
                    labelText: 'Confirm Password',
                    hintText: 'Re-enter new password',
                    prefixIcon: Icon(Icons.lock_outline, size: 20),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryGreen,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: auth.isLoading ? null : _submit,
                    child: auth.isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Save New Password',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

