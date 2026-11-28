import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/entity/user.dart';
import 'package:flutter_starter/domain/use_case/auth/drop_pending_sign_in_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/link_pending_sign_in_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/sign_in_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/sign_in_with_apple_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/sign_in_with_google_use_case.dart';
import 'package:flutter_starter/presentation/auth/bloc/auth_validator.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_in_event.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_in_state.dart';
import 'package:injectable/injectable.dart';

@injectable
class SignInBloc extends Bloc<SignInEvent, SignInState> {
  SignInBloc(
    this._signIn,
    this._signInWithGoogle,
    this._signInWithApple,
    this._linkPendingSignIn,
    this._dropPendingSignIn,
  ) : super(const SignInState()) {
    // A repeated submit or provider tap while a request runs is ignored
    // (AUTH-4).
    on<SignInEvent>(
      (event, emit) => switch (event) {
        SignInSubmitted() => _onSubmitted(event, emit),
        SignInWithGoogleRequested() => _signInWithProvider(
          SignInMethod.google,
          () => _signInWithGoogle(()),
          emit,
        ),
        SignInWithAppleRequested() => _signInWithProvider(
          SignInMethod.apple,
          () => _signInWithApple(()),
          emit,
        ),
      },
      transformer: droppable(),
    );
  }

  final SignInUseCase _signIn;
  final SignInWithGoogleUseCase _signInWithGoogle;
  final SignInWithAppleUseCase _signInWithApple;
  final LinkPendingSignInUseCase _linkPendingSignIn;
  final DropPendingSignInUseCase _dropPendingSignIn;

  /// Also forgets a pending sign-in, so it never outlives the page (AUTH-18).
  @override
  Future<void> close() {
    unawaited(_dropPendingSignIn(()));
    return super.close();
  }

  Future<void> _onSubmitted(
    SignInSubmitted event,
    Emitter<SignInState> emit,
  ) async {
    final pendingLink = state.pendingLink;
    final emailError = validateEmail(event.email);
    final passwordError = validatePassword(event.password);
    if (emailError != null || passwordError != null) {
      emit(
        SignInState(
          emailError: emailError,
          passwordError: passwordError,
          pendingLink: pendingLink,
        ),
      );
      return;
    }

    emit(SignInState(isSubmitting: true, pendingLink: pendingLink));
    final result = await _signIn((
      email: event.email,
      password: event.password,
    ));
    switch (result) {
      case Ok():
        emit(await _signedIn(SignInMethod.password));
      case Err(:final failure):
        emit(SignInState(failure: failure, pendingLink: pendingLink));
    }
  }

  Future<void> _signInWithProvider(
    SignInMethod method,
    Future<Result<User>> Function() signIn,
    Emitter<SignInState> emit,
  ) async {
    final before = state;
    emit(SignInState(isSubmitting: true, pendingLink: before.pendingLink));
    final result = await signIn();
    switch (result) {
      case Ok():
        emit(await _signedIn(method));
      // A closed Google or Apple dialog leaves the page as it was (AUTH-11).
      case Err(failure: AuthFailure(reason: AuthFailureReason.cancelled)):
        emit(before);
      // The page asks for the account's own method, then links this one
      // (AUTH-17).
      case Err(
        failure: AuthFailure(
          reason: AuthFailureReason.accountExistsWithDifferentCredential,
        ),
      ):
        emit(SignInState(pendingLink: method));
      case Err(:final failure):
        emit(SignInState(failure: failure, pendingLink: before.pendingLink));
    }
  }

  /// The success state; links a pending sign-in first. A failed link still
  /// signs the user in (AUTH-18).
  Future<SignInState> _signedIn(SignInMethod method) async {
    final pendingLink = state.pendingLink;
    if (pendingLink == null) return SignInState(signedInWith: method);

    final link = await _linkPendingSignIn(());
    return SignInState(
      signedInWith: method,
      pendingLink: pendingLink,
      linkOutcome: switch (link) {
        Ok(value: _?) => SignInLinkOutcome.linked,
        _ => SignInLinkOutcome.notLinked,
      },
    );
  }
}
