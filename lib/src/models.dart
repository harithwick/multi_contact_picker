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
  const ContactValue(this.value, {this.label});

  final String value;
  final String? label;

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
