import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/entity/user.dart';
import 'package:flutter_starter/l10n/gen/app_localizations.dart';
import 'package:flutter_starter/presentation/_shared/l10n/build_context_l10n.dart';
import 'package:flutter_starter/presentation/_shared/theme/const/app_spacing.dart';
import 'package:flutter_starter/presentation/_shared/widget/field/password_field.dart';
import 'package:flutter_starter/presentation/_shared/widget/state/failure_text.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_in_method_bloc.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_in_method_event.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_in_method_state.dart';
import 'package:flutter_starter/presentation/auth/widget/auth_field_error_message.dart';
import 'package:flutter_starter/presentation/auth/widget/email_field.dart';
import 'package:flutter_starter/presentation/auth/widget/sign_in_method_label.dart';
import 'package:material_ui/material_ui.dart';

/// What a [SignInMethodDialog] does with its method.
enum SignInMethodDialogAction {
  link,
  addPassword,
  unlink,
  changePassword,
  changeEmail,
}

/// Confirms a change of a sign-in method, the password or the email, and says
/// how the user is checked first (PRF-16 to PRF-18, PRF-21, PRF-22). It stays
/// open while the request runs, shows its failure (PRF-24), and closes on
/// success or a cancelled provider sign-in.
class SignInMethodDialog extends StatefulWidget {
  const SignInMethodDialog({
    required this.action,
    required this.method,
    required this.user,
    required this.offeredProviders,
    super.key,
  });

  final SignInMethodDialogAction action;
  final SignInMethod method;

  /// The providers the sign-in page offers on this device (AUTH-9); they
  /// decide how the user is checked first (PRF-16, PRF-17).
  final Set<SignInMethod> offeredProviders;

  /// Read once: the dialog must not switch its content while the methods
  /// change under it.
  final User user;

  @override
  State<SignInMethodDialog> createState() => _SignInMethodDialogState();
}

class _SignInMethodDialogState extends State<SignInMethodDialog> {
  final _password = TextEditingController();
  final _confirmation = TextEditingController();

  /// The new password of a password change; [_password] holds the current one.
  final _newPassword = TextEditingController();

  /// The new address of an email change.
  final _email = TextEditingController();

  /// The method that checks the user before a link or an added password.
  SignInMethod get _checkMethod => widget.user.reauthenticationMethod(
    offeredProviders: widget.offeredProviders,
  );

  /// Whether the user enters the current password to confirm.
  bool get _asksCurrentPassword => switch (widget.action) {
    SignInMethodDialogAction.link => _checkMethod == SignInMethod.password,
    SignInMethodDialogAction.unlink => widget.method == SignInMethod.password,
    SignInMethodDialogAction.addPassword => false,
    // Checked with the password whatever other methods the account has
    // (PRF-21, PRF-22).
    SignInMethodDialogAction.changePassword ||
    SignInMethodDialogAction.changeEmail => true,
  };

