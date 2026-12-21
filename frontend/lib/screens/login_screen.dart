import 'dart:ui';
import 'package:flutter/material.dart';
import '../state/app_state.dart';
import '../widgets/status_banner.dart';

class LoginScreen extends StatefulWidget {
  final AppState appState;

  const LoginScreen({super.key, required this.appState});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with TickerProviderStateMixin {
  final _emailController = TextEditingController(text: 'admin@example.com');
  final _passwordController = TextEditingController(text: 'Admin123!');
  final _codeController = TextEditingController();

  late final TextEditingController _baseUrlController;

  late AnimationController _backgroundController;
  late AnimationController _entranceController;

  bool _obscurePassword = true;

  static const Color neon = Color(0xFFB6FF5C);
  static const Color background = Color(0xFF080B09);
  static const Color surface = Color(0xFF111713);

  @override
  void initState() {
    super.initState();

    _baseUrlController = TextEditingController(text: widget.appState.baseUrl);

    _backgroundController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat(reverse: true);

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..forward();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _codeController.dispose();
    _baseUrlController.dispose();
    _backgroundController.dispose();
    _entranceController.dispose();
    super.dispose();
  }

  void _fillCredentials(String email, String password) {
    setState(() {
      _emailController.text = email;
      _passwordController.text = password;
    });
  }

  InputDecoration _decoration(String label, IconData icon, {Widget? suffix}) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: neon, size: 20),
      suffixIcon: suffix,
      filled: true,
      fillColor: Colors.white.withOpacity(0.035),
      labelStyle: const TextStyle(color: Colors.white54),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: Colors.white.withOpacity(0.08)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: Colors.white.withOpacity(0.09)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: neon, width: 1.5),
      ),
    );
  }

  Widget _glassPanel({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF141B16).withOpacity(0.82),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: neon.withOpacity(0.16)),
            boxShadow: [
              BoxShadow(
                color: neon.withOpacity(0.06),
                blurRadius: 35,
                spreadRadius: 2,
              ),
            ],
          ),
          padding: const EdgeInsets.all(25),
          child: child,
        ),
      ),
    );
  }

  Widget _heading(AppState state) {
    return Column(
      children: [
        Container(
          width: 70,
          height: 70,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              colors: [Color(0xFFD6FF91), Color(0xFF75C934)],
            ),
            boxShadow: [
              BoxShadow(color: neon.withOpacity(0.25), blurRadius: 25),
            ],
          ),
          child: const Icon(
            Icons.task_alt_rounded,
            size: 38,
            color: Color(0xFF101A0B),
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'TASK MANAGER',
          style: TextStyle(
            color: Colors.white,
            fontSize: 27,
            fontWeight: FontWeight.w800,
            letterSpacing: 3,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Secure access to your workspace',
          style: TextStyle(
            color: Colors.white.withOpacity(0.5),
            fontSize: 13,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 25),
      ],
    );
  }

  Widget _sectionTitle(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 19,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          subtitle,
          style: const TextStyle(color: Colors.white54, fontSize: 12),
        ),
      ],
    );
  }

  Widget _primaryButton({
    required String label,
    required IconData icon,
    required VoidCallback? onPressed,
  }) {
    return SizedBox(
      height: 54,
      width: double.infinity,
      child: FilledButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, color: Colors.black),
        label: Text(
          label,
          style: const TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.3,
          ),
        ),
        style: FilledButton.styleFrom(
          backgroundColor: neon,
          disabledBackgroundColor: neon.withOpacity(0.3),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
      ),
    );
  }

  Widget _loginForm(AppState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle('Welcome back', 'Enter your credentials to continue.'),
        const SizedBox(height: 20),

        Center(
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _demoChip(
                'Admin',
                Icons.admin_panel_settings,
                () => _fillCredentials('admin@example.com', 'Admin123!'),
              ),
              _demoChip(
                'James Bond',
                Icons.person_outline,
                () => _fillCredentials('jamesbond@example.com', 'Bond007!'),
              ),
            ],
          ),
        ),

        const SizedBox(height: 30),

        TextField(
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          style: const TextStyle(color: Colors.white),
          decoration: _decoration('Email address', Icons.email_outlined),
        ),

        const SizedBox(height: 15),

        TextField(
          controller: _passwordController,
          obscureText: _obscurePassword,
          style: const TextStyle(color: Colors.white),
          decoration: _decoration(
            'Password',
            Icons.lock_outline,
            suffix: IconButton(
              onPressed: () {
                setState(() {
                  _obscurePassword = !_obscurePassword;
                });
              },
              icon: Icon(
                _obscurePassword ? Icons.visibility_off : Icons.visibility,
                color: Colors.white54,
              ),
            ),
          ),
        ),

        const SizedBox(height: 22),

        _primaryButton(
          label: 'Continue securely',
          icon: Icons.arrow_forward_rounded,
          onPressed: state.isLoading
              ? null
              : () => state.startLogin(
                  email: _emailController.text,
                  password: _passwordController.text,
                ),
        ),
      ],
    );
  }

  Widget _demoChip(String label, IconData icon, VoidCallback onTap) {
    return ActionChip(
      onPressed: onTap,
      avatar: Icon(icon, color: neon, size: 17),
      label: Text(
        label,
        style: const TextStyle(color: Colors.black, fontSize: 12),
      ),
      backgroundColor: Colors.white.withOpacity(0.04),
      side: BorderSide(color: neon.withOpacity(0.15)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }

  Widget _twoFactorForm(AppState state) {
    final challenge = state.pendingChallenge!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle(
          'Two-factor verification',
          'One more step to secure your account.',
        ),
        const SizedBox(height: 20),

        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: neon.withOpacity(0.06),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: neon.withOpacity(0.15)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.shield_outlined, color: neon, size: 28),
              const SizedBox(height: 12),
              const Text(
                'Verification challenge',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                'ID: ${challenge.loginChallengeId}',
                style: const TextStyle(color: Colors.white54, fontSize: 11),
              ),
              const SizedBox(height: 5),
              Text(
                'Expires in ${challenge.expiresInSeconds}s',
                style: const TextStyle(color: neon, fontSize: 12),
              ),
              const SizedBox(height: 5),
              Text(
                'Sent to ${state.pendingEmail ?? ""}',
                style: const TextStyle(color: Colors.white54, fontSize: 12),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        OutlinedButton.icon(
          onPressed: state.isLoading
              ? null
              : () async {
                  await state.fetchLatestDevEmailCode();
                  if (!mounted) return;
                  final code = state.latestDevEmail?.verificationCode;
                  if (code != null) {
                    setState(() {
                      _codeController.text = code;
                    });
                  }
                },
          icon: const Icon(Icons.mark_email_read_outlined, color: neon),
          label: const Text(
            'Fetch Latest Dev Email Code',
            style: TextStyle(color: neon),
          ),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            side: BorderSide(color: neon.withOpacity(0.4)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),

        const SizedBox(height: 16),

        TextField(
          controller: _codeController,
          keyboardType: TextInputType.number,
          maxLength: 6,
          style: const TextStyle(
            color: neon,
            fontSize: 22,
            letterSpacing: 9,
            fontWeight: FontWeight.bold,
          ),
          decoration: _decoration(
            '6-digit verification code',
            Icons.password_rounded,
          ),
        ),

        const SizedBox(height: 15),

        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: state.isLoading ? null : state.cancelTwoFactor,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white70,
                  minimumSize: const Size.fromHeight(52),
                  side: BorderSide(color: Colors.white.withOpacity(0.2)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text('Back'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: _primaryButton(
                label: 'Verify & Sign In',
                icon: Icons.verified_user_outlined,
                onPressed: state.isLoading
                    ? null
                    : () => state.verifyTwoFactor(_codeController.text),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _background() {
    return AnimatedBuilder(
      animation: _backgroundController,
      builder: (context, child) {
        final value = _backgroundController.value;

        return Stack(
          children: [
            Container(color: background),
            Positioned(
              top: -100 + value * 80,
              left: -100 + value * 100,
              child: _glow(300, neon.withOpacity(0.12)),
            ),
            Positioned(
              bottom: -120 + value * 60,
              right: -100 + value * 80,
              child: _glow(350, const Color(0xFF286B49).withOpacity(0.18)),
            ),
            Positioned(
              top: MediaQuery.of(context).size.height * 0.4,
              right: -120 + value * 30,
              child: _glow(220, const Color(0xFFB6FF5C).withOpacity(0.05)),
            ),
          ],
        );
      },
    );
  }

  Widget _glow(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: color, blurRadius: 100, spreadRadius: 30)],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.appState;
    final challenge = state.pendingChallenge;

    return Scaffold(
      backgroundColor: background,
      body: Stack(
        children: [
          Positioned.fill(child: _background()),

          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 30,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: AnimatedBuilder(
                    animation: _entranceController,
                    builder: (context, child) {
                      final progress = Curves.easeOutCubic.transform(
                        _entranceController.value,
                      );

                      return Opacity(
                        opacity: progress,
                        child: Transform.translate(
                          offset: Offset(0, 35 * (1 - progress)),
                          child: child,
                        ),
                      );
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _heading(state),

                        _glassPanel(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // const Row(
                              //   children: [
                              //     Icon(Icons.circle, color: neon, size: 9),
                              //     SizedBox(width: 8),
                              //     Text(
                              //       'SYSTEM CONNECTION',
                              //       style: TextStyle(
                              //         color: neon,
                              //         fontSize: 10,
                              //         letterSpacing: 2,
                              //         fontWeight: FontWeight.bold,
                              //       ),
                              //     ),
                              //   ],
                              // ),
                              //
                              // const SizedBox(height: 16),
                              //
                              // TextField(
                              //   controller: _baseUrlController,
                              //   onChanged: state.updateBaseUrl,
                              //   style: const TextStyle(
                              //     color: Colors.white,
                              //     fontSize: 12,
                              //   ),
                              //   decoration: _decoration(
                              //     'Rust API Base URL',
                              //     Icons.dns_outlined,
                              //   ),
                              // ),
                              //
                              // const SizedBox(height: 10),
                              //
                              // OutlinedButton.icon(
                              //   onPressed: state.isLoading
                              //       ? null
                              //       : state.seedDemoUsers,
                              //   icon: const Icon(
                              //     Icons.group_add_outlined,
                              //     color: neon,
                              //   ),
                              //   label: const Text(
                              //     'Seed Demo Users',
                              //     style: TextStyle(color: neon),
                              //   ),
                              //   style: OutlinedButton.styleFrom(
                              //     side: BorderSide(
                              //       color: neon.withOpacity(0.3),
                              //     ),
                              //     shape: RoundedRectangleBorder(
                              //       borderRadius: BorderRadius.circular(13),
                              //     ),
                              //   ),
                              // ),
                              //
                              // const SizedBox(height: 20),
                              //
                              // StatusBanner(
                              //   errorMessage: state.errorMessage,
                              //   successMessage: state.successMessage,
                              //   onDismiss: state.clearMessages,
                              // ),
                              //
                              // if (state.isLoading) ...[
                              //   const SizedBox(height: 12),
                              //   const LinearProgressIndicator(
                              //     color: neon,
                              //     backgroundColor: Colors.white12,
                              //   ),
                              // ],
                              const SizedBox(height: 10),

                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 450),
                                reverseDuration: const Duration(
                                  milliseconds: 300,
                                ),
                                switchInCurve: Curves.easeOutBack,
                                switchOutCurve: Curves.easeIn,
                                transitionBuilder: (child, animation) {
                                  return FadeTransition(
                                    opacity: animation,
                                    child: SlideTransition(
                                      position: Tween<Offset>(
                                        begin: const Offset(0, 0.08),
                                        end: Offset.zero,
                                      ).animate(animation),
                                      child: child,
                                    ),
                                  );
                                },
                                child: challenge == null
                                    ? KeyedSubtree(
                                        key: const ValueKey('login'),
                                        child: _loginForm(state),
                                      )
                                    : KeyedSubtree(
                                        key: const ValueKey('2fa'),
                                        child: _twoFactorForm(state),
                                      ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 25),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.lock_outline,
                              color: neon.withOpacity(0.7),
                              size: 14,
                            ),
                            const SizedBox(width: 7),
                            const Text(
                              'SECURE AUTHENTICATION • 2FA PROTECTED',
                              style: TextStyle(
                                color: Colors.white38,
                                fontSize: 9,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 10),

                        const Text(
                          'Powered by Rust API',
                          style: TextStyle(color: Colors.white24, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
