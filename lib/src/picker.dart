// Flutter 3.47 moved Material and Cupertino into their own packages. This
// package keeps importing the SDK libraries so it works on Flutter 3.38 and
// later.
// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import 'controller.dart';
import 'models.dart';
import 'source.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets/alphabet_index.dart';
import 'widgets/contact_tile.dart';
import 'widgets/parts.dart';
import 'widgets/permission_view.dart';
import 'widgets/scope.dart';

/// Builds a custom row. Call [toggle] when the row is tapped.
typedef ContactTileBuilder =
    Widget Function(
      BuildContext context,
      PickerContact contact,
      bool selected,
      VoidCallback toggle,
    );

/// Builds the view shown when contacts can't be read. [request] shows the
/// system prompt again where allowed; [openSettings] opens the app's Settings.
/// Builds a section letter row, such as "A". Used for the pinned letter too.
typedef SectionHeaderBuilder =
    Widget Function(BuildContext context, String letter);

/// Builds the picture at the start of a row.
typedef ContactAvatarBuilder =
    Widget Function(BuildContext context, PickerContact contact);

/// The line under a contact's name. [picked] is the selection for the
/// contact, if it is selected. Return null for no second line.
typedef ContactSubtitleBuilder =
    String? Function(PickerContact contact, PickedContact? picked);

/// Builds a chip for a picked contact. Call [remove] to deselect it.
typedef SelectionChipBuilder =
    Widget Function(
      BuildContext context,
      PickedContact picked,
      VoidCallback remove,
    );

/// Builds the confirm button at the bottom. [onConfirm] is null while too few
/// contacts are picked.
typedef DoneButtonBuilder =
    Widget Function(BuildContext context, int count, VoidCallback? onConfirm);

typedef PermissionDeniedBuilder =
    Widget Function(
      BuildContext context,
      ContactsPermissionStatus status,
      VoidCallback request,
      VoidCallback openSettings,
    );

/// A screen for picking several contacts.
///
/// Open it with [MultiContactPicker.show], which returns the picked contacts,
/// or null if the user closed it. You can also push or embed it yourself: it
/// pops the route with a `List<PickedContact>` unless [onConfirm] is set.
class MultiContactPicker extends StatefulWidget {
  const MultiContactPicker({
    super.key,
    this.controller,
    this.source,
    this.style = PickerStyle.adaptive,
    this.selectionMode = ContactSelectionMode.contact,
    this.require = ContactRequirement.none,
    this.filter,
    this.maxSelection,
    this.minSelection = 1,
    this.initiallySelected = const [],
    this.showSearch = true,
    this.showAlphabetIndex = true,
    this.showSelectedChips = true,
    this.showSelectAll = true,
    this.strings = const MultiContactPickerStrings(),
    this.tileBuilder,
    this.tileExtent,
    this.permissionDeniedBuilder,
    this.onConfirm,
    this.onCancel,
    this.appBar,
    this.leadingAvatarColor,
    this.loader,
    this.floatingActionButton,
    @Deprecated('Use tileBuilder, which also passes a toggle callback.')
    this.contactBuilder,
    @Deprecated('Use permissionDeniedBuilder.') this.error,
    @Deprecated('Use strings.noContacts, or emptyBuilder.') this.emptyState,
    this.emptyBuilder,
    this.theme,
    this.showSectionHeaders,
    this.pinnedHeaders = true,
    this.showAvatars = true,
    this.hapticFeedback = true,
    this.confirmOnSingleSelect = true,
    this.sectionHeaderBuilder,
    this.avatarBuilder,
    this.subtitleBuilder,
    this.chipBuilder,
    this.doneButtonBuilder,
    this.onSelectionChanged,
    this.showAddContact = false,
    this.onContactCreated,
  });

  /// Holds contacts and selection. One is created when null; the options
  /// below that also exist on the controller are then used to create it.
  final MultiContactPickerController? controller;

  /// Where contacts come from. Defaults to the device address book. Use
  /// [FakeContactsSource] for tests, simulators and demos.
  final ContactsSource? source;

  /// Cupertino on iOS and Material 3 on Android by default. Colours come from
  /// the app's theme; see [MultiContactPickerTheme].
  final PickerStyle style;

  final ContactSelectionMode selectionMode;
  final ContactRequirement require;
  final bool Function(PickerContact contact)? filter;

  /// The most contacts that can be picked. With 1, the picker works as a
  /// single-select list.
  final int? maxSelection;

  /// How many must be picked before the confirm button is enabled.
  final int minSelection;

  /// Contact ids to show as selected when the picker opens.
  final Iterable<String> initiallySelected;

  final bool showSearch;
  final bool showAlphabetIndex;

  /// Shows the picked contacts as removable chips above the list.
  final bool showSelectedChips;

  /// Shows "Select all" and "Clear" in the app bar. Hidden when
  /// [maxSelection] is set.
  final bool showSelectAll;

  final MultiContactPickerStrings strings;

  /// Replaces the default row.
  final ContactTileBuilder? tileBuilder;

