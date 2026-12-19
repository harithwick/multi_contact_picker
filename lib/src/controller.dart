import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';

import 'models.dart';
import 'source.dart';
import 'text_utils.dart';

/// Where the picker is in loading contacts.
enum PickerLoadState {
  /// [MultiContactPickerController.load] has not been called yet.
  idle,

  /// Asking for permission or reading contacts.
  loading,

  /// Contacts are loaded.
  ready,

  /// The app can't read contacts. See
  /// [MultiContactPickerController.permissionStatus].
  permissionDenied,

  /// Reading contacts failed. See [MultiContactPickerController.error].
  error,
}

/// What happened when a contact was tapped.
enum ToggleResult {
  selected,
  unselected,

  /// Nothing changed because [MultiContactPickerController.maxSelection] was
  /// reached.
  limitReached,

  /// The contact has several phone numbers or emails, so the caller must ask
  /// which one, then call [MultiContactPickerController.select].
  needsChoice,
}

/// Holds the picker's contacts, search text and selection.
///
/// Create one to read or change the selection from outside the picker, or to
/// test it without a device. Dispose it when you created it.
class MultiContactPickerController extends ChangeNotifier {
  MultiContactPickerController({
    ContactsSource? source,
    this.selectionMode = ContactSelectionMode.contact,
    this.require = ContactRequirement.none,
    this.filter,
    this.maxSelection,
    this.minSelection = 1,
    Iterable<String> initiallySelected = const [],
  }) : assert(maxSelection == null || maxSelection > 0),
       assert(minSelection >= 0),
       source = source ?? DeviceContactsSource(),
       _initialIds = initiallySelected.toSet(),
       _hadInitialSelection = initiallySelected.isNotEmpty;

  final ContactsSource source;

  /// Whether the user picks contacts, phone numbers or emails.
  final ContactSelectionMode selectionMode;

  /// Hides contacts without a phone number or email.
  final ContactRequirement require;

  /// Return false to hide a contact.
  final bool Function(PickerContact contact)? filter;

  /// The most contacts that can be selected. Null means no limit. With 1, a
  /// tap replaces the current selection.
  final int? maxSelection;

  /// How many contacts must be selected before the user can confirm.
  final int minSelection;

  final Set<String> _initialIds;
  final bool _hadInitialSelection;

  PickerLoadState _state = PickerLoadState.idle;
  PickerLoadState get state => _state;

  ContactsPermissionStatus? _permissionStatus;

  /// The last permission state seen, or null before [load].
  ContactsPermissionStatus? get permissionStatus => _permissionStatus;

  /// True on iOS 18 and later when the user shared only some contacts.
  bool get isLimited => _permissionStatus == ContactsPermissionStatus.limited;

  Object? _error;
  Object? get error => _error;

  List<PickerContact> _contacts = const [];
  List<_Indexed> _indexed = const [];

  /// Every contact that passes the filters, sorted by name.
  List<PickerContact> get contacts => _contacts;

  Map<String, String> _sections = const {};

  /// The A-Z section header for [contact], or `#`.
  String sectionFor(PickerContact contact) => _sections[contact.id] ?? '#';

  String _query = '';
  String get query => _query;

  List<PickerContact>? _visible;

  /// The contacts that match [query].
  List<PickerContact> get visibleContacts => _visible ??= _search();

  final LinkedHashMap<String, PickedContact> _selected = LinkedHashMap();

  /// The picked contacts, in the order they were picked.
  List<PickedContact> get selected => List.unmodifiable(_selected.values);

  int get selectedCount => _selected.length;

  bool isSelected(String id) => _selected.containsKey(id);

  /// The picked entry for [id], or null.
  PickedContact? pickedFor(String id) => _selected[id];

  bool get canSelectMore =>
      maxSelection == null ||
      maxSelection == 1 ||
      _selected.length < maxSelection!;

  /// True when enough contacts are selected to confirm. When the picker
  /// opened with a selection, confirming an empty one is allowed too, so the
  /// user can remove everything they picked before.
  bool get canConfirm =>
      _selected.length >= minSelection ||
      (_hadInitialSelection && _selected.isEmpty);

