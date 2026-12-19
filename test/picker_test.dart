// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:multi_contact_picker/multi_contact_picker.dart';

Widget app(Widget child) => MaterialApp(home: child);

/// A home screen with a button that opens the picker and records the result.
class Launcher extends StatefulWidget {
  const Launcher({super.key, required this.open});
  final Future<List<PickedContact>?> Function(BuildContext) open;
  @override
  State<Launcher> createState() => LauncherState();
}

class LauncherState extends State<Launcher> {
  List<PickedContact>? result;
  bool returned = false;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: ElevatedButton(
        onPressed: () async {
          final r = await widget.open(context);
          setState(() {
            result = r;
            returned = true;
          });
        },
        child: const Text('open'),
      ),
    ),
  );
}

void main() {
  testWidgets('shows contacts with section headers and confirms a pick', (
    tester,
  ) async {
    final source = FakeContactsSource.generated(30);
    await tester.pumpWidget(
      app(
        Launcher(
          open: (context) => MultiContactPicker.show(context, source: source),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Select contacts'), findsOneWidget);
    expect(find.text('A'), findsWidgets); // section header and index
    final first = source.contacts
        .where((c) => c.hasName)
        .reduce((a, b) => a.displayName.compareTo(b.displayName) < 0 ? a : b);
    await tester.tap(find.text(first.displayName));
    await tester.pumpAndSettle();
    expect(find.text('Done (1)'), findsOneWidget);
    await tester.tap(find.text('Done (1)'));
    await tester.pumpAndSettle();

    final state = tester.state<LauncherState>(find.byType(Launcher));
    expect(state.returned, isTrue);
    expect(state.result!.single.id, first.id);
  });

  testWidgets('close button returns null', (tester) async {
    await tester.pumpWidget(
      app(
        Launcher(
          open: (context) => MultiContactPicker.show(
            context,
            source: FakeContactsSource.generated(5),
            presentation: PickerPresentation.dialog,
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    final state = tester.state<LauncherState>(find.byType(Launcher));
    expect(state.returned, isTrue);
    expect(state.result, isNull);
    expect(find.text('Select contacts'), findsNothing);
  });

  testWidgets('custom tileBuilder can select through toggle', (tester) async {
    final controller = MultiContactPickerController(
      source: FakeContactsSource.generated(5),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      app(
        MultiContactPicker(
          controller: controller,
          tileBuilder: (context, contact, selected, toggle) => ListTile(
            key: ValueKey(contact.id),
            title: Text(contact.displayName),
            trailing: Icon(selected ? Icons.star : Icons.star_border),
            onTap: toggle,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final target = controller.contacts.first;
    await tester.tap(find.byKey(ValueKey(target.id)));
    await tester.pump();
    expect(controller.isSelected(target.id), isTrue);
    expect(find.byIcon(Icons.star), findsOneWidget);
  });

  testWidgets('legacy contactBuilder rows are tappable', (tester) async {
    final controller = MultiContactPickerController(
      source: FakeContactsSource.generated(5),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      app(
        MultiContactPicker(
          controller: controller,
          // ignore: deprecated_member_use_from_same_package
          contactBuilder: (context, contact, selected) =>
              ListTile(title: Text(contact.displayName)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(controller.contacts.first.displayName));
    await tester.pump();
    expect(controller.selectedCount, 1);
  });

  testWidgets('search filters the list and shows no matches', (tester) async {
    await tester.pumpWidget(
      app(MultiContactPicker(source: FakeContactsSource.generated(30))),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'zoe');
    await tester.pumpAndSettle();
    expect(find.textContaining('Zoë'), findsWidgets);
    expect(find.textContaining('Amélie'), findsNothing);
    await tester.enterText(find.byType(TextField), 'qqqqq');
    await tester.pumpAndSettle();
    expect(find.text('No matches'), findsOneWidget);
  });

  testWidgets('permanently denied offers Open Settings', (tester) async {
    final source = FakeContactsSource(
      status: ContactsPermissionStatus.permanentlyDenied,
    );
    await tester.pumpWidget(app(MultiContactPicker(source: source)));
    await tester.pumpAndSettle();
    expect(find.text('Allow access to contacts'), findsOneWidget);
    await tester.tap(find.text('Open Settings'));
    expect(source.openSettingsCount, 1);
  });

  testWidgets('denied then allowed loads contacts', (tester) async {
    final source = FakeContactsSource(
      contacts: FakeContactsSource.generate(3),
      status: ContactsPermissionStatus.denied,
      statusAfterRequest: ContactsPermissionStatus.denied,
    );
    await tester.pumpWidget(app(MultiContactPicker(source: source)));
    await tester.pumpAndSettle();
    expect(find.text('Allow access'), findsOneWidget);
    source.statusAfterRequest = ContactsPermissionStatus.granted;
    await tester.tap(find.text('Allow access'));
    await tester.pumpAndSettle();
    expect(find.byType(Checkbox), findsNWidgets(3));
  });

  testWidgets('limited access shows a banner that opens the picker', (
    tester,
  ) async {
    final source = FakeContactsSource(
      contacts: FakeContactsSource.generate(3),
      status: ContactsPermissionStatus.limited,
    );
    await tester.pumpWidget(app(MultiContactPicker(source: source)));
    await tester.pumpAndSettle();
    expect(find.text('You shared only some of your contacts.'), findsOneWidget);
    await tester.tap(find.text('Add more'));
    await tester.pumpAndSettle();
    expect(source.limitedPickerCount, 1);
  });

  testWidgets('max selection shows a message', (tester) async {
    final controller = MultiContactPickerController(
      source: FakeContactsSource.generated(5),
      maxSelection: 2,
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      app(MultiContactPicker(controller: controller, showAlphabetIndex: false)),
    );
    await tester.pumpAndSettle();
    for (final contact in controller.contacts.take(3)) {
      await tester.tap(find.text(contact.displayName));
      await tester.pump();
    }
    expect(controller.selectedCount, 2);
    expect(find.text('You can select up to 2 contacts.'), findsOneWidget);
  });

  testWidgets('phone mode asks which number', (tester) async {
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
    await tester.pumpWidget(app(MultiContactPicker(controller: controller)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ben'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a number: Ben'), findsOneWidget);
    await tester.tap(find.text('02 9999 0000'));
    await tester.pumpAndSettle();
    expect(controller.selected.single.phone?.label, 'work');
  });

  testWidgets('landscape phone with the A-Z index has no overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(2532, 1170);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      app(MultiContactPicker(source: FakeContactsSource.generated(250))),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('works in dark mode with large text', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: MultiContactPicker(source: FakeContactsSource.generated(20)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
