import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/profile.dart';
import '../../providers/auth_provider.dart';
import '../../theme/app_theme.dart';
import 'widgets/social_sign_in_buttons.dart';

class AuthScreen extends StatefulWidget {
  /// When true (screen was pushed from a guest action such as the top-right
  /// "Log In" button) the screen closes itself as soon as login succeeds.
  final bool popOnLogin;

  const AuthScreen({super.key, this.popOnLogin = false});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  static const TextStyle _transparentHintStyle = TextStyle(
    color: Color(0x7864748B),
    fontSize: 13.5,
    fontWeight: FontWeight.w400,
  );

  bool _isSignUp = false;
  bool _popScheduled = false;
  bool _obscureLoginPassword = true;
  bool _obscureSignupPassword = true;

  // Login Controllers (empty by default for real user input)
  final _loginIdentifierController = TextEditingController();
  final _loginPasswordController = TextEditingController();

  // Sign Up Controllers
  final _signupNameController = TextEditingController();
  final _signupPhoneController = TextEditingController();
  final _signupEmailController = TextEditingController();
  final _signupPasswordController = TextEditingController();

  @override
  void dispose() {
    _loginIdentifierController.dispose();
    _loginPasswordController.dispose();
    _signupNameController.dispose();
    _signupPhoneController.dispose();
    _signupEmailController.dispose();
    _signupPasswordController.dispose();
    super.dispose();
  }

