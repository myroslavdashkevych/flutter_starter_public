import 'package:flutter_starter/presentation/_shared/theme/const/app_spacing.dart';
import 'package:material_ui/material_ui.dart';

class AuthFormLayout extends StatelessWidget {
  const AuthFormLayout({
    required this.title,
    required this.isBusy,
    required this.children,
    super.key,
  });

  final String title;

  /// Shows the progress of the running request under the app bar (AUTH-4).
  final bool isBusy;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    // One autofill group per form. Leaving the page saves nothing; the page
    // asks to save after a successful sign-in or sign-up (AUTH-15).
    return AutofillGroup(
      onDisposeAction: AutofillContextAction.cancel,
      child: Scaffold(
        appBar: AppBar(title: Text(title)),
        body: SafeArea(
          // The indicator lies over the form's padding, so the form does not
          // move when it appears.
          child: Stack(
            children: [
              SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.content),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.item,
                  children: children,
                ),
              ),
              if (isBusy)
                const Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: LinearProgressIndicator(),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
