import 'dart:async';

import 'package:flutter_starter/domain/use_case/auth/watch_auth_state_use_case.dart';
import 'package:flutter_starter/domain/use_case/crash_reporting/set_crash_reporting_user_use_case.dart';

/// Keeps the user id of crash reports equal to the signed-in user. The auth
/// stream also emits on token refreshes and method changes, so only a new id
/// is set.
StreamSubscription<String?> syncCrashReportingUser({
  required WatchAuthStateUseCase watchAuthState,
  required SetCrashReportingUserUseCase setCrashReportingUser,
}) =>
    watchAuthState(())
        .map((user) => user?.id)
        .distinct()
        .listen((userId) => unawaited(setCrashReportingUser((userId: userId))));
