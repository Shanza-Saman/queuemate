// UI state for login/logout. Calls use cases only.
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:queuemate/core/errors/failures.dart';
import 'package:queuemate/features/authentication/domain/entities/app_user.dart';
import 'package:queuemate/features/authentication/domain/usecases/auth_usecases.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider({
    required this.signInUseCase,
    required this.signOutUseCase,
    required GetCurrentUser getCurrentUser,
    required WatchAuthState watchAuthState,
  }) {
    _user = getCurrentUser(); // saved session -> works offline
    _sub = watchAuthState().listen((u) {
      _user = u;
      notifyListeners();
    });
  }

  final SignIn signInUseCase;
  final SignOut signOutUseCase;
  AppUser? _user;
  StreamSubscription<AppUser?>? _sub;

  bool isLoading = false;
  String? error;

  AppUser? get user => _user;
  bool get isLoggedIn => _user != null;

  Future<bool> signIn(String email, String password) async {
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      await signInUseCase(email, password);
      return true;
    } on AppException catch (e) {
      error = e.message;
      return false;
    } catch (_) {
      error = 'Login failed. Please try again.';
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> signOut() => signOutUseCase();

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
