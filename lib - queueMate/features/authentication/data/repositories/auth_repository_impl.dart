// Implements AuthRepository with Firebase Authentication.
import 'package:queuemate/features/authentication/data/datasources/auth_remote_datasource.dart';
import 'package:queuemate/features/authentication/domain/entities/app_user.dart';
import 'package:queuemate/features/authentication/domain/repositories/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl(this._remote);
  final AuthRemoteDataSource _remote;

  @override
  AppUser? get currentUser => _remote.currentUser;

  @override
  Stream<AppUser?> get authStateChanges => _remote.authStateChanges;

  @override
  Future<AppUser> signIn(String email, String password) =>
      _remote.signIn(email, password);

  @override
  Future<void> signOut() => _remote.signOut();
}
