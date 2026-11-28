import 'dart:async';

import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/use_case/auth/check_apple_credential_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/watch_apple_credential_revocations_use_case.dart';
import 'package:flutter_starter/presentation/_shared/l10n/build_context_l10n.dart';
import 'package:flutter_starter/presentation/_shared/widget/snack_bar/scaffold_messenger_state_message.dart';
import 'package:material_ui/material_ui.dart';

/// Checks the Apple credential of a session started with Apple now, on every
/// return to the foreground and on each revocation iOS reports, and tells the
/// user when a check signed them out (AUTH-21, AUTH-22). Does nothing when
/// [offeredProviders] (AUTH-9) has no Apple. Call it after the first frame;
/// the returned listener lives as long as the app.
AppLifecycleListener? checkAppleCredential({
  required Set<SignInMethod> offeredProviders,
  required CheckAppleCredentialUseCase check,
  required WatchAppleCredentialRevocationsUseCase watchRevocations,
  required GlobalKey<ScaffoldMessengerState> messengerKey,
}) {
  if (!offeredProviders.contains(SignInMethod.apple)) return null;
  var isRunning = false;

  Future<void> run() async {
    // A resume and a revocation can arrive together; one check is enough.
    if (isRunning) return;
    isRunning = true;
    final Result<bool> result;
    try {
      result = await check(());
    } finally {
      isRunning = false;
    }
    if (result case Ok(value: true)) {
      final context = messengerKey.currentContext;
      if (context == null || !context.mounted) return;
      messengerKey.currentState?.showMessage(
        context.l10n.authAppleCredentialSignedOut,
      );
    }
  }

  unawaited(run());
  watchRevocations(()).listen((_) => unawaited(run()));
  return AppLifecycleListener(onResume: () => unawaited(run()));
}
