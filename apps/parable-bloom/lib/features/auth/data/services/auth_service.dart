import 'package:firebase_auth/firebase_auth.dart';
import '../../../../core/services/logger_service.dart';

/// Service responsible for handling user authentication.
class AuthService {
  final FirebaseAuth _firebaseAuth;

  AuthService(this._firebaseAuth);

  /// Helper to get the current user.
  User? get currentUser => _firebaseAuth.currentUser;

  /// Stream of auth state changes.
  Stream<User?> get authStateChanges => _firebaseAuth.authStateChanges();

  /// Sign in anonymously.
  /// Used for "Guest" access.
  Future<UserCredential> signInAnonymously() async {
    try {
      final credential = await _firebaseAuth.signInAnonymously();
      LoggerService.info('Signed in anonymously: ${credential.user?.uid}',
          tag: 'AuthService');
      return credential;
    } catch (e, stack) {
      LoggerService.error('Error signing in anonymously',
          error: e, stackTrace: stack, tag: 'AuthService');
      rethrow;
    }
  }

  /// Create user with email and password.
  Future<UserCredential> createUserWithEmailAndPassword(
    String email,
    String password,
  ) async {
    try {
      final credential = await _firebaseAuth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      // If we were anonymous, link could be handled here or separately.
      // For now, raw creation.
      return credential;
    } catch (e, stack) {
      LoggerService.error('Error creating user',
          error: e, stackTrace: stack, tag: 'AuthService');
      rethrow;
    }
  }

  /// Upgrade anonymous account to permanent account with email/password
  Future<UserCredential> linkEmailAndPassword(
      String email, String password) async {
    final user = _firebaseAuth.currentUser;
    if (user == null) {
      throw FirebaseAuthException(
          code: 'no-current-user', message: 'No user signed in');
    }

    try {
      final credential =
          EmailAuthProvider.credential(email: email, password: password);
      return await user.linkWithCredential(credential);
    } catch (e, stack) {
      // If the email is already in use by another account, we might want to sign in to that account instead.
      // handling that case requires UI intervention (merge accounts?)
      LoggerService.error('Error linking account',
          error: e, stackTrace: stack, tag: 'AuthService');
      rethrow;
    }
  }

  static const int _authMaxRetries = 3;
  static const Duration _authBaseRetryDelay = Duration(milliseconds: 300);

  /// Returns true when the [FirebaseAuthException] is a transient error that
  /// may succeed on retry (e.g. a network blip or internal Firebase hiccup).
  static bool _isTransientAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'network-request-failed':
      case 'unknown':
      case 'internal-error':
      case 'too-many-requests':
      case 'app-not-authorized':
        return true;
      default:
        return false;
    }
  }

  /// Sign in with email and password.
  ///
  /// Retries transient Firebase Auth errors (network blips, internal server
  /// errors, rate limiting) with exponential backoff before surfacing them to
  /// the caller. Permanent errors (bad credentials, invalid email, etc.) are
  /// rethrown immediately.
  Future<UserCredential> signInWithEmailAndPassword(
    String email,
    String password,
  ) async {
    for (int attempt = 1; attempt <= _authMaxRetries; attempt++) {
      try {
        final credential = await _firebaseAuth.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
        if (attempt > 1) {
          LoggerService.info('Sign in recovered after retry',
              tag: 'AuthService',
              metadata: {
                'attempts_used': attempt,
                'max_retries': _authMaxRetries,
              });
        }
        return credential;
      } on FirebaseAuthException catch (e, stack) {
        final isRetryable = _isTransientAuthError(e);
        final isLastAttempt = attempt == _authMaxRetries;

        if (!isRetryable) {
          LoggerService.error('Error signing in (non-retryable)',
              error: e, stackTrace: stack, tag: 'AuthService');
          rethrow;
        }

        if (isLastAttempt) {
          LoggerService.error('Error signing in (retries exhausted)',
              error: e, stackTrace: stack, tag: 'AuthService');
          rethrow;
        }

        final backoff = Duration(
          milliseconds:
              _authBaseRetryDelay.inMilliseconds * (1 << (attempt - 1)),
        );
        LoggerService.warn('Error signing in, retrying',
            error: e,
            stackTrace: stack,
            tag: 'AuthService',
            metadata: {
              'attempt': attempt,
              'max_retries': _authMaxRetries,
              'backoff_ms': backoff.inMilliseconds,
            });
        await Future<void>.delayed(backoff);
      }
    }
    // Unreachable: either we return on success or rethrow on the last attempt.
    throw StateError(
        'signInWithEmailAndPassword exited retry loop unexpectedly');
  }

  /// Delete the user account.
  Future<void> deleteAccount() async {
    final user = _firebaseAuth.currentUser;
    if (user == null) {
      throw FirebaseAuthException(
          code: 'no-current-user', message: 'No user signed in');
    }
    try {
      await user.delete();
      LoggerService.info('Account deleted successfully', tag: 'AuthService');
    } catch (e, stack) {
      LoggerService.error('Error deleting account',
          error: e, stackTrace: stack, tag: 'AuthService');
      rethrow;
    }
  }

  /// Send a password reset email
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _firebaseAuth.sendPasswordResetEmail(email: email);
      LoggerService.info('Password reset email sent securely',
          tag: 'AuthService');
    } catch (e, stack) {
      LoggerService.error('Error sending password reset email',
          error: e, stackTrace: stack, tag: 'AuthService');
      rethrow;
    }
  }

  /// Sign out.
  Future<void> signOut() async {
    await _firebaseAuth.signOut();
  }
}
