# Design elements

**Here:** the element catalog: every design element
([spec/architecture.md](../spec/architecture.md), Terms) with what builds it, its file and
the code that uses it.

**Not here:** when a row is added or changed ([spec/design.md](../spec/design.md), Design
and code in step); how a widget is found and reused
([spec/architecture.md](../spec/architecture.md), Principles).

Paths are relative to `lib/presentation/`. "Used by" lists the consumers
([spec/architecture.md](../spec/architecture.md), Principles) in three forms: a feature by
its folder (`auth`); shared code as `_shared` with the class or function that uses the
element (`_shared` (`CharacterTile`)); `app` alone, or, when `app` passes the element to
pages through a builder, `app`, for the features of those pages. A component theme of
`ThemeData` is used by every widget of its kind, so its row names that kind (every text
field).
Material widgets that the app uses with the default look of the theme have no row until
`AppTheme` sets a component theme for them; private classes of pages have none either, and
the reuse procedure searches them.

## Shared

| Element | Built by | File | Used by |
|---|---|---|---|
| App bar: flat, hairline below, title at the start | `ThemeData.appBarTheme` | `_shared/theme/app_theme.dart` | every app bar |
| Card: flat, hairline border | `ThemeData.cardTheme` | `_shared/theme/app_theme.dart` | every card |
| Dialog: flat, hairline border | `ThemeData.dialogTheme` | `_shared/theme/app_theme.dart` | every dialog |
| Divider: hairline | `ThemeData.dividerTheme` | `_shared/theme/app_theme.dart` | every divider |
| Filled button: shape | `ThemeData.filledButtonTheme` | `_shared/theme/app_theme.dart` | every filled button |
| Text button: shape | `ThemeData.textButtonTheme` | `_shared/theme/app_theme.dart` | every text button |
| List tile: title style | `ThemeData.listTileTheme` | `_shared/theme/app_theme.dart` | every list tile |
| Navigation bar: flat, indicator shape | `ThemeData.navigationBarTheme` | `_shared/theme/app_theme.dart` | every navigation bar |
| SnackBar: floating, shape | `ThemeData.snackBarTheme` | `_shared/theme/app_theme.dart` | every SnackBar |
| Text field: border, error lines | `ThemeData.inputDecorationTheme` | `_shared/theme/app_theme.dart` | every text field |
| Password field with a show button | `PasswordField` | `_shared/widget/field/password_field.dart` | `auth`, `profile` |
| Destructive button | `DestructiveButton` | `_shared/widget/button/destructive_button.dart` | `profile`, `_shared` (`showConfirmDialog`) |
| Confirm dialog | `showConfirmDialog` | `_shared/widget/dialog/confirm_dialog.dart` | `profile`, `_shared` (`showNotificationPermissionDialog`) |
| Notification permission dialog | `showNotificationPermissionDialog` | `_shared/widget/dialog/notification_permission_dialog.dart` | `app` |
| Character image, optionally rounded | `CharacterImage` | `_shared/widget/image/character_image.dart` | `character_detail`, `_shared` (`CharacterTile`) |
| Character tile | `CharacterTile` | `_shared/widget/tile/character_tile.dart` | `character_list`, `favorite_list` |
| SnackBar message | `ScaffoldMessengerStateMessage.showMessage` | `_shared/widget/snack_bar/scaffold_messenger_state_message.dart` | `app`, `auth`, `character_list`, `favorite_list`, `profile`, `settings`, `_shared` (`FavoriteToggle`) |
| Failure message in a form or a dialog | `FailureText` | `_shared/widget/state/failure_text.dart` | `auth`, `profile` |
| Failure view with a retry | `FailureView` | `_shared/widget/state/failure_view.dart` | `character_list`, `character_detail` |
| Loading view | `LoadingView` | `_shared/widget/state/loading_view.dart` | `character_list`, `character_detail`, `favorite_list` |
| Message view: guest, empty, not found | `MessageView` | `_shared/widget/state/message_view.dart` | `character_list`, `character_detail`, `favorite_list`, `profile`, `_shared` (`FailureView`) |
| Favorite toggle (component) | `FavoriteToggle` | `_shared/component/favorite_toggle/widget/favorite_toggle.dart` | `app`, for `character_list`, `character_detail` and `favorite_list` |

## Feature

| Element | Built by | File | Used by |
|---|---|---|---|
| Auth form layout | `AuthFormLayout` | `auth/widget/auth_form_layout.dart` | `auth` |
| Auth submit button | `AuthSubmitButton` | `auth/widget/auth_submit_button.dart` | `auth` |
| Email field | `EmailField` | `auth/widget/email_field.dart` | `auth` |
| Google sign-in button | `GoogleSignInButton` | `auth/widget/google_sign_in_button.dart` | `auth` |
| Apple sign-in button | `AppleSignInButton` | `auth/widget/apple_sign_in_button.dart` | `auth` |
| Sign-in method dialog | `SignInMethodDialog` | `auth/widget/sign_in_method_dialog.dart` | `auth` |
| Delete account dialog | `DeleteAccountDialog` | `profile/widget/delete_account_dialog.dart` | `profile` |
| Remove favorite button | `RemoveFavoriteButton` | `favorite_list/widget/remove_favorite_button.dart` | `app`, for `character_detail` |
