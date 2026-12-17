import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../providers/auth_provider.dart';
import '../../../services/social_auth_service.dart';
import '../../../theme/app_theme.dart';

/// "or continue with" divider + Google (all platforms) and Apple (iOS/macOS)
/// buttons of identical size. Apple is required by App Store Guideline 4.8
/// whenever another third-party login is offered.
class SocialSignInButtons extends StatefulWidget {
  /// Overrides platform detection (used by widget tests).
  final bool? showApple;

  const SocialSignInButtons({super.key, this.showApple});

  @override
  State<SocialSignInButtons> createState() => _SocialSignInButtonsState();
}

class _SocialSignInButtonsState extends State<SocialSignInButtons> {
  static const double _buttonHeight = 48;

  String? _activeProvider;

  Future<void> _run(
    BuildContext context, {
    required String providerKey,
    required Future<bool> Function(AuthProvider auth) action,
  }) async {
    final auth = context.read<AuthProvider>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _activeProvider = providerKey);
    try {
      await action(auth);
      final error = auth.lastError;
      if (error != null && error.isNotEmpty) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(error),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
          ),
        );
        auth.clearError();
      }
    } finally {
      if (mounted) {
        setState(() => _activeProvider = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final busy = auth.isLoading;
    final googleLoading = busy && _activeProvider == 'google';
    final appleLoading = busy && _activeProvider == 'apple';
    final renderApple = widget.showApple ?? SocialAuthService.isApplePlatform;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Row(
          children: [
            Expanded(child: Divider(color: AppTheme.borderLight)),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'or continue with',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textMuted,
                ),
              ),
            ),
            Expanded(child: Divider(color: AppTheme.borderLight)),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: _buttonHeight,
          child: OutlinedButton(
            key: const Key('google_sign_in_button'),
            onPressed: busy
                ? null
                : () => _run(
                      context,
                      providerKey: 'google',
                      action: (a) => a.signInWithGoogle(),
                    ),
            style: OutlinedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF1F2937),
              disabledBackgroundColor: const Color(0xFFF8FAFC),
              side: const BorderSide(color: Color(0xFFCBD5E1)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            child: googleLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppTheme.primaryGreen,
                    ),
                  )
                : const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: CustomPaint(painter: _GoogleGLogoPainter()),
                      ),
                      SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          'Continue with Google',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
        if (renderApple) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: _buttonHeight,
            child: ElevatedButton(
              key: const Key('apple_sign_in_button'),
              onPressed: busy
                  ? null
                  : () => _run(
                        context,
                        providerKey: 'apple',
                        action: (a) => a.signInWithApple(),
                      ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.black,
                foregroundColor: Colors.white,
                disabledBackgroundColor: Colors.black54,
                disabledForegroundColor: Colors.white70,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              child: appleLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.apple, size: 22, color: Colors.white),
                        SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Continue with Apple',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Vector 4-color Google 'G' emblem so zero external assets are needed.
class _GoogleGLogoPainter extends CustomPainter {
  const _GoogleGLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.19;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    double rad(double deg) => deg * math.pi / 180.0;

    // Red top arc
    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, rad(-145), rad(105), false, paint);

    // Yellow left arc
    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, rad(140), rad(75), false, paint);

    // Green bottom arc
    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, rad(42), rad(98), false, paint);

    // Blue bottom-right arc + crossbar
    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, rad(-12), rad(54), false, paint);

    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    canvas.drawRect(
      Rect.fromLTWH(
        size.width * 0.50,
        (size.height - stroke * 0.92) / 2,
        size.width * 0.46,
        stroke * 0.92,
      ),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