  final Map<String, Future<Uint8List?>> _thumbnails = {};
  int _loadToken = 0;
  bool _disposed = false;

  /// Checks permission, asks for it when the app still may, then reads
  /// contacts. Pass `request: false` to only re-check, for example when the
  /// app returns from Settings.
  Future<void> load({bool request = true}) async {
    final token = ++_loadToken;
    _setState(PickerLoadState.loading);
    try {
      var status = await source.checkPermission();
      if (request && status == ContactsPermissionStatus.denied) {
        status = await source.requestPermission();
      }
      if (token != _loadToken || _disposed) return;
      _permissionStatus = status;
      if (!status.canRead) {
        _setState(PickerLoadState.permissionDenied);
        return;
      }
      final all = await source.getContacts();
      if (token != _loadToken || _disposed) return;
      _setContacts(all);
      _error = null;
      _setState(PickerLoadState.ready);
    } catch (e) {
      if (token != _loadToken || _disposed) return;
      _error = e;
      _setState(PickerLoadState.error);
    }
  }

  /// Shows the system permission prompt, then loads contacts if allowed.
  Future<void> requestPermission() => load();

  /// Opens this app's page in Settings.
  Future<bool> openSettings() => source.openSettings();

  /// iOS 18 and later: lets the user share more contacts, then reloads.
  Future<void> manageLimitedAccess() async {
    final shown = await source.presentLimitedAccessPicker();
    if (shown && !_disposed) await load(request: false);
  }

  void _setContacts(List<PickerContact> all) {
    bool keep(PickerContact c) {
      if (c.displayName.isEmpty) return false;
      final needs = switch (selectionMode) {
        ContactSelectionMode.phone => ContactRequirement.phone,
        ContactSelectionMode.email => ContactRequirement.email,
        ContactSelectionMode.contact => require,
      };
      final ok = switch (needs) {
        ContactRequirement.none => true,
        ContactRequirement.phone => c.phones.isNotEmpty,
        ContactRequirement.email => c.emails.isNotEmpty,
        ContactRequirement.phoneOrEmail =>
          c.phones.isNotEmpty || c.emails.isNotEmpty,
      };
      return ok && (filter?.call(c) ?? true);
    }

    final indexed = [
      for (final c in all)
        if (keep(c)) _Indexed(c),
    ]..sort(_Indexed.compare);
    _indexed = indexed;
    _sections = {for (final e in indexed) e.contact.id: e.section};
    _contacts = List.unmodifiable(indexed.map((e) => e.contact));
    _visible = null;

    // Keep selections that still exist, and apply the initial selection once.
    final byId = {for (final c in _contacts) c.id: c};
    _selected.removeWhere((id, _) => !byId.containsKey(id));
    for (final id in _initialIds) {
      if (maxSelection != null && _selected.length >= maxSelection!) break;
      final c = byId[id];
      if (c != null && !_selected.containsKey(id)) {
        _selected[id] = _defaultPick(c);
      }
    }
    _initialIds.clear();
  }

  /// Filters by name, email, or phone digits. Accents and case are ignored.
  void setQuery(String query) {
    if (query == _query) return;
    _query = query;
    _visible = null;
    _notify();
  }

  List<PickerContact> _search() {
    final q = normalize(_query.trim());
    if (q.isEmpty) return _contacts;
    final digits = digitsOf(q);
    final searchDigits = digits.length >= 3 && digits.length * 2 >= q.length;
    // "kat bel" finds "Kate Bell": every word must start a word of the name.
    final words = q.split(RegExp(r'\s+'));
    bool nameMatches(_Indexed e) =>
        e.name.contains(q) ||
        (words.length > 1 &&
            words.every((w) => e.nameWords.any((n) => n.startsWith(w))));
    return [
      for (final e in _indexed)
        if (nameMatches(e) ||
            e.emails.any((m) => m.contains(q)) ||
            (searchDigits && e.phoneDigits.any((p) => p.contains(digits))))
          e.contact,
    ];
  }

