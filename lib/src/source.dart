import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MissingPluginException;

import 'models.dart';
import 'phone_format.dart';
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

  /// Whether the phone's own contact picker is there, and whether it can pick
  /// several contacts.
  Future<SystemPickerSupport> systemPickerSupport() async =>
      SystemPickerSupport.unavailable;

  /// Opens the phone's own contact picker, which needs no contacts
  /// permission. [mode] says whether the user picks contacts, phone numbers
  /// or emails. [limit] caps how many come back; 0 means no cap. Returns
  /// null when the user cancels.
  Future<List<PickerContact>?> pickWithSystemPicker({
    ContactSelectionMode mode = ContactSelectionMode.contact,
    bool multiple = true,
    int limit = 0,
  }) => throw UnsupportedError('This source has no system picker.');

  /// The device's country as an ISO 3166 code such as "AU", used to put
  /// local phone numbers in international form. Null when unknown.
  Future<String?> deviceRegion() async => null;

  /// Whether [createContact] can show the phone's new-contact screen.
  Future<bool> canCreateContact() async => false;

  /// Opens the phone's own new-contact screen, filled in with [name],
  /// [phone] and [email]. The phone's Contacts app saves the contact.
  ///
  /// Returns the saved contact, or null when the user cancels. On Android,
  /// when the Contacts app doesn't say which contact it saved, the plugin
  /// looks for the one added while the screen was open; in the rare case it
  /// can't find it, null can also mean a contact was saved, so reload.
  Future<PickerContact?> createContact({
    String? name,
    String? phone,
    String? email,
  }) => throw UnsupportedError('This source cannot create contacts.');
}

/// Reads the device address book through the plugin's native code.
class DeviceContactsSource extends ContactsSource {
  DeviceContactsSource({@visibleForTesting ContactsHostApi? api})
    : _api = api ?? ContactsHostApi();

  final ContactsHostApi _api;

