# Multi Contact Picker

[![pub](https://img.shields.io/pub/v/multi_contact_picker?label=pub.dev)](https://pub.dev/packages/multi_contact_picker)
[![CI](https://github.com/harithwick/multi_contact_picker/actions/workflows/ci.yml/badge.svg)](https://github.com/harithwick/multi_contact_picker/actions/workflows/ci.yml)

A Flutter contact picker that lets users select several contacts at once. It has search, an A–Z index and permission handling built in. It looks native on both platforms: Cupertino on iOS and Material 3 on Android.

<p>
  <img src="https://raw.githubusercontent.com/harithwick/multi_contact_picker/main/doc/screenshots/ios_list.png" width="200" alt="iOS: contacts with a few selected">
  <img src="https://raw.githubusercontent.com/harithwick/multi_contact_picker/main/doc/screenshots/android_list.png" width="200" alt="Android: contacts with a few selected">
  <img src="https://raw.githubusercontent.com/harithwick/multi_contact_picker/main/doc/screenshots/ios_search.png" width="200" alt="iOS: searching contacts">
  <img src="https://raw.githubusercontent.com/harithwick/multi_contact_picker/main/doc/screenshots/android_dark.png" width="200" alt="Android: dark mode">
</p>

## Install

```sh
flutter pub add multi_contact_picker
```

**iOS:** add a reason for contacts access to `ios/Runner/Info.plist`:

```xml
<key>NSContactsUsageDescription</key>
<string>Choose friends to invite from your contacts.</string>
```

**Android:** nothing to add. The plugin adds the `READ_CONTACTS` permission itself.

## Usage

```dart
final picked = await MultiContactPicker.show(context);

if (picked != null) {
  for (final contact in picked) {
    print('${contact.displayName}: ${contact.phone?.value}');
  }
}
```

`picked` is null if the user closed the picker. The picker asks for permission when it opens. If the user said no for good, it shows a button to open Settings.

## Look and colours

The picker follows the platform by default. Pass `style: PickerStyle.material` or `PickerStyle.cupertino` to use one look everywhere.

Colours come from your app's theme. Android uses your `ColorScheme`. iOS uses your Cupertino primary colour, or a brighter version of your Material primary, on Apple's grey list colours. To set every colour yourself, add a `MultiContactPickerTheme` to your theme:

```dart
ThemeData(
  extensions: [
    MultiContactPickerTheme.cupertino(
      brightness: Brightness.light,
      accent: Colors.teal,
    ),
  ],
)
```

## Customisation

```dart
final picked = await MultiContactPicker.show(
  context,
  presentation: PickerPresentation.bottomSheet, // or page, dialog
  selectionMode: ContactSelectionMode.phone,    // pick one number per contact
  maxSelection: 5,
  initiallySelected: previous.map((c) => c.id),
  strings: const MultiContactPickerStrings(title: 'Invite friends'),
  tileBuilder: (context, contact, selected, toggle) => ListTile(
    title: Text(contact.displayName),
    trailing: Icon(selected ? Icons.check_circle : Icons.circle_outlined),
    onTap: toggle,
  ),
);
```

Every option is documented in the [API reference](https://pub.dev/documentation/multi_contact_picker/latest/). Two worth knowing:

- **Simulators and tests:** pass `source: FakeContactsSource.generated(100)` to show made-up contacts without any permission prompt.
- **Apps on `material_ui`:** the picker uses `package:flutter/material.dart`. Add Flutter's `MaterialUiCompatibilityBridge` in `MaterialApp.builder` so it picks up your theme, and wrap a custom `tileBuilder` row in `Material(type: MaterialType.transparency)`, as the [example app](example/lib/main.dart) does.
- **iOS Settings:** iOS restarts your app when the user changes contacts access in Settings. That's normal, and the picker loads with the new access next time it opens.

## Migrating from 1.x

- The result is now a `List<PickedContact>`. Use `contact.displayName`, `contact.phone`, `contact.email`, or `contact.contact` for every number and email.
- Replace `contactBuilder` with `tileBuilder`, and call `toggle` when the row is tapped.
- Replace `error` with `permissionDeniedBuilder`, and `emptyState` with `emptyBuilder`.
- Remove `contacts_service` and `permission_handler` if nothing else in your app uses them. Android no longer needs `WRITE_CONTACTS`.
