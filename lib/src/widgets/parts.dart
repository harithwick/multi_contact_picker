// Flutter 3.47 moved Material and Cupertino into their own packages. This
// package keeps importing the SDK libraries so it works on Flutter 3.38 and
// later.
// ignore_for_file: deprecated_member_use

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../models.dart';
import '../strings.dart';
import '../theme.dart';
import 'scope.dart';

Duration _motion(BuildContext context, int ms) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: ms);

/// The top bar: a way out, the title, and an optional action on the right.
///
/// In [compact] mode (phones in landscape) the title gives way to [search],
/// so header and search share one bar.
class PickerHeader extends StatelessWidget implements PreferredSizeWidget {
  const PickerHeader({
    super.key,
    required this.title,
    required this.onClose,
    this.action,
    this.onAction,
    this.showSeparator = false,
    this.compact = false,
    this.search,
  });

  final String title;
  final VoidCallback onClose;

  /// The right-hand button label, such as "Select all" or "Clear".
  final String? action;
  final VoidCallback? onAction;

  /// iOS: the hairline that appears once the list scrolls under the bar.
  final bool showSeparator;

  final bool compact;
  final Widget? search;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    final scope = PickerScope.of(context);
    final colors = scope.colors;
    final s = scope.strings;
    final text = PickerText.of(context);
    final middle = compact && search != null;

    if (scope.cupertino) {
      Widget textButton(String label, VoidCallback? onPressed) =>
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            minimumSize: const Size(44, 44),
            onPressed: onPressed,
            child: Text(
              label,
              style: text.iosBody.copyWith(color: colors.accent),
            ),
          );
      final cancel = textButton(s.cancel, onClose);
      final right = action == null
          ? const SizedBox(width: 16)
          : textButton(action!, onAction);
      return Container(
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border(
            bottom: BorderSide(
              color: showSeparator ? colors.separator : const Color(0x00000000),
              width: 0.5,
            ),
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: 44,
            child: middle
                ? Row(
                    children: [
                      cancel,
                      Expanded(child: search!),
                      right,
                    ],
                  )
                : NavigationToolbar(
                    leading: cancel,
                    middle: Semantics(
                      header: true,
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.iosNavTitle.copyWith(color: colors.ink),
                      ),
                    ),
                    trailing: right,
                  ),
          ),
        ),
      );
    }

    return Material(
      color: colors.surface,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: middle ? 64 : 64,
          child: Row(
            children: [
              const SizedBox(width: 4),
              IconButton(
                icon: const Icon(Icons.close),
                color: colors.ink,
                tooltip: s.close,
                onPressed: onClose,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: middle
                    ? search!
                    : Semantics(
                        header: true,
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.mdTitleLarge.copyWith(color: colors.ink),
                        ),
                      ),
              ),
              if (action != null)
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: colors.accent),
                  onPressed: onAction,
                  child: Text(action!),
                ),
              const SizedBox(width: 8),
            ],
          ),
        ),
      ),
    );
  }
}

/// The search field: a 36px rounded field on iOS with a Cancel button while
/// focused, a 56px search bar on Android.
class PickerSearchField extends StatefulWidget {
  const PickerSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    this.dense = false,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  /// Smaller, for the combined landscape bar.
  final bool dense;

  @override
  State<PickerSearchField> createState() => _PickerSearchFieldState();
}

