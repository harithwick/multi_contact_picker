import 'package:flutter/foundation.dart';

import 'models.dart';

/// Every piece of text the picker shows. Pass your own to translate or reword.
@immutable
class MultiContactPickerStrings {
  const MultiContactPickerStrings({
    this.title = 'Select contacts',
    this.searchHint = 'Search name, number or email',
    this.done = 'Done',
    this.selectAll = 'Select all',
    this.clear = 'Clear',
    this.close = 'Close',
    this.cancel = 'Cancel',
    this.cupertinoSelectAll = 'Select All',
    this.noContacts = 'No contacts to show',
    this.noResults = 'No matches',
    this.unnamed = 'No name',
    this.choosePhone = 'Choose a number',
    this.chooseEmail = 'Choose an email',
    this.limitedAccess = 'You shared only some of your contacts.',
    this.manageAccess = 'Add more',
    this.deniedTitle = 'Allow access to contacts',
    this.deniedMessage =
        'Contacts permission is needed so you can choose people from your address book.',
    this.permanentlyDeniedMessage =
        'Contacts access is turned off. You can turn it on in Settings.',
    this.restrictedMessage =
        'Contacts access is blocked on this device, for example by parental controls.',
    this.allowAccess = 'Allow access',
    this.openSettings = 'Open Settings',
    this.loadError = "Couldn't load your contacts.",
    this.retry = 'Try again',
    this.newContact = 'New contact',
    this.doneWithCount = _doneWithCount,
    this.maxReached = _maxReached,
    this.selectedCount = _selectedCount,
    this.doneWithLimit = _doneWithLimit,
    this.remove = _remove,
    this.addToContacts = _addToContacts,
  });

  final String title;
  final String searchHint;
  final String done;
  final String selectAll;
  final String clear;

  /// The tooltip on the Android close button.
  final String close;

  /// The iOS Cancel button, in the header and on the number chooser.
  final String cancel;

  /// "Select all" in iOS title case, for the iOS header.
  final String cupertinoSelectAll;
  final String noContacts;
  final String noResults;
  final String unnamed;
  final String choosePhone;
  final String chooseEmail;
  final String limitedAccess;
  final String manageAccess;
  final String deniedTitle;
  final String deniedMessage;
  final String permanentlyDeniedMessage;
  final String restrictedMessage;
  final String allowAccess;
  final String openSettings;
  final String loadError;
  final String retry;

  /// The row at the top of the list that opens the new-contact screen.
  final String newContact;

  /// The confirm button with a count, such as "Done (3)".
  final String Function(int count) doneWithCount;

  /// Shown when the user tries to pick more than the limit.
  final String Function(int max) maxReached;

  /// Read by screen readers, such as "3 selected".
  final String Function(int count) selectedCount;

  /// The confirm button when there is a limit, such as "Done (2 of 3)".
  final String Function(int count, int max) doneWithLimit;

  /// The tooltip on a chip's remove button, such as "Remove Ada".
  final String Function(String name) remove;

  /// The button under a search with no matches, such as
  /// 'Add "0412 345 678" to contacts'.
  final String Function(String query) addToContacts;

  /// The message for a permission state.
  String messageFor(ContactsPermissionStatus status) => switch (status) {
    ContactsPermissionStatus.permanentlyDenied => permanentlyDeniedMessage,
    ContactsPermissionStatus.restricted => restrictedMessage,
    _ => deniedMessage,
  };

  static String _doneWithCount(int count) => 'Done ($count)';
  static String _maxReached(int max) =>
      'You can select up to $max ${max == 1 ? 'contact' : 'contacts'}.';
  static String _selectedCount(int count) => '$count selected';
  static String _doneWithLimit(int count, int max) => 'Done ($count of $max)';
  static String _remove(String name) => 'Remove $name';
  static String _addToContacts(String query) => 'Add "$query" to contacts';
}
