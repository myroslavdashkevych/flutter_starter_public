import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/presentation/_shared/l10n/build_context_l10n.dart';
import 'package:flutter_starter/presentation/_shared/l10n/failure_message.dart';
import 'package:material_ui/material_ui.dart';

/// The message of a failed request inside a form or a dialog.
class FailureText extends StatelessWidget {
  const FailureText({required this.failure, super.key});

  final Failure failure;

  @override
  Widget build(BuildContext context) {
    return Text(
      failure.message(context.l10n),
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    );
  }
}
