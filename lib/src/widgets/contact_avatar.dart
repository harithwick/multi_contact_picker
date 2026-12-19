// Flutter 3.47 moved Material into package:material_ui. This package keeps
// importing flutter/material.dart so it works on Flutter 3.38 and later.
// ignore_for_file: deprecated_member_use

import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';

/// The contact's photo, or initials on one of the theme's avatar colours.
///
/// The colour comes from a stable hash of the name, so a person keeps their
/// colour between launches.
class ContactAvatar extends StatelessWidget {
  const ContactAvatar({
    super.key,
    required this.contact,
    required this.colors,
    this.thumbnail,
    this.backgroundColor,
    this.radius,
  });

  final PickerContact contact;
  final MultiContactPickerTheme colors;

  /// Loads the photo. Usually [MultiContactPickerController.thumbnail].
  final Future<Uint8List?>? thumbnail;

  /// Overrides the colour picked from the name.
  final Color? backgroundColor;

  /// Defaults to [MultiContactPickerTheme.avatarRadius], then 20.
  final double? radius;

  /// The index into [MultiContactPickerTheme.avatarColors] for [name].
  static int colorIndex(String name, int count) {
    // FNV-1a: String.hashCode is not guaranteed to be stable.
    var hash = 0x811c9dc5;
    for (final unit in name.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
    }
    return hash % count;
  }

  @override
  Widget build(BuildContext context) {
    final palette = colors.avatarColors;
    final bg =
        backgroundColor ??
        palette[colorIndex(contact.displayName, palette.length)];
    final fg = backgroundColor == null
        ? colors.avatarInk
        : (ThemeData.estimateBrightnessForColor(bg) == Brightness.dark
              ? Colors.white
              : Colors.black87);
    final initials = contact.initials;
    final radius = this.radius ?? colors.avatarRadius ?? 20;
    final corners = colors.avatarBorderRadius;
    final decoration = corners == null
        ? BoxDecoration(color: bg, shape: BoxShape.circle)
        : BoxDecoration(color: bg, borderRadius: corners);

    final fallback = Container(
      width: radius * 2,
      height: radius * 2,
      alignment: Alignment.center,
      decoration: decoration,
      child: initials.isEmpty
          ? Icon(Icons.person, size: radius, color: fg)
          : Text(
              initials,
              style: TextStyle(
                fontSize: radius * 0.75,
                fontWeight: FontWeight.w600,
                color: fg,
                height: 1,
              ),
              maxLines: 1,
              textScaler: TextScaler.noScaling,
            ),
    );
    if (thumbnail == null) return ExcludeSemantics(child: fallback);

    return ExcludeSemantics(
      child: FutureBuilder<Uint8List?>(
        future: thumbnail,
        builder: (context, snapshot) {
          final bytes = snapshot.data;
          if (bytes == null || bytes.isEmpty) return fallback;
          return Container(
            width: radius * 2,
            height: radius * 2,
            decoration: decoration.copyWith(
              image: DecorationImage(
                image: MemoryImage(bytes),
                fit: BoxFit.cover,
              ),
            ),
          );
        },
      ),
    );
  }
}
