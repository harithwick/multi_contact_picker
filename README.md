# Multi Contact Picker

[![pub](https://img.shields.io/pub/v/multi_contact_picker?label=pub.dev)](https://pub.dev/packages/multi_contact_picker)
[![CI](https://github.com/agent44-ai/multi_contact_picker/actions/workflows/ci.yml/badge.svg)](https://github.com/agent44-ai/multi_contact_picker/actions/workflows/ci.yml)

<img src="https://raw.githubusercontent.com/agent44-ai/multi_contact_picker/main/doc/banner.png" alt="Multi Contact Picker: pick many contacts at once, with a picker that looks native on iOS and Android">

A Flutter contact picker that lets users select several contacts at once. It has search, an A–Z index and permission handling built in. It looks native on both platforms: Cupertino on iOS and Material 3 on Android.

### Picking

✅ **Many at once:** pick several contacts, or one phone number or email per contact

✅ **No contacts permission needed:** set `mode: ContactPickerMode.system` and the phone's own contact picker is used, so your app never asks for access

✅ **Add new contacts:** create someone without leaving the picker, using the phone's own new-contact screen (no write permission needed)

✅ **Search:** by name, number or email, ignoring accents

### Look and feel

✅ **Native look:** Cupertino on iOS, Material 3 on Android, light and dark

✅ **Customisable:** colours, text, avatars, headers, chips, buttons and rows

✅ **Local index letters:** in the user's language, including Chinese, Japanese, Korean and Cyrillic names, pinned while you scroll

✅ **Accessible:** screen readers, large text and reduced motion

### Under the hood

✅ **Cross-platform:** iOS and Android, with its own native code and no other plugins

✅ **International numbers:** each phone number in E.164 format (+61412345678) next to the number as saved

✅ **Permissions handled:** prompts, Settings and iOS limited access

<p>
  <img src="https://raw.githubusercontent.com/agent44-ai/multi_contact_picker/main/doc/screenshots/framed/ios_list.png" width="180" alt="iOS: contacts with a few selected">
  <img src="https://raw.githubusercontent.com/agent44-ai/multi_contact_picker/main/doc/screenshots/framed/android_list.png" width="180" alt="Android: contacts with a few selected">
  <img src="https://raw.githubusercontent.com/agent44-ai/multi_contact_picker/main/doc/screenshots/framed/ios_search.png" width="180" alt="iOS: searching contacts">
  <img src="https://raw.githubusercontent.com/agent44-ai/multi_contact_picker/main/doc/screenshots/framed/android_dark.png" width="180" alt="Android: dark mode">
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

Each phone number has `value`, as saved in the address book, and `e164`, the same number in international form such as `+61412345678`. Local numbers get the country code of the phone's region. `e164` is null for short codes such as 000.

## Without contacts permission

Pass `mode` to use the phone's own contact picker. The app then never asks for contacts permission.

```dart
final picked = await MultiContactPicker.show(
  context,
  mode: ContactPickerMode.systemPreferred,
);
```

| Mode | iOS | Android 17+ | Android 16 and earlier |
| --- | --- | --- | --- |
| `inApp` (default) | This package's list | This package's list | This package's list |
| `systemPreferred` | Phone's picker, several contacts | Phone's picker, several contacts | This package's list, or the phone's picker when `maxSelection` is 1 |
| `system` | Phone's picker, several contacts | Phone's picker, several contacts | Phone's picker, one contact |

The phone's picker has its own look, so `style`, `strings` and the builders don't apply to it. Results that fail `require` or `filter` are left out. Check `MultiContactPicker.systemPickerSupport()` to see what the device can do.

The plugin compiles against Android SDK 37 for Android 17's multi-select picker. Apps on `compileSdk` 34 to 36 still build and work, but the build prints a warning about it. Set `compileSdk = 37` in `android/app/build.gradle.kts` to silence it.

If your app only uses `system`, you can drop the contacts permission from your Android app with `<uses-permission android:name="android.permission.READ_CONTACTS" tools:node="remove" />` in its manifest. Keep `NSContactsUsageDescription` on iOS, because App Store checks look for it in any app that includes contacts code.

## Adding a new contact

Pass `showAddContact: true` to put a "New contact" row at the top of the list. When a search finds nobody, the picker also offers to add the search text as a new contact, filling in the number, email or name.

```dart
final picked = await MultiContactPicker.show(
  context,
  showAddContact: true,
  onContactCreated: (contact) => debugPrint('Added ${contact.displayName}'),
);
```

Both open the phone's own new-contact screen. The phone's Contacts app saves the contact, so your app needs no write permission. Afterwards the list reloads and the new contact is selected, unless the selection limit is reached or it fails `require` or `filter`. In single-select the new contact is picked straight away.

To open the screen without the picker, call `MultiContactPicker.createContact(name: ..., phone: ..., email: ...)`. It returns the saved contact, or null if the user cancelled. Some Android Contacts apps, such as Google Contacts, don't report which contact they saved; then the plugin looks for the contact added while the screen was open.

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

Replace any part, or switch it off:

| Option | What it does |
| --- | --- |
| `tileBuilder` | Replaces each row |
| `avatarBuilder`, `showAvatars` | Replaces or hides the photo and initials |
| `subtitleBuilder` | Sets the line under each name |
| `sectionHeaderBuilder`, `showSectionHeaders`, `pinnedHeaders` | Replaces, hides or unpins the section letters |
| `showAlphabetIndex`, `showSearch`, `showSelectAll`, `showSelectedChips` | Hides the index, search, Select all and chips |
| `chipBuilder` | Replaces the chips for picked contacts |
| `doneButtonBuilder` | Replaces the Done button |
| `emptyBuilder`, `permissionDeniedBuilder` | Replaces the empty and no-permission screens |
| `theme` | Colours, text styles and avatar shape for this picker |
| `tileExtent` | Row height |
| `hapticFeedback`, `confirmOnSingleSelect` | Turns off haptics, or waits for Done in single-select |
| `onSelectionChanged` | Hears about every change to the selection |
| `showAddContact`, `onContactCreated` | Adds a "New contact" row and hears about new contacts |

Text styles and avatar shape live on the theme:

```dart
MultiContactPicker.show(
  context,
  theme: MultiContactPickerTheme.material(Theme.of(context).colorScheme)
      .copyWith(
        nameStyle: const TextStyle(fontWeight: FontWeight.w600),
        avatarBorderRadius: BorderRadius.circular(8), // rounded squares
        avatarRadius: 22,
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

## Maintained by agent44

<a href="https://agent44.ai"><img src="https://raw.githubusercontent.com/agent44-ai/multi_contact_picker/main/doc/maintained-by-agent44.png" alt="Maintained by agent44. Proudly maintained by the team at agent44, AI agents that handle support inside your app."></a>

Proudly maintained by the team at [agent44](https://agent44.ai), AI agents that handle support inside your app.
