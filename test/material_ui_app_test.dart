// Apps created with Flutter 3.47 and later use package:material_ui. These
// tests check the picker works there when the app adds Flutter's
// MaterialUiCompatibilityBridge, as the README describes.
// The picker's widgets come from flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as legacy show Checkbox;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:multi_contact_picker/multi_contact_picker.dart';

void main() {
  Widget app({
    required Widget home,
    Brightness brightness = Brightness.light,
  }) => MaterialApp(
    theme: ThemeData(brightness: brightness),
    builder: (context, child) =>
        // ignore: deprecated_member_use
        MaterialUiCompatibilityBridge(child: child!),
    home: home,
  );

  testWidgets('opens as a page, picks and returns', (tester) async {
    List<PickedContact>? result;
    await tester.pumpWidget(
      app(
        brightness: Brightness.dark,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  result = await MultiContactPicker.show(
                    context,
                    source: FakeContactsSource.generated(10),
                    maxSelection: 1,
                    minSelection: 1,
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Select contacts'), findsOneWidget);
    await tester.tap(find.byType(legacy.Checkbox).first);
    await tester.pumpAndSettle();
    expect(result, hasLength(1));
  });

  testWidgets('dialog and bottom sheet open without errors', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532); // a phone, at 3x
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    for (final presentation in [
      PickerPresentation.dialog,
      PickerPresentation.bottomSheet,
    ]) {
      await tester.pumpWidget(
        app(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => MultiContactPicker.show(
                  context,
                  presentation: presentation,
                  source: FakeContactsSource.generated(10),
                  maxSelection: 2,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // Hitting the limit shows a snack bar inside the picker.
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byType(legacy.Checkbox).at(i));
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('You can select up to 2 contacts.'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Select contacts'), findsNothing);
    }
  });
}
