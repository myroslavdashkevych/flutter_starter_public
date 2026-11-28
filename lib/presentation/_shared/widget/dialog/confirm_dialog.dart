import 'package:flutter_starter/presentation/_shared/widget/button/destructive_button.dart';
import 'package:material_ui/material_ui.dart';

/// Asks the user to confirm an action. Returns whether they confirmed; a
/// dismissed dialog counts as cancelled.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String cancelLabel,
  required String confirmLabel,
  String? body,
  bool isDestructive = false,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      void close({required bool confirmed}) =>
          Navigator.of(dialogContext).pop(confirmed);
      final confirm = Text(confirmLabel);
      return AlertDialog(
        // Large text on a phone in landscape would cut the body (ACC-4).
        scrollable: true,
        title: Text(title),
        content: body == null ? null : Text(body),
        actions: [
          TextButton(
            onPressed: () => close(confirmed: false),
            child: Text(cancelLabel),
          ),
          if (isDestructive)
            DestructiveButton(
              onPressed: () => close(confirmed: true),
              child: confirm,
            )
          else
            TextButton(onPressed: () => close(confirmed: true), child: confirm),
        ],
      );
    },
  );
  return confirmed ?? false;
}
