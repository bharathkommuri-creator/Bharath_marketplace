import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';
import '../models/profile.dart';
import '../services/storage_service.dart';

class AuthProvider extends ChangeNotifier {
  Profile? _currentProfile;
  bool _isLoggedIn = false;
  bool _isLoading = false;
  bool _isUploadingAvatar = false;
  String? _lastError;

  Profile? get currentProfile => _currentProfile;
  UserRole get currentRole => _currentProfile?.role ?? UserRole.buyer;
  bool get isLoggedIn => _isLoggedIn;
  bool get isLoading => _isLoading;
  bool get isUploadingAvatar => _isUploadingAvatar;
  String? get lastError => _lastError;

  AuthProvider() {
    _initSupabaseSession();
  }

  /// Restores active Supabase Auth session on app launch
  Future<void> _initSupabaseSession() async {
    try {
      final session = Supabase.instance.client.auth.currentSession;
      if (session != null) {
        final profile = await _fetchProfileFromSupabase(session.user.id);

        if (profile != null) {
          _currentProfile = profile;
          _isLoggedIn = true;
          notifyListeners();
        }
      }
    } catch (e) {
      debugPrint('[AuthProvider] Supabase session init notice: $e');
    }
  }

  /// Production Supabase Signup
  Future<bool> signUp({
    required String email,
    required String password,
    required String fullName,
    required UserRole role,
    String? businessName,
  }) async {
    _isLoading = true;
    _lastError = null;
    notifyListeners();

    if (role != UserRole.buyer) {
      _setFailure('New accounts must be registered as buyers.');
      return false;
    }

    try {
      final response = await Supabase.instance.client.auth.signUp(
        email: email.trim(),
        password: password,
        data: {
          'full_name': fullName.trim(),
          // Account roles are assigned server-side. Never trust role metadata
          // supplied by a client during public registration.
          'role': UserRole.buyer.dbValue,
          if (businessName != null) 'business_name': businessName.trim(),
        },
      );

      if (response.user == null) {
        throw const AuthException('Account creation did not return a user.');
      }

      // With email confirmation enabled Supabase creates a user but no session.
      // The app must not grant authenticated access until confirmation is done.
      if (response.session == null) {
        _setFailure(
            'Check your email and confirm your account before signing in.');
        return false;
      }

      final profile = await _fetchProfileFromSupabase(response.user!.id);
      if (profile == null) {
        throw const AuthException(
            'Your account was created, but its profile is not ready. Please sign in again shortly.');
      }

      _currentProfile = profile;
      _isLoggedIn = true;
      _isLoading = false;
      notifyListeners();
      return true;
    } on AuthException catch (e) {
      _setFailure(e.message);
    } catch (e) {
      debugPrint('[AuthProvider] Supabase signUp exception: $e');
      _setFailure('Unable to create your account. Please try again.');
    }
    return false;
  }

  /// Production Supabase login. Roles always come from the profile record.
  Future<bool> login(String email, String password) async {
    final cleanEmail = email.trim().toLowerCase();
    _isLoading = true;
    _lastError = null;
    notifyListeners();

    try {
      if (cleanEmail.isEmpty || password.isEmpty) {
        throw const AuthException(
            'Enter both your email address and password.');
      }

      final response = await Supabase.instance.client.auth.signInWithPassword(
        email: cleanEmail,
        password: password,
      );
      if (response.user == null) {
        throw const AuthException('Sign in did not return a user.');
      }

      final profile = await _fetchProfileFromSupabase(response.user!.id);
      if (profile == null) {
        throw const AuthException('Your account profile could not be loaded.');
      }

      _currentProfile = profile;
      _isLoggedIn = true;
      _isLoading = false;
      notifyListeners();
      return true;
    } on AuthException catch (e) {
      _setFailure(e.message);
    } catch (e) {
      debugPrint('[AuthProvider] Supabase signIn error: $e');
      _setFailure('Unable to sign in. Please try again.');
    }
    return false;
  }

  /// Send Password Recovery Email
  Future<bool> sendPasswordReset(String email) async {
    final cleanEmail = email.trim().toLowerCase();
    _isLoading = true;
    _lastError = null;
    notifyListeners();

    try {
      if (cleanEmail.isEmpty) {
        throw const AuthException('Please enter your email address.');
      }
      await Supabase.instance.client.auth.resetPasswordForEmail(
        cleanEmail,
        redirectTo: kIsWeb ? Uri.base.origin : null,
      );
      _isLoading = false;
      notifyListeners();
      return true;
    } on AuthException catch (e) {
      _setFailure(e.message);
    } catch (e) {
      _setFailure('Unable to send password reset email. Please try again.');
    }
    return false;
  }

