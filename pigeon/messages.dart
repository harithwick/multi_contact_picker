import 'package:pigeon/pigeon.dart';

// The interface between Dart and the native contacts code.
// After editing this file, run
//   dart run pigeon --input pigeon/messages.dart
// to regenerate the output files.

@ConfigurePigeon(
  PigeonOptions(
    dartPackageName: 'multi_contact_picker',
    dartOut: 'lib/src/platform/messages.g.dart',
    kotlinOut:
        'android/src/main/kotlin/com/harithwick/multi_contact_picker/Messages.g.kt',
    kotlinOptions: KotlinOptions(package: 'com.harithwick.multi_contact_picker'),
    swiftOut:
        'ios/multi_contact_picker/Sources/multi_contact_picker/Messages.g.swift',
  ),
)
enum PermissionStatusMessage {
  /// Full access to the address book.
  granted,

  /// iOS 18+: the user shared only some contacts.
  limited,

  /// Not granted yet, and the app may still ask.
  denied,

  /// Denied and the system will not show the prompt again.
  permanentlyDenied,

  /// Blocked by parental controls or device policy.
  restricted,
}

/// Whether the phone's own contact picker can be used without permission.
enum SystemPickerSupportMessage {
  /// It can return several contacts (iOS, Android 17 and later).
  multiple,

  /// It returns one contact at a time (Android 16 and older).
  single,

  /// There is no system picker.
  unavailable,
}

/// What the system picker asks the user to choose.
enum SystemPickerFieldMessage { contact, phone, email }

class LabeledValueMessage {
  LabeledValueMessage({required this.value, this.label, this.normalized});
  String value;
  String? label;

  /// Phones only: the number in E.164 form (+61412345678), when the platform
  /// knows it.
  String? normalized;
}

class ContactMessage {
  ContactMessage({
    required this.id,
    required this.displayName,
    required this.phones,
    required this.emails,
    required this.hasThumbnail,
  });
  String id;
  String displayName;
  String? givenName;
  String? familyName;
  String? organization;
  List<LabeledValueMessage> phones;
  List<LabeledValueMessage> emails;
  bool hasThumbnail;

  /// The index letter the phone's own Contacts app uses for this contact,
  /// such as "A", "Б" or "あ".
  String? sectionLabel;

  /// Sorts contacts in the phone's own order for the user's language.
  String? sortKey;
}

/// What to fill in on the phone's new-contact screen.
class NewContactMessage {
  NewContactMessage({this.name, this.phone, this.email});
  String? name;
  String? phone;
  String? email;
}

@HostApi()
abstract class ContactsHostApi {
  PermissionStatusMessage checkPermission();

  @async
  PermissionStatusMessage requestPermission();

  bool openSettings();

  /// Reads every contact the app can see, with names, phones and emails only.
  @async
  List<ContactMessage> getContacts();

  /// Reads one contact's thumbnail photo, or null when it has none.
  @async
  Uint8List? getThumbnail(String id);

  /// iOS 18+: shows the system picker that lets the user share more contacts
  /// with the app when access is limited. Returns false where unsupported.
  @async
  bool presentLimitedAccessPicker();

  /// Whether the phone's own picker is there and how many it can return.
  SystemPickerSupportMessage systemPickerSupport();

  /// Opens the phone's own contact picker. It needs no contacts permission.
  /// Returns null when the user cancels.
  @async
  List<ContactMessage>? pickWithSystemPicker(
    SystemPickerFieldMessage field,
    bool multiple,
    int limit,
  );

  /// Whether the phone can show its own new-contact screen.
  bool canCreateContact();

  /// Opens the phone's own new-contact screen, filled in from [prefill]. The
  /// Contacts app saves the contact, so no write permission is needed.
  /// Returns the saved contact, or null when the user cancels or the
  /// Contacts app doesn't say which contact it saved.
  @async
  ContactMessage? createContact(NewContactMessage prefill);

  /// The device's region as an ISO 3166 code such as "AU", used to put local
  /// phone numbers in international form.
  String? deviceRegion();
}
