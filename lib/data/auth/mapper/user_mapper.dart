import 'package:firebase_auth/firebase_auth.dart' as firebase;
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/entity/user.dart';

extension FirebaseUserMapper on firebase.User {
  User toEntity() => User(
    id: uid,
    email: email,
    signInMethods: providerData
        .map((info) => signInMethodFromProviderId(info.providerId))
        .nonNulls
        .toSet(),
    isEmailVerified: emailVerified,
  );
}

extension SignInMethodToFirebaseProviderIdMapper on SignInMethod {
  /// The Firebase provider id of this method.
  String toFirebaseProviderId() => switch (this) {
    SignInMethod.password => 'password',
    SignInMethod.google => 'google.com',
    SignInMethod.apple => 'apple.com',
  };
}

/// The method of a Firebase provider id; null for a provider the app does not
/// offer.
SignInMethod? signInMethodFromProviderId(String providerId) => SignInMethod
    .values
    .where((method) => method.toFirebaseProviderId() == providerId)
    .firstOrNull;