  /// Whether the current password is followed by more fields.
  bool get _isChange =>
      widget.action == SignInMethodDialogAction.changePassword ||
      widget.action == SignInMethodDialogAction.changeEmail;

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    _newPassword.dispose();
    _email.dispose();
    super.dispose();
  }

  /// The title, the message and the confirm label; none of them depends on
  /// the state.
  ({String title, String message, String confirm}) _texts(
    AppLocalizations l10n,
  ) {
    final methodLabel = widget.method.label(l10n);
    final checkLabel = _checkMethod.label(l10n);
    return switch (widget.action) {
      SignInMethodDialogAction.link => (
        title: l10n.signInMethodLinkTitle(methodLabel),
        message: _asksCurrentPassword
            ? l10n.signInMethodConfirmWithPassword
            : l10n.signInMethodConfirmWithProvider(checkLabel),
        confirm: l10n.signInMethodContinue,
      ),
      SignInMethodDialogAction.addPassword => (
        title: l10n.signInMethodAddPasswordTitle,
        message: l10n.signInMethodAddPasswordMessage(
          widget.user.email ?? '',
          checkLabel,
        ),
        confirm: l10n.signInMethodAdd,
      ),
      SignInMethodDialogAction.unlink => (
        title: l10n.signInMethodUnlinkTitle(methodLabel),
        message: _asksCurrentPassword
            ? l10n.signInMethodUnlinkPasswordMessage
            : l10n.signInMethodUnlinkProviderMessage(methodLabel),
        confirm: l10n.signInMethodUnlink,
      ),
      SignInMethodDialogAction.changePassword => (
        title: l10n.signInMethodChangePassword,
        message: l10n.signInMethodChangePasswordMessage,
        confirm: l10n.signInMethodChange,
      ),
      SignInMethodDialogAction.changeEmail => (
        title: l10n.signInMethodChangeEmail,
        message: l10n.signInMethodChangeEmailMessage,
        confirm: l10n.signInMethodSendLink,
      ),
    };
  }

  void _handleConfirm() {
    final password = _asksCurrentPassword ? _password.text : null;
    context.read<SignInMethodBloc>().add(switch (widget.action) {
      SignInMethodDialogAction.link => SignInMethodLinkRequested(
        method: widget.method,
        offeredProviders: widget.offeredProviders,
        password: password,
      ),
      SignInMethodDialogAction.addPassword => SignInMethodPasswordAddRequested(
        password: _password.text,
        confirmation: _confirmation.text,
        offeredProviders: widget.offeredProviders,
      ),
      SignInMethodDialogAction.unlink => SignInMethodUnlinkRequested(
        method: widget.method,
        password: password,
      ),
      SignInMethodDialogAction.changePassword =>
        SignInMethodPasswordChangeRequested(
          currentPassword: _password.text,
          password: _newPassword.text,
          confirmation: _confirmation.text,
        ),
      SignInMethodDialogAction.changeEmail => SignInMethodEmailChangeRequested(
        currentPassword: _password.text,
        email: _email.text.trim(),
        languageCode: Localizations.localeOf(context).languageCode,
      ),
    });
  }

  @override
  Widget build(BuildContext context) {
    final texts = _texts(context.l10n);
    return BlocListener<SignInMethodBloc, SignInMethodState>(
      // Also after a cancelled Google or Apple sign-in, which ends without a
      // failure.
      listenWhen: (previous, current) =>
          previous.isBusy && !current.isBusy && current.failure == null,
      listener: (context, _) => Navigator.of(context).pop(),
      child: AlertDialog(
        // The title scrolls with the fields, so a phone in landscape with the
        // keyboard open still fits the dialog (ACC-4).
        scrollable: true,
        title: Text(texts.title),
        content: AutofillGroup(
          onDisposeAction: AutofillContextAction.cancel,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.item,
                children: [
                  Text(texts.message),
                  if (_asksCurrentPassword)
                    _CurrentPasswordField(
                      controller: _password,
                      isLast: !_isChange,
                      onSubmitted: _handleConfirm,
                    ),
                  if (widget.action == SignInMethodDialogAction.addPassword)
                    _NewPasswordFields(
                      password: _password,
                      confirmation: _confirmation,
                      onSubmitted: _handleConfirm,
                    ),
                  if (widget.action == SignInMethodDialogAction.changePassword)
                    _NewPasswordFields(
                      password: _newPassword,
                      confirmation: _confirmation,
                      isChange: true,
                      onSubmitted: _handleConfirm,
                    ),
                  if (widget.action == SignInMethodDialogAction.changeEmail)
                    _NewEmailField(
                      controller: _email,
                      onSubmitted: _handleConfirm,
                    ),
                ],
              ),
              // Outside the spaced column: without a failure it adds no gap.
              const _Failure(),
            ],
          ),
        ),
        actions: [
          const _CancelButton(),
          _ConfirmButton(
            label: texts.confirm,
            requiredPassword: _asksCurrentPassword ? _password : null,
            onPressed: _handleConfirm,
          ),
        ],
      ),
    );
  }
}

/// The account's current password, when the check is the password. It is the
/// last field unless a password or email change follows it (PRF-21, PRF-22).
class _CurrentPasswordField extends StatelessWidget {
  const _CurrentPasswordField({
    required this._controller,
    required this._isLast,
    required this._onSubmitted,
  });

