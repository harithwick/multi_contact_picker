// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:multi_contact_picker/multi_contact_picker.dart';
import 'package:multi_contact_picker/src/text_utils.dart';

import 'picker_test.dart' show Launcher, LauncherState;

Widget app(Widget child) => MaterialApp(home: child);

Future<LauncherState> open(
  WidgetTester tester,
  Future<List<PickedContact>?> Function(BuildContext) show,
) async {
  await tester.pumpWidget(app(Launcher(open: show)));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return tester.state<LauncherState>(
    find.byType(Launcher, skipOffstage: false),
  );
}

void main() {
  group('no-permission mode', () {
    testWidgets('system mode uses the phone picker without asking', (
      tester,
    ) async {
      final source = FakeContactsSource(
        status: ContactsPermissionStatus.denied,
      );
      final state = await open(
        tester,
        (context) => MultiContactPicker.show(
          context,
          source: source,
          mode: ContactPickerMode.system,
          selectionMode: ContactSelectionMode.phone,
        ),
      );
      expect(state.returned, isTrue);
      expect(source.systemPickCount, 1);
      expect(source.requestCount, 0);
      expect(state.result, hasLength(3));
      for (final p in state.result!) {
        expect(p.phone, isNotNull);
        expect(p.phone!.e164, startsWith('+61'));
      }
    });

    testWidgets('systemPreferred falls back to the list on single-only '
        'phones', (tester) async {
      final source = FakeContactsSource(
        pickerSupport: SystemPickerSupport.single,
      );
      await open(
        tester,
        (context) => MultiContactPicker.show(
          context,
          source: source,
          mode: ContactPickerMode.systemPreferred,
        ),
      );
      expect(source.systemPickCount, 0);
      expect(find.text('Select contacts'), findsOneWidget);
    });

    testWidgets('systemPreferred uses a single-only picker for one contact', (
      tester,
    ) async {
      final source = FakeContactsSource(
        pickerSupport: SystemPickerSupport.single,
      );
      final state = await open(
        tester,
        (context) => MultiContactPicker.show(
          context,
          source: source,
          mode: ContactPickerMode.systemPreferred,
          maxSelection: 1,
        ),
      );
      expect(source.systemPickCount, 1);
      expect(state.result, hasLength(1));
    });

    testWidgets('a cancelled system pick returns null', (tester) async {
      final source = FakeContactsSource(systemPickResult: (_, _, _) => null);
      final state = await open(
        tester,
        (context) => MultiContactPicker.show(
          context,
          source: source,
          mode: ContactPickerMode.system,
        ),
      );
      expect(state.returned, isTrue);
      expect(state.result, isNull);
    });

    testWidgets('system results honour filter and maxSelection', (
      tester,
    ) async {
      final source = FakeContactsSource(
        systemPickResult: (_, _, _) => FakeContactsSource.generate(10),
      );
      final state = await open(
        tester,
        (context) => MultiContactPicker.show(
          context,
          source: source,
          mode: ContactPickerMode.system,
          filter: (c) => c.id != 'fake-0',
          maxSelection: 2,
        ),
      );
      expect(state.result!.map((p) => p.id), ['fake-1', 'fake-2']);
    });

    testWidgets('no system picker falls back to the list', (tester) async {
      final source = FakeContactsSource(
        pickerSupport: SystemPickerSupport.unavailable,
      );
      await open(
        tester,
        (context) => MultiContactPicker.show(
          context,
          source: source,
          mode: ContactPickerMode.system,
        ),
      );
      expect(find.text('Select contacts'), findsOneWidget);
    });
  });

  group('index letters', () {
    test('fallback letters for other alphabets', () {
      expect(sectionOf('Анна'), 'А');
      expect(sectionOf('Ελένη'), 'Ε');
      expect(sectionOf('김민준'), 'ㄱ');
      expect(sectionOf('이서연'), 'ㅇ');
      expect(sectionOf('王伟'), '#');
      expect(sectionOf('Émile'), 'E');
      expect(sectionOf('42'), '#');
    });

    test('Latin first, then other alphabets, then #', () {
      final sorted = ['#', 'Б', 'Z', 'А', 'A']..sort(compareSections);
      expect(sorted, ['A', 'Z', 'А', 'Б', '#']);
    });

    test('the platform letter and order win', () async {
      final source = FakeContactsSource(
        contacts: [
          PickerContact(
            id: '1',
            displayName: '佐藤 花子',
            sectionLabel: 'さ',
            sortKey: '0002',
          ),
          PickerContact(
            id: '2',
            displayName: 'Ann',
            sectionLabel: 'A',
            sortKey: '0001',
          ),
          PickerContact(
            id: '3',
            displayName: '田中',
            sectionLabel: 'た',
            sortKey: '0003',
          ),
        ],
      );
      final controller = MultiContactPickerController(source: source);
      await controller.load();
      expect(controller.contacts.map((c) => c.id), ['2', '1', '3']);
      expect(controller.sectionFor(controller.contacts[1]), 'さ');
      controller.dispose();
    });

    testWidgets('a letter used by two sections still pins its header', (
      tester,
    ) async {
      // Android files emoji first and, in English, Chinese and Japanese
      // names last, both under "…".
      final source = FakeContactsSource(
        contacts: [
          PickerContact(
            id: 'e',
            displayName: '😀 Emoji',
            sectionLabel: '…',
            sortKey: '0000',
          ),
          for (var i = 0; i < 40; i++)
            PickerContact(
              id: 'a$i',
              displayName: 'Ann ${String.fromCharCode(65 + i % 26)}$i',
              sectionLabel: 'A',
              sortKey: '0001${i.toString().padLeft(3, '0')}',
            ),
          PickerContact(
            id: 'c',
            displayName: '王伟',
            sectionLabel: '…',
            sortKey: '9999',
          ),
        ],
      );
      await tester.pumpWidget(
        app(
          MultiContactPicker(
            source: source,
            showAlphabetIndex: false,
            showSectionHeaders: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pumpAndSettle();
      // The "A" header row has scrolled away; the pinned copy shows it.
      expect(find.text('A'), findsOneWidget);
    });

    testWidgets('international names get their own sections', (tester) async {
      final source = FakeContactsSource(
        contacts: [
          ...FakeContactsSource.generate(3),
          ...FakeContactsSource.international(),
        ],
      );
      await tester.pumpWidget(app(MultiContactPicker(source: source)));
      await tester.pumpAndSettle();
      expect(find.text('А'), findsWidgets);
    });
  });

  group('international numbers', () {
    test('local numbers take the region code', () {
      expect(toE164('0412 345 678', region: 'AU'), '+61412345678');
      expect(toE164('(415) 555-2671', region: 'US'), '+14155552671');
      expect(toE164('020 7946 0958', region: 'GB'), '+442079460958');
      expect(toE164('06 1234 5678', region: 'IT'), '+390612345678');
      expect(toE164('8 912 345-67-89', region: 'RU'), '+79123456789');
    });

    test('international numbers keep their code', () {
      expect(toE164('+61 412 345 678'), '+61412345678');
      expect(toE164('0049 30 123456', region: 'AU'), '+4930123456');
      expect(toE164('011 44 20 7946 0958', region: 'US'), '+442079460958');
      expect(toE164('+1 415 555 2671 ext. 12'), '+14155552671');
    });

    test('short codes and unknown regions give null', () {
      expect(toE164('000', region: 'AU'), isNull);
      expect(toE164('112', region: 'DE'), isNull);
      expect(toE164('0412 345 678'), isNull);
      expect(toE164('0412 345 678', region: 'ZZ'), isNull);
      // Not a North American number: area codes don't start with 0 or 1.
      expect(toE164('0412 345 678', region: 'US'), isNull);
      expect(toE164('1 015 555 2671', region: 'CA'), isNull);
    });
  });

  group('customisation', () {
    testWidgets('builders replace the parts', (tester) async {
      final changes = <int>[];
      await tester.pumpWidget(
        app(
          MultiContactPicker(
            source: FakeContactsSource.generated(12),
            sectionHeaderBuilder: (context, letter) => Text('[$letter]'),
            avatarBuilder: (context, c) => const Icon(Icons.star),
            subtitleBuilder: (c, picked) => 'id ${c.id}',
            chipBuilder: (context, p, remove) =>
                TextButton(onPressed: remove, child: Text('chip ${p.id}')),
            doneButtonBuilder: (context, count, confirm) =>
                TextButton(onPressed: confirm, child: Text('Go $count')),
            onSelectionChanged: (s) => changes.add(s.length),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('[A]'), findsWidgets);
      expect(find.byIcon(Icons.star), findsWidgets);
      expect(find.text('id fake-0'), findsOneWidget);
      await tester.tap(find.text('id fake-0'));
      await tester.pumpAndSettle();
      expect(find.text('chip fake-0'), findsOneWidget);
      expect(find.text('Go 1'), findsOneWidget);
      await tester.tap(find.text('chip fake-0'));
      await tester.pumpAndSettle();
      expect(changes, [1, 0]);
    });

    testWidgets('toggles hide avatars, headers and the index', (tester) async {
      await tester.pumpWidget(
        app(
          MultiContactPicker(
            source: FakeContactsSource.generated(12),
            showAvatars: false,
            showSectionHeaders: false,
            showAlphabetIndex: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('AB'), findsNothing); // Initials of "Amélie Brown".
      expect(find.text('A'), findsNothing);
    });

    testWidgets('confirmOnSingleSelect false waits for Done', (tester) async {
      final state = await open(
        tester,
        (context) => MultiContactPicker.show(
          context,
          source: FakeContactsSource.generated(5),
          maxSelection: 1,
          confirmOnSingleSelect: false,
        ),
      );
      await tester.tap(find.text('Amélie Anderson'));
      await tester.pumpAndSettle();
      expect(state.returned, isFalse);
    });

    testWidgets('theme styles and avatar shape apply', (tester) async {
      final theme =
          MultiContactPickerTheme.material(
            ColorScheme.fromSeed(seedColor: Colors.teal),
          ).copyWith(
            nameStyle: const TextStyle(fontWeight: FontWeight.w900),
            avatarBorderRadius: BorderRadius.circular(6),
          );
      await tester.pumpWidget(
        app(
          MultiContactPicker(
            source: FakeContactsSource.generated(3),
            theme: theme,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final name = tester.widget<Text>(find.text('Amélie Anderson'));
      expect(name.style!.fontWeight, FontWeight.w900);
    });
  });
}
