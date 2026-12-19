import 'dart:math';

import 'package:flutter/foundation.dart';

import 'models.dart';
import 'platform/messages.g.dart';
import 'text_utils.dart';

/// Where the picker gets contacts and permission state from.
///
/// [DeviceContactsSource] reads the real address book. [FakeContactsSource]
/// serves made-up contacts for tests, simulators and demos.
abstract class ContactsSource {
  const ContactsSource();

  /// The current permission state, without prompting the user.
  Future<ContactsPermissionStatus> checkPermission();

  /// Shows the system prompt when the app may still ask, and returns the result.
  Future<ContactsPermissionStatus> requestPermission();

  /// Opens this app's page in the system Settings. Returns false if it can't.
  Future<bool> openSettings();

  /// Every contact the app can read.
  Future<List<PickerContact>> getContacts();

  /// A small photo for the contact, or null.
  Future<Uint8List?> getThumbnail(String id);

  /// iOS 18 and later: lets the user share more contacts when access is
  /// limited. Returns false where this isn't supported.
  Future<bool> presentLimitedAccessPicker();
}

/// Reads the device address book through the plugin's native code.
class DeviceContactsSource extends ContactsSource {
  DeviceContactsSource({@visibleForTesting ContactsHostApi? api})
    : _api = api ?? ContactsHostApi();

  final ContactsHostApi _api;

  @override
  Future<ContactsPermissionStatus> checkPermission() async =>
      _map(await _api.checkPermission());

  @override
  Future<ContactsPermissionStatus> requestPermission() async =>
      _map(await _api.requestPermission());

  @override
  Future<bool> openSettings() => _api.openSettings();

  @override
  Future<List<PickerContact>> getContacts() async {
    final messages = await _api.getContacts();
    return [
      for (final m in messages)
        PickerContact(
          id: m.id,
          displayName: m.displayName,
          givenName: m.givenName,
          familyName: m.familyName,
          organization: m.organization,
          phones: [
            for (final p in m.phones) ContactValue(p.value, label: p.label),
          ],
          emails: [
            for (final e in m.emails) ContactValue(e.value, label: e.label),
          ],
          hasThumbnail: m.hasThumbnail,
        ),
    ];
  }

  @override
  Future<Uint8List?> getThumbnail(String id) => _api.getThumbnail(id);

  @override
  Future<bool> presentLimitedAccessPicker() =>
      _api.presentLimitedAccessPicker();

  static ContactsPermissionStatus _map(PermissionStatusMessage status) =>
      switch (status) {
        PermissionStatusMessage.granted => ContactsPermissionStatus.granted,
        PermissionStatusMessage.limited => ContactsPermissionStatus.limited,
        PermissionStatusMessage.denied => ContactsPermissionStatus.denied,
        PermissionStatusMessage.permanentlyDenied =>
          ContactsPermissionStatus.permanentlyDenied,
        PermissionStatusMessage.restricted =>
          ContactsPermissionStatus.restricted,
      };
}

/// Serves made-up contacts, so the picker runs in tests, on simulators without
/// contacts, and in demos.
class FakeContactsSource extends ContactsSource {
  FakeContactsSource({
    List<PickerContact>? contacts,
    this.status = ContactsPermissionStatus.granted,
    this.statusAfterRequest = ContactsPermissionStatus.granted,
    this.delay = Duration.zero,
    this.error,
  }) : contacts = contacts ?? generate(40);

  /// A fake with [count] generated contacts.
  FakeContactsSource.generated(
    int count, {
    ContactsPermissionStatus status = ContactsPermissionStatus.granted,
    Duration delay = Duration.zero,
  }) : this(contacts: generate(count), status: status, delay: delay);

  List<PickerContact> contacts;

  /// What [checkPermission] returns.
  ContactsPermissionStatus status;

  /// What [status] becomes when [requestPermission] is called while denied.
  ContactsPermissionStatus statusAfterRequest;

  /// How long each call takes, to show loading states.
  Duration delay;

  /// When set, [getContacts] throws this.
  Object? error;