  final TextEditingController _controller;
  final bool _isLast;
  final VoidCallback _onSubmitted;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (:isBusy, :error) = context.select(
      (SignInMethodBloc bloc) =>
          (isBusy: bloc.state.isBusy, error: bloc.state.currentPasswordError),
    );
    return PasswordField(
      controller: _controller,
      label: _isLast
          ? l10n.authPasswordLabel
          : l10n.signInMethodCurrentPassword,
      enabled: !isBusy,
      autofillHint: AutofillHints.password,
      textInputAction: _isLast ? TextInputAction.done : TextInputAction.next,
      onSubmitted: _isLast ? _onSubmitted : null,
      errorText: error?.message(l10n),
    );
  }
}

/// The new address of an email change (PRF-22).
class _NewEmailField extends StatelessWidget {
  const _NewEmailField({required this._controller, required this._onSubmitted});

  final TextEditingController _controller;
  final VoidCallback _onSubmitted;

  @override
  Widget build(BuildContext context) {
    final (:isBusy, :error) = context.select(
      (SignInMethodBloc bloc) =>
          (isBusy: bloc.state.isBusy, error: bloc.state.emailError),
    );
    return EmailField(
      controller: _controller,
      label: context.l10n.signInMethodNewEmail,
      enabled: !isBusy,
      textInputAction: TextInputAction.done,
      onSubmitted: _onSubmitted,
      error: error,
    );
  }
}

/// A new password and its confirmation, under the sign-up rules (PRF-17,
/// PRF-21); [_isChange] labels the first field as the new password.
class _NewPasswordFields extends StatelessWidget {
  const _NewPasswordFields({
    required this._password,
    required this._confirmation,
    required this._onSubmitted,
    this._isChange = false,
  });

  final TextEditingController _password;
  final TextEditingController _confirmation;
  final VoidCallback _onSubmitted;
  final bool _isChange;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (:isBusy, :passwordError, :confirmationError) = context.select(
      (SignInMethodBloc bloc) => (
        isBusy: bloc.state.isBusy,
        passwordError: bloc.state.passwordError,
        confirmationError: bloc.state.confirmationError,
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.item,
      children: [
        PasswordField(
          controller: _password,
          label: _isChange
              ? l10n.signInMethodNewPassword
              : l10n.authPasswordLabel,
          enabled: !isBusy,
          autofillHint: AutofillHints.newPassword,
          textInputAction: TextInputAction.next,
          errorText: passwordError?.message(l10n),
        ),
        PasswordField(
          controller: _confirmation,
          label: l10n.authConfirmPasswordLabel,
          enabled: !isBusy,
          autofillHint: AutofillHints.newPassword,
          textInputAction: TextInputAction.done,
          onSubmitted: _onSubmitted,
          errorText: confirmationError?.message(l10n),
        ),
      ],
    );
  }
}

class _Failure extends StatelessWidget {
  const _Failure();

  @override
  Widget build(BuildContext context) {
    final failure = context.select(
      (SignInMethodBloc bloc) => bloc.state.failure,
    );
    if (failure == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.item),
      child: FailureText(failure: failure),
    );
  }
}

class _CancelButton extends StatelessWidget {
  const _CancelButton();

  @override
  Widget build(BuildContext context) {
    final isBusy = context.select((SignInMethodBloc bloc) => bloc.state.isBusy);
    return TextButton(
      onPressed: isBusy ? null : () => Navigator.of(context).pop(),
      child: Text(context.l10n.commonCancel),
    );
  }
}

/// Enabled when no request runs and, if [_requiredPassword] is given, it is
/// not empty.
class _ConfirmButton extends StatelessWidget {
  const _ConfirmButton({
    required this._label,
    required this._requiredPassword,
    required this._onPressed,
  });

  final String _label;
  final TextEditingController? _requiredPassword;
  final VoidCallback _onPressed;

  @override
  Widget build(BuildContext context) {
    final isBusy = context.select((SignInMethodBloc bloc) => bloc.state.isBusy);
    final password = _requiredPassword;
    if (password == null) {
      return TextButton(
        onPressed: isBusy ? null : _onPressed,
        child: Text(_label),
      );
    }
    return ListenableBuilder(
      listenable: password,
      builder: (context, _) => TextButton(
        onPressed: isBusy || password.text.isEmpty ? null : _onPressed,
        child: Text(_label),
      ),
    );
  }
}
