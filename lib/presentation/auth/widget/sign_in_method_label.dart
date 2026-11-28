import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/l10n/gen/app_localizations.dart';

extension SignInMethodLabel on SignInMethod {
  /// The name shown for this method: "Google", "Apple" or the localized
  /// "Password".
  String label(AppLocalizations l10n) => switch (this) {
    SignInMethod.password => l10n.signInMethodPassword,
    SignInMethod.google => l10n.signInMethodGoogle,
    SignInMethod.apple => l10n.signInMethodApple,
  };
}
