import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/use_case/auth/add_password_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/change_email_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/change_password_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/link_sign_in_method_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/unlink_sign_in_method_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/watch_auth_state_use_case.dart';
import 'package:flutter_starter/presentation/auth/bloc/auth_field_error.dart';
import 'package:flutter_starter/presentation/auth/bloc/auth_validator.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_in_method_event.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_in_method_outcome.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_in_method_state.dart';
import 'package:injectable/injectable.dart';

@injectable
class SignInMethodBloc extends Bloc<SignInMethodEvent, SignInMethodState> {
  SignInMethodBloc(
    this._watchAuthState,
    this._linkSignInMethod,
    this._addPassword,
    this._unlinkSignInMethod,
    this._changePassword,
    this._changeEmail,
  ) : super(const SignInMethodState()) {
    on<SignInMethodStarted>(
      (event, emit) => emit.forEach(
        _watchAuthState(()),
        onData: (user) => state.copyWith(user: user, isAuthKnown: true),
      ),
      transformer: restartable(),
    );
    on<SignInMethodAction>(
      (event, emit) => switch (event) {
        SignInMethodDialogOpened() => _onDialogOpened(event, emit),
        SignInMethodLinkRequested() => _run(
          () => _linkSignInMethod((
            method: event.method,
            password: event.password,
            offeredProviders: event.offeredProviders,
          )),
          emit,
        ),
        SignInMethodPasswordAddRequested() => _onPasswordAddRequested(
          event,
          emit,
        ),
        SignInMethodUnlinkRequested(:final method, :final password) => _run(
          () => _unlinkSignInMethod((method: method, password: password)),
          emit,
        ),
        SignInMethodPasswordChangeRequested() => _onPasswordChangeRequested(
          event,
          emit,
        ),
        SignInMethodEmailChangeRequested() => _onEmailChangeRequested(
          event,
          emit,
        ),
      },
      transformer: droppable(),
    );
    add(const SignInMethodStarted());
  }

  final WatchAuthStateUseCase _watchAuthState;
  final LinkSignInMethodUseCase _linkSignInMethod;
  final AddPasswordUseCase _addPassword;
  final UnlinkSignInMethodUseCase _unlinkSignInMethod;
  final ChangePasswordUseCase _changePassword;
  final ChangeEmailUseCase _changeEmail;

  void _onDialogOpened(
    SignInMethodDialogOpened event,
    Emitter<SignInMethodState> emit,
  ) => emit(
    state.copyWith(
      failure: null,
      passwordError: null,
      confirmationError: null,
      currentPasswordError: null,
      emailError: null,
      outcome: null,
    ),
  );

  Future<void> _onPasswordAddRequested(
    SignInMethodPasswordAddRequested event,
    Emitter<SignInMethodState> emit,
  ) async {
    final passwordError = validateNewPassword(event.password);
    final confirmationError = validateConfirmation(
      event.password,
      event.confirmation,
    );
    if (passwordError != null || confirmationError != null) {
      _showFieldErrors(
        emit,
        passwordError: passwordError,
        confirmationError: confirmationError,
      );
      return;
    }
    await _run(
      () => _addPassword((
        password: event.password,
        offeredProviders: event.offeredProviders,
      )),
      emit,
    );
  }

  Future<void> _onPasswordChangeRequested(
    SignInMethodPasswordChangeRequested event,
    Emitter<SignInMethodState> emit,
  ) async {
    final currentPasswordError = validatePassword(event.currentPassword);
    final passwordError = validateNewPassword(event.password);
    final confirmationError = validateConfirmation(
      event.password,
      event.confirmation,
    );
    if (currentPasswordError != null ||
        passwordError != null ||
        confirmationError != null) {
      _showFieldErrors(
        emit,
        currentPasswordError: currentPasswordError,
        passwordError: passwordError,
        confirmationError: confirmationError,
      );
      return;
    }
    await _run(
      () => _changePassword((
        currentPassword: event.currentPassword,
        newPassword: event.password,
      )),
      emit,
      outcome: SignInMethodOutcome.passwordChanged,
    );
  }

  Future<void> _onEmailChangeRequested(
    SignInMethodEmailChangeRequested event,
    Emitter<SignInMethodState> emit,
  ) async {
    final currentPasswordError = validatePassword(event.currentPassword);
    final currentEmail = state.user?.email?.toLowerCase();
    final emailError =
        validateEmail(event.email) ??
        (event.email.toLowerCase() == currentEmail
            ? AuthFieldError.emailUnchanged
            : null);
    if (currentPasswordError != null || emailError != null) {
      _showFieldErrors(
        emit,
        currentPasswordError: currentPasswordError,
        emailError: emailError,
      );
      return;
    }
    await _run(
      () => _changeEmail((
        currentPassword: event.currentPassword,
        newEmail: event.email,
        languageCode: event.languageCode,
      )),
      emit,
      outcome: SignInMethodOutcome.emailChangeRequested,
    );
  }

  /// Shows validation errors; no request is sent.
  void _showFieldErrors(
    Emitter<SignInMethodState> emit, {
    AuthFieldError? currentPasswordError,
    AuthFieldError? passwordError,
    AuthFieldError? confirmationError,
    AuthFieldError? emailError,
  }) => emit(
    state.copyWith(
      failure: null,
      outcome: null,
      currentPasswordError: currentPasswordError,
      passwordError: passwordError,
      confirmationError: confirmationError,
      emailError: emailError,
    ),
  );

  /// Runs one action; the new methods arrive through the user stream. On
  /// success the state carries [outcome], which the page confirms.
  Future<void> _run(
    Future<Result<void>> Function() action,
    Emitter<SignInMethodState> emit, {
    SignInMethodOutcome? outcome,
  }) async {
    emit(
      state.copyWith(
        isBusy: true,
        failure: null,
        passwordError: null,
        confirmationError: null,
        currentPasswordError: null,
        emailError: null,
        outcome: null,
      ),
    );
    final result = await action();
    emit(
      state.copyWith(
        isBusy: false,
        failure: switch (result) {
          Ok() => null,
          // A closed Google or Apple dialog changes nothing and shows nothing
          // (PRF-16 to PRF-18).
          Err(failure: AuthFailure(reason: AuthFailureReason.cancelled)) =>
            null,
          Err(:final failure) => failure,
        },
        outcome: switch (result) {
          Ok() => outcome,
          Err() => null,
        },
      ),
    );
  }
}
