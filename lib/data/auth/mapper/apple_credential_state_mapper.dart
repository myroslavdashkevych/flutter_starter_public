import 'package:flutter_starter/domain/entity/apple_credential_state.dart';

/// The state that the Apple credential channel names; null for a name it
/// does not know.
AppleCredentialState? appleCredentialStateFromName(String name) =>
    AppleCredentialState.values.asNameMap()[name];
