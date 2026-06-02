import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';

class AppUser {
  const AppUser({
    required this.id,
    required this.email,
    required this.displayName,
  });

  final String id;
  final String email;
  final String displayName;

  Map<String, String> toJson() {
    return {'id': id, 'email': email, 'displayName': displayName};
  }

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: (json['id'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      displayName: (json['displayName'] ?? '').toString(),
    );
  }

  AppUser copyWith({String? displayName}) {
    return AppUser(
      id: id,
      email: email,
      displayName: displayName ?? this.displayName,
    );
  }
}

class AppAuthException implements Exception {
  AppAuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AppAuthService {
  AppAuthService._();

  static final AppAuthService instance = AppAuthService._();
  static const String _firebaseUnavailableMessage =
      'Authentication is unavailable on this device. Configure Firebase for desktop first.';
  static const String _socialAuthUnavailableMessage =
      'Social sign-in is not configured. Enable providers in Firebase console first.';

  FirebaseAuth? _auth;

  final _authStateController = StreamController<AppUser?>.broadcast();
  StreamSubscription<User?>? _authSubscription;
  AppUser? _currentUser;

  bool get isAvailable => _auth != null;
  bool get isSocialSignInAvailable => false;
  AppUser? get currentUser => _currentUser;
  Stream<AppUser?> authStateChanges() => _authStateController.stream;

  Future<void> initialize({required bool firebaseEnabled}) async {
    if (!firebaseEnabled) {
      _auth = null;
      _currentUser = null;
      _authStateController.add(null);
      return;
    }

    _auth ??= FirebaseAuth.instance;
    _authSubscription ??= _auth!.authStateChanges().listen((_) {
      unawaited(_refreshAuthState());
    });
    await _refreshAuthState();
  }

  FirebaseAuth _requireAuth() {
    final auth = _auth;
    if (auth == null) {
      throw AppAuthException(_firebaseUnavailableMessage);
    }
    return auth;
  }

  AppAuthException _mapError(Object error) {
    if (error is AppAuthException) return error;
    return AppAuthException('Authentication failed. Please try again.');
  }

  AppUser _fromFirebaseUser(User user) {
    final email = user.email?.trim() ?? '';
    final displayName = (user.displayName ?? '').trim();
    return AppUser(id: user.uid, email: email, displayName: displayName);
  }

  Future<void> _refreshAuthState() async {
    final auth = _auth;
    if (auth == null) {
      _currentUser = null;
      _authStateController.add(null);
      return;
    }

    final authUser = auth.currentUser;
    if (authUser == null) {
      _currentUser = null;
      _authStateController.add(null);
      return;
    }

    User refreshed = authUser;
    try {
      await authUser.reload();
      refreshed = auth.currentUser ?? authUser;
    } catch (_) {
      // Keep cached signed-in session when offline.
      refreshed = auth.currentUser ?? authUser;
    }

    _currentUser = _fromFirebaseUser(refreshed);
    _authStateController.add(_currentUser);
  }

  bool _isValidEmailFormat(String email) {
    return RegExp(
      r"^[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+$",
    ).hasMatch(email);
  }

  String? _strongPasswordError(String password) {
    if (password.length < 8) {
      return 'Password must be at least 8 characters.';
    }
    if (!RegExp(r'[A-Z]').hasMatch(password)) {
      return 'Password must include an uppercase letter.';
    }
    if (!RegExp(r'[a-z]').hasMatch(password)) {
      return 'Password must include a lowercase letter.';
    }
    if (!RegExp(r'[0-9]').hasMatch(password)) {
      return 'Password must include a number.';
    }
    if (!RegExp(r'[^A-Za-z0-9]').hasMatch(password)) {
      return 'Password must include a special character.';
    }
    return null;
  }

  Future<AppUser> signInWithEmailPassword({
    required String email,
    required String password,
  }) async {
    try {
      final auth = _requireAuth();
      final normalizedEmail = email.trim();
      if (normalizedEmail.isEmpty || !_isValidEmailFormat(normalizedEmail)) {
        throw AppAuthException('Invalid email address.');
      }
      if (password.isEmpty) {
        throw AppAuthException('Password is required.');
      }

      final credential = await auth.signInWithEmailAndPassword(
        email: normalizedEmail,
        password: password,
      );
      final firebaseUser = credential.user;
      if (firebaseUser == null) {
        throw AppAuthException('Unable to sign in right now.');
      }

      final user = _fromFirebaseUser(auth.currentUser ?? firebaseUser);
      _currentUser = user;
      _authStateController.add(_currentUser);
      return user;
    } catch (error) {
      if (error is FirebaseAuthException) {
        switch (error.code) {
          case 'user-not-found':
            throw AppAuthException('Account not found. Please sign up first.');
          case 'wrong-password':
          case 'invalid-credential':
            throw AppAuthException('Incorrect email or password.');
          case 'too-many-requests':
            throw AppAuthException(
              'Too many attempts. Please try again later.',
            );
          default:
            throw AppAuthException(error.message ?? 'Unable to sign in.');
        }
      }
      throw _mapError(error);
    }
  }

  Future<AppUser> signUpWithEmailPassword({
    required String email,
    required String password,
  }) async {
    try {
      final auth = _requireAuth();
      final normalizedEmail = email.trim();
      if (normalizedEmail.isEmpty || !_isValidEmailFormat(normalizedEmail)) {
        throw AppAuthException('Invalid email address.');
      }
      if (password.isEmpty) {
        throw AppAuthException('Password is required.');
      }
      final strongPasswordError = _strongPasswordError(password);
      if (strongPasswordError != null) {
        throw AppAuthException(strongPasswordError);
      }

      final credential = await auth.createUserWithEmailAndPassword(
        email: normalizedEmail,
        password: password,
      );

      final firebaseUser = credential.user;
      if (firebaseUser == null) {
        throw AppAuthException('Unable to create account right now.');
      }

      final user = _fromFirebaseUser(auth.currentUser ?? firebaseUser);
      _currentUser = user;
      _authStateController.add(_currentUser);
      return user;
    } catch (error) {
      if (error is FirebaseAuthException) {
        switch (error.code) {
          case 'email-already-in-use':
            throw AppAuthException('Account already exists. Please log in.');
          case 'weak-password':
            throw AppAuthException('Password is too weak.');
          default:
            throw AppAuthException(error.message ?? 'Unable to sign up.');
        }
      }
      throw _mapError(error);
    }
  }

  Future<void> sendPasswordReset(String email) async {
    final auth = _requireAuth();
    final normalizedEmail = email.trim();
    if (normalizedEmail.isEmpty || !_isValidEmailFormat(normalizedEmail)) {
      throw AppAuthException('Invalid email address.');
    }
    await auth.sendPasswordResetEmail(email: normalizedEmail);
  }

  Future<AppUser> signInWithGoogle() async {
    throw AppAuthException(_socialAuthUnavailableMessage);
  }

  Future<AppUser> signInWithFacebook() async {
    throw AppAuthException(_socialAuthUnavailableMessage);
  }

  Future<AppUser> signInWithApple() async {
    throw AppAuthException(_socialAuthUnavailableMessage);
  }

  Future<void> updateDisplayName(String name) async {
    final auth = _auth;
    if (auth == null) return;

    final authUser = auth.currentUser;
    if (authUser == null) return;

    final displayName = name.trim();
    await authUser.updateDisplayName(displayName);
    await authUser.reload();
    final refreshed = auth.currentUser;
    if (refreshed == null) return;

    _currentUser = _fromFirebaseUser(refreshed);
    _authStateController.add(_currentUser);
  }

  Future<void> signOut() async {
    final auth = _auth;
    if (auth != null) {
      await auth.signOut();
    }
    _currentUser = null;
    _authStateController.add(null);
  }
}
