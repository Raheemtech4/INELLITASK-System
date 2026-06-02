import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../widgets/dark_auth_brand.dart';
import 'notification_feedback.dart';

class _TopLeftBackButton extends StatelessWidget {
  const _TopLeftBackButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(left: 12, top: 8),
        child: Align(
          alignment: Alignment.topLeft,
          child: IconButton.filledTonal(
            onPressed: onPressed,
            icon: const Icon(Icons.arrow_back_rounded),
            tooltip: 'Back',
          ),
        ),
      ),
    );
  }
}

class NameSetupPage extends StatefulWidget {
  const NameSetupPage({
    super.key,
    required this.email,
    required this.initialName,
    required this.onSaveName,
    required this.onBack,
  });

  final String email;
  final String initialName;
  final Future<void> Function(String) onSaveName;
  final VoidCallback onBack;

  @override
  State<NameSetupPage> createState() => _NameSetupPageState();
}

class _NameSetupPageState extends State<NameSetupPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _submitting = true);
    try {
      await widget.onSaveName(_nameController.text.trim());
    } catch (error) {
      if (!mounted) return;
      final message = error is AppAuthException
          ? error.message
          : 'Unable to save name right now.';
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
    const authPanelSoft = Color(0xFF151D2E);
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
          _TopLeftBackButton(onPressed: _submitting ? null : widget.onBack),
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
                                        'SET UP',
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
                                        'YOUR PROFILE',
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
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: authPanelSoft,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: authStroke),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xFF3F68FF),
                                        Color(0xFF47D8FF),
                                      ],
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.alternate_email_rounded,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Logged in as',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelLarge
                                            ?.copyWith(
                                              color: authText,
                                              fontWeight: FontWeight.w800,
                                            ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        widget.email,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: authMuted,
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _nameController,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.done,
                            style: const TextStyle(color: authText),
                            onFieldSubmitted: (_) => _submit(),
                            decoration: _darkProfileDecoration(),
                            validator: (value) {
                              final text = value?.trim() ?? '';
                              if (text.isEmpty) {
                                return 'Please enter your name';
                              }
                              if (text.length < 2) {
                                return 'Name must be at least 2 characters';
                              }
                              if (!RegExp(
                                r"^[a-zA-Z][a-zA-Z '\-]*$",
                              ).hasMatch(text)) {
                                return 'Use letters, spaces, apostrophes, or hyphens only';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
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
                                : const Text(
                                    'CONTINUE TO WORKSPACE',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: _submitting ? null : widget.onBack,
                            icon: const Icon(Icons.arrow_back_rounded),
                            label: const Text('Use a different account'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: authMuted,
                              backgroundColor: authPanelSoft,
                              side: const BorderSide(color: authStroke),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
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

  InputDecoration _darkProfileDecoration() {
    const muted = Color(0xFF96A3C6);

    return InputDecoration(
      hintText: 'Enter your full name',
      hintStyle: const TextStyle(color: muted, fontSize: 13.5),
      prefixIcon: const Icon(Icons.badge_outlined, color: muted, size: 19),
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
