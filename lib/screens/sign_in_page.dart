import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/auth_service.dart';
import '../widgets/dark_auth_brand.dart';
import 'notification_feedback.dart';

class SignInPage extends StatefulWidget {
  const SignInPage({super.key, required this.onSignIn, this.onBack});

  final ValueChanged<AppUser> onSignIn;
  final VoidCallback? onBack;

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  static const String _rememberMeStorageKey = 'intellitask_remember_me';
  static const String _rememberedEmailStorageKey = 'intellitask_saved_email';

  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isSignUpMode = true;
  bool _rememberMe = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    unawaited(_restoreRememberedEmail());
  }

  Future<void> _restoreRememberedEmail() async {
    final prefs = await SharedPreferences.getInstance();
    final remembered = prefs.getBool(_rememberMeStorageKey) ?? true;
    final email = prefs.getString(_rememberedEmailStorageKey) ?? '';

    if (!mounted) return;

    setState(() {
      _rememberMe = remembered;
      if (remembered && email.isNotEmpty) {
        _emailController.text = email;
        _isSignUpMode = false;
      }
    });
  }

  Future<void> _persistRememberedEmailChoice() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_rememberMeStorageKey, _rememberMe);

    if (_rememberMe) {
      await prefs.setString(
        _rememberedEmailStorageKey,
        _emailController.text.trim(),
      );
      return;
    }

    await prefs.remove(_rememberedEmailStorageKey);
  }

  bool _isValidEmailFormat(String email) {
    return RegExp(
      r"^[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+$",
    ).hasMatch(email);
  }

  String? _strongPasswordError(String value) {
    if (value.length < 8) {
      return 'Password must be at least 8 characters';
    }
    if (!RegExp(r'[A-Z]').hasMatch(value)) {
      return 'Add at least one uppercase letter';
    }
    if (!RegExp(r'[a-z]').hasMatch(value)) {
      return 'Add at least one lowercase letter';
    }
    if (!RegExp(r'[0-9]').hasMatch(value)) {
      return 'Add at least one number';
    }
    if (!RegExp(r'[^A-Za-z0-9]').hasMatch(value)) {
      return 'Add at least one special character';
    }
    return null;
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _submitting = true);
    try {
      final user = _isSignUpMode
          ? await AppAuthService.instance.signUpWithEmailPassword(
              email: _emailController.text.trim(),
              password: _passwordController.text,
            )
          : await AppAuthService.instance.signInWithEmailPassword(
              email: _emailController.text.trim(),
              password: _passwordController.text,
            );
      if (!_isSignUpMode) {
        await _persistRememberedEmailChoice();
      }
      if (!mounted) return;
      widget.onSignIn(user);
    } catch (error) {
      if (!mounted) return;
      final message = error is AppAuthException
          ? error.message
          : 'Unable to sign in right now.';
      showSimpleNotification(context, message);
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isSmallPhone = screenWidth < 380;
    const authPrimary = Color(0xFF3F68FF);
    const authSecondary = Color(0xFF47D8FF);
    const authGlow = Color(0xFF7B6BFF);
    const authBackground = Color(0xFF050916);
    const authBackgroundSoft = Color(0xFF0C1222);
    const authStroke = Color(0xFF25304B);
    const authText = Color(0xFFF7F9FF);
    const authMuted = Color(0xFF96A3C6);

    return Scaffold(
      body: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: const [
                  Color(0xFF040713),
                  authBackground,
                  authBackgroundSoft,
                ],
                stops: const [0.0, 0.48, 1.0],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
          if (widget.onBack != null)
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(left: 12, top: 8),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: IconButton.filledTonal(
                    onPressed: widget.onBack,
                    icon: const Icon(Icons.arrow_back_rounded),
                    tooltip: 'Back',
                  ),
                ),
              ),
            ),
          Positioned(
            top: -90,
            left: -80,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: authPrimary.withValues(alpha: 0.14),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x553F68FF),
                    blurRadius: 120,
                    spreadRadius: 20,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            bottom: -60,
            right: -70,
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: authSecondary.withValues(alpha: 0.12),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x5547D8FF),
                    blurRadius: 120,
                    spreadRadius: 10,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: 40,
            left: -22,
            child: Transform.rotate(
              angle: -0.78,
              child: Container(
                width: 74,
                height: 170,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  gradient: LinearGradient(
                    colors: [
                      authSecondary.withValues(alpha: 0.95),
                      authGlow.withValues(alpha: 0.8),
                      Colors.transparent,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 48,
            right: -16,
            child: Transform.rotate(
              angle: 0.82,
              child: Container(
                width: 86,
                height: 188,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(30),
                  gradient: LinearGradient(
                    colors: [
                      authPrimary.withValues(alpha: 0.95),
                      authSecondary.withValues(alpha: 0.78),
                      Colors.transparent,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.white.withValues(alpha: 0.03),
                      Colors.transparent,
                      Colors.white.withValues(alpha: 0.02),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  isSmallPhone ? 14 : 20,
                  isSmallPhone ? 18 : 28,
                  isSmallPhone ? 14 : 20,
                  isSmallPhone ? 18 : 28,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 360),
                  child: Container(
                    padding: EdgeInsets.fromLTRB(
                      isSmallPhone ? 18 : 22,
                      isSmallPhone ? 18 : 22,
                      isSmallPhone ? 18 : 22,
                      isSmallPhone ? 18 : 20,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(30),
                      gradient: const LinearGradient(
                        colors: [Color(0xFF0E1424), Color(0xFF141B2D)],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                      border: Border.all(
                        color: authStroke.withValues(alpha: 0.95),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: authPrimary.withValues(alpha: 0.14),
                          blurRadius: 42,
                          offset: const Offset(0, 20),
                        ),
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.38),
                          blurRadius: 24,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const DarkAuthBrand(),
                          SizedBox(height: isSmallPhone ? 18 : 22),
                          Container(
                            height: isSmallPhone ? 82 : 96,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(22),
                              gradient: const LinearGradient(
                                colors: [Color(0xFF0A0F1D), Color(0xFF11182A)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              border: Border.all(
                                color: authStroke.withValues(alpha: 0.8),
                              ),
                            ),
                            child: Stack(
                              children: [
                                Positioned(
                                  left: -18,
                                  top: 8,
                                  child: Transform.rotate(
                                    angle: -0.92,
                                    child: Container(
                                      width: 34,
                                      height: 82,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(18),
                                        gradient: const LinearGradient(
                                          colors: [
                                            Color(0xFF4FDBFF),
                                            Color(0xFF4B66FF),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  right: -18,
                                  bottom: 8,
                                  child: Transform.rotate(
                                    angle: 0.92,
                                    child: Container(
                                      width: 34,
                                      height: 82,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(18),
                                        gradient: const LinearGradient(
                                          colors: [
                                            Color(0xFF4B66FF),
                                            Color(0xFF4FDBFF),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        _isSignUpMode
                                            ? 'SIGN UP TO'
                                            : 'LOGIN TO',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelLarge
                                            ?.copyWith(
                                              color: authText,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 1.0,
                                            ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _isSignUpMode
                                            ? 'CREATE ACCOUNT'
                                            : 'YOUR ACCOUNT',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge
                                            ?.copyWith(
                                              color: authText,
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: 0.4,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            _isSignUpMode ? 'Create account' : 'Log in',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: authMuted,
                                  fontWeight: FontWeight.w500,
                                ),
                          ),
                          const SizedBox(height: 18),
                          TextFormField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            style: const TextStyle(color: authText),
                            autofillHints: const [
                              AutofillHints.username,
                              AutofillHints.email,
                            ],
                            decoration: _darkAuthDecoration(
                              hintText: 'Enter your email information',
                              icon: Icons.alternate_email_rounded,
                            ),
                            onFieldSubmitted: (_) {
                              FocusScope.of(context).nextFocus();
                            },
                            validator: (value) {
                              final text = value?.trim() ?? '';
                              if (text.isEmpty) {
                                return 'Please enter your email';
                              }
                              if (!_isValidEmailFormat(text)) {
                                return 'Enter a valid email address';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            textInputAction: _isSignUpMode
                                ? TextInputAction.next
                                : TextInputAction.done,
                            style: const TextStyle(color: authText),
                            autofillHints: [
                              _isSignUpMode
                                  ? AutofillHints.newPassword
                                  : AutofillHints.password,
                            ],
                            onFieldSubmitted: (_) {
                              if (_isSignUpMode) {
                                FocusScope.of(context).nextFocus();
                                return;
                              }
                              _submit();
                            },
                            decoration: _darkAuthDecoration(
                              hintText: 'Password',
                              icon: Icons.lock_outline_rounded,
                              suffix: IconButton(
                                tooltip: _obscurePassword
                                    ? 'Show password'
                                    : 'Hide password',
                                onPressed: () {
                                  setState(
                                    () => _obscurePassword = !_obscurePassword,
                                  );
                                },
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  color: authMuted,
                                  size: 20,
                                ),
                              ),
                            ),
                            validator: (value) {
                              final text = value?.trim() ?? '';
                              if (text.isEmpty) {
                                return 'Please enter your password';
                              }
                              if (_isSignUpMode) {
                                return _strongPasswordError(text);
                              }
                              return null;
                            },
                          ),
                          if (_isSignUpMode)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                'Use strong password: 8+ chars, upper, lower, number, special.',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: authMuted.withValues(alpha: 0.9),
                                      fontWeight: FontWeight.w500,
                                    ),
                              ),
                            ),
                          if (_isSignUpMode) ...[
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _confirmPasswordController,
                              obscureText: _obscureConfirmPassword,
                              textInputAction: TextInputAction.done,
                              style: const TextStyle(color: authText),
                              autofillHints: const [AutofillHints.newPassword],
                              onFieldSubmitted: (_) => _submit(),
                              decoration: _darkAuthDecoration(
                                hintText: 'Confirm password',
                                icon: Icons.lock_reset_rounded,
                                suffix: IconButton(
                                  tooltip: _obscureConfirmPassword
                                      ? 'Show password'
                                      : 'Hide password',
                                  onPressed: () {
                                    setState(
                                      () => _obscureConfirmPassword =
                                          !_obscureConfirmPassword,
                                    );
                                  },
                                  icon: Icon(
                                    _obscureConfirmPassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    color: authMuted,
                                    size: 20,
                                  ),
                                ),
                              ),
                              validator: (value) {
                                final text = value?.trim() ?? '';
                                if (!_isSignUpMode) return null;
                                if (text.isEmpty) {
                                  return 'Please confirm your password';
                                }
                                if (text != _passwordController.text.trim()) {
                                  return 'Passwords do not match';
                                }
                                return null;
                              },
                            ),
                          ],
                          const SizedBox(height: 12),
                          if (!_isSignUpMode)
                            Row(
                              children: [
                                Theme(
                                  data: Theme.of(context).copyWith(
                                    checkboxTheme: CheckboxThemeData(
                                      fillColor:
                                          WidgetStateProperty.resolveWith((
                                            states,
                                          ) {
                                            if (states.contains(
                                              WidgetState.selected,
                                            )) {
                                              return authPrimary;
                                            }
                                            return Colors.transparent;
                                          }),
                                      side: const BorderSide(
                                        color: Color(0xFF43506E),
                                      ),
                                    ),
                                  ),
                                  child: Checkbox(
                                    value: _rememberMe,
                                    onChanged: (value) {
                                      setState(
                                        () => _rememberMe = value ?? false,
                                      );
                                      unawaited(
                                        _persistRememberedEmailChoice(),
                                      );
                                    },
                                  ),
                                ),
                                Text(
                                  'Remember me',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: authMuted,
                                        fontWeight: FontWeight.w500,
                                      ),
                                ),
                                const Spacer(),
                                TextButton(
                                  onPressed: () async {
                                    final email = _emailController.text.trim();
                                    if (email.isEmpty ||
                                        !_isValidEmailFormat(email)) {
                                      showSimpleNotification(
                                        context,
                                        'Enter a valid email first.',
                                      );
                                      return;
                                    }

                                    try {
                                      await AppAuthService.instance
                                          .sendPasswordReset(email);
                                      if (!context.mounted) return;
                                      showSimpleNotification(
                                        context,
                                        'Password reset email sent.',
                                      );
                                    } catch (error) {
                                      if (!context.mounted) return;
                                      final message = error is AppAuthException
                                          ? error.message
                                          : 'Unable to send reset email.';
                                      showSimpleNotification(context, message);
                                    }
                                  },
                                  style: TextButton.styleFrom(
                                    foregroundColor: authMuted,
                                    padding: EdgeInsets.zero,
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: const Text('Forgot password'),
                                ),
                              ],
                            ),
                          const SizedBox(height: 14),
                          FilledButton(
                            onPressed: _submitting ? null : _submit,
                            style: FilledButton.styleFrom(
                              backgroundColor: authPrimary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: _submitting
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation(
                                        Colors.white,
                                      ),
                                    ),
                                  )
                                : Text(
                                    _isSignUpMode ? 'SIGN UP' : 'LOGIN',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                          ),
                          TextButton(
                            onPressed: _submitting
                                ? null
                                : () {
                                    setState(() {
                                      _isSignUpMode = !_isSignUpMode;
                                      _confirmPasswordController.clear();
                                    });
                                  },
                            style: TextButton.styleFrom(
                              foregroundColor: authSecondary,
                              textStyle: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            child: Text(
                              _isSignUpMode
                                  ? 'Already have an account? Login'
                                  : 'No account? Sign up',
                            ),
                          ),
                        ],
                      ),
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

  InputDecoration _darkAuthDecoration({
    required String hintText,
    required IconData icon,
    Widget? suffix,
  }) {
    const muted = Color(0xFF96A3C6);

    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(color: muted, fontSize: 13.5),
      prefixIcon: Icon(icon, color: muted, size: 19),
      suffixIcon: suffix,
      filled: true,
      fillColor: const Color(0xFF151D2E),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF25304B)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF25304B)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF3F68FF), width: 1.4),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFFF6B86)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFFF6B86), width: 1.4),
      ),
    );
  }
}
