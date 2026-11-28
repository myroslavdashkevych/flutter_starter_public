import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/entity/user.dart';
import 'package:flutter_starter/presentation/auth/bloc/auth_field_error.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_in_method_outcome.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'sign_in_method_state.freezed.dart';

@freezed
abstract class SignInMethodState with _$SignInMethodState {
  const factory SignInMethodState({
    User? user,
    @Default(false) bool isAuthKnown,

    /// A link, add or unlink runs (PRF-19).
    @Default(false) bool isBusy,
    Failure? failure,

    /// Validation of a new password (PRF-17, PRF-21: AUTH-2, AUTH-3).
    AuthFieldError? passwordError,
    AuthFieldError? confirmationError,

    /// Validation of the current password and the new address of a password
    /// or email change (PRF-21, PRF-22).
    AuthFieldError? currentPasswordError,
    AuthFieldError? emailError,

    /// The change the page confirms; cleared when the next action starts, so
    /// the same confirmation shows again.
    SignInMethodOutcome? outcome,
  }) = _SignInMethodState;
}
