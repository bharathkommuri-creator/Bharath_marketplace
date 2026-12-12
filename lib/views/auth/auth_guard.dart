import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/marketplace_provider.dart';
import '../../theme/app_theme.dart';
import 'auth_screen.dart';

/// Guest-friendly login gate.
///
/// Guests can browse the marketplace freely. Anything that needs an account
/// (posting an ad, chatting, contacting a host, ...) calls this first.
/// If the user is already logged in it returns `true` immediately; otherwise it
/// opens the login screen on top of the current page and resolves to `true`
/// only if the user ends up logged in (the login screen closes itself on
/// success, or the user can go back to keep browsing).
Future<bool> requireLogin(BuildContext context) async {
  final auth = context.read<AuthProvider>();
  if (auth.isLoggedIn) return true;

  final marketplace = context.read<MarketplaceProvider>();
  final navigator = Navigator.of(context);
  auth.clearError();
  await navigator.push<void>(
    MaterialPageRoute(
      settings: const RouteSettings(name: '/login'),
      builder: (_) => const AuthScreen(popOnLogin: true),
    ),
  );
  if (auth.isLoggedIn) {
    await marketplace.loadListings();
  }
  return auth.isLoggedIn;
}

/// Shows [child] for logged-in users and the login screen for guests.
/// Used for deep links (e.g. `/chat`, `/create-ad`) that need an account.
class AuthGuard extends StatelessWidget {
  final Widget child;

  const AuthGuard({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isLoggedIn = context.watch<AuthProvider>().isLoggedIn;
    return isLoggedIn ? child : const AuthScreen();
  }
}

/// Placeholder shown in account-only tabs (Chats, My Ads, Account) for guests.
class GuestLoginPrompt extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;

  const GuestLoginPrompt({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(28, 24, 28, 100),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: const BoxDecoration(
                    color: AppTheme.lightMintBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 40, color: AppTheme.primaryGreen),
                ),
                const SizedBox(height: 18),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textDark,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 1.45,
                    color: AppTheme.textMuted,
                  ),
                ),
                const SizedBox(height: 22),
                ElevatedButton.icon(
                  onPressed: () => requireLogin(context),
                  icon: const Icon(Icons.login_rounded, size: 18),
                  label: const Text(
                    'Log In / Sign Up',
                    style: TextStyle(fontWeight: FontWeight.w800),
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
