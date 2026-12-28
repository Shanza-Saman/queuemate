// Talks to Firebase Authentication. Firebase keeps the session on the phone,
// so `currentUser` is still available when the app starts without internet.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:queuemate/core/errors/failures.dart';
import 'package:queuemate/features/authentication/data/models/user_model.dart';

class AuthRemoteDataSource {
  AuthRemoteDataSource(this._auth);
  final FirebaseAuth _auth;

  UserModel? get currentUser {
    final u = _auth.currentUser;
    return u == null ? null : UserModel.fromFirebase(u);
  }

  Stream<UserModel?> get authStateChanges => _auth
      .authStateChanges()
      .map((u) => u == null ? null : UserModel.fromFirebase(u));

  Future<UserModel> signIn(String email, String password) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
          email: email, password: password);
      return UserModel.fromFirebase(cred.user!);
    } on FirebaseAuthException catch (e) {
      throw AppException(_message(e.code));
    } catch (_) {
      throw const AppException('Login failed. Please try again.');
    }
  }

  Future<void> signOut() => _auth.signOut();

  String _message(String code) {
    switch (code) {
      case 'invalid-email':
        return 'That email address is not valid.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email or password.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'network-request-failed':
        return 'No internet connection. Logging in needs internet the first time.';
      default:
        return 'Login failed ($code).';
    }
  }
}
