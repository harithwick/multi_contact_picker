import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:multi_contact_picker_example/main.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('picks two sample contacts', (tester) async {
    await tester.pumpWidget(const ExampleApp());
    await tester.tap(find.text('Use sample contacts'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pick contacts'));
    await tester.pumpAndSettle();

    expect(find.text('Select contacts'), findsOneWidget);
    await tester.tap(find.textContaining('Amélie').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'zoe');
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Zoë').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done (2)'));
    await tester.pumpAndSettle();

    expect(find.text('Picked (2)'), findsOneWidget);
  });
}
