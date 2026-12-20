// Flutter 3.47 moved Material and Cupertino into their own packages. This
// package keeps importing the SDK libraries so it works on Flutter 3.38 and
// later.
// ignore_for_file: deprecated_member_use

import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../models.dart';
import 'contact_avatar.dart';
import 'scope.dart';

/// The default row for a contact: a check circle, avatar and name on iOS;
/// avatar, name and a trailing checkbox on Android.
class ContactTile extends StatelessWidget {
  const ContactTile({
    super.key,
    required this.contact,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.thumbnail,
    this.avatarColor,
    this.enabled = true,
    this.showSeparator = true,
    this.endInset = 0,
    this.avatar,
    this.showAvatar = true,
  });

  final PickerContact contact;
  final bool selected;
  final VoidCallback onTap;
  final String? subtitle;
  final Future<Uint8List?>? thumbnail;
  final Color? avatarColor;

  /// False when the selection limit is reached and this row is not selected.
  /// The row still takes taps so the picker can say why nothing happened.
  final bool enabled;

  /// iOS only: the hairline under the row. Off for the last row of a section.
  final bool showSeparator;

  /// Room kept clear on the end side, for the A-Z index. The row's
  /// background still runs to the edge.
  final double endInset;

  /// Replaces the default photo or initials.
  final Widget? avatar;

  /// False hides the avatar.
  final bool showAvatar;

  static const _disabledOpacity = 0.38;

