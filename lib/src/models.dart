import 'package:flutter/foundation.dart';

import 'text_utils.dart';

/// Whether the app can read the address book.
enum ContactsPermissionStatus {
  /// Full access.
  granted,

  /// iOS 18 and later: the user shared only some contacts with the app.
  limited,

  /// Not granted yet. The app may still ask.
  denied,

  /// Denied, and the system will not ask again. Only Settings can change it.
  permanentlyDenied,

  /// Blocked by parental controls or a device policy.
  restricted;

  /// True when contacts can be read, fully or in part.
  bool get canRead => this == granted || this == limited;
}

/// A phone number or email address with its label, such as "mobile" or "work".
@immutable
class ContactValue {
  const ContactValue(this.value, {this.label, this.e164});

  /// The value exactly as saved in the address book.
  final String value;
  final String? label;

  /// Phones only: the number in the standard international form (E.164),
  /// such as `+61412345678`. Local numbers get the device's country code.
  /// Null for emails, and for numbers that can't be put in that form, such
  /// as short codes.
  final String? e164;

  @override
  bool operator ==(Object other) =>
      other is ContactValue && other.value == value && other.label == label;

  @override
  int get hashCode => Object.hash(value, label);

  @override
  String toString() => label == null ? value : '$value ($label)';
}

/// A contact as shown in the picker.
@immutable
class PickerContact {
  PickerContact({
    required this.id,
    required String displayName,
    this.givenName,
    this.familyName,
    this.organization,
    this.phones = const [],
    this.emails = const [],
    this.hasThumbnail = false,
    this.sectionLabel,
    this.sortKey,
  }) : hasName = displayName.trim().isNotEmpty,
       displayName = _resolveName(displayName, organization, phones, emails);

  /// The platform's identifier for the contact.
  final String id;

  /// The name to show. Falls back to the organisation, then the first phone
  /// number or email, when the contact has no name.
  final String displayName;

  /// False when [displayName] is a fallback because the contact has no name.
  final bool hasName;

  final String? givenName;
  final String? familyName;
  final String? organization;
  final List<ContactValue> phones;
  final List<ContactValue> emails;

  /// Whether a photo can be loaded with [ContactsSource.getThumbnail].
  final bool hasThumbnail;

  /// The index letter the phone's own Contacts app files this contact under,
  /// such as "A", "Б", "ㄱ" or "あ". Null when the platform doesn't say; the
  /// picker then works it out from the name.
  final String? sectionLabel;

  /// Sorts contacts in the order the phone's Contacts app uses for the
  /// user's language. Compare with [String.compareTo]. Null when the platform
  /// doesn't say; the picker then sorts by name.
  final String? sortKey;

  /// Up to two initials for the avatar.
  String get initials => initialsOf(hasName ? displayName : '');

  static String _resolveName(
    String name,
    String? organization,
    List<ContactValue> phones,
    List<ContactValue> emails,
  ) {
    final trimmed = name.trim();
    if (trimmed.isNotEmpty) return trimmed;
    if (organization != null && organization.trim().isNotEmpty) {
      return organization.trim();
    }
    if (phones.isNotEmpty) return phones.first.value;
    if (emails.isNotEmpty) return emails.first.value;
    return '';
  }

  @override
  bool operator ==(Object other) => other is PickerContact && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'PickerContact($id, $displayName)';
}

/// A contact the user picked, with the phone number and email that go with it.
///
/// In [ContactSelectionMode.contact] these are the contact's first phone and
/// email. In the phone and email modes they are the value the user chose.
@immutable
class PickedContact {
  const PickedContact(this.contact, {this.phone, this.email});

  final PickerContact contact;
  final ContactValue? phone;
  final ContactValue? email;

  String get id => contact.id;
  String get displayName => contact.displayName;

  @override
  bool operator ==(Object other) =>
      other is PickedContact &&
      other.contact == contact &&
      other.phone == phone &&
      other.email == email;

  @override
  int get hashCode => Object.hash(contact, phone, email);

  @override
  String toString() =>
      'PickedContact(${contact.displayName}, phone: $phone, email: $email)';
}

/// What the user picks.
enum ContactSelectionMode {
  /// Whole contacts. Each result carries the contact's first phone and email.
  contact,

  /// One phone number per contact. Contacts without a number are hidden, and
  /// the user chooses when a contact has several.
  phone,

  /// One email address per contact. Contacts without an email are hidden, and
  /// the user chooses when a contact has several.
  email,
}

/// Which contacts to show.
enum ContactRequirement {
  /// Every contact.
  none,

  /// Only contacts with at least one phone number.
  phone,

  /// Only contacts with at least one email address.
  email,

  /// Only contacts with a phone number or an email address.
  phoneOrEmail,
}

/// How [MultiContactPicker.show] opens the picker.
enum PickerPresentation {
  /// A full-screen page with a close button.
  page,

  /// A dialog over the current screen.
  dialog,

  /// A tall modal bottom sheet.
  bottomSheet,
}

/// How [MultiContactPicker.show] lets the user pick.
enum ContactPickerMode {
  /// This package's own list, with search, an index and your styling. Needs
  /// contacts permission, which the picker asks for.
  inApp,

  /// The phone's own contact picker when it can pick several contacts, and
  /// the in-app list otherwise. Needs no permission when the phone's picker
  /// is used.
  ///
  /// iOS: always the phone's picker. Android 17 and later: the phone's
  /// picker. Older Android: the phone's picker only picks one contact, so
  /// this uses the in-app list unless `maxSelection` is 1.
  systemPreferred,

  /// Always the phone's own contact picker, so the app never asks for
  /// contacts permission. On Android 16 and earlier it picks one contact.
  /// Falls back to the in-app list only where the phone has no picker.
  system,
}

/// What the phone's own contact picker can do on this device.
enum SystemPickerSupport {
  /// It can return several contacts (iOS, Android 17 and later).
  multiple,

  /// It returns one contact (Android 16 and earlier).
  single,

  /// There is no system picker.
  unavailable,
}
