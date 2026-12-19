// Flutter 3.47 moved Material into package:material_ui. This package keeps
// importing flutter/material.dart so it works on Flutter 3.38 and later.
// ignore_for_file: deprecated_member_use

import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models.dart';

/// A round avatar with the contact's photo, or initials on a colour derived
/// from the name.
class ContactAvatar extends StatelessWidget {
  const ContactAvatar({
    super.key,
    required this.contact,
    this.thumbnail,
    this.backgroundColor,
    this.radius = 20,
  });

  final PickerContact contact;

  /// Loads the photo. Usually [MultiContactPickerController.thumbnail].
  final Future<Uint8List?>? thumbnail;

  /// Overrides the colour picked from the name.
  final Color? backgroundColor;

  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final hue = (contact.displayName.hashCode % 360).abs().toDouble();
    final bg =
        backgroundColor ??
        HSLColor.fromAHSL(1, hue, 0.45, dark ? 0.32 : 0.82).toColor();
    final fg = ThemeData.estimateBrightnessForColor(bg) == Brightness.dark
        ? Colors.white
        : Colors.black87;
    final initials = contact.initials;

    final fallback = CircleAvatar(
      radius: radius,
      backgroundColor: bg,
      foregroundColor: fg,
      child: initials.isEmpty
          ? Icon(Icons.person, size: radius, color: fg)
          : Text(
              initials,
              style: TextStyle(
                fontSize: radius * 0.75,
                fontWeight: FontWeight.w600,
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
          return CircleAvatar(
            radius: radius,
            backgroundColor: scheme.surfaceContainerHighest,
            backgroundImage: MemoryImage(bytes),
          );
        },
      ),
    );
  }
}
