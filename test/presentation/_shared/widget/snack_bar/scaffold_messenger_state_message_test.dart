import 'package:flutter_starter/presentation/_shared/widget/snack_bar/scaffold_messenger_state_message.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  /// Well below the 4 seconds a SnackBar stays by default, and longer than
  /// its exit and entrance animations.
  const replaceTime = Duration(seconds: 1);
  const step = Duration(milliseconds: 100);

  Future<ScaffoldMessengerState> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    return tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger));
  }

  testWidgets('FDB-1.1: a new message replaces the shown one', (tester) async {
    final messenger = await pumpApp(tester);
    messenger.showMessage('First');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('First'), findsOneWidget);

    messenger.showMessage('Second');
    await tester.pump();
    await tester.pump(replaceTime);

    expect(find.text('First'), findsNothing);
    expect(find.text('Second'), findsOneWidget);
  });

  testWidgets('FDB-1.2: earlier messages never show after the last', (
    tester,
  ) async {
    final messenger = await pumpApp(tester);

    messenger
      ..showMessage('First')
      ..showMessage('Second')
      ..showMessage('Third');
    await tester.pump();
    await tester.pump(replaceTime);

    expect(find.text('Third'), findsOneWidget);
    // Past the time the last one and every queued one would stay.
    for (
      var elapsed = Duration.zero;
      elapsed < const Duration(seconds: 15);
      elapsed += step
    ) {
      await tester.pump(step);
      expect(find.text('First'), findsNothing);
      expect(find.text('Second'), findsNothing);
    }
  });
}
