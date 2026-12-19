import 'package:flutter_test/flutter_test.dart';
import 'package:multi_contact_picker/multi_contact_picker.dart';

PickerContact c(
  String id,
  String name, {
  List<String> phones = const [],
  List<String> emails = const [],
}) => PickerContact(
  id: id,
  displayName: name,
  phones: [for (final p in phones) ContactValue(p)],
  emails: [for (final e in emails) ContactValue(e)],
);

final sample = [
  c('1', 'zoë Adams', phones: ['+61 400 111 222']),
  c('2', 'Émile Zola', emails: ['emile@example.com']),
  c('3', 'Ben Brown', phones: ['0400 333 444', '02 9999 0000']),
  c('4', '', phones: ['+61 400 000 007']),
  c('5', ''), // no name, phone or email: hidden
  c('6', 'adam smith', emails: ['a@x.com', 'adam@work.com']),
];

MultiContactPickerController make({
  List<PickerContact>? contacts,
  ContactsPermissionStatus status = ContactsPermissionStatus.granted,
  ContactSelectionMode mode = ContactSelectionMode.contact,
  ContactRequirement require = ContactRequirement.none,
  int? max,
  int min = 1,
  Iterable<String> initial = const [],
}) => MultiContactPickerController(
  source: FakeContactsSource(contacts: contacts ?? sample, status: status),
  selectionMode: mode,
  require: require,
  maxSelection: max,
  minSelection: min,
  initiallySelected: initial,
);

