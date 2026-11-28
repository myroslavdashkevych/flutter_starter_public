import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'user.freezed.dart';

@freezed
abstract class User with _$User {
  const factory User({
    required String id,
    String? email,

    /// How the account signs in; a change of these methods and account
    /// deletion check the user again with one of them (PRF-5, PRF-16 to
    /// PRF-18).
    @Default({}) Set<SignInMethod> signInMethods,

    /// Whether the user opened the link of a verification email (PRF-11).
    @Default(false) bool isEmailVerified,
  }) = _User;

  const User._();

  /// The method that checks the user again before deleting the account,
  /// linking a method or adding a password, in the order of PRF-5 (PRF-16,
  /// PRF-17); [offeredProviders] are the providers the sign-in page offers on
  /// this device (AUTH-9). Why this order:
  /// doc/spec/implementation/profile.md, Use case.
  SignInMethod reauthenticationMethod({
    required Set<SignInMethod> offeredProviders,
  }) {
    bool has(SignInMethod method) => signInMethods.contains(method);
    if (has(SignInMethod.apple) &&
        offeredProviders.contains(SignInMethod.apple)) {
      return SignInMethod.apple;
    }
    if (has(SignInMethod.password)) return SignInMethod.password;
    if (has(SignInMethod.google)) return SignInMethod.google;
    return SignInMethod.apple;
  }
}
