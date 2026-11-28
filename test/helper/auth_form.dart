import 'package:flutter_starter/presentation/auth/widget/apple_sign_in_button.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Checks the busy state of an auth form (AUTH-4): the progress indicator,
/// the submit button with its [submitLabel], and every field and button
/// disabled.
void expectAuthFormBusy(WidgetTester tester, {required String submitLabel}) {
  expect(find.byType(LinearProgressIndicator), findsOneWidget);
  expect(find.widgetWithText(FilledButton, submitLabel), findsOneWidget);
  _expectControlsEnabled(tester, isEnabled: false);
}

/// Whether the [index]th text field of the form has the focus (AUTH-4).
bool fieldHasFocus(WidgetTester tester, int index) => tester
    .widget<EditableText>(find.byType(EditableText).at(index))
    .focusNode
    .hasFocus;

/// Checks that an auth form is idle again after a request (AUTH-4): no
/// progress indicator, and every field and button enabled.
void expectAuthFormIdle(WidgetTester tester) {
  expect(find.byType(LinearProgressIndicator), findsNothing);
  _expectControlsEnabled(tester, isEnabled: true);
}

void _expectControlsEnabled(WidgetTester tester, {required bool isEnabled}) {
  final pressed = isEnabled ? isNotNull : isNull;
  for (final field in tester.widgetList<TextField>(find.byType(TextField))) {
    expect(field.enabled, isEnabled);
  }
  final buttons = tester.widgetList<ButtonStyleButton>(
    find.bySubtype<ButtonStyleButton>(),
  );
  expect(buttons, isNotEmpty);
  for (final button in buttons) {
    expect(button.onPressed, pressed);
  }
  for (final button in tester.widgetList<IconButton>(find.byType(IconButton))) {
    expect(button.onPressed, pressed);
  }
  for (final button in tester.widgetList<AppleSignInButton>(
    find.byType(AppleSignInButton),
  )) {
    expect(button.onPressed, pressed);
  }
}

/// The `finishAutofillContext` calls sent to the platform, `true` for each
/// request to save (AUTH-15).
Iterable<Object?> autofillContextFinishes(WidgetTester tester) => tester
    .testTextInput
    .log
    .where((call) => call.method == 'TextInput.finishAutofillContext')
    .map((call) => call.arguments);

/// The autofill hints of the text fields, in order (AUTH-15).
List<Iterable<String>?> autofillHints(WidgetTester tester) => [
  for (final field in tester.widgetList<TextField>(find.byType(TextField)))
    field.autofillHints,
];

/// Whether the password field at [index] among the text fields hides its
/// text (AUTH-16).
bool isObscured(WidgetTester tester, int index) =>
    tester.widget<TextField>(find.byType(TextField).at(index)).obscureText;

/// Checks that every text field is inside the one [AutofillGroup] of the
/// form, which saves nothing when it is disposed (AUTH-15).
void expectOneAutofillGroup() {
  final group = find.byType(AutofillGroup);
  expect(group, findsOneWidget);
  expect(
    find.descendant(of: group, matching: find.byType(TextField)),
    findsWidgets,
  );
  expect(
    find.byType(TextField).evaluate().length,
    find
        .descendant(of: group, matching: find.byType(TextField))
        .evaluate()
        .length,
  );
  final widget = group.evaluate().single.widget as AutofillGroup;
  expect(widget.onDisposeAction, AutofillContextAction.cancel);
}