  /// The height of each row before text scaling: 60 on iOS and 72 on Android
  /// by default. Rows have a fixed height so the A-Z index can jump straight
  /// to a letter on long lists.
  final double? tileExtent;

  final PermissionDeniedBuilder? permissionDeniedBuilder;

  /// Called with the picked contacts instead of popping the route.
  final ValueChanged<List<PickedContact>>? onConfirm;

  /// Called by the close button instead of popping the route.
  final VoidCallback? onCancel;

  /// Replaces the default app bar.
  final PreferredSizeWidget? appBar;

  /// The background of the initials avatar. By default each contact gets a
  /// colour from its name.
  final Color? leadingAvatarColor;

  /// Shown while contacts load.
  final Widget? loader;

  /// Replaces the bottom confirm button with a floating one. Tapping it
  /// confirms the selection.
  final Widget? floatingActionButton;

  final Widget Function(
    BuildContext context,
    PickerContact contact,
    bool selected,
  )?
  contactBuilder;

  final Widget Function(ContactsPermissionStatus status)? error;
  final Widget? emptyState;

  /// Shown when there are no contacts, or none match the search.
  final Widget Function(BuildContext context, String query)? emptyBuilder;

  /// Colours, text styles and avatar shape for this picker. When null they
  /// come from a [MultiContactPickerTheme] in the app's theme, or from the
  /// app's colours. Start from [MultiContactPickerTheme.material] or
  /// [MultiContactPickerTheme.cupertino] and use `copyWith` to change a few.
  final MultiContactPickerTheme? theme;

  /// Shows a letter row at the start of each section. Follows
  /// [showAlphabetIndex] when null.
  final bool? showSectionHeaders;

  /// Keeps the current section's letter pinned at the top while scrolling.
  final bool pinnedHeaders;

  /// Shows the photo or initials at the start of each row.
  final bool showAvatars;

  /// iOS: light taps when picking and on the A-Z index.
  final bool hapticFeedback;

  /// With [maxSelection] 1, picking a contact closes the picker straight
  /// away. Set false to wait for the Done button.
  final bool confirmOnSingleSelect;

  /// Replaces the section letter rows and the pinned letter.
  final SectionHeaderBuilder? sectionHeaderBuilder;

  /// Replaces the photo or initials at the start of each default row.
  final ContactAvatarBuilder? avatarBuilder;

  /// Replaces the line under each name in the default row.
  final ContactSubtitleBuilder? subtitleBuilder;

  /// Replaces the chips for picked contacts.
  final SelectionChipBuilder? chipBuilder;

  /// Replaces the Done button at the bottom.
  final DoneButtonBuilder? doneButtonBuilder;

  /// Called whenever the selection changes.
  final ValueChanged<List<PickedContact>>? onSelectionChanged;

  /// Shows a "New contact" row at the top of the list, and an "Add to
  /// contacts" button when a search finds nobody. Both open the phone's own
  /// new-contact screen; the search text fills in the name, number or email.
  /// The new contact is then selected. The phone's Contacts app saves the
  /// contact, so no write permission is needed.
  final bool showAddContact;

  /// Called after the user saves a new contact from the picker.
  final ValueChanged<PickerContact>? onContactCreated;