class _PickerSearchFieldState extends State<PickerSearchField> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_refresh);
    widget.controller.addListener(_refresh);
  }

  @override
  void didUpdateWidget(PickerSearchField old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_refresh);
      widget.controller.addListener(_refresh);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_refresh);
    _focus.dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _clear() {
    widget.controller.clear();
    widget.onChanged('');
  }

  @override
  Widget build(BuildContext context) {
    final scope = PickerScope.of(context);
    final colors = scope.colors;
    final s = scope.strings;
    final text = PickerText.of(context);
    final cupertino = scope.cupertino;
    final hasText = widget.controller.text.isNotEmpty;

    final style = (cupertino ? text.iosBody : text.mdBodyLarge).copyWith(
      color: colors.ink,
    );
    final field = TextField(
      controller: widget.controller,
      focusNode: _focus,
      onChanged: widget.onChanged,
      autocorrect: false,
      enableSuggestions: false,
      textCapitalization: TextCapitalization.none,
      textInputAction: TextInputAction.search,
      onTapOutside: (_) => _focus.unfocus(),
      style: style,
      cursorColor: colors.accent,
      decoration: InputDecoration(
        hintText: s.searchHint,
        hintStyle: style.copyWith(color: colors.inkMuted),
        hintMaxLines: 1,
        filled: true,
        fillColor: colors.surfaceFill,
        isDense: true,
        contentPadding: cupertino
            ? const EdgeInsets.symmetric(vertical: 7)
            : EdgeInsets.symmetric(vertical: widget.dense ? 10 : 16),
        prefixIcon: Icon(
          cupertino ? CupertinoIcons.search : Icons.search,
          color: colors.inkMuted,
          size: cupertino ? 20 : 24,
        ),
        prefixIconConstraints: BoxConstraints(
          minWidth: cupertino ? 32 : 52,
          minHeight: cupertino ? 36 : 40,
        ),
        suffixIcon: !hasText
            ? null
            : IconButton(
                icon: Icon(
                  cupertino ? CupertinoIcons.xmark_circle_fill : Icons.close,
                  color: colors.inkMuted,
                  size: cupertino ? 18 : 24,
                ),
                tooltip: s.clear,
                onPressed: _clear,
              ),
        suffixIconConstraints: const BoxConstraints(
          minWidth: 44,
          minHeight: 36,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(cupertino ? 10 : 28),
          borderSide: BorderSide.none,
        ),
      ),
    );

    if (!cupertino) return field;

    // iOS: Cancel slides in while the field has focus.
    final showCancel = _focus.hasFocus;
    return Row(
      children: [
        Expanded(child: SizedBox(height: 36, child: field)),
        AnimatedSize(
          duration: _motion(context, 250),
          curve: Curves.easeOut,
          child: showCancel
              ? CupertinoButton(
                  padding: const EdgeInsetsDirectional.only(start: 12),
                  minimumSize: const Size(44, 36),
                  onPressed: () {
                    _clear();
                    _focus.unfocus();
                  },
                  child: Text(
                    s.cancel,
                    style: text.iosBody.copyWith(color: colors.accent),
                  ),
                )
              : const SizedBox(height: 36),
        ),
      ],
    );
  }
}

/// A row of what's selected, newest last, each removable.
class SelectionChips extends StatefulWidget {
  const SelectionChips({
    super.key,
    required this.picked,
    required this.onRemove,
    this.chipBuilder,
  });

  final List<PickedContact> picked;
  final ValueChanged<PickedContact> onRemove;

  /// Replaces each default chip.
  final Widget Function(
    BuildContext context,
    PickedContact picked,
    VoidCallback remove,
  )?
  chipBuilder;

  @override
  State<SelectionChips> createState() => _SelectionChipsState();
}

class _SelectionChipsState extends State<SelectionChips> {
  final _scroll = ScrollController();