  int requestCount = 0;
  int openSettingsCount = 0;
  int limitedPickerCount = 0;

  Future<void> _wait() =>
      delay == Duration.zero ? Future.value() : Future.delayed(delay);

  @override
  Future<ContactsPermissionStatus> checkPermission() async {
    await _wait();
    return status;
  }

  @override
  Future<ContactsPermissionStatus> requestPermission() async {
    await _wait();
    requestCount++;
    if (status == ContactsPermissionStatus.denied) status = statusAfterRequest;
    return status;
  }

  @override
  Future<bool> openSettings() async {
    openSettingsCount++;
    return true;
  }

  @override
  Future<List<PickerContact>> getContacts() async {
    await _wait();
    if (error != null) throw error!;
    if (!status.canRead) throw StateError('Permission not granted');
    return List.of(contacts);
  }

  @override
  Future<Uint8List?> getThumbnail(String id) async => null;

  @override
  Future<bool> presentLimitedAccessPicker() async {
    limitedPickerCount++;
    return status == ContactsPermissionStatus.limited;
  }

  static const _first = [
    'Amélie',
    'Ben',
    'Chloé',
    'Daniel',
    'Émile',
    'Fatima',
    'George',
    'Hana',
    'Isaac',
    'Jürgen',
    'Kai',
    'Lucía',
    'Mohammed',
    'Nadia',
    'Oliver',
    'Priya',
    'Quinn',
    'Rahul',
    'Søren',
    'Tomás',
    'Uma',
    'Victor',
    'Wei',
    'Xavier',
    'Yasmin',
    'Zoë',
    'Aisha',
    'Bruno',
    'Carmen',
    'Dmitri',
    'Elena',
    'Felix',
    'Grace',
    'Hugo',
    'Ines',
    'Jamal',
    'Kenji',
    'Leila',
    'Mateo',
    'Nora',
    'Omar',
    'Paula',
    'Rosa',
    'Sanjay',
    'Tara',
    'Ursula',
    'Vera',
    'Wanjiru',
    'Yusuf',
    'Zara',
  ];
  static const _last = [
    'Anderson',
    'Brown',
    'Chen',
    'Dubois',
    'Evans',
    'Fernández',
    'García',
    'Hughes',
    'Ito',
    'Jones',
    'Kowalski',
    'López',
    'Müller',
    'Nguyen',
    "O'Brien",
    'Patel',
    'Rossi',
    'Silva',
    'Taylor',
    'Wright',
  ];

  /// Deterministic sample contacts: a mix of single and multiple phone
  /// numbers, emails, accented names, and one contact without a name.
  static List<PickerContact> generate(int count) {
    final random = Random(42);
    return List.generate(count, (i) {
      if (i == 7) {
        return PickerContact(
          id: 'fake-$i',
          displayName: '',
          phones: const [ContactValue('+61 400 000 007', label: 'mobile')],
        );
      }
      final first = _first[i % _first.length];
      final last = _last[(i * 7 + i ~/ _first.length) % _last.length];
      String number() =>
          '+61 4${random.nextInt(100).toString().padLeft(2, '0')} '
          '${random.nextInt(1000).toString().padLeft(3, '0')} '
          '${random.nextInt(1000).toString().padLeft(3, '0')}';
      final phones = <ContactValue>[
        if (i % 5 != 4) ContactValue(number(), label: 'mobile'),
        if (i % 3 == 0) ContactValue(number(), label: 'work'),
      ];
      final emails = <ContactValue>[
        if (i % 2 == 0)
          ContactValue(
            '${normalizeAscii(first)}.${normalizeAscii(last)}@example.com',
            label: 'home',
          ),
        if (i % 6 == 0)
          ContactValue(
            '${normalizeAscii(first)}@work.example.com',
            label: 'work',
          ),
      ];
      return PickerContact(
        id: 'fake-$i',
        displayName: '$first $last',
        givenName: first,
        familyName: last,
        phones: phones,
        emails: emails,
      );
    });
  }

  @visibleForTesting
  static String normalizeAscii(String s) =>
      normalize(s).replaceAll(RegExp(r'[^a-z]'), '');
}