  /// Send Magic Link / Passwordless Sign-In
  Future<bool> sendMagicLink(String email) async {
    final cleanEmail = email.trim().toLowerCase();
    _isLoading = true;
    _lastError = null;
    notifyListeners();

    try {
      if (cleanEmail.isEmpty) {
        throw const AuthException('Please enter your email address.');
      }
      await Supabase.instance.client.auth.signInWithOtp(
        email: cleanEmail,
        emailRedirectTo: kIsWeb ? Uri.base.origin : null,
      );
      _isLoading = false;
      notifyListeners();
      return true;
    } on AuthException catch (e) {
      _setFailure(e.message);
    } catch (e) {
      _setFailure('Unable to send magic link. Please try again.');
    }
    return false;
  }

  /// Clears any stale error so a re-opened login screen starts clean.
  void clearError() {
    if (_lastError == null) return;
    _lastError = null;
    notifyListeners();
  }

  /// Production Supabase Logout
  Future<void> logout() async {
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (e) {
      debugPrint('[AuthProvider] Supabase signOut notice: $e');
    }
    _currentProfile = null;
    _isLoggedIn = false;
    _lastError = null;
    notifyListeners();
  }


  void _setFailure(String message) {
    _isLoading = false;
    String friendlyMessage = message;
    
    if (message.contains('Failed to fetch') || message.contains('ClientException') || message.contains('SocketException')) {
      friendlyMessage = 'Unable to reach the authentication server. Please check your internet connection or disable ad-blockers for localhost.';
    } else if (message.toLowerCase().contains('invalid login credentials') || message.toLowerCase().contains('invalid_credentials')) {
      friendlyMessage = 'Invalid email or password. If you don\'t have an account yet, please tap the "Sign Up" tab above.';
    } else if (message.toLowerCase().contains('user already registered') || message.toLowerCase().contains('already exists')) {
      friendlyMessage = 'An account with this email already exists. Please switch to "Log In" above.';
    } else if (message.toLowerCase().contains('email not confirmed')) {
      friendlyMessage = 'Please check your email inbox and confirm your account before logging in.';
    } else if (message.toLowerCase().contains('password should be at least 6')) {
      friendlyMessage = 'Password must be at least 6 characters long.';
    }

    _lastError = friendlyMessage;
    notifyListeners();
  }

  /// Fetches profile row from PostgreSQL `profiles` table
  Future<Profile?> _fetchProfileFromSupabase(String userId) async {
    try {
      final row = await Supabase.instance.client
          .from('profiles')
          .select('id, full_name, email, role, avatar_url, created_at')
          .eq('id', userId)
          .maybeSingle();

      if (row != null) {
        UserRole role = UserRole.buyer;
        final roleStr = row['role'] as String?;
        if (roleStr == 'seller') role = UserRole.seller;
        if (roleStr == 'service_provider') role = UserRole.serviceProvider;

        return Profile(
          id: row['id'] as String,
          fullName: row['full_name'] as String,
          email: row['email'] as String,
          role: role,
          avatarUrl: row['avatar_url'] as String?,
          createdAt: row['created_at'] != null
              ? DateTime.tryParse(row['created_at'] as String)
              : null,
        );
      } else {
        // Auto-heal missing profile row for authenticated Supabase user
        final currentUser = Supabase.instance.client.auth.currentUser;
        if (currentUser != null) {
          final userEmail = currentUser.email ?? 'user@resalehub.com';
          final fullName = (currentUser.userMetadata?['full_name'] as String?) ??
              userEmail.split('@').first;
          await Supabase.instance.client.from('profiles').upsert({
            'id': userId,
            'full_name': fullName,
            'email': userEmail,
            'role': 'buyer',
          });
          return Profile(
            id: userId,
            fullName: fullName,
            email: userEmail,
            role: UserRole.buyer,
          );
        }
      }
    } catch (e) {
      debugPrint('[AuthProvider] _fetchProfileFromSupabase error: $e');
    }
    return null;
  }

  /// Uploads a new profile picture and saves the URL to Supabase.
  Future<void> updateAvatar(Uint8List bytes, String extension) async {
    final profile = _currentProfile;
    if (profile == null) return;

    _isUploadingAvatar = true;
    notifyListeners();

    try {
      final url = await StorageService.uploadAvatarBytes(
        bytes: bytes,
        extension: extension,
        userId: profile.id,
      );

      // Persist the new avatar URL in the profiles table
      await Supabase.instance.client
          .from('profiles')
          .update({'avatar_url': url})
          .eq('id', profile.id);

      _currentProfile = profile.copyWith(avatarUrl: url);
      notifyListeners();
    } catch (e) {
      debugPrint('[AuthProvider] updateAvatar error: $e');
    } finally {
      _isUploadingAvatar = false;
      notifyListeners();
    }
  }
}