  @override
  void didUpdateWidget(SelectionChips old) {
    super.didUpdateWidget(old);
    if (widget.picked.length > old.picked.length) {
      // Show the one just added.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_scroll.hasClients) return;
        final end = _scroll.position.maxScrollExtent;
        if (MediaQuery.disableAnimationsOf(context)) {
          _scroll.jumpTo(end);
        } else {
          _scroll.animateTo(
            end,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = PickerScope.of(context);
    final colors = scope.colors;
    final s = scope.strings;
    final text = PickerText.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final height = (scope.cupertino ? 44.0 : 48.0) * scale.clamp(1.0, 2.5);

    Widget chip(PickedContact p) {
      final custom = widget.chipBuilder;
      if (custom != null) return custom(context, p, () => widget.onRemove(p));
      if (!scope.cupertino) {
        return Chip(
          label: Text(p.displayName),
          labelStyle: text.mdLabelLarge.copyWith(color: colors.ink),
          side: BorderSide(color: colors.controlBorder),
          backgroundColor: colors.surface,
          deleteIconColor: colors.inkMuted,
          onDeleted: () => widget.onRemove(p),
          deleteButtonTooltipMessage: s.remove(p.displayName),
        );
      }
      return Container(
        constraints: const BoxConstraints(minHeight: 32),
        padding: const EdgeInsetsDirectional.only(start: 12),
        decoration: BoxDecoration(
          color: colors.accentContainer,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              p.displayName,
              style: text.iosSubhead.copyWith(color: colors.onAccentContainer),
            ),
            Semantics(
              button: true,
              label: s.remove(p.displayName),
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => widget.onRemove(p),
                child: SizedBox(
                  width: 36,
                  height: 32,
                  child: Icon(
                    CupertinoIcons.xmark_circle_fill,
                    size: 18,
                    color: colors.onAccentContainer.withValues(alpha: 0.6),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return SizedBox(
      height: height,
      child: ListView(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          for (final p in widget.picked)
            Padding(
              key: ValueKey(p.id),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Center(child: chip(p)),
            ),
        ],
      ),
    );
  }
}

/// A filled pill button: Done, and the buttons in permission and error views.
class PickerButton extends StatelessWidget {
  const PickerButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.expand = false,
    this.semanticsHint,
  });

  final String label;
  final VoidCallback? onPressed;

  /// Full width, for the Done bar.
  final bool expand;
  final String? semanticsHint;

  @override
  Widget build(BuildContext context) {
    final scope = PickerScope.of(context);
    final colors = scope.colors;
    final text = PickerText.of(context);
    final height = scope.cupertino ? 50.0 : 48.0;
    final button = FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: colors.accent,
        foregroundColor: colors.onAccent,
        disabledBackgroundColor: colors.ink.withValues(alpha: 0.12),
        disabledForegroundColor: colors.ink.withValues(alpha: 0.38),
        minimumSize: Size(expand ? double.infinity : 64, height),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        shape: const StadiumBorder(),
        textStyle: scope.cupertino ? text.iosButton : text.mdLabelLarge,
        splashFactory: scope.cupertino ? NoSplash.splashFactory : null,
      ),
      onPressed: onPressed,
      child: Text(label),
    );
    return semanticsHint == null
        ? button
        : Semantics(hint: semanticsHint, child: button);
  }
}

/// The bottom bar with the Done button, in the bottom safe area.
class DoneBar extends StatelessWidget {
  const DoneBar({
    super.key,
    required this.label,
    required this.onPressed,
    this.semanticsHint,
  });

  final String label;
  final VoidCallback? onPressed;
  final String? semanticsHint;

  @override
  Widget build(BuildContext context) {
    final colors = PickerScope.of(context).colors;
    final short = MediaQuery.sizeOf(context).height < 480;
    return ColoredBox(
      color: colors.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: short
              ? const EdgeInsets.fromLTRB(16, 4, 16, 4)
              : const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: PickerButton(
            label: label,
            onPressed: onPressed,
            expand: true,
            semanticsHint: semanticsHint,
          ),
        ),
      ),
    );
  }
}

/// Says why a tap did nothing. A toast pill on iOS, a snackbar on Android.
class LimitNotice extends StatelessWidget {
  const LimitNotice({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final scope = PickerScope.of(context);
    final colors = scope.colors;
    final text = PickerText.of(context);
    final content = Text(
      message,
      textAlign: scope.cupertino ? TextAlign.center : TextAlign.start,
      style: (scope.cupertino ? text.iosFootnote : text.mdBodyMedium).copyWith(
        color: colors.toastForeground,
      ),
    );
    return Semantics(
      liveRegion: true,
      child: scope.cupertino
          ? Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: colors.toastBackground,
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x2E000000),
                      blurRadius: 24,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: content,
              ),
            )
          : Material(
              color: colors.toastBackground,
              elevation: 3,
              borderRadius: BorderRadius.circular(4),
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 48),
                alignment: AlignmentDirectional.centerStart,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: content,
              ),
            ),
    );
  }
}