  void _showAuthError(String? message) {
    if (message == null || message.isEmpty) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red.shade700),
    );
  }

  Widget _buildAuthErrorBox(AuthProvider auth, {required String emailCandidate}) {
    if (auth.lastError == null || auth.lastError!.isEmpty) {
      return const SizedBox.shrink();
    }
    final showResend = auth.lastError!.toLowerCase().contains('confirm');
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.red.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.error_outline_rounded,
                  color: Colors.red.shade700, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  auth.lastError!,
                  style: TextStyle(
                    color: Colors.red.shade900,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (showResend) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.darkForest,
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: const Icon(Icons.mark_email_unread_outlined, size: 16),
              label: const Text(
                'Resend Confirmation Email',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
              ),
              onPressed: auth.isLoading
                  ? null
                  : () async {
                      final email = emailCandidate.trim();
                      if (email.isEmpty || !email.contains('@')) {
                        _showAuthError('Enter your email address first.');
                        return;
                      }
                      final sent = await auth.resendConfirmationEmail(email);
                      if (sent && mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                                'Confirmation email resent to $email. Please check your inbox.'),
                            backgroundColor: AppTheme.primaryGreen,
                          ),
                        );
                      } else if (mounted && auth.lastError != null) {
                        _showAuthError(auth.lastError);
                      }
                    },
            ),
          ],
        ],
      ),
    );
  }

  void _showForgotPasswordDialog(BuildContext context) {
    final emailController = TextEditingController(text: _loginIdentifierController.text.trim());
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Row(
          children: [
            Icon(Icons.lock_reset_rounded, color: AppTheme.primaryGreen, size: 24),
            SizedBox(width: 8),
            Text('Reset Password', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter your email address. We will send a secure password recovery link to your inbox.',
              style: TextStyle(fontSize: 13, color: AppTheme.textMuted, height: 1.4),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                hintText: 'name@example.com',
                hintStyle: _transparentHintStyle,
                prefixIcon: Icon(Icons.email_outlined, color: AppTheme.textMuted, size: 20),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: AppTheme.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryGreen,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              final email = emailController.text.trim();
              if (email.isEmpty) {
                _showAuthError('Please enter your email.');
                return;
              }
              Navigator.pop(ctx);
              final auth = context.read<AuthProvider>();
              final sent = await auth.sendPasswordReset(email);
              if (sent && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('✓ Password reset link sent to $email. Please check your inbox.'),
                    backgroundColor: AppTheme.primaryGreen,
                    duration: const Duration(seconds: 4),
                  ),
                );
              } else if (context.mounted && auth.lastError != null) {
                _showAuthError(auth.lastError);
              }
            },
            child: const Text('Send Reset Link', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildShowPasswordButton({
    required bool obscure,
    required VoidCallback onToggle,
  }) {
    return TextButton.icon(
      onPressed: onToggle,
      style: TextButton.styleFrom(
        foregroundColor: AppTheme.primaryGreen,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: Icon(
        obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
        size: 17,
        color: AppTheme.textMuted,
      ),
      label: Text(
        obscure ? 'Show' : 'Hide',
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppTheme.primaryGreen,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Close the login page automatically once the user is logged in.
    final isLoggedIn = context.watch<AuthProvider>().isLoggedIn;
    if (widget.popOnLogin && isLoggedIn && !_popScheduled) {
      _popScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      });
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/images/app_icon.png',
                width: 36,
                height: 36,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(width: 12),
            const Flexible(
              child: Text(
                'ResaleHub Login Portal',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                  color: AppTheme.darkForest,
                ),
              ),
            ),
          ],
        ),
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.darkForest,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 24.0),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 440),
            padding: const EdgeInsets.all(28.0),
            decoration: BoxDecoration(
              color: AppTheme.cardWhite,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppTheme.borderLight, width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.darkForest.withOpacity(0.08),
                  blurRadius: 24,
                  spreadRadius: 2,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Brand Header (Exact 1:1 match with Web)
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.asset(
                        'assets/images/app_icon.png',
                        width: 40,
                        height: 40,
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ResaleHub',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.darkForest,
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
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Pill Tabs: Log In vs Sign Up (Exact 1:1 match with Web)
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () => setState(() => _isSignUp = false),
                          borderRadius: BorderRadius.circular(10),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: !_isSignUp
                                  ? AppTheme.primaryGreen
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Center(
                              child: Text(
                                'Log In',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: !_isSignUp
                                      ? Colors.white
                                      : AppTheme.textMuted,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: InkWell(
                          onTap: () => setState(() => _isSignUp = true),
                          borderRadius: BorderRadius.circular(10),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: _isSignUp
                                  ? AppTheme.primaryGreen
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Center(
                              child: Text(
                                'Sign Up',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: _isSignUp
                                      ? Colors.white
                                      : AppTheme.textMuted,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Form Views
                if (!_isSignUp)
                  _buildLoginFormView(context)
                else
                  _buildSignupFormView(context),

                const SizedBox(height: 20),

                // Google (all platforms) + Apple (iOS/macOS) social sign-in
                const SocialSignInButtons(),

                const SizedBox(height: 20),

                // Terms Note
                const Text(
                  'By continuing, you agree to ResaleHub\'s Terms of Use and Privacy Policy.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 11, color: AppTheme.textMuted, height: 1.4),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Log In Form View (Exact Match with Web)
  Widget _buildLoginFormView(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Email Address:',
          style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: AppTheme.darkForest),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _loginIdentifierController,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            hintText: 'name@example.com',
            hintStyle: _transparentHintStyle,
            prefixIcon:
                Icon(Icons.email_outlined, color: AppTheme.textMuted, size: 20),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Password',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.darkForest),
            ),
            InkWell(
              onTap: () => _showForgotPasswordDialog(context),
              child: const Text(
                'Forgot Password?',
                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.primaryGreen,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _loginPasswordController,
          obscureText: _obscureLoginPassword,
          decoration: InputDecoration(
            hintText: 'Password',
            hintStyle: _transparentHintStyle,
            prefixIcon:
                const Icon(Icons.lock_outline, color: AppTheme.textMuted, size: 20),
            suffixIcon: _buildShowPasswordButton(
              obscure: _obscureLoginPassword,
              onToggle: () => setState(
                () => _obscureLoginPassword = !_obscureLoginPassword,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),

        Consumer<AuthProvider>(
          builder: (context, auth, _) => _buildAuthErrorBox(
            auth,
            emailCandidate: _loginIdentifierController.text,
          ),
        ),

        SizedBox(
          width: double.infinity,
          height: 48,
          child: Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppTheme.primaryGreen, AppTheme.darkForest],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primaryGreen.withOpacity(0.3),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Consumer<AuthProvider>(
              builder: (context, auth, _) {
                return ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: auth.isLoading
                      ? null
                      : () async {
                          final email = _loginIdentifierController.text.trim();
                          final password = _loginPasswordController.text;
                          if (email.isEmpty || password.isEmpty) {
                            _showAuthError('Please enter both email and password.');
                            return;
                          }
                          final loggedIn = await auth.login(email, password);
                          if (!loggedIn && mounted && auth.lastError != null) {
                            _showAuthError(auth.lastError);
                          }
                        },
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
                          'Log In to Account →',
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: Colors.white),
                        ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: InkWell(
            onTap: () => setState(() => _isSignUp = true),
            borderRadius: BorderRadius.circular(8),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Text.rich(
                TextSpan(
                  text: "Don't have an account? ",
                  style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
                  children: [
                    TextSpan(
                      text: "Sign Up here",
                      style: TextStyle(
                        color: AppTheme.primaryGreen,
                        fontWeight: FontWeight.bold,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Sign Up Form View (Exact Match with Web)
  Widget _buildSignupFormView(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Full Name:',
          style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: AppTheme.darkForest),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _signupNameController,
          decoration: const InputDecoration(
            hintText: 'Name',
            hintStyle: _transparentHintStyle,
            prefixIcon:
                Icon(Icons.person_outline, color: AppTheme.textMuted, size: 20),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Mobile Number:',
          style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: AppTheme.darkForest),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _signupPhoneController,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            hintText: 'Enter number',
            hintStyle: _transparentHintStyle,
            prefixIcon: Icon(Icons.phone_android_outlined,
                color: AppTheme.textMuted, size: 20),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Email Address:',
          style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: AppTheme.darkForest),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _signupEmailController,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            hintText: 'name@example.com',
            hintStyle: _transparentHintStyle,
            prefixIcon:
                Icon(Icons.mail_outline, color: AppTheme.textMuted, size: 20),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Create Password:',
          style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: AppTheme.darkForest),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _signupPasswordController,
          obscureText: _obscureSignupPassword,
          decoration: InputDecoration(
            hintText: 'Minimum 6 characters',
            hintStyle: _transparentHintStyle,
            prefixIcon:
                const Icon(Icons.lock_outline, color: AppTheme.textMuted, size: 20),
            suffixIcon: _buildShowPasswordButton(
              obscure: _obscureSignupPassword,
              onToggle: () => setState(
                () => _obscureSignupPassword = !_obscureSignupPassword,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Consumer<AuthProvider>(
          builder: (context, auth, _) => _buildAuthErrorBox(
            auth,
            emailCandidate: _signupEmailController.text,
          ),
        ),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppTheme.primaryGreen, AppTheme.darkForest],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primaryGreen.withOpacity(0.3),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () async {
                final authProvider = context.read<AuthProvider>();

                // --- Client-side validation ---
                final name = _signupNameController.text.trim();
                final phone = _signupPhoneController.text.trim();
                final email = _signupEmailController.text.trim();
                final password = _signupPasswordController.text;

                if (name.isEmpty) {
                  _showAuthError('Please enter your full name.');
                  return;
                }
                final phoneError = AuthProvider.validateMobileNumber(phone);
                if (phoneError != null) {
                  _showAuthError(phoneError);
                  return;
                }
                if (email.isEmpty || !email.contains('@') || !email.contains('.')) {
                  _showAuthError('Please enter a valid email address.');
                  return;
                }
                if (password.length < 6) {
                  _showAuthError('Password must be at least 6 characters.');
                  return;
                }
                // --- End validation ---

                final signedUp = await authProvider.signUp(
                  email: email,
                  password: password,
                  fullName: name.isNotEmpty ? name : email.split('@').first,
                  phone: phone,
                  role: UserRole.buyer,
                );
                if (!signedUp && mounted) {
                  _showAuthError(authProvider.lastError);
                }
              },
              child: const Text(
                'Create Free Account →',
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Colors.white),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: InkWell(
            onTap: () => setState(() => _isSignUp = false),
            borderRadius: BorderRadius.circular(8),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Text.rich(
                TextSpan(
                  text: "Already have an account? ",
                  style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
                  children: [
                    TextSpan(
                      text: "Log In here",
                      style: TextStyle(
                        color: AppTheme.primaryGreen,
                        fontWeight: FontWeight.bold,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
