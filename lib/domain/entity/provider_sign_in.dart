import 'package:flutter_starter/domain/entity/user.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'provider_sign_in.freezed.dart';

/// The result of a Google or Apple sign-in. [isNewUser] is true when the
/// sign-in created the account (AUTH-8: `sign_up` instead of `login`).
@freezed
abstract class ProviderSignIn with _$ProviderSignIn {
  const factory ProviderSignIn({required User user, required bool isNewUser}) =
      _ProviderSignIn;
}