/// The letter above a group of contacts.
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.letter, this.endInset = 0});

  final String letter;

  /// Room kept clear on the end side for the A-Z index.
  final double endInset;

  @override
  Widget build(BuildContext context) {
    final scope = PickerScope.of(context);
    final colors = scope.colors;
    final text = PickerText.of(context);
    return Semantics(
      header: true,
      child: Container(
        alignment: AlignmentDirectional.centerStart,
        padding: EdgeInsetsDirectional.only(start: 16, end: 16 + endInset),
        color: scope.cupertino ? colors.surfaceGrouped : colors.surface,
        child: Text(
          letter,
          maxLines: 1,
          style:
              (scope.cupertino
                      ? text.iosSection.copyWith(color: colors.ink)
                      : text.mdTitleSmall.copyWith(color: colors.accent))
                  .merge(colors.sectionStyle),
        ),
      ),
    );
  }
}

/// iOS 18 limited access: says only some contacts are shared, with a way to
/// share more.
class LimitedAccessBanner extends StatelessWidget {
  const LimitedAccessBanner({super.key, required this.onAddMore});

  final VoidCallback onAddMore;

  @override
  Widget build(BuildContext context) {
    final scope = PickerScope.of(context);
    final colors = scope.colors;
    final s = scope.strings;
    final text = PickerText.of(context);
    final body = (scope.cupertino ? text.iosSubhead : text.mdBodyMedium)
        .copyWith(color: colors.ink);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 4, 4),
        decoration: BoxDecoration(
          color: colors.surfaceGrouped,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(
              scope.cupertino ? CupertinoIcons.info : Icons.info_outline,
              color: colors.inkMuted,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(s.limitedAccess, style: body)),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: colors.accent,
                textStyle: scope.cupertino
                    ? text.iosSubhead
                    : text.mdLabelLarge,
                splashFactory: scope.cupertino ? NoSplash.splashFactory : null,
              ),
              onPressed: onAddMore,
              child: Text(s.manageAccess),
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks which number or email to use. An action sheet on iOS, a bottom sheet
/// on Android.
Future<ContactValue?> chooseContactValue(
  BuildContext context, {
  required PickerContact contact,
  required List<ContactValue> values,
  required bool phone,
  required bool cupertino,
  required MultiContactPickerTheme colors,
  required MultiContactPickerStrings strings,
}) {
  final s = strings;
  final text = PickerText.of(context);
  final title =
      '${phone ? s.choosePhone : s.chooseEmail}: ${contact.displayName}';

  if (cupertino) {
    return showCupertinoModalPopup<ContactValue>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: Text(
          title,
          style: text.iosFootnote.copyWith(color: colors.inkMuted),
        ),
        actions: [
          for (final v in values)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.of(context).pop(v),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    v.value,
                    style: text.iosBody.copyWith(
                      color: colors.accent,
                      fontSize: 20,
                    ),
                  ),
                  if (v.label != null)
                    Text(
                      v.label!,
                      style: text.iosFootnote.copyWith(color: colors.inkMuted),
                    ),
                ],
              ),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            s.cancel,
            style: text.iosButton.copyWith(color: colors.accent, fontSize: 20),
          ),
        ),
      ),
    );
  }

  return showModalBottomSheet<ContactValue>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: colors.surfaceRaised,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(
              title,
              style: text.mdTitleMedium.copyWith(color: colors.ink),
            ),
          ),
          for (final v in values)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              leading: Icon(
                phone ? Icons.phone_outlined : Icons.email_outlined,
                color: colors.inkMuted,
              ),
              title: Text(
                v.value,
                style: text.mdBodyLarge.copyWith(color: colors.ink),
              ),
              subtitle: v.label == null
                  ? null
                  : Text(
                      v.label!,
                      style: text.mdBodyMedium.copyWith(color: colors.inkMuted),
                    ),
              onTap: () => Navigator.of(context).pop(v),
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}