  Future<String?>? _region;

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
    final region = await deviceRegion();
    return [for (final m in messages) _contact(m, region)];
  }

  @override
  Future<bool> canCreateContact() async {
    try {
      return await _api.canCreateContact();
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<PickerContact?> createContact({
    String? name,
    String? phone,
    String? email,
  }) async {
    final message = await _api.createContact(
      NewContactMessage(name: name, phone: phone, email: email),
    );
    if (message == null) return null;
    return _contact(message, await deviceRegion());
  }

  @override
  Future<String?> deviceRegion() => _region ??= _api.deviceRegion().then(
    (r) => r,
    onError: (Object _) => null,
  );

  @override
  Future<SystemPickerSupport> systemPickerSupport() async {
    try {
      return switch (await _api.systemPickerSupport()) {
        SystemPickerSupportMessage.multiple => SystemPickerSupport.multiple,
        SystemPickerSupportMessage.single => SystemPickerSupport.single,
        SystemPickerSupportMessage.unavailable =>
          SystemPickerSupport.unavailable,
      };
    } on MissingPluginException {
      return SystemPickerSupport.unavailable;
    }
  }

  @override
  Future<List<PickerContact>?> pickWithSystemPicker({
    ContactSelectionMode mode = ContactSelectionMode.contact,
    bool multiple = true,
    int limit = 0,
  }) async {
    final field = switch (mode) {
      ContactSelectionMode.contact => SystemPickerFieldMessage.contact,
      ContactSelectionMode.phone => SystemPickerFieldMessage.phone,
      ContactSelectionMode.email => SystemPickerFieldMessage.email,
    };
    final messages = await _api.pickWithSystemPicker(field, multiple, limit);
    if (messages == null) return null;
    final region = await deviceRegion();
    return [for (final m in messages) _contact(m, region)];
  }

  static PickerContact _contact(ContactMessage m, String? region) =>
      PickerContact(
        id: m.id,
        displayName: m.displayName,
        givenName: m.givenName,
        familyName: m.familyName,
        organization: m.organization,
        phones: [
          for (final p in m.phones)
            ContactValue(
              p.value,
              label: p.label,
              e164: p.normalized ?? toE164(p.value, region: region),
            ),
        ],
        emails: [
          for (final e in m.emails) ContactValue(e.value, label: e.label),
        ],
        hasThumbnail: m.hasThumbnail,
        sectionLabel: m.sectionLabel,
        sortKey: m.sortKey,
      );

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
    this.pickerSupport = SystemPickerSupport.multiple,
    this.systemPickResult,
    this.region = 'AU',
    this.canCreate = true,
    this.createResult,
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

  /// What [systemPickerSupport] returns.
  SystemPickerSupport pickerSupport;

  /// What the simulated system picker returns. Null means the user
  /// cancelled. When unset, it returns the first three [contacts] that have
  /// the value the mode asks for.
  List<PickerContact>? Function(
    ContactSelectionMode mode,
    bool multiple,
    int limit,
  )?
  systemPickResult;

  /// What [deviceRegion] returns.
  String? region;

  /// What [canCreateContact] returns.
  bool canCreate;

  /// What the simulated new-contact screen returns. Return null to act as
  /// if the user cancelled. When unset, it saves a contact made from the
  /// filled-in values and adds it to [contacts].
  PickerContact? Function(String? name, String? phone, String? email)?
  createResult;

  /// The values the last [createContact] call filled in.
  ({String? name, String? phone, String? email})? lastPrefill;

  int requestCount = 0;
  int createCount = 0;
  int systemPickCount = 0;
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

  @override
  Future<SystemPickerSupport> systemPickerSupport() async => pickerSupport;

  @override
  Future<bool> canCreateContact() async => canCreate;

  @override
  Future<PickerContact?> createContact({
    String? name,
    String? phone,
    String? email,
  }) async {
    await _wait();
    createCount++;
    lastPrefill = (name: name, phone: phone, email: email);
    final custom = createResult;
    if (custom != null) {
      final made = custom(name, phone, email);
      if (made != null && !contacts.any((c) => c.id == made.id)) {
        contacts = [...contacts, made];
      }
      return made;
    }
    final parts = (name ?? '').trim().split(RegExp(r'\s+'));
    final made = PickerContact(
      id: 'new-$createCount',
      // PickerContact falls back to the number or email without a name.
      displayName:
          name?.trim() ??
          (phone == null && email == null ? 'New person $createCount' : ''),
      givenName: parts.first.isEmpty ? null : parts.first,
      familyName: parts.length > 1 ? parts.sublist(1).join(' ') : null,
      phones: [
        if (phone != null && phone.isNotEmpty)
          ContactValue(phone, label: 'mobile'),
      ],
      emails: [
        if (email != null && email.isNotEmpty)
          ContactValue(email, label: 'home'),
      ],
    );
    contacts = [...contacts, made];
    return made;
  }

  @override
  Future<List<PickerContact>?> pickWithSystemPicker({
    ContactSelectionMode mode = ContactSelectionMode.contact,
    bool multiple = true,
    int limit = 0,
  }) async {
    await _wait();
    systemPickCount++;
    if (pickerSupport == SystemPickerSupport.unavailable) {
      throw UnsupportedError('No system picker.');
    }
    final custom = systemPickResult;
    if (custom != null) return custom(mode, multiple, limit);
    final eligible = contacts.where(
      (c) => switch (mode) {
        ContactSelectionMode.contact => true,
        ContactSelectionMode.phone => c.phones.isNotEmpty,
        ContactSelectionMode.email => c.emails.isNotEmpty,
      },
    );
    var count = multiple ? 3 : 1;
    if (limit > 0 && limit < count) count = limit;
    return eligible.take(count).toList();
  }

  @override
  Future<String?> deviceRegion() async => region;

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
          phones: const [
            ContactValue(
              '+61 400 000 007',
              label: 'mobile',
              e164: '+61400000007',
            ),
          ],
        );
      }
      final first = _first[i % _first.length];
      final last = _last[(i * 7 + i ~/ _first.length) % _last.length];
      String number() =>
          '+61 4${random.nextInt(100).toString().padLeft(2, '0')} '
          '${random.nextInt(1000).toString().padLeft(3, '0')} '
          '${random.nextInt(1000).toString().padLeft(3, '0')}';
      ContactValue phone(String label) {
        final n = number();
        return ContactValue(n, label: label, e164: toE164(n));
      }

      final phones = <ContactValue>[
        if (i % 5 != 4) phone('mobile'),
        if (i % 3 == 0) phone('work'),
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

  /// Sample contacts with Cyrillic, Greek, Chinese, Japanese, Korean and
  /// Arabic names, without platform index letters, to show how the picker
  /// files them on its own.
  static List<PickerContact> international() {
    const names = [
      'Анна Иванова',
      'Борис Петров',
      'Дмитрий Смирнов',
      'Ελένη Παπαδοπούλου',
      '王伟',
      '李娜',
      '佐藤 花子',
      'たなか ゆき',
      '김민준',
      '이서연',
      'محمد علي',
    ];
    return [
      for (var i = 0; i < names.length; i++)
        PickerContact(
          id: 'intl-$i',
          displayName: names[i],
          phones: [
            ContactValue(
              '04${(10 + i).toString()} 555 ${(100 + i).toString()}',
              label: 'mobile',
              e164: toE164('04${10 + i} 555 ${100 + i}', region: 'AU'),
            ),
          ],
        ),
    ];
  }

  @visibleForTesting
  static String normalizeAscii(String s) =>
      normalize(s).replaceAll(RegExp(r'[^a-z]'), '');
}
