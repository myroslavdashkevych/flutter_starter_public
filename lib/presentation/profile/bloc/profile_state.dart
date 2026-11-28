import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/entity/user.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'profile_state.freezed.dart';

@freezed
abstract class ProfileState with _$ProfileState {
  const factory ProfileState({
    User? user,
    @Default(false) bool isAuthKnown,
    @Default(false) bool isDeleting,
    Failure? deleteFailure,
    Failure? signOutFailure,

    /// The outcome of **Send again** or **I have verified**, shown once
    /// (PRF-12, PRF-13).
    ProfileVerificationMessage? verificationMessage,
    Failure? verificationFailure,
  }) = _ProfileState;
}

enum ProfileVerificationMessage { sent, notVerifiedYet }
