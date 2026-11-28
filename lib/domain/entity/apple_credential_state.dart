/// What Apple reports about the Apple credential of a session started with
/// Apple (AUTH-21).
enum AppleCredentialState {
  authorized,

  /// The user stopped using Sign in with Apple for the app (AUTH-22).
  revoked,

  /// The Apple Account on the device has no Sign in with Apple for the app
  /// with this identifier (AUTH-22).
  notFound,

  /// The app moved to another developer team; the identifier needs a
  /// migration on a server (AUTH-23).
  transferred,
}
