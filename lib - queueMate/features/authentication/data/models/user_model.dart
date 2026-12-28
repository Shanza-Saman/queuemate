// Converts a Firebase User into our domain AppUser.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:queuemate/features/authentication/domain/entities/app_user.dart';

class UserModel extends AppUser {
  const UserModel({required super.uid, required super.email});

  factory UserModel.fromFirebase(User user) =>
      UserModel(uid: user.uid, email: user.email ?? '');
}
