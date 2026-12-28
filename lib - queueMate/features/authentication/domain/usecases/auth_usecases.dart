// Authentication use cases.
import 'package:queuemate/features/authentication/domain/entities/app_user.dart';
import 'package:queuemate/features/authentication/domain/repositories/auth_repository.dart';

class SignIn {
  SignIn(this._repo);
  final AuthRepository _repo;
  Future<AppUser> call(String email, String password) =>
      _repo.signIn(email.trim(), password);
}

class SignOut {
  SignOut(this._repo);
  final AuthRepository _repo;
  Future<void> call() => _repo.signOut();
}

class GetCurrentUser {
  GetCurrentUser(this._repo);
  final AuthRepository _repo;
  AppUser? call() => _repo.currentUser;
}

class WatchAuthState {
  WatchAuthState(this._repo);
  final AuthRepository _repo;
  Stream<AppUser?> call() => _repo.authStateChanges;
}
