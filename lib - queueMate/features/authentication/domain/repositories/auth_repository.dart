// Contract for authentication.
import 'package:queuemate/features/authentication/domain/entities/app_user.dart';

abstract class AuthRepository {
  AppUser? get currentUser; // restored from the saved session (works offline)
  Stream<AppUser?> get authStateChanges;
  Future<AppUser> signIn(String email, String password);
  Future<void> signOut();
}
