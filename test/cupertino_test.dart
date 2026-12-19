// ignore_for_file: deprecated_member_use
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:multi_contact_picker/multi_contact_picker.dart';
import 'package:multi_contact_picker/src/widgets/contact_tile.dart';

Widget iosApp(Widget home, {ThemeData? theme}) => MaterialApp(
  theme: (theme ?? ThemeData(colorSchemeSeed: Colors.indigo)).copyWith(
    platform: TargetPlatform.iOS,
  ),
  home: home,
);

Widget opener(
  Future<List<PickedContact>?> Function(BuildContext) open,
  void Function(List<PickedContact>?) done,
) => Builder(
  builder: (context) => Scaffold(
    body: Center(
      child: ElevatedButton(
        onPressed: () async => done(await open(context)),
        child: const Text('open'),
      ),
    ),
  ),
);

void main() {
  _styleSwitchRegression();
  testWidgets('adaptive style is Cupertino on iOS', (tester) async {
    await tester.pumpWidget(
      iosApp(MultiContactPicker(source: FakeContactsSource.generated(30))),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CheckCircle), findsWidgets);
    expect(find.byType(Checkbox), findsNothing);
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('Select All'), findsOneWidget);
  });

  testWidgets('material style on iOS keeps checkboxes', (tester) async {
    await tester.pumpWidget(
      iosApp(
        MultiContactPicker(
          style: PickerStyle.material,
          source: FakeContactsSource.generated(5),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Checkbox), findsWidgets);
    expect(find.byType(CheckCircle), findsNothing);
  });

  testWidgets('picks, shows chips and confirms from a Cupertino sheet', (
    tester,
  ) async {
    List<PickedContact>? result;
    final source = FakeContactsSource.generated(20);
    await tester.pumpWidget(
      iosApp(
        opener(
          (context) => MultiContactPicker.show(
            context,
            source: source,
            presentation: PickerPresentation.bottomSheet,
          ),
          (r) => result = r,
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final contacts = (await source.getContacts())
      ..sort((a, b) => a.displayName.compareTo(b.displayName));
    final first = find.byType(ContactTile).first;
    await tester.tap(first);
    await tester.pumpAndSettle();
    expect(find.text('Done (1)'), findsOneWidget);
    expect(find.text('Clear'), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.xmark_circle_fill), findsOneWidget);
    await tester.tap(find.text('Done (1)'));
    await tester.pumpAndSettle();
    expect(result, hasLength(1));
    expect(contacts.map((c) => c.id), contains(result!.single.id));
  });

  testWidgets('the limit shows a toast that goes away', (tester) async {
    await tester.pumpWidget(
      iosApp(
        MultiContactPicker(
          source: FakeContactsSource.generated(10),
          maxSelection: 2,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final rows = find.byType(ContactTile);
    for (var i = 0; i < 3; i++) {
      await tester.tap(rows.at(i));
      await tester.pump();
    }
    expect(find.text('You can select up to 2 contacts.'), findsOneWidget);
    expect(find.text('Done (2 of 2)'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('You can select up to 2 contacts.'), findsNothing);
  });

  testWidgets('search shows Cancel while focused', (tester) async {
    await tester.pumpWidget(
      iosApp(MultiContactPicker(source: FakeContactsSource.generated(30))),
    );
    await tester.pumpAndSettle();
    expect(find.text('Cancel'), findsOneWidget); // header only
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(find.text('Cancel'), findsNWidgets(2));
    await tester.enterText(find.byType(TextField), 'qqqq');
    await tester.pumpAndSettle();
    expect(find.text('No matches'), findsOneWidget);
    await tester.tap(find.text('Cancel').last);
    await tester.pumpAndSettle();
    expect(find.text('No matches'), findsNothing);
    expect(find.text('Cancel'), findsOneWidget);
  });

  testWidgets('phone mode asks with an action sheet', (tester) async {
    final ben = PickerContact(
      id: 'ben',
      displayName: 'Ben',
      phones: const [
        ContactValue('0400 111 111', label: 'mobile'),
        ContactValue('02 9999 0000', label: 'work'),
      ],
    );
    final controller = MultiContactPickerController(
      source: FakeContactsSource(contacts: [ben]),
      selectionMode: ContactSelectionMode.phone,
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(iosApp(MultiContactPicker(controller: controller)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ben'));
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoActionSheet), findsOneWidget);
    await tester.tap(find.text('02 9999 0000'));
    await tester.pumpAndSettle();
    expect(controller.selected.single.phone?.label, 'work');
  });

  testWidgets('a theme extension sets the colours', (tester) async {
    const accent = Color(0xFF00AA55);
    final colors = MultiContactPickerTheme.cupertino(
      brightness: Brightness.light,
    ).copyWith(accent: accent);
    await tester.pumpWidget(
      iosApp(
        MultiContactPicker(source: FakeContactsSource.generated(3)),
        theme: ThemeData(extensions: [colors]),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ContactTile).first);
    await tester.pumpAndSettle();
    final circle = tester
        .widgetList<AnimatedContainer>(
          find.descendant(
            of: find.byType(CheckCircle),
            matching: find.byType(AnimatedContainer),
          ),
        )
        .map((c) => (c.decoration! as BoxDecoration).color)
        .toList();
    expect(circle, contains(accent));
  });

  testWidgets('works in a CupertinoApp, dark, with large text', (tester) async {
    await tester.pumpWidget(
      CupertinoApp(
        theme: const CupertinoThemeData(brightness: Brightness.dark),
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            textScaler: TextScaler.linear(2),
          ),
          child: MultiContactPicker(
            style: PickerStyle.cupertino,
            source: FakeContactsSource.generated(40),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byType(ContactTile).first);
    await tester.pumpAndSettle();
    expect(find.text('Done (1)'), findsOneWidget);
  });

  testWidgets('landscape puts search in the header', (tester) async {
    tester.view.physicalSize = const Size(2532, 1170);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      iosApp(MultiContactPicker(source: FakeContactsSource.generated(250))),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Select contacts'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
  });

  test('avatar colours are stable', () {
    final colors = MultiContactPickerTheme.cupertino(
      brightness: Brightness.light,
    );
    expect(colors.avatarColors, hasLength(6));
  });
}

void _styleSwitchRegression() {
  testWidgets('ending a search keeps one list and does not assert', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MultiContactPicker(source: FakeContactsSource.generated(120)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -500));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'ame and');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), '');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(ListView).last, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