void main() {
  group('loading', () {
    test('sorts by name ignoring case and accents, nameless last', () async {
      final ctl = make();
      await ctl.load();
      expect(ctl.state, PickerLoadState.ready);
      expect(ctl.contacts.map((e) => e.id), ['6', '3', '2', '1', '4']);
      expect(ctl.contacts.last.displayName, '+61 400 000 007');
      expect(ctl.contacts.last.hasName, isFalse);
      expect(ctl.sectionFor(ctl.contacts.first), 'A');
      expect(ctl.sectionFor(ctl.contacts.last), '#');
    });

    test('requests permission when denied, then loads', () async {
      final source = FakeContactsSource(
        contacts: sample,
        status: ContactsPermissionStatus.denied,
      );
      final ctl = MultiContactPickerController(source: source);
      await ctl.load();
      expect(source.requestCount, 1);
      expect(ctl.state, PickerLoadState.ready);
    });

    test('stops at permanently denied without prompting', () async {
      final source = FakeContactsSource(
        status: ContactsPermissionStatus.permanentlyDenied,
      );
      final ctl = MultiContactPickerController(source: source);
      await ctl.load();
      expect(source.requestCount, 0);
      expect(ctl.state, PickerLoadState.permissionDenied);
      expect(ctl.permissionStatus, ContactsPermissionStatus.permanentlyDenied);
      await ctl.openSettings();
      expect(source.openSettingsCount, 1);
    });

    test('limited access still loads and is flagged', () async {
      final ctl = make(status: ContactsPermissionStatus.limited);
      await ctl.load();
      expect(ctl.state, PickerLoadState.ready);
      expect(ctl.isLimited, isTrue);
    });

    test('reports load errors instead of spinning', () async {
      final source = FakeContactsSource(contacts: sample)
        ..error = Exception('boom');
      final ctl = MultiContactPickerController(source: source);
      await ctl.load();
      expect(ctl.state, PickerLoadState.error);
      source.error = null;
      await ctl.load();
      expect(ctl.state, PickerLoadState.ready);
    });

    test('require phone hides contacts without one', () async {
      final ctl = make(require: ContactRequirement.phone);
      await ctl.load();
      expect(ctl.contacts.map((e) => e.id), ['3', '1', '4']);
    });

    test('initiallySelected never exceeds maxSelection', () async {
      final ctl = make(initial: ['1', '2', '3'], max: 1);
      await ctl.load();
      expect(ctl.selectedCount, 1);
    });

    test('an initial selection can be cleared and confirmed', () async {
      final ctl = make(initial: ['2']);
      await ctl.load();
      ctl.clearSelection();
      expect(ctl.canConfirm, isTrue);
    });

    test('initiallySelected is applied after loading', () async {
      final ctl = make(initial: ['2', 'missing']);
      await ctl.load();
      expect(ctl.selected.map((p) => p.id), ['2']);
    });
  });

  group('search', () {
    test('matches names without accents or case', () async {
      final ctl = make();
      await ctl.load();
      ctl.setQuery('ZOE');
      expect(ctl.visibleContacts.map((e) => e.id), ['1']);
      ctl.setQuery('emile');
      expect(ctl.visibleContacts.map((e) => e.id), ['2']);
      ctl.setQuery('ben bro');
      expect(ctl.visibleContacts.map((e) => e.id), ['3']);
    });

    test('matches phone digits and emails', () async {
      final ctl = make();
      await ctl.load();
      ctl.setQuery('333 444');
      expect(ctl.visibleContacts.map((e) => e.id), ['3']);
      ctl.setQuery('work.com');
      expect(ctl.visibleContacts.map((e) => e.id), ['6']);
      ctl.setQuery('');
      expect(ctl.visibleContacts.length, 5);
    });
  });

  group('selection', () {
    test('toggle selects and unselects', () async {
      final ctl = make();
      await ctl.load();
      final ben = ctl.contacts.firstWhere((e) => e.id == '3');
      expect(ctl.canConfirm, isFalse);
      expect(ctl.toggle(ben), ToggleResult.selected);
      expect(ctl.selected.single.phone?.value, '0400 333 444');
      expect(ctl.canConfirm, isTrue);
      expect(ctl.toggle(ben), ToggleResult.unselected);
      expect(ctl.selectedCount, 0);
    });

    test('maxSelection blocks extra picks', () async {
      final ctl = make(max: 2);
      await ctl.load();
      expect(ctl.toggle(ctl.contacts[0]), ToggleResult.selected);
      expect(ctl.toggle(ctl.contacts[1]), ToggleResult.selected);
      expect(ctl.toggle(ctl.contacts[2]), ToggleResult.limitReached);
      expect(ctl.selectedCount, 2);
    });

    test('maxSelection 1 replaces the selection', () async {
      final ctl = make(max: 1);
      await ctl.load();
      ctl.toggle(ctl.contacts[0]);
      ctl.toggle(ctl.contacts[1]);
      expect(ctl.selected.single.id, ctl.contacts[1].id);
    });

    test('phone mode asks when there are several numbers', () async {
      final ctl = make(mode: ContactSelectionMode.phone);
      await ctl.load();
      final ben = ctl.contacts.firstWhere((e) => e.id == '3');
      expect(ctl.toggle(ben), ToggleResult.needsChoice);
      expect(ctl.selectedCount, 0);
      ctl.select(ben, value: ben.phones[1]);
      expect(ctl.selected.single.phone?.value, '02 9999 0000');
      // Contacts without phones are hidden in phone mode.
      expect(ctl.contacts.any((e) => e.id == '2'), isFalse);
    });

    test('selectAll respects the limit and clear empties', () async {
      final ctl = make(max: 3);
      await ctl.load();
      ctl.selectAll();
      expect(ctl.selectedCount, 3);
      ctl.clearSelection();
      expect(ctl.selectedCount, 0);
    });

    test('keeps the order contacts were picked in', () async {
      final ctl = make();
      await ctl.load();
      ctl.toggle(ctl.contacts[3]);
      ctl.toggle(ctl.contacts[0]);
      expect(ctl.selected.map((p) => p.id), [
        ctl.contacts[3].id,
        ctl.contacts[0].id,
      ]);
    });
  });

  test('generated fake contacts are deterministic and varied', () {
    final a = FakeContactsSource.generate(30);
    final b = FakeContactsSource.generate(30);
    expect(a.map((e) => e.displayName), b.map((e) => e.displayName));
    expect(a.any((e) => e.phones.length > 1), isTrue);
    expect(a.any((e) => !e.hasName), isTrue);
    expect(a.any((e) => e.displayName.contains('é')), isTrue);
  });
}