  /// Opens the picker and returns the picked contacts, or null if the user
  /// closed it.
  ///
  /// [mode] chooses between this package's list and the phone's own contact
  /// picker, which needs no contacts permission. See [ContactPickerMode].
  /// The phone's picker ignores [presentation], [style], [strings] and the
  /// builders, and contacts it returns that fail [require] or [filter] are
  /// left out of the result.
  static Future<List<PickedContact>?> show(
    BuildContext context, {
    ContactPickerMode mode = ContactPickerMode.inApp,
    PickerPresentation presentation = PickerPresentation.page,
    PickerStyle style = PickerStyle.adaptive,
    ContactsSource? source,
    ContactSelectionMode selectionMode = ContactSelectionMode.contact,
    ContactRequirement require = ContactRequirement.none,
    bool Function(PickerContact contact)? filter,
    int? maxSelection,
    int minSelection = 1,
    Iterable<String> initiallySelected = const [],
    bool showSearch = true,
    bool showAlphabetIndex = true,
    bool showSelectedChips = true,
    MultiContactPickerStrings strings = const MultiContactPickerStrings(),
    ContactTileBuilder? tileBuilder,
    PermissionDeniedBuilder? permissionDeniedBuilder,
    MultiContactPickerTheme? theme,
    double? tileExtent,
    bool showSelectAll = true,
    bool? showSectionHeaders,
    bool pinnedHeaders = true,
    bool showAvatars = true,
    bool hapticFeedback = true,
    bool confirmOnSingleSelect = true,
    SectionHeaderBuilder? sectionHeaderBuilder,
    ContactAvatarBuilder? avatarBuilder,
    ContactSubtitleBuilder? subtitleBuilder,
    SelectionChipBuilder? chipBuilder,
    DoneButtonBuilder? doneButtonBuilder,
    Widget Function(BuildContext context, String query)? emptyBuilder,
    ValueChanged<List<PickedContact>>? onSelectionChanged,
    bool showAddContact = false,
    ValueChanged<PickerContact>? onContactCreated,
  }) async {
    if (mode != ContactPickerMode.inApp) {
      final contacts = source ?? DeviceContactsSource();
      final support = await contacts.systemPickerSupport();
      final useSystem = switch (support) {
        SystemPickerSupport.multiple => true,
        SystemPickerSupport.single =>
          mode == ContactPickerMode.system || maxSelection == 1,
        SystemPickerSupport.unavailable => false,
      };
      if (useSystem) {
        return pickWithSystemPicker(
          source: contacts,
          selectionMode: selectionMode,
          require: require,
          filter: filter,
          maxSelection: support == SystemPickerSupport.single
              ? 1
              : maxSelection,
        );
      }
      if (!context.mounted) return null;
    }
    final picker = MultiContactPicker(
      source: source,
      style: style,
      selectionMode: selectionMode,
      require: require,
      filter: filter,
      maxSelection: maxSelection,
      minSelection: minSelection,
      initiallySelected: initiallySelected,
      showSearch: showSearch,
      showAlphabetIndex: showAlphabetIndex,
      showSelectedChips: showSelectedChips,
      strings: strings,
      tileBuilder: tileBuilder,
      permissionDeniedBuilder: permissionDeniedBuilder,
      theme: theme,
      tileExtent: tileExtent,
      showSelectAll: showSelectAll,
      showSectionHeaders: showSectionHeaders,
      pinnedHeaders: pinnedHeaders,
      showAvatars: showAvatars,
      hapticFeedback: hapticFeedback,
      confirmOnSingleSelect: confirmOnSingleSelect,
      sectionHeaderBuilder: sectionHeaderBuilder,
      avatarBuilder: avatarBuilder,
      subtitleBuilder: subtitleBuilder,
      chipBuilder: chipBuilder,
      doneButtonBuilder: doneButtonBuilder,
      emptyBuilder: emptyBuilder,
      onSelectionChanged: onSelectionChanged,
      showAddContact: showAddContact,
      onContactCreated: onContactCreated,
    );
    if (style.isCupertino(context)) {
      final wide = MediaQuery.sizeOf(context).shortestSide >= 600;
      return switch (presentation) {
        PickerPresentation.page => Navigator.of(context).push(
          CupertinoPageRoute<List<PickedContact>>(
            fullscreenDialog: true,
            builder: (_) => picker,
          ),
        ),
        // iPad gets a form sheet; an iPhone has no room for a dialog.
        PickerPresentation.dialog when wide => _dialog(context, picker, 12),
        PickerPresentation.dialog || PickerPresentation.bottomSheet =>
          showCupertinoSheet<List<PickedContact>>(
            context: context,
            builder: (_) => picker,
          ),
      };
    }
    return switch (presentation) {
      PickerPresentation.page => Navigator.of(context).push(
        MaterialPageRoute<List<PickedContact>>(
          fullscreenDialog: true,
          builder: (_) => picker,
        ),
      ),
      PickerPresentation.dialog => _dialog(context, picker, 28),
      PickerPresentation.bottomSheet =>
        showModalBottomSheet<List<PickedContact>>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          showDragHandle: true,
          clipBehavior: Clip.antiAlias,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          builder: (_) =>
              FractionallySizedBox(heightFactor: 0.92, child: picker),
        ),
    };
  }

  /// What the phone's own contact picker can do on this device. Use it to
  /// decide whether [ContactPickerMode.system] picks one contact or several.
  static Future<SystemPickerSupport> systemPickerSupport({
    ContactsSource? source,
  }) => (source ?? DeviceContactsSource()).systemPickerSupport();

  /// Opens the phone's own new-contact screen, filled in with [name],
  /// [phone] and [email], without showing the picker. Returns the saved
  /// contact, or null when the user cancels.
  ///
  /// The phone's Contacts app saves the contact, so no write permission is
  /// needed, but the app must be able to read contacts to get it back. When
  /// an Android Contacts app (such as Google Contacts) doesn't report what it
  /// saved, the plugin looks for the contact added while the screen was open.
  static Future<PickerContact?> createContact({
    String? name,
    String? phone,
    String? email,
    ContactsSource? source,
  }) => (source ?? DeviceContactsSource()).createContact(
    name: name,
    phone: phone,
    email: email,
  );

  /// Opens the phone's own contact picker straight away. It needs no
  /// contacts permission. Returns null when the user cancels, or when no
  /// contact they chose passes [require] and [filter].
  ///
  /// In [ContactSelectionMode.phone] and [ContactSelectionMode.email] each
  /// result carries the value the user tapped, or the contact's first one
  /// when the picker returned whole contacts.
  static Future<List<PickedContact>?> pickWithSystemPicker({
    ContactsSource? source,
    ContactSelectionMode selectionMode = ContactSelectionMode.contact,
    ContactRequirement require = ContactRequirement.none,
    bool Function(PickerContact contact)? filter,
    int? maxSelection,
  }) async {
    final contacts = source ?? DeviceContactsSource();
    final picked = await contacts.pickWithSystemPicker(
      mode: selectionMode,
      multiple: maxSelection != 1,
      limit: maxSelection ?? 0,
    );
    if (picked == null) return null;
    final needs = switch (selectionMode) {
      ContactSelectionMode.phone => ContactRequirement.phone,
      ContactSelectionMode.email => ContactRequirement.email,
      ContactSelectionMode.contact => require,
    };
    bool keep(PickerContact c) {
      final ok = switch (needs) {
        ContactRequirement.none => true,
        ContactRequirement.phone => c.phones.isNotEmpty,
        ContactRequirement.email => c.emails.isNotEmpty,
        ContactRequirement.phoneOrEmail =>
          c.phones.isNotEmpty || c.emails.isNotEmpty,
      };
      return ok && (filter?.call(c) ?? true);
    }

    final result = [
      for (final c in picked.where(keep))
        PickedContact(
          c,
          phone: c.phones.firstOrNull,
          email: c.emails.firstOrNull,
        ),
    ];
    if (maxSelection != null && result.length > maxSelection) {
      result.removeRange(maxSelection, result.length);
    }
    return result.isEmpty ? null : result;
  }

  static Future<List<PickedContact>?> _dialog(
    BuildContext context,
    Widget picker,
    double radius,
  ) {
    return showDialog<List<PickedContact>>(
      context: context,
      builder: (_) => Dialog(
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
        ),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 720),
          child: picker,
        ),
      ),
    );
  }

  @override
  State<MultiContactPicker> createState() => _MultiContactPickerState();
}

