// ignore_for_file: deprecated_member_use
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:multi_contact_picker/multi_contact_picker.dart';

PickerContact person(String id, String name, {String? phone}) => PickerContact(
  id: id,
  displayName: name,
  phones: [if (phone != null) ContactValue(phone)],
);

List<PickerContact> people() => [
  person('1', 'Ada Lovelace', phone: '0412 000 001'),
  person('2', 'Grace Hopper', phone: '0412 000 002'),
  person('3', 'Alan Turing', phone: '0412 000 003'),
];

Future<void> pump(
  WidgetTester tester,
  FakeContactsSource source, {
  bool showAddContact = true,
  int? maxSelection,
  bool cupertino = false,
  ContactRequirement require = ContactRequirement.none,
  ValueChanged<PickerContact>? onContactCreated,
  ValueChanged<List<PickedContact>>? onConfirm,
}) async {
  final picker = MultiContactPicker(
    source: source,
    style: cupertino ? PickerStyle.cupertino : PickerStyle.material,
    showAddContact: showAddContact,
    maxSelection: maxSelection,
    require: require,
    onContactCreated: onContactCreated,
    onConfirm: onConfirm ?? (_) {},
  );
  await tester.pumpWidget(
    cupertino
        ? CupertinoApp(home: picker)
        : MaterialApp(home: Scaffold(body: picker)),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the row is off by default', (tester) async {
    await pump(
      tester,
      FakeContactsSource(contacts: people()),
      showAddContact: false,
    );
    expect(find.text('New contact'), findsNothing);
  });

  testWidgets('the row is hidden when the phone has no new-contact screen', (
    tester,
  ) async {
    await pump(
      tester,
      FakeContactsSource(contacts: people(), canCreate: false),
    );
    expect(find.text('New contact'), findsNothing);
  });

  testWidgets('the row opens the form, then selects the new contact', (
    tester,
  ) async {
    final source = FakeContactsSource(
      contacts: people(),
      createResult: (name, phone, email) =>
          person('9', 'Zed New', phone: '0400 999 999'),
    );
    PickerContact? created;
    await pump(tester, source, onContactCreated: (c) => created = c);
    expect(find.text('New contact'), findsOneWidget);

    await tester.tap(find.text('New contact'));
    await tester.pumpAndSettle();

    expect(source.createCount, 1);
    expect(source.lastPrefill, (name: null, phone: null, email: null));
    expect(created?.id, '9');
    // The row and its chip.
    expect(find.text('Zed New'), findsNWidgets(2));
    expect(find.text('Done (1)'), findsOneWidget);
  });

  testWidgets('cancelling changes nothing', (tester) async {
    final source = FakeContactsSource(
      contacts: people(),
      createResult: (_, _, _) => null,
    );
    PickerContact? created;
    await pump(tester, source, onContactCreated: (c) => created = c);
    await tester.tap(find.text('New contact'));
    await tester.pumpAndSettle();
    expect(source.createCount, 1);
    expect(created, isNull);
    expect(find.text('Done'), findsOneWidget);
  });

  group('a search with no matches', () {
    Future<FakeContactsSource> search(WidgetTester tester, String q) async {
      final source = FakeContactsSource(contacts: people());
      await pump(tester, source);
      await tester.enterText(find.byType(TextField), q);
      await tester.pumpAndSettle();
      return source;
    }

    testWidgets('fills in a number as the phone', (tester) async {
      final source = await search(tester, '0499 123 456');
      expect(find.text('Add "0499 123 456" to contacts'), findsOneWidget);
      await tester.tap(find.text('Add "0499 123 456" to contacts'));
      await tester.pumpAndSettle();
      expect(source.lastPrefill, (
        name: null,
        phone: '0499 123 456',
        email: null,
      ));
      // The search is cleared and the new contact is picked.
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      expect(find.text('0499 123 456'), findsWidgets);
      expect(find.text('Done (1)'), findsOneWidget);
    });

    testWidgets('fills in an email', (tester) async {
      final source = await search(tester, 'zed@example.com');
      await tester.tap(find.text('Add "zed@example.com" to contacts'));
      await tester.pumpAndSettle();
      expect(source.lastPrefill?.email, 'zed@example.com');
      expect(source.lastPrefill?.name, isNull);
    });

    testWidgets('fills in other text as the name', (tester) async {
      final source = await search(tester, 'Zed Shaw');
      await tester.tap(find.text('Add "Zed Shaw" to contacts'));
      await tester.pumpAndSettle();
      expect(source.lastPrefill?.name, 'Zed Shaw');
      expect(find.text('Zed Shaw'), findsNWidgets(2));
      expect(find.text('Done (1)'), findsOneWidget);
    });
  });

  testWidgets('at the limit the new contact is shown but not picked', (
    tester,
  ) async {
    final source = FakeContactsSource(contacts: people());
    await pump(tester, source, maxSelection: 2);
    await tester.tap(find.text('Ada Lovelace'));
    await tester.tap(find.text('Grace Hopper'));
    await tester.pump();
    await tester.tap(find.text('New contact'));
    await tester.pumpAndSettle();
    expect(source.createCount, 1);
    expect(find.text('Done (2 of 2)'), findsOneWidget);
    expect(find.text('You can select up to 2 contacts.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('single select confirms with the new contact', (tester) async {
    List<PickedContact>? result;
    final source = FakeContactsSource(
      contacts: people(),
      createResult: (_, _, _) => person('9', 'Zed New'),
    );
    await pump(tester, source, maxSelection: 1, onConfirm: (r) => result = r);
    await tester.tap(find.text('New contact'));
    await tester.pumpAndSettle();
    expect(result?.single.contact.id, '9');
  });

  testWidgets('a contact that fails require is not picked', (tester) async {
    final source = FakeContactsSource(
      contacts: people(),
      createResult: (_, _, _) => person('9', 'No Number'),
    );
    PickerContact? created;
    await pump(
      tester,
      source,
      require: ContactRequirement.phone,
      onContactCreated: (c) => created = c,
    );
    await tester.tap(find.text('New contact'));
    await tester.pumpAndSettle();
    expect(created?.id, '9');
    expect(find.text('No Number'), findsNothing);
    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('iOS look shows the row too', (tester) async {
    final source = FakeContactsSource(contacts: people());
    await pump(tester, source, cupertino: true);
    expect(find.text('New contact'), findsOneWidget);
    await tester.tap(find.text('New contact'));
    await tester.pumpAndSettle();
    expect(source.createCount, 1);
  });

  test('MultiContactPicker.createContact uses the source', () async {
    final source = FakeContactsSource(contacts: people());
    final made = await MultiContactPicker.createContact(
      name: 'Zed Shaw',
      phone: '0400 000 000',
      source: source,
    );
    expect(made?.displayName, 'Zed Shaw');
    expect(made?.givenName, 'Zed');
    expect(made?.familyName, 'Shaw');
    expect(source.contacts.last.id, made?.id);
  });
}
