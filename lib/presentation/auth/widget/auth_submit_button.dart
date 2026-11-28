import 'package:material_ui/material_ui.dart';

/// Keeps its label while a request runs: the form shows the progress
/// (AUTH-4). Disabled when [onPressed] is null.
class AuthSubmitButton extends StatelessWidget {
  const AuthSubmitButton({
    required this.label,
    required this.onPressed,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(onPressed: onPressed, child: Text(label));
  }
}
