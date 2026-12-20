# Changelog

## 2.3.4

- README: "Maintained by agent44" footer image. No code changes.

## 2.3.3

- README: smaller screenshots so all four fit in one row on pub.dev. No code changes.
- Android frames get a lighter metal rim so the dark-mode shot shows its outline.

## 2.3.2

- README: a short "Maintained by agent44" section. No code changes.

## 2.3.1

**Changed**
- The README screenshots now sit in iPhone and Android phone frames.

## 2.3.0

**New**
- `showAddContact` puts a "New contact" row at the top of the list. When a search finds nobody, an "Add to contacts" button fills in the search text as the number, email or name. Both open the phone's own new-contact screen, then reload and select the new contact. `onContactCreated` reports it.
- `MultiContactPicker.createContact()` opens the new-contact screen on its own.
- `ContactsSource.createContact()` and `canCreateContact()`. `FakeContactsSource` simulates them, with `createResult`, `canCreate` and `lastPrefill`.
- `MultiContactPickerStrings.newContact` and `addToContacts`.

The phone's Contacts app saves new contacts, so no write permission is needed. On Android, when the Contacts app (such as Google Contacts) doesn't say which contact it saved, the plugin finds the contact added while the screen was open, so it is still selected.

**Changed**
- The repository moved to [agent44-ai/multi_contact_picker](https://github.com/agent44-ai/multi_contact_picker). Links in the README and pubspec point there.
- The README's feature list is grouped under headings so it's easier to scan.

## 2.2.0

**New**
- No-permission mode: `mode: ContactPickerMode.system` or `systemPreferred` opens the phone's own contact picker, which needs no contacts permission. It picks several contacts on iOS and Android 17, and one on older Android. `MultiContactPicker.pickWithSystemPicker()` and `systemPickerSupport()` are there for direct use.
- Index letters and order now come from the phone, so Chinese, Japanese, Korean and Cyrillic names sit under the same letters as in the Contacts app. Without platform letters, Cyrillic, Greek and Korean names get their own sections instead of `#`.
- `ContactValue.e164`: each phone number in international form, next to the number as saved. `toE164()` is exported for your own numbers.
- Customisation: `theme`, `sectionHeaderBuilder`, `avatarBuilder`, `subtitleBuilder`, `chipBuilder`, `doneButtonBuilder`, `onSelectionChanged`, `showSectionHeaders`, `pinnedHeaders`, `showAvatars`, `hapticFeedback` and `confirmOnSingleSelect`. `show()` takes them too, plus `tileExtent`, `showSelectAll` and `emptyBuilder`.
- `MultiContactPickerTheme` gains `nameStyle`, `subtitleStyle`, `sectionStyle`, `avatarRadius` and `avatarBorderRadius`.
- `PickerContact.sectionLabel` and `sortKey`.
- `FakeContactsSource` simulates the system picker and has `international()` sample names.

**Changed**
- The Android plugin compiles against SDK 37 for the Android 17 contact picker. Apps on `compileSdk` 34 to 36 still build, with a warning; set `compileSdk = 37` to silence it.

## 2.1.0

A rewrite. See "Migrating from 1.x" in the README.

**Breaking**
- The package is now a plugin with its own Android (Kotlin) and iOS (Swift) code. `contacts_service` and `permission_handler` are no longer dependencies.
- The picker returns `List<PickedContact>` instead of `contacts_service`'s `Contact`.
- `error` now receives a `ContactsPermissionStatus`. It, `contactBuilder` and `emptyState` are deprecated in favour of `permissionDeniedBuilder`, `tileBuilder` and `emptyBuilder`.
- Requires Flutter 3.38, Android API 24 and iOS 15.
- Android apps no longer need `WRITE_CONTACTS`. `READ_CONTACTS` is added by the plugin.

**Fixed**
- The close button now closes the picker.
- Custom rows can select contacts: `tileBuilder` passes a `toggle` callback, and `contactBuilder` rows are tappable.
- No more crash on launch with Flutter's UIScene app lifecycle on iOS.
- Permanently denied permission shows an Open Settings button, and the picker re-checks when the app returns.
- Load errors show a retry button instead of an endless spinner.
- Initials no longer crash on names with double spaces, skip titles such as "Dr.", and use one character for CJK names. Titles don't decide where a name sorts.
- Sorting ignores case and accents. Contacts without a name are kept, under `#`.

**New**
- Native look on each platform: Cupertino on iOS (check circles, iOS search field with Cancel, capsule chips, action sheet for numbers, a toast and haptic at the limit) and Material 3 on Android. Choose one look everywhere with `style`.
- `MultiContactPickerTheme`, a theme extension for every colour. Avatars use six fixed colours picked by a stable hash of the name.
- Sticky section headers. On phones in landscape the search field moves into the header so more rows fit.
- `MultiContactPicker.show()` opens the picker as a page, dialog or bottom sheet and returns the result.
- Search by name, number or email, ignoring accents.
- A-Z section headers and a scrubbable index.
- `maxSelection`, `minSelection`, `initiallySelected` and a single-select mode.
- Pick a specific phone number or email with `selectionMode`.
- `require` and `filter` to hide contacts.
- Select all, clear, and removable chips for picked contacts.
- iOS 18 limited contacts access, with a banner to share more contacts.
- Photos load lazily, with coloured initials as the fallback.
- Follows the app theme, including dark mode and large text, with screen reader labels.
- All text can be changed through `MultiContactPickerStrings`.
- `MultiContactPickerController` to read or drive the selection.
- `FakeContactsSource` for tests, simulators and demos.

## 1.1.6

Fixed padding of the top close button
contactBuilder how has a selected callback to indicate if a contact has been selected 
Updated example repo to include an a advanced usage example

## 1.1.5

Added example

## 1.1.2

Adding comments

## 1.1.1

Refactoring
Adding empty state when no contacts are available to select from

## 1.1.0

Making the widget more customisable

## 1.0.0

Initial release of plugin