  /// Selects or unselects [contact].
  ///
  /// Returns [ToggleResult.needsChoice] when the contact has several values in
  /// the phone or email mode. Ask the user, then call [select].
  ToggleResult toggle(PickerContact contact) {
    if (_selected.containsKey(contact.id)) {
      _selected.remove(contact.id);
      _notify();
      return ToggleResult.unselected;
    }
    final options = choicesFor(contact);
    if (options.length > 1) return ToggleResult.needsChoice;
    return select(contact) ? ToggleResult.selected : ToggleResult.limitReached;
  }

  /// The values the user must choose between in the phone or email mode.
  List<ContactValue> choicesFor(PickerContact contact) =>
      switch (selectionMode) {
        ContactSelectionMode.contact => const [],
        ContactSelectionMode.phone => contact.phones,
        ContactSelectionMode.email => contact.emails,
      };

  /// Selects [contact], optionally with a chosen [value]. Returns false when
  /// [maxSelection] is reached.
  bool select(PickerContact contact, {ContactValue? value}) {
    if (maxSelection == 1) {
      _selected.clear();
    } else if (!_selected.containsKey(contact.id) && !canSelectMore) {
      return false;
    }
    _selected[contact.id] = _pick(contact, value);
    _notify();
    return true;
  }

  void deselect(String id) {
    if (_selected.remove(id) != null) _notify();
  }

  /// Selects the visible contacts, up to [maxSelection]. Contacts that need a
  /// choice get their first phone number or email.
  void selectAll() {
    for (final c in visibleContacts) {
      if (_selected.containsKey(c.id)) continue;
      if (maxSelection != null && _selected.length >= maxSelection!) break;
      _selected[c.id] = _defaultPick(c);
    }
    _notify();
  }

  void clearSelection() {
    if (_selected.isEmpty) return;
    _selected.clear();
    _notify();
  }

  PickedContact _defaultPick(PickerContact c) => _pick(c, null);

  PickedContact _pick(PickerContact c, ContactValue? value) =>
      switch (selectionMode) {
        ContactSelectionMode.phone => PickedContact(
          c,
          phone: value ?? c.phones.firstOrNull,
          email: c.emails.firstOrNull,
        ),
        ContactSelectionMode.email => PickedContact(
          c,
          phone: c.phones.firstOrNull,
          email: value ?? c.emails.firstOrNull,
        ),
        ContactSelectionMode.contact => PickedContact(
          c,
          phone: c.phones.firstOrNull,
          email: c.emails.firstOrNull,
        ),
      };

  /// The contact's photo, loaded once and cached.
  Future<Uint8List?> thumbnail(PickerContact contact) {
    if (!contact.hasThumbnail) return Future.value();
    return _thumbnails.putIfAbsent(
      contact.id,
      () => source.getThumbnail(contact.id).catchError((_) => null),
    );
  }

  void _setState(PickerLoadState state) {
    _state = state;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// A contact with its search and sort keys worked out once.
class _Indexed {
  _Indexed(this.contact)
    : name = normalize(withoutHonorifics(contact.displayName)),
      nameWords = normalize(contact.displayName).split(RegExp(r'\s+')),
      section = !contact.hasName
          ? '#'
          : (contact.sectionLabel?.trim().isNotEmpty ?? false)
          ? contact.sectionLabel!.trim()
          : sectionOf(withoutHonorifics(contact.displayName)),
      emails = [for (final e in contact.emails) normalize(e.value)],
      phoneDigits = [for (final p in contact.phones) digitsOf(p.value)];

  final PickerContact contact;
  final String name;
  final List<String> nameWords;
  final String section;
  final List<String> emails;
  final List<String> phoneDigits;

  static int compare(_Indexed a, _Indexed b) {
    // Contacts without a name go last, under "#".
    final aHash = a.section == '#', bHash = b.section == '#';
    if (aHash != bHash) return aHash ? 1 : -1;
    // The phone's own order, for the user's language, when it gives one.
    final aKey = a.contact.sortKey, bKey = b.contact.sortKey;
    if (aKey != null && bKey != null) {
      final byKey = aKey.compareTo(bKey);
      if (byKey != 0) return byKey;
    } else {
      final bySection = compareSections(a.section, b.section);
      if (bySection != 0) return bySection;
    }
    final byName = a.name.compareTo(b.name);
    return byName != 0 ? byName : a.contact.id.compareTo(b.contact.id);
  }
}
