// Flutter 3.47 moved Material into package:material_ui. This package keeps
// importing flutter/material.dart so it works on Flutter 3.38 and later.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import 'controller.dart';
import 'models.dart';
import 'source.dart';
import 'strings.dart';
import 'widgets/alphabet_index.dart';
import 'widgets/contact_tile.dart';
import 'widgets/permission_view.dart';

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
    this.tileExtent = 72,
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
  });

  /// Holds contacts and selection. One is created when null; the options
  /// below that also exist on the controller are then used to create it.
  final MultiContactPickerController? controller;

  /// Where contacts come from. Defaults to the device address book. Use
  /// [FakeContactsSource] for tests, simulators and demos.
  final ContactsSource? source;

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

  /// The height of each row before text scaling. Rows have a fixed height so
  /// the A-Z index can jump straight to a letter on long lists.
  final double tileExtent;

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

  /// Opens the picker and returns the picked contacts, or null if the user
  /// closed it.
  static Future<List<PickedContact>?> show(
    BuildContext context, {
    PickerPresentation presentation = PickerPresentation.page,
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
  }) {
    final picker = MultiContactPicker(
      source: source,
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
    );
    return switch (presentation) {
      PickerPresentation.page => Navigator.of(context).push(
        MaterialPageRoute<List<PickedContact>>(
          fullscreenDialog: true,
          builder: (_) => picker,
        ),
      ),
      PickerPresentation.dialog => showDialog<List<PickedContact>>(
        context: context,
        builder: (_) => Dialog(
          clipBehavior: Clip.antiAlias,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 48,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560, maxHeight: 720),
            child: picker,
          ),
        ),
      ),
      PickerPresentation.bottomSheet =>
        showModalBottomSheet<List<PickedContact>>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          showDragHandle: true,
          clipBehavior: Clip.antiAlias,
          builder: (_) =>
              FractionallySizedBox(heightFactor: 0.92, child: picker),
        ),
    };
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

  /// The picker has its own messenger so snack bars work in any app,
  /// including apps that use package:material_ui.
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  /// Rows in display order: a section letter (String) or a contact.
  List<Object> _rows = const [];
  Map<String, int> _letterRow = const {};
  List<PickerContact>? _rowsFor;

  MultiContactPickerStrings get _s => widget.strings;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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
    if (_controller.state == PickerLoadState.idle) _controller.load();
    _searchController.text = _controller.query;
  }

  @override
  void didUpdateWidget(MultiContactPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _controller.removeListener(_changed);
      if (_ownsController) _controller.dispose();
      _rowsFor = null;
      _attach();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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
  }

  void _changed() {
    if (mounted) setState(() {});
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
        _announce(_s.maxReached(_controller.maxSelection ?? 0), snack: true);
      case ToggleResult.needsChoice:
        final value = await _chooseValue(contact);
        if (value != null &&
            mounted &&
            !_controller.select(contact, value: value)) {
          _announce(_s.maxReached(_controller.maxSelection ?? 0), snack: true);
        }
      case ToggleResult.selected || ToggleResult.unselected:
        if (_controller.maxSelection == 1 &&
            result == ToggleResult.selected &&
            _controller.minSelection <= 1 &&
            widget.floatingActionButton == null) {
          // Single select: picking someone is the confirmation.
          _confirm();
        }
    }
  }

  void _announce(String message, {bool snack = false}) {
    if (snack) {
      final messenger = _messengerKey.currentState;
      if (messenger != null) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(message)));
        return;
      }
    }
    SemanticsService.sendAnnouncement(
      View.of(context),
      message,
      Directionality.of(context),
    );
  }

  Future<ContactValue?> _chooseValue(PickerContact contact) {
    final values = _controller.choicesFor(contact);
    final isPhone = _controller.selectionMode == ContactSelectionMode.phone;
    return showModalBottomSheet<ContactValue>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                '${isPhone ? _s.choosePhone : _s.chooseEmail}: ${contact.displayName}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (final v in values)
              ListTile(
                leading: Icon(
                  isPhone ? Icons.phone_outlined : Icons.email_outlined,
                ),
                title: Text(v.value),
                subtitle: v.label == null ? null : Text(v.label!),
                onTap: () => Navigator.of(context).pop(v),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  // Rows

  void _buildRows() {
    final visible = _controller.visibleContacts;
    if (identical(visible, _rowsFor)) return;
    _rowsFor = visible;
    final rows = <Object>[];
    final letterRow = <String, int>{};
    final withHeaders = widget.showAlphabetIndex && _controller.query.isEmpty;
    String? current;
    for (final c in visible) {
      if (withHeaders) {
        final section = _controller.sectionFor(c);
        if (section != current) {
          current = section;
          letterRow[section] = rows.length;
          rows.add(section);
        }
      }
      rows.add(c);
    }
    _rows = rows;
    _letterRow = letterRow;
  }

  double get _textScale => MediaQuery.textScalerOf(context).scale(16) / 16;
  double get _rowExtent => widget.tileExtent * _textScale.clamp(1.0, 3.0);
  double get _headerExtent => 32 * _textScale.clamp(1.0, 2.0);

  void _jumpTo(String letter) {
    final row = _letterRow[letter];
    if (row == null || !_scrollController.hasClients) return;
    var offset = 0.0;
    for (var i = 0; i < row; i++) {
      offset += _rows[i] is String ? _headerExtent : _rowExtent;
    }
    final max = _scrollController.position.maxScrollExtent;
    _scrollController.jumpTo(offset.clamp(0, max));
  }

  String? _subtitleFor(PickerContact c) {
    final subtitle = _subtitleText(c);
    // A nameless contact already shows its number or email as the name.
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

  Widget _tile(BuildContext context, PickerContact c) {
    final selected = _controller.isSelected(c.id);
    void toggle() => _toggle(c);
    if (widget.tileBuilder != null) {
      return widget.tileBuilder!(context, c, selected, toggle);
    }
    // ignore: deprecated_member_use_from_same_package
    final legacy = widget.contactBuilder;
    if (legacy != null) {
      return InkWell(onTap: toggle, child: legacy(context, c, selected));
    }
    return ContactTile(
      contact: c,
      selected: selected,
      onTap: toggle,
      subtitle: _subtitleFor(c),
      thumbnail: c.hasThumbnail ? _controller.thumbnail(c) : null,
      avatarColor: widget.leadingAvatarColor,
      enabled: selected || _controller.canSelectMore,
    );
  }

  // Build

  @override
  Widget build(BuildContext context) {
    final showFab =
        widget.floatingActionButton != null && _controller.selectedCount > 0;
    return ScaffoldMessenger(
      key: _messengerKey,
      child: Scaffold(
        appBar: widget.appBar ?? _appBar(context),
        // Keeps rows clear of the notch and Dynamic Island in landscape.
        body: SafeArea(top: false, bottom: false, child: _body(context)),
        floatingActionButton: showFab
            ? GestureDetector(
                behavior: HitTestBehavior.deferToChild,
                onTap: _confirm,
                child: widget.floatingActionButton,
              )
            : null,
        bottomNavigationBar:
            widget.floatingActionButton == null &&
                _controller.state == PickerLoadState.ready &&
                !(_controller.maxSelection == 1 &&
                    _controller.minSelection <= 1)
            ? _confirmBar(context)
            : null,
      ),
    );
  }

  PreferredSizeWidget _appBar(BuildContext context) {
    final ready = _controller.state == PickerLoadState.ready;
    final showBulk = widget.showSelectAll && ready;
    final canSelectAll = _controller.maxSelection == null;
    return AppBar(
      automaticallyImplyLeading: false,
      leading: IconButton(
        icon: const Icon(Icons.close),
        tooltip: _s.close,
        onPressed: _close,
      ),
      title: Text(_s.title),
      actions: [
        if (showBulk && _controller.selectedCount > 0)
          TextButton(
            onPressed: _controller.clearSelection,
            child: Text(_s.clear),
          )
        else if (showBulk &&
            canSelectAll &&
            _controller.visibleContacts.isNotEmpty)
          TextButton(
            onPressed: _controller.selectAll,
            child: Text(_s.selectAll),
          ),
        const SizedBox(width: 8),
      ],
    );
  }

  Widget _confirmBar(BuildContext context) {
    final count = _controller.selectedCount;
    return SafeArea(
      top: false,
      child: Padding(
        padding: MediaQuery.sizeOf(context).height < 480
            ? const EdgeInsets.fromLTRB(16, 4, 16, 4)
            : const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Semantics(
          hint: _s.selectedCount(count),
          child: FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: _controller.canConfirm ? _confirm : null,
            child: Text(
              _controller.maxSelection != null
                  ? _s.doneWithLimit(count, _controller.maxSelection!)
                  : count == 0
                  ? _s.done
                  : _s.doneWithCount(count),
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    switch (_controller.state) {
      case PickerLoadState.idle || PickerLoadState.loading:
        if (_controller.contacts.isNotEmpty) return _content(context);
        return widget.loader ??
            const Center(child: CircularProgressIndicator());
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
          strings: _s,
          onRequest: _controller.requestPermission,
          onOpenSettings: _controller.openSettings,
        );
      case PickerLoadState.error:
        return MessageView(
          icon: Icons.error_outline,
          title: _s.loadError,
          action: OutlinedButton(
            onPressed: () => _controller.load(),
            child: Text(_s.retry),
          ),
        );
      case PickerLoadState.ready:
        return _content(context);
    }
  }

  Widget _content(BuildContext context) {
    _buildRows();
    final theme = Theme.of(context);
    return Column(
      children: [
        if (_controller.isLimited)
          MaterialBanner(
            content: Text(_s.limitedAccess),
            leading: const Icon(Icons.info_outline),
            actions: [
              TextButton(
                onPressed: _controller.manageLimitedAccess,
                child: Text(_s.manageAccess),
              ),
            ],
          ),
        if (widget.showSearch)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _searchController,
              onChanged: _controller.setQuery,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.none,
              textInputAction: TextInputAction.search,
              onTapOutside: (_) => FocusScope.of(context).unfocus(),
              decoration: InputDecoration(
                hintText: _s.searchHint,
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _controller.query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        tooltip: _s.clear,
                        onPressed: () {
                          _searchController.clear();
                          _controller.setQuery('');
                        },
                      ),
                filled: true,
                fillColor: theme.colorScheme.surfaceContainerHigh,
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
        // Phones in landscape have little height, so the chips give way to
        // the list there. The confirm button still shows the count.
        if (widget.showSelectedChips &&
            _controller.selectedCount > 0 &&
            MediaQuery.sizeOf(context).height >= 480)
          SizedBox(
            height: 48 * _textScale.clamp(1.0, 2.5),
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final p in _controller.selected)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Center(
                      child: Chip(
                        label: Text(p.displayName),
                        onDeleted: () => _controller.deselect(p.id),
                        deleteButtonTooltipMessage: _s.remove(p.displayName),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        Expanded(child: _list(context, theme)),
      ],
    );
  }

  Widget _list(BuildContext context, ThemeData theme) {
    if (_rows.isEmpty) {
      final query = _controller.query;
      if (widget.emptyBuilder != null) {
        return widget.emptyBuilder!(context, query);
      }
      // ignore: deprecated_member_use_from_same_package
      if (query.isEmpty && widget.emptyState != null) return widget.emptyState!;
      return MessageView(
        icon: query.isEmpty ? Icons.people_outline : Icons.search_off,
        title: query.isEmpty ? _s.noContacts : _s.noResults,
      );
    }

    final rowExtent = _rowExtent;
    final headerExtent = _headerExtent;
    final letters = _letterRow.keys.toList();
    final showIndex = letters.length > 1;

    final list = Scrollbar(
      controller: _scrollController,
      child: ListView.builder(
        controller: _scrollController,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.only(right: showIndex ? 24 : 0, bottom: 24),
        itemCount: _rows.length,
        itemExtentBuilder: (index, _) =>
            index < _rows.length && _rows[index] is String
            ? headerExtent
            : rowExtent,
        itemBuilder: (context, index) {
          final row = _rows[index];
          if (row is String) {
            return Semantics(
              header: true,
              child: Container(
                alignment: AlignmentDirectional.centerStart,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                color: theme.colorScheme.surfaceContainerLow,
                child: Text(
                  row,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            );
          }
          return _tile(context, row as PickerContact);
        },
      ),
    );

    if (!showIndex) return list;
    return Stack(
      children: [
        Positioned.fill(child: list),
        Positioned(
          right: 0,
          top: 8,
          bottom: 8,
          child: AlphabetIndex(letters: letters, onLetter: _jumpTo),
        ),
      ],
    );
  }
}