class _MultiContactPickerState extends State<MultiContactPicker>
    with WidgetsBindingObserver {
  late MultiContactPickerController _controller;
  bool _ownsController = false;
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();

  /// Rows in display order: a section letter (String) or a contact.
  List<Object> _rows = const [];

  /// The first row of each letter, for the A-Z index.
  Map<String, int> _letterRow = const {};

  /// Every section's letter and first row, in order. A letter can start two
  /// sections: Android files both emoji (first) and, in some languages,
  /// Chinese and Japanese names (last) under "…".
  List<(String, int)> _sectionRows = const [];
  List<PickerContact>? _rowsFor;

  /// The limit notice on screen, if any.
  String? _notice;
  Timer? _noticeTimer;

  /// iOS: the header shows a hairline once the list scrolls under it.
  bool _scrolled = false;

  bool _cupertino = false;
  late MultiContactPickerTheme _colors;

  /// The selection last reported to [MultiContactPicker.onSelectionChanged].
  List<PickedContact> _reported = const [];

  /// Whether the phone can show its new-contact screen.
  bool _canCreate = false;

  /// The new-contact screen is open.
  bool _creating = false;

  /// Whether [_rows] starts with the "New contact" row.
  bool _rowsHaveNew = false;

  MultiContactPickerStrings get _s => widget.strings;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scrollController.addListener(_onScroll);
    _attach();
  }

  void _attach() {
    if (widget.controller != null) {
      _controller = widget.controller!;
      _ownsController = false;
    } else {
      _controller = MultiContactPickerController(
        source: widget.source,
        selectionMode: widget.selectionMode,
        require: widget.require,
        filter: widget.filter,
        maxSelection: widget.maxSelection,
        minSelection: widget.minSelection,
        initiallySelected: widget.initiallySelected,
      );
      _ownsController = true;
    }
    _controller.addListener(_changed);
    _reported = _controller.selected;
    if (_controller.state == PickerLoadState.idle) _controller.load();
    _searchController.text = _controller.query;
    _checkCanCreate();
  }

  Future<void> _checkCanCreate() async {
    if (!widget.showAddContact) return;
    bool can;
    try {
      can = await _controller.source.canCreateContact();
    } catch (_) {
      can = false;
    }
    if (mounted && can != _canCreate) setState(() => _canCreate = can);
  }

  @override
  void didUpdateWidget(MultiContactPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _controller.removeListener(_changed);
      if (_ownsController) _controller.dispose();
      _rowsFor = null;
      _attach();
    } else if (widget.showAddContact && !oldWidget.showAddContact) {
      _checkCanCreate();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _noticeTimer?.cancel();
    _controller.removeListener(_changed);
    if (_ownsController) _controller.dispose();
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back from Settings: pick up a permission change.
    if (state == AppLifecycleState.resumed &&
        (_controller.state == PickerLoadState.permissionDenied ||
            _controller.isLimited)) {
      _controller.load(request: false);
    }
    if (state == AppLifecycleState.resumed && !_canCreate) _checkCanCreate();
  }

  void _changed() {
    final onChanged = widget.onSelectionChanged;
    if (onChanged != null) {
      final now = _controller.selected;
      if (!listEquals(now, _reported)) {
        _reported = now;
        onChanged(now);
      }
    }
    if (mounted) setState(() {});
  }

  void _onScroll() {
    final scrolled = _listOffset(_scrollController) > 0;
    if (scrolled != _scrolled) setState(() => _scrolled = scrolled);
  }

  // Actions

  void _close() {
    if (widget.onCancel != null) {
      widget.onCancel!();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  void _confirm() {
    if (!_controller.canConfirm) return;
    final picked = _controller.selected;
    if (widget.onConfirm != null) {
      widget.onConfirm!(picked);
    } else {
      Navigator.of(context).pop(picked);
    }
  }

  Future<void> _toggle(PickerContact contact) async {
    final result = _controller.toggle(contact);
    switch (result) {
      case ToggleResult.limitReached:
        _limitReached();
      case ToggleResult.needsChoice:
        final value = await chooseContactValue(
          context,
          contact: contact,
          values: _controller.choicesFor(contact),
          phone: _controller.selectionMode == ContactSelectionMode.phone,
          cupertino: _cupertino,
          colors: _colors,
          strings: _s,
        );
        if (value != null && mounted) {
          if (_controller.select(contact, value: value)) {
            _selectionHaptic();
          } else {
            _limitReached();
          }
        }
      case ToggleResult.selected || ToggleResult.unselected:
        _selectionHaptic();
        if (_controller.maxSelection == 1 &&
            result == ToggleResult.selected &&
            _controller.minSelection <= 1 &&
            widget.confirmOnSingleSelect &&
            widget.floatingActionButton == null) {
          // Single select: picking someone is the confirmation.
          _confirm();
        }
    }
  }

  /// Opens the phone's new-contact screen, filled in from [query], then
  /// reloads and selects the new contact.
  Future<void> _createContact([String query = '']) async {
    if (_creating) return;
    final text = query.trim();
    final digits = text.replaceAll(RegExp(r'[^0-9]'), '');
    final isEmail = text.contains('@');
    final isPhone =
        !isEmail &&
        digits.length >= 3 &&
        RegExp(r'^[0-9+()\-.\s]+$').hasMatch(text);
    _creating = true;
    PickerContact? made;
    try {
      made = await _controller.source.createContact(
        name: text.isEmpty || isEmail || isPhone ? null : text,
        phone: isPhone ? text : null,
        email: isEmail ? text : null,
      );
    } catch (e) {
      debugPrint('multi_contact_picker: could not create a contact: $e');
    } finally {
      _creating = false;
    }
    if (!mounted) return;
    // Some Android Contacts apps don't say what they saved, so reload anyway.
    await _controller.load(request: false);
    if (!mounted || made == null) return;
    widget.onContactCreated?.call(made);
    final contact = _controller.contacts
        .where((c) => c.id == made!.id)
        .firstOrNull;
    // A contact that fails [require] or [filter] isn't in the list.
    if (contact == null) return;
    if (_controller.query.isNotEmpty) {
      _searchController.clear();
      _controller.setQuery('');
    }
    final values = _controller.choicesFor(contact);
    final value =
        values.where((v) => v.value == text).firstOrNull ?? values.firstOrNull;
    if (!_controller.isSelected(contact.id) &&
        !_controller.select(contact, value: value)) {
      _limitReached();
    } else {
      _selectionHaptic();
      if (_controller.maxSelection == 1 &&
          _controller.minSelection <= 1 &&
          widget.confirmOnSingleSelect &&
          widget.floatingActionButton == null) {
        _confirm();
        return;
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scrollToContact(contact.id);
    });
  }

  void _scrollToContact(String id) {
    final row = _rows.indexWhere((r) => r is PickerContact && r.id == id);
    if (row < 0 || !_scrollController.hasClients) return;
    final position = _scrollController.positions.last;
    // Leave the row below the pinned letter.
    final offset = _offsetOf(row) - (_showHeaders ? _headerExtent : 0);
    position.jumpTo(offset.clamp(0, position.maxScrollExtent));
  }

  void _selectionHaptic() {
    if (_cupertino && widget.hapticFeedback) HapticFeedback.selectionClick();
  }

  void _limitReached() {
    final message = _s.maxReached(_controller.maxSelection ?? 0);
    if (_cupertino && widget.hapticFeedback) {
      HapticFeedback.heavyImpact();
    }
    _noticeTimer?.cancel();
    setState(() => _notice = message);
    _noticeTimer = Timer(Duration(seconds: _cupertino ? 2 : 4), () {
      if (mounted) setState(() => _notice = null);
    });
    SemanticsService.sendAnnouncement(
      View.of(context),
      message,
      Directionality.of(context),
    );
  }

  // Rows

  void _buildRows() {
    final visible = _controller.visibleContacts;
    final withNew =
        widget.showAddContact && _canCreate && _controller.query.isEmpty;
    if (identical(visible, _rowsFor) && withNew == _rowsHaveNew) return;
    _rowsFor = visible;
    _rowsHaveNew = withNew;
    final rows = <Object>[if (withNew) _newContactRow];
    final letterRow = <String, int>{};
    final sectionRows = <(String, int)>[];
    final headers = _showHeaders;
    final withSections =
        (headers || widget.showAlphabetIndex) && _controller.query.isEmpty;
    String? current;
    for (final c in visible) {
      if (withSections) {
        final section = _controller.sectionFor(c);
        if (section != current) {
          current = section;
          // Without header rows the index jumps to the section's first
          // contact.
          letterRow.putIfAbsent(section, () => rows.length);
          sectionRows.add((section, rows.length));
          if (headers) rows.add(section);
        }
      }
      rows.add(c);
    }
    _rows = rows;
    _letterRow = letterRow;
    _sectionRows = sectionRows;
  }

  bool get _showHeaders =>
      widget.showSectionHeaders ?? widget.showAlphabetIndex;

  Widget _sectionHeader(BuildContext context, String letter, double endInset) {
    final custom = widget.sectionHeaderBuilder;
    if (custom != null) return custom(context, letter);
    return SectionHeader(letter: letter, endInset: endInset);
  }

  double get _textScale => MediaQuery.textScalerOf(context).scale(16) / 16;
  double get _rowExtent =>
      (widget.tileExtent ?? (_cupertino ? 60 : 72)) *
      _textScale.clamp(1.0, 3.0);
  double get _headerExtent =>
      (_cupertino ? 28 : 40) * _textScale.clamp(1.0, 2.0);

  double _offsetOf(int row) {
    var offset = 0.0;
    for (var i = 0; i < row; i++) {
      offset += _rows[i] is String ? _headerExtent : _rowExtent;
    }
    return offset;
  }

  void _jumpTo(String letter) {
    final row = _letterRow[letter];
    if (row == null || !_scrollController.hasClients) return;
    // While the list is rebuilt the controller can briefly hold two
    // positions; jump the newest.
    final position = _scrollController.positions.last;
    position.jumpTo(_offsetOf(row).clamp(0, position.maxScrollExtent));
  }

  String? _subtitleFor(PickerContact c) {
    final custom = widget.subtitleBuilder;
    if (custom != null) return custom(c, _controller.pickedFor(c.id));
    if (!c.hasName) {
      // The name line already shows this value: say what kind it is.
      final shown = [
        ...c.phones,
        ...c.emails,
      ].where((v) => v.value == c.displayName).firstOrNull;
      if (shown != null) {
        final label = shown.label;
        if (label == null || label.isEmpty) return null;
        return label[0].toUpperCase() + label.substring(1);
      }
    }
    final subtitle = _subtitleText(c);
    return subtitle == c.displayName ? null : subtitle;
  }

  String? _subtitleText(PickerContact c) {
    final picked = _controller.pickedFor(c.id);
    switch (_controller.selectionMode) {
      case ContactSelectionMode.email:
        final e = picked?.email ?? c.emails.firstOrNull;
        if (e == null) return null;
        final more = picked == null && c.emails.length > 1
            ? '  +${c.emails.length - 1}'
            : '';
        return '${e.value}$more';
      case ContactSelectionMode.phone || ContactSelectionMode.contact:
        final p = picked?.phone ?? c.phones.firstOrNull;
        if (p == null) return c.emails.firstOrNull?.value;
        final more = picked == null && c.phones.length > 1
            ? '  +${c.phones.length - 1}'
            : '';
        return '${p.value}$more';
    }
  }

  Widget _tile(
    BuildContext context,
    int index,
    PickerContact c,
    double endInset,
  ) {
    final selected = _controller.isSelected(c.id);
    void toggle() => _toggle(c);
    // Custom rows keep clear of the A-Z index.
    Widget inset(Widget row) => endInset == 0
        ? row
        : Padding(
            padding: EdgeInsetsDirectional.only(end: endInset),
            child: row,
          );
    if (widget.tileBuilder != null) {
      return inset(widget.tileBuilder!(context, c, selected, toggle));
    }
    // ignore: deprecated_member_use_from_same_package
    final legacy = widget.contactBuilder;
    if (legacy != null) {
      return inset(InkWell(onTap: toggle, child: legacy(context, c, selected)));
    }
    final next = index + 1 < _rows.length ? _rows[index + 1] : null;
    return ContactTile(
      contact: c,
      selected: selected,
      onTap: toggle,
      subtitle: _subtitleFor(c),
      thumbnail: c.hasThumbnail ? _controller.thumbnail(c) : null,
      avatarColor: widget.leadingAvatarColor,
      enabled: selected || _controller.canSelectMore,
      showSeparator: next is PickerContact,
      endInset: endInset,
      showAvatar: widget.showAvatars,
      avatar: widget.avatarBuilder?.call(context, c),
    );
  }

  // Build

  @override
  Widget build(BuildContext context) {
    _cupertino = widget.style.isCupertino(context);
    final colors = _colors =
        widget.theme ??
        MultiContactPickerTheme.of(context, cupertino: _cupertino);
    final compact = MediaQuery.sizeOf(context).height < 480;
    final ready = _controller.state == PickerLoadState.ready;
    final showDone =
        widget.floatingActionButton == null &&
        ready &&
        !(_controller.maxSelection == 1 && _controller.minSelection <= 1);
    final showFab =
        widget.floatingActionButton != null && _controller.selectedCount > 0;
    final searchInHeader = compact && widget.showSearch && ready;

    // A CupertinoApp has no Material localizations, and an app on
    // package:material_ui may lack the SDK's; the search field needs them.
    final missing = <LocalizationsDelegate<dynamic>>[
      if (Localizations.of<MaterialLocalizations>(
            context,
            MaterialLocalizations,
          ) ==
          null)
        DefaultMaterialLocalizations.delegate,
      if (Localizations.of<CupertinoLocalizations>(
            context,
            CupertinoLocalizations,
          ) ==
          null)
        DefaultCupertinoLocalizations.delegate,
    ];
    final picker = PickerScope(
      cupertino: _cupertino,
      colors: colors,
      strings: _s,
      child: Builder(
        builder: (context) => Material(
          color: colors.surface,
          child: Column(
            children: [
              widget.appBar ?? _header(context, compact: searchInHeader),
              Expanded(
                child: SafeArea(
                  top: false,
                  bottom: false,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: _body(context, searchInHeader: searchInHeader),
                      ),
                      if (_notice != null)
                        Positioned(
                          left: 16,
                          right: 16,
                          bottom: 12,
                          child: LimitNotice(message: _notice!),
                        ),
                      if (showFab)
                        PositionedDirectional(
                          end: 16,
                          bottom: 16,
                          child: SafeArea(
                            top: false,
                            child: GestureDetector(
                              behavior: HitTestBehavior.deferToChild,
                              onTap: _confirm,
                              child: widget.floatingActionButton,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (showDone) _doneBar(context),
            ],
          ),
        ),
      ),
    );
    if (missing.isEmpty) return picker;
    return Localizations.override(
      context: context,
      delegates: missing,
      child: picker,
    );
  }

  Widget _header(BuildContext context, {required bool compact}) {
    final ready = _controller.state == PickerLoadState.ready;
    final showBulk = widget.showSelectAll && ready;
    final canSelectAll = _controller.maxSelection == null;
    String? action;
    VoidCallback? onAction;
    if (showBulk && _controller.selectedCount > 0) {
      action = _s.clear;
      onAction = _controller.clearSelection;
    } else if (showBulk &&
        canSelectAll &&
        _controller.visibleContacts.isNotEmpty) {
      action = _cupertino ? _s.cupertinoSelectAll : _s.selectAll;
      onAction = _controller.selectAll;
    }
    return PickerHeader(
      title: _s.title,
      onClose: _close,
      action: action,
      onAction: onAction,
      showSeparator: _scrolled,
      compact: compact,
      search: compact ? _search(dense: true) : null,
    );
  }

  Widget _search({bool dense = false}) => PickerSearchField(
    controller: _searchController,
    onChanged: _controller.setQuery,
    dense: dense,
  );

  Widget _doneBar(BuildContext context) {
    final count = _controller.selectedCount;
    final custom = widget.doneButtonBuilder;
    if (custom != null) {
      return custom(context, count, _controller.canConfirm ? _confirm : null);
    }
    return DoneBar(
      semanticsHint: _s.selectedCount(count),
      onPressed: _controller.canConfirm ? _confirm : null,
      label: _controller.maxSelection != null
          ? _s.doneWithLimit(count, _controller.maxSelection!)
          : count == 0
          ? _s.done
          : _s.doneWithCount(count),
    );
  }

  Widget _body(BuildContext context, {required bool searchInHeader}) {
    switch (_controller.state) {
      case PickerLoadState.idle || PickerLoadState.loading:
        if (_controller.contacts.isNotEmpty) {
          return _content(context, searchInHeader: searchInHeader);
        }
        return widget.loader ??
            Center(
              child: _cupertino
                  ? const CupertinoActivityIndicator(radius: 14)
                  : const CircularProgressIndicator(),
            );
      case PickerLoadState.permissionDenied:
        final status =
            _controller.permissionStatus ?? ContactsPermissionStatus.denied;
        if (widget.permissionDeniedBuilder != null) {
          return widget.permissionDeniedBuilder!(
            context,
            status,
            _controller.requestPermission,
            _controller.openSettings,
          );
        }
        // ignore: deprecated_member_use_from_same_package
        if (widget.error != null) return widget.error!(status);
        return PermissionView(
          status: status,
          onRequest: _controller.requestPermission,
          onOpenSettings: _controller.openSettings,
        );
      case PickerLoadState.error:
        return MessageView(
          icon: _cupertino
              ? CupertinoIcons.exclamationmark_circle
              : Icons.error_outline,
          title: _s.loadError,
          action: PickerButton(
            label: _s.retry,
            onPressed: () => _controller.load(),
          ),
        );
      case PickerLoadState.ready:
        return _content(context, searchInHeader: searchInHeader);
    }
  }

  Widget _content(BuildContext context, {required bool searchInHeader}) {
    _buildRows();
    final compact = MediaQuery.sizeOf(context).height < 480;
    final showChips =
        widget.showSelectedChips && _controller.selectedCount > 0 && !compact;
    return Column(
      children: [
        if (_controller.isLimited)
          LimitedAccessBanner(onAddMore: _controller.manageLimitedAccess),
        if (widget.showSearch && !searchInHeader)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: _search(),
          ),
        // The chips slide in rather than shoving the list under the finger.
        // Phones in landscape have little height, so the chips give way to
        // the list there; Done still shows the count.
        AnimatedSize(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: showChips
              ? SelectionChips(
                  picked: _controller.selected,
                  onRemove: (p) => _controller.deselect(p.id),
                  chipBuilder: widget.chipBuilder,
                )
              : const SizedBox(width: double.infinity),
        ),
        Expanded(child: _list(context)),
      ],
    );
  }

  Widget _list(BuildContext context) {
    if (_rows.isEmpty) {
      final query = _controller.query;
      if (widget.emptyBuilder != null) {
        return widget.emptyBuilder!(context, query);
      }
      // ignore: deprecated_member_use_from_same_package
      if (query.isEmpty && widget.emptyState != null) return widget.emptyState!;
      final canAdd = widget.showAddContact && _canCreate;
      return MessageView(
        icon: query.isEmpty
            ? (_cupertino ? CupertinoIcons.person_2 : Icons.people_outline)
            : (_cupertino ? CupertinoIcons.search : Icons.search_off),
        title: query.isEmpty ? _s.noContacts : _s.noResults,
        action: canAdd
            ? PickerButton(
                label: query.trim().isEmpty
                    ? _s.newContact
                    : _s.addToContacts(query.trim()),
                onPressed: () => _createContact(query),
              )
            : null,
      );
    }

    final rowExtent = _rowExtent;
    final headerExtent = _headerExtent;
    final letters = _letterRow.keys.toList();
    final showIndex = widget.showAlphabetIndex && letters.length > 1;
    final endInset = showIndex ? 24.0 : 0.0;

    final list = Scrollbar(
      controller: _scrollController,
      child: ListView.builder(
        controller: _scrollController,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        // Rows run to the screen edge under the A-Z index, with their
        // content inset, so a selected row's tint isn't cut short.
        padding: const EdgeInsets.only(bottom: 24),
        itemCount: _rows.length,
        itemExtentBuilder: (index, _) =>
            index < _rows.length && _rows[index] is String
            ? headerExtent
            : rowExtent,
        itemBuilder: (context, index) {
          final row = _rows[index];
          if (row is String) return _sectionHeader(context, row, endInset);
          if (identical(row, _newContactRow)) {
            return NewContactTile(
              label: _s.newContact,
              onTap: _createContact,
              endInset: endInset,
              showAvatar: widget.showAvatars,
            );
          }
          return _tile(context, index, row as PickerContact, endInset);
        },
      ),
    );

    // Always the same Stack around the list, with or without section
    // headers: changing the list's parent when a search starts or ends would
    // build a second list for a frame and lose the scroll position.
    return Stack(
      children: [
        Positioned.fill(child: list),
        // The current section's letter stays pinned at the top.
        if (_letterRow.isNotEmpty && _showHeaders && widget.pinnedHeaders)
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: headerExtent,
            child: _StickyHeader(
              controller: _scrollController,
              headers: [
                for (final (letter, row) in _sectionRows)
                  (letter, _offsetOf(row)),
              ],
              extent: headerExtent,
              builder: (context, letter) =>
                  _sectionHeader(context, letter, endInset),
            ),
          ),
        if (showIndex)
          Positioned(
            right: 0,
            top: 8,
            bottom: 8,
            child: AlphabetIndex(
              letters: letters,
              onLetter: _jumpTo,
              haptics: widget.hapticFeedback,
            ),
          ),
      ],
    );
  }
}

/// Marks the "New contact" row in the picker's rows.
const Object _newContactRow = Object();

/// The list's scroll offset. When the list is rebuilt (a style or theme
/// change, a route leaving) the old and new list are both attached for one
/// frame, so `controller.offset` would assert; read the newest position.
double _listOffset(ScrollController controller) {
  if (!controller.hasClients) return 0;
  final position = controller.positions.last;
  return position.hasPixels ? position.pixels : 0;
}

/// Pins the letter of the section at the top of the list, and lets the next
/// section's header push it up.
class _StickyHeader extends StatelessWidget {
  const _StickyHeader({
    required this.controller,
    required this.headers,
    required this.extent,
    required this.builder,
  });

  final ScrollController controller;
  final SectionHeaderBuilder builder;

  /// Each section letter with the scroll offset of its header row.
  final List<(String, double)> headers;
  final double extent;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final offset = _listOffset(controller);
        if (offset <= 0 || headers.isEmpty) return const SizedBox.shrink();
        var current = -1;
        for (var i = 0; i < headers.length; i++) {
          if (headers[i].$2 <= offset) {
            current = i;
          } else {
            break;
          }
        }
        if (current < 0) return const SizedBox.shrink();
        var shift = 0.0;
        if (current + 1 < headers.length) {
          final gap = headers[current + 1].$2 - offset;
          if (gap < extent) shift = gap - extent;
        }
        return ClipRect(
          child: ExcludeSemantics(
            child: Transform.translate(
              offset: Offset(0, shift),
              child: builder(context, headers[current].$1),
            ),
          ),
        );
      },
    );
  }
}