  @override
  Widget build(BuildContext context) {
    final scope = PickerScope.of(context);
    final colors = scope.colors;
    final text = PickerText.of(context);
    final cupertino = scope.cupertino;

    final avatar = showAvatar
        ? Opacity(
            opacity: enabled ? 1 : _disabledOpacity,
            child:
                this.avatar ??
                ContactAvatar(
                  contact: contact,
                  colors: colors,
                  thumbnail: thumbnail,
                  backgroundColor: avatarColor,
                ),
          )
        : null;

    final labels = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Opacity(
          opacity: enabled ? 1 : _disabledOpacity,
          child: Text(
            contact.displayName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: (cupertino ? text.iosBody : text.mdBodyLarge)
                .copyWith(color: colors.ink)
                .merge(colors.nameStyle),
          ),
        ),
        if (subtitle != null)
          Text(
            subtitle!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: (cupertino ? text.iosSubhead : text.mdBodyMedium)
                .copyWith(color: colors.inkMuted)
                .merge(colors.subtitleStyle),
          ),
      ],
    );

    final Widget row;
    if (cupertino) {
      row = _CupertinoRow(
        selected: selected,
        onTap: onTap,
        showSeparator: showSeparator,
        endInset: endInset,
        avatar: avatar,
        labels: labels,
      );
    } else {
      row = Material(
        color: selected ? colors.selectedRow : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsetsDirectional.only(start: 16, end: 4 + endInset),
            child: Row(
              children: [
                if (avatar != null) ...[avatar, const SizedBox(width: 16)],
                Expanded(child: labels),
                const SizedBox(width: 8),
                Checkbox(
                  value: selected,
                  activeColor: colors.accent,
                  checkColor: colors.onAccent,
                  side: BorderSide(color: colors.controlBorder, width: 2),
                  // Stays tappable at the limit so the user hears why
                  // nothing happened.
                  onChanged: (_) => onTap(),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Semantics(
      selected: selected,
      button: true,
      enabled: enabled,
      label: subtitle == null
          ? contact.displayName
          : '${contact.displayName}, $subtitle',
      excludeSemantics: true,
      child: row,
    );
  }
}

class _CupertinoRow extends StatefulWidget {
  const _CupertinoRow({
    required this.selected,
    required this.onTap,
    required this.showSeparator,
    required this.endInset,
    required this.avatar,
    required this.labels,
  });

  final bool selected;
  final VoidCallback onTap;
  final bool showSeparator;
  final double endInset;
  final Widget? avatar;
  final Widget labels;

  @override
  State<_CupertinoRow> createState() => _CupertinoRowState();
}

class _CupertinoRowState extends State<_CupertinoRow> {
  bool _pressed = false;

  void _press(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final colors = PickerScope.of(context).colors;
    final highlighted = widget.selected || _pressed;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _press(true),
      onTapCancel: () => _press(false),
      onTapUp: (_) => _press(false),
      onTap: widget.onTap,
      child: ColoredBox(
        color: highlighted ? colors.selectedRow : const Color(0x00000000),
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: 16),
          child: Row(
            children: [
              CheckCircle(selected: widget.selected),
              const SizedBox(width: 12),
              if (widget.avatar != null) ...[
                widget.avatar!,
                const SizedBox(width: 12),
              ],
              Expanded(
                child: DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: BoxDecoration(
                    border: widget.showSeparator
                        ? Border(
                            bottom: BorderSide(
                              color: colors.separator,
                              width: 0.5,
                            ),
                          )
                        : null,
                  ),
                  child: Padding(
                    padding: EdgeInsetsDirectional.only(
                      end: 16 + widget.endInset,
                    ),
                    child: SizedBox.expand(child: widget.labels),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The iOS selection circle: an empty ring, or a filled accent disc with a
/// check.
class CheckCircle extends StatelessWidget {
  const CheckCircle({super.key, required this.selected, this.size = 22});

  final bool selected;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = PickerScope.of(context).colors;
    return AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 150),
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? colors.accent : const Color(0x00000000),
        border: Border.all(
          color: selected ? colors.accent : colors.controlBorder,
          width: 1.5,
        ),
      ),
      child: selected
          ? Icon(
              CupertinoIcons.checkmark,
              size: size * 0.6,
              color: colors.onAccent,
            )
          : null,
    );
  }
}

/// The "New contact" row at the top of the list. It opens the phone's own
/// new-contact screen.
class NewContactTile extends StatelessWidget {
  const NewContactTile({
    super.key,
    required this.label,
    required this.onTap,
    this.endInset = 0,
    this.showAvatar = true,
  });

  final String label;
  final VoidCallback onTap;

  /// Room kept clear on the end side, for the A-Z index.
  final double endInset;

  /// False leaves out the round icon, to line up with rows without avatars.
  final bool showAvatar;

  @override
  Widget build(BuildContext context) {
    final scope = PickerScope.of(context);
    final colors = scope.colors;
    final text = PickerText.of(context);
    final cupertino = scope.cupertino;
    final radius = colors.avatarRadius ?? 20;

    final icon = Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        color: colors.accentContainer,
        shape: colors.avatarBorderRadius == null
            ? BoxShape.circle
            : BoxShape.rectangle,
        borderRadius: colors.avatarBorderRadius,
      ),
      child: Icon(
        cupertino ? CupertinoIcons.person_add : Icons.person_add_alt_1,
        size: radius,
        color: colors.onAccentContainer,
      ),
    );
    final title = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: (cupertino ? text.iosBody : text.mdBodyLarge)
          .merge(colors.nameStyle)
          .copyWith(color: colors.accent),
    );
    // Lines the icon up with the avatars below. iOS rows start with a check
    // circle, so the icon skips that space.
    final leadGap = cupertino ? 12.0 : 16.0;
    final row = Padding(
      padding: EdgeInsetsDirectional.only(start: 16, end: 16 + endInset),
      child: Row(
        children: [
          if (cupertino) const SizedBox(width: 22 + 12),
          if (showAvatar) ...[icon, SizedBox(width: leadGap)],
          Expanded(child: title),
        ],
      ),
    );
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: cupertino
          ? CupertinoButton(
              padding: EdgeInsets.zero,
              pressedOpacity: 0.5,
              onPressed: onTap,
              child: row,
            )
          : Material(
              color: Colors.transparent,
              child: InkWell(onTap: onTap, child: row),
            ),
    );
  }
}
