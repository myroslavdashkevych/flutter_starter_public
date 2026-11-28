import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/presentation/auth/bloc/auth_field_error.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'sign_in_state.freezed.dart';

@freezed
abstract class SignInState with _$SignInState {
  const factory SignInState({
    AuthFieldError? emailError,
    AuthFieldError? passwordError,
    @Default(false) bool isSubmitting,

    /// Set on success: only an email sign-in asks to save the credentials
    /// (AUTH-15).
    SignInMethod? signedInWith,
    Failure? failure,

    /// The Google or Apple sign-in that waits to be linked after the next
    /// sign-in, because its email has an account with another method
    /// (AUTH-17).
    SignInMethod? pendingLink,

    /// Set on success when a sign-in was pending: whether it was linked
    /// (AUTH-17, AUTH-18).
    SignInLinkOutcome? linkOutcome,
  }) = _SignInState;
}

enum SignInLinkOutcome { linked, notLinked }
