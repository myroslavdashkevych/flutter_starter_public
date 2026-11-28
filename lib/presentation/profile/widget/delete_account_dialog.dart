import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/presentation/_shared/l10n/build_context_l10n.dart';
import 'package:flutter_starter/presentation/_shared/l10n/failure_message.dart';
import 'package:flutter_starter/presentation/_shared/theme/const/app_spacing.dart';
import 'package:flutter_starter/presentation/_shared/widget/button/destructive_button.dart';
import 'package:flutter_starter/presentation/_shared/widget/field/password_field.dart';
import 'package:flutter_starter/presentation/_shared/widget/state/failure_text.dart';
import 'package:flutter_starter/presentation/profile/bloc/profile_bloc.dart';
import 'package:flutter_starter/presentation/profile/bloc/profile_event.dart';
import 'package:flutter_starter/presentation/profile/bloc/profile_state.dart';
import 'package:material_ui/material_ui.dart';

class DeleteAccountDialog extends StatefulWidget {
  const DeleteAccountDialog({required this.offeredProviders, super.key});

  /// The providers the sign-in page offers on this device (AUTH-9); they
  /// decide how the user is checked again (PRF-5).
  final Set<SignInMethod> offeredProviders;

  @override
  State<DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<DeleteAccountDialog> {
  final _password = TextEditingController();

  /// Whether the check before deletion is the password; an account with Apple
  /// is checked with Apple where Apple is offered, even when it has a
  /// password (PRF-5, PRF-10). Read once: deleting the account ends the
  /// session before the deletion finishes, and the dialog must not switch its
  /// content meanwhile.
  late final bool _hasPassword;

  @override
  void initState() {
    super.initState();
    final user = context.read<ProfileBloc>().state.user;
    _hasPassword =
        user?.reauthenticationMethod(
          offeredProviders: widget.offeredProviders,
        ) ==
        SignInMethod.password;
  }

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocConsumer<ProfileBloc, ProfileState>(
      // Also after a cancelled Google or Apple sign-in, which ends without a
      // failure (PRF-5).
      listenWhen: (previous, current) =>
          previous.isDeleting &&
          !current.isDeleting &&
          current.deleteFailure == null,
      listener: (context, _) => Navigator.of(context).pop(),
      builder: (context, state) {
        final hasPassword = _hasPassword;
        return AlertDialog(
          // The title scrolls with the field, so a phone in landscape with
          // the keyboard open still fits the dialog (ACC-4).
          scrollable: true,
          title: Text(l10n.profileDeleteAccountTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.item,
            children: [
              if (hasPassword) ...[
                Text(l10n.profileDeleteAccountWarning),
                // A saved password may fill the field; closing the dialog
                // saves nothing, as on the auth forms (AUTH-15).
                AutofillGroup(
                  onDisposeAction: AutofillContextAction.cancel,
                  // No submit from the keyboard: the deletion cannot be
                  // undone, so only the confirm button starts it.
                  child: PasswordField(
                    controller: _password,
                    label: l10n.authPasswordLabel,
                    enabled: !state.isDeleting,
                    autofillHint: AutofillHints.password,
                    textInputAction: TextInputAction.done,
                    errorText: state.deleteFailure?.message(l10n),
                  ),
                ),
              ] else ...[
                Text(l10n.profileDeleteAccountProviderWarning),
                if (state.deleteFailure case final failure?)
                  FailureText(failure: failure),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: state.isDeleting
                  ? null
                  : () => Navigator.of(context).pop(),
              child: Text(l10n.commonCancel),
            ),
            ListenableBuilder(
              listenable: _password,
              builder: (context, _) => DestructiveButton(
                onPressed:
                    state.isDeleting || (hasPassword && _password.text.isEmpty)
                    ? null
                    : () => context.read<ProfileBloc>().add(
                        ProfileDeleteRequested(
                          offeredProviders: widget.offeredProviders,
                          password: hasPassword ? _password.text : null,
                        ),
                      ),
                child: Text(l10n.profileDeleteAccountConfirm),
              ),
            ),
          ],
        );
      },
    );
  }
}
