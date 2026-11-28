import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/use_case/auth/delete_account_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/reload_user_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/send_email_verification_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/sign_out_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/watch_auth_state_use_case.dart';
import 'package:flutter_starter/presentation/profile/bloc/profile_event.dart';
import 'package:flutter_starter/presentation/profile/bloc/profile_state.dart';
import 'package:injectable/injectable.dart';

@injectable
class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  ProfileBloc(
    this._watchAuthState,
    this._signOut,
    this._deleteAccount,
    this._sendEmailVerification,
    this._reloadUser,
  ) : super(const ProfileState()) {
    on<ProfileStarted>(
      (event, emit) => emit.forEach(
        _watchAuthState(()),
        onData: (user) => state.copyWith(user: user, isAuthKnown: true),
      ),
      transformer: restartable(),
    );
    on<ProfileAction>(
      (event, emit) => switch (event) {
        ProfileSignOutRequested() => _onSignOutRequested(event, emit),
        ProfileDeleteRequested() => _onDeleteRequested(event, emit),
        ProfileVerificationEmailRequested() => _onVerificationEmailRequested(
          event,
          emit,
        ),
        ProfileVerificationCheckRequested() => _onVerificationCheckRequested(
          event,
          emit,
        ),
      },
      transformer: droppable(),
    );
    add(const ProfileStarted());
  }

  final WatchAuthStateUseCase _watchAuthState;
  final SignOutUseCase _signOut;
  final DeleteAccountUseCase _deleteAccount;
  final SendEmailVerificationUseCase _sendEmailVerification;
  final ReloadUserUseCase _reloadUser;

  Future<void> _onSignOutRequested(
    ProfileSignOutRequested event,
    Emitter<ProfileState> emit,
  ) async {
    emit(state.copyWith(signOutFailure: null));
    final result = await _signOut(());
    if (result case Err(:final failure)) {
      emit(state.copyWith(signOutFailure: failure));
    }
  }

  Future<void> _onDeleteRequested(
    ProfileDeleteRequested event,
    Emitter<ProfileState> emit,
  ) async {
    emit(state.copyWith(isDeleting: true, deleteFailure: null));
    final result = await _deleteAccount((
      password: event.password,
      offeredProviders: event.offeredProviders,
    ));
    emit(
      state.copyWith(
        isDeleting: false,
        deleteFailure: switch (result) {
          Ok() => null,
          // A closed Google or Apple dialog deletes nothing and shows nothing
          // (PRF-5); the user stays signed in.
          Err(failure: AuthFailure(reason: AuthFailureReason.cancelled)) =>
            null,
          Err(:final failure) => failure,
        },
      ),
    );
  }

  Future<void> _onVerificationEmailRequested(
    ProfileVerificationEmailRequested event,
    Emitter<ProfileState> emit,
  ) async {
    _clearVerificationOutcome(emit);
    final result = await _sendEmailVerification((
      languageCode: event.languageCode,
    ));
    emit(switch (result) {
      Ok() => state.copyWith(
        verificationMessage: ProfileVerificationMessage.sent,
      ),
      Err(:final failure) => state.copyWith(verificationFailure: failure),
    });
  }

  Future<void> _onVerificationCheckRequested(
    ProfileVerificationCheckRequested event,
    Emitter<ProfileState> emit,
  ) async {
    _clearVerificationOutcome(emit);
    final result = await _reloadUser(());
    emit(switch (result) {
      // No Firebase docs say that the auth stream emits after a reload, so
      // the user comes from the result (PRF-13).
      Ok(value: final user) => state.copyWith(
        user: user,
        verificationMessage: user.isEmailVerified
            ? null
            : ProfileVerificationMessage.notVerifiedYet,
      ),
      Err(:final failure) => state.copyWith(verificationFailure: failure),
    });
  }

  /// Clears the last outcome, so the same message shows again.
  void _clearVerificationOutcome(Emitter<ProfileState> emit) {
    if (state.verificationMessage == null &&
        state.verificationFailure == null) {
      return;
    }
    emit(state.copyWith(verificationMessage: null, verificationFailure: null));
  }
}
