import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_starter/data/auth/mapper/user_mapper.dart';
import 'package:flutter_starter/domain/entity/provider_sign_in.dart';

extension UserCredentialMapper on UserCredential {
  /// A successful sign-in always has a user.
  ProviderSignIn toProviderSignIn() => ProviderSignIn(
    user: user!.toEntity(),
    isNewUser: additionalUserInfo?.isNewUser ?? false,
  );
}
