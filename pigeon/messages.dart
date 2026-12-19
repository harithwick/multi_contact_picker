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

class LabeledValueMessage {
  LabeledValueMessage({required this.value, this.label});
  String value;
  String? label;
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
}
