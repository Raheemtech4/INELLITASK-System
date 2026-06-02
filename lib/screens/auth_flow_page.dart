import 'dart:async';

import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import 'firebase_unavailable_page.dart';
import 'intelli_task_splash_page.dart';
import 'name_setup_page.dart';
import 'sign_in_page.dart';
import 'signed_in_page.dart';

class AuthFlowPage extends StatefulWidget {
  const AuthFlowPage({super.key, required this.firebaseEnabled});

  final bool firebaseEnabled;

  @override
  State<AuthFlowPage> createState() => _AuthFlowPageState();
}

class _AuthFlowPageState extends State<AuthFlowPage> {
  bool _showSplash = true;
  bool _isSignedIn = false;
  String _signedInEmail = '';
  String _signedInName = '';
  StreamSubscription<AppUser?>? _authStateSubscription;

  @override
  void initState() {
    super.initState();
    _syncFromUser(AppAuthService.instance.currentUser);
    _authStateSubscription = AppAuthService.instance.authStateChanges().listen(
      _syncFromUser,
    );
    Future<void>.delayed(const Duration(milliseconds: 2400), () {
      if (!mounted) return;
      setState(() => _showSplash = false);
    });
  }

  @override
  void dispose() {
    _authStateSubscription?.cancel();
    super.dispose();
  }

  void _syncFromUser(AppUser? user) {
    if (!mounted) return;

    setState(() {
      _signedInEmail = user?.email ?? '';
      _signedInName = (user?.displayName ?? '').trim();
      _isSignedIn = user != null;
      if (!_isSignedIn) {
        _signedInEmail = '';
        _signedInName = '';
      }
    });
  }

  String _suggestedNameFromEmail(String email) {
    final localPart = email.split('@').first.trim();
    if (localPart.isEmpty) return '';

    final words = localPart
        .split(RegExp(r'[._\-]+'))
        .where((part) => part.isNotEmpty)
        .map((part) => part[0].toUpperCase() + part.substring(1).toLowerCase())
        .toList();

    return words.join(' ');
  }

  void _signIn(AppUser user) {
    _syncFromUser(user);
  }

  Future<void> _saveName(String name) async {
    final trimmedName = name.trim();
    await AppAuthService.instance.updateDisplayName(trimmedName);
    if (!mounted) return;
    setState(() => _signedInName = trimmedName);
  }

  Future<void> _signOut() async {
    await AppAuthService.instance.signOut();
    if (!mounted) return;
    _syncFromUser(null);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 560),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        final slide =
            Tween<Offset>(
              begin: const Offset(0, 0.035),
              end: Offset.zero,
            ).animate(
              CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
            );
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(position: slide, child: child),
        );
      },
      child: _showSplash
          ? const IntelliTaskSplashPage(key: ValueKey('logo-splash'))
          : !widget.firebaseEnabled
          ? const FirebaseUnavailablePage(key: ValueKey('firebase-unavailable'))
          : !_isSignedIn
          ? SignInPage(key: const ValueKey('sign-in'), onSignIn: _signIn)
          : _signedInName.isEmpty
          ? NameSetupPage(
              key: const ValueKey('name-setup'),
              email: _signedInEmail,
              initialName: _suggestedNameFromEmail(_signedInEmail),
              onSaveName: _saveName,
              onBack: () => unawaited(_signOut()),
            )
          : SignedInPage(
              key: const ValueKey('signed-in'),
              email: _signedInEmail,
              name: _signedInName,
              onBack: () {
                setState(() {
                  _signedInName = '';
                });
              },
              onSignOut: () => unawaited(_signOut()),
            ),
    );
  }
}

