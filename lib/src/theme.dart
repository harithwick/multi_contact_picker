// Flutter 3.47 moved Material and Cupertino into their own packages. This
// package keeps importing the SDK libraries so it works on Flutter 3.38 and
// later.
// ignore_for_file: deprecated_member_use

import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Which platform's look the picker uses.
enum PickerStyle {
  /// Cupertino on iOS and macOS, Material 3 everywhere else.
  adaptive,

  /// Material 3 on every platform.
  material,

  /// Cupertino on every platform.
  cupertino;

  /// Whether this style draws Cupertino widgets in [context].
  bool isCupertino(BuildContext context) => switch (this) {
    PickerStyle.material => false,
    PickerStyle.cupertino => true,
    PickerStyle.adaptive => switch (Theme.of(context).platform) {
      TargetPlatform.iOS || TargetPlatform.macOS => true,
      _ => false,
    },
  };
}

/// The picker's colours.
///
/// By default they come from the app: the Material [ColorScheme] on Android,
/// and on iOS the Cupertino primary colour (or a brighter version of the
/// Material primary) on Apple's grouped-list neutrals. Add one to
/// [ThemeData.extensions] to set every colour yourself.
@immutable
class MultiContactPickerTheme extends ThemeExtension<MultiContactPickerTheme> {
  const MultiContactPickerTheme({
    required this.accent,
    required this.onAccent,
    required this.accentContainer,
    required this.onAccentContainer,
    required this.surface,
    required this.surfaceGrouped,
    required this.surfaceFill,
    required this.surfaceRaised,
    required this.ink,
    required this.inkMuted,
    required this.selectedRow,
    required this.separator,
    required this.controlBorder,
    required this.toastBackground,
    required this.toastForeground,
    required this.toastAction,
    required this.avatarInk,
    required this.avatarColors,
    this.nameStyle,
    this.subtitleStyle,
    this.sectionStyle,
    this.avatarRadius,
    this.avatarBorderRadius,
  });

  /// The Material 3 colours, taken from [scheme].
  factory MultiContactPickerTheme.material(ColorScheme scheme) {
    final dark = scheme.brightness == Brightness.dark;
    return MultiContactPickerTheme(
      accent: scheme.primary,
      onAccent: scheme.onPrimary,
      accentContainer: scheme.primaryContainer,
      onAccentContainer: scheme.onPrimaryContainer,
      surface: scheme.surface,
      surfaceGrouped: scheme.surfaceContainerLow,
      surfaceFill: scheme.surfaceContainerHigh,
      surfaceRaised: scheme.surfaceContainer,
      ink: scheme.onSurface,
      inkMuted: scheme.onSurfaceVariant,
      selectedRow: Color.alphaBlend(
        scheme.primary.withValues(alpha: dark ? 0.16 : 0.10),
        scheme.surface,
      ),
      separator: scheme.outlineVariant,
      controlBorder: scheme.outline,
      toastBackground: scheme.inverseSurface,
      toastForeground: scheme.onInverseSurface,
      toastAction: scheme.inversePrimary,
      avatarInk: dark ? _avatarInkDark : _avatarInkLight,
      avatarColors: dark ? _avatarsDark : _avatarsLight,
    );
  }

  /// The iOS colours: Apple's neutrals with [accent] as the tint.
  factory MultiContactPickerTheme.cupertino({
    required Brightness brightness,
    Color? accent,
  }) {
    final dark = brightness == Brightness.dark;
    final a = _readableAccent(
      accent ?? (dark ? _iosAccentDark : _iosAccentLight),
      dark,
    );
    final h = HSLColor.fromColor(a);
    final surface = dark ? const Color(0xFF000000) : const Color(0xFFFFFFFF);
    return MultiContactPickerTheme(
      accent: a,
      onAccent: _contrast(const Color(0xFFFFFFFF), a) >= 4.5
          ? const Color(0xFFFFFFFF)
          : h
                .withLightness(0.12)
                .withSaturation(math.min(h.saturation, 0.4))
                .toColor(),
      accentContainer: dark
          ? h
                .withLightness(0.24)
                .withSaturation(math.min(h.saturation, 0.45))
                .toColor()
          : h
                .withLightness(0.94)
                .withSaturation(math.min(h.saturation, 0.75))
                .toColor(),
      onAccentContainer: dark
          ? h.withLightness(0.90).toColor()
          : h
                .withLightness(0.25)
                .withSaturation(math.min(h.saturation, 0.6))
                .toColor(),
      surface: surface,
      surfaceGrouped: dark ? const Color(0xFF1C1C1E) : const Color(0xFFF2F2F7),
      surfaceFill: dark ? const Color(0xFF1C1C1E) : const Color(0xFFEEEEF0),
      surfaceRaised: dark ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF),
      ink: dark ? const Color(0xFFFFFFFF) : const Color(0xFF000000),
      inkMuted: dark ? const Color(0xFFAEAEB2) : const Color(0xFF6C6C70),
      selectedRow: Color.alphaBlend(
        a.withValues(alpha: dark ? 0.18 : 0.09),
        surface,
      ),
      separator: dark ? const Color(0xFF38383A) : const Color(0xFFC6C6C8),
      controlBorder: dark ? const Color(0xFF7C7C80) : const Color(0xFF86868B),
      toastBackground: dark ? const Color(0xFFE5E5EA) : const Color(0xFF2C2C2E),
      toastForeground: dark ? const Color(0xFF000000) : const Color(0xFFFFFFFF),
      toastAction: dark ? _iosAccentLight : _iosAccentDark,
      avatarInk: dark ? _avatarInkDark : _avatarInkLight,
      avatarColors: dark ? _avatarsDark : _avatarsLight,
    );
  }

  /// The colours for the Cupertino or Material look in [context]: the app's
  /// extension if it set one, otherwise the defaults described on
  /// [MultiContactPickerTheme].
  static MultiContactPickerTheme of(
    BuildContext context, {
    required bool cupertino,
  }) {
    final theme = Theme.of(context);
    final custom = theme.extension<MultiContactPickerTheme>();
    if (custom != null) return custom;
    if (!cupertino) return MultiContactPickerTheme.material(theme.colorScheme);

    final hasMaterialTheme =
        context.findAncestorWidgetOfExactType<Theme>() != null;
    final override = theme.cupertinoOverrideTheme;
    final Brightness brightness;
    Color? accent;
    if (hasMaterialTheme) {
      brightness = theme.brightness;
      accent =
          override?.primaryColor ??
          _brighten(theme.colorScheme.primary, brightness);
    } else {
      // A CupertinoApp: its own theme says it all.
      final cupertinoTheme = CupertinoTheme.of(context);
      brightness = CupertinoTheme.brightnessOf(context);
      accent = cupertinoTheme.primaryColor;
    }
    if (accent is CupertinoDynamicColor) {
      accent = accent.resolveFrom(context);
    }
    return MultiContactPickerTheme.cupertino(
      brightness: brightness,
      accent: accent,
    );
  }

  /// The colour for things that are chosen or act: checks, Done, index letters.
  final Color accent;

  /// Text and checks on [accent].
  final Color onAccent;

  /// iOS chips and the index bubble.
  final Color accentContainer;

  /// Text on [accentContainer].
  final Color onAccentContainer;

  /// The screen.
  final Color surface;

  /// iOS section headers and the limited-access card.
  final Color surfaceGrouped;

  /// The search field.
  final Color surfaceFill;

  /// Sheets and dialogs.
  final Color surfaceRaised;

  /// Primary text.
  final Color ink;

  /// Secondary text and icons.
  final Color inkMuted;

  /// The background of a selected row.
  final Color selectedRow;

  /// Hairlines between iOS rows.
  final Color separator;

  /// Unselected checkboxes and chip outlines.
  final Color controlBorder;

  /// The limit notice.
  final Color toastBackground;

  /// Text on [toastBackground].
  final Color toastForeground;

  /// An action on [toastBackground].
  final Color toastAction;

  /// Initials on [avatarColors].
  final Color avatarInk;

  /// Avatar backgrounds. Each contact gets one from a hash of its name.
  final List<Color> avatarColors;

  /// Merged over the default style of each contact's name.
  final TextStyle? nameStyle;

  /// Merged over the default style of the line under the name.
  final TextStyle? subtitleStyle;

  /// Merged over the default style of the section letters.
  final TextStyle? sectionStyle;

  /// The avatar's radius. 20 by default.
  final double? avatarRadius;

  /// Rounds the avatar's corners instead of making it a circle, such as
  /// `BorderRadius.circular(8)` for rounded squares.
  final BorderRadius? avatarBorderRadius;

  @override
  MultiContactPickerTheme copyWith({
    Color? accent,
    Color? onAccent,
    Color? accentContainer,
    Color? onAccentContainer,
    Color? surface,
    Color? surfaceGrouped,
    Color? surfaceFill,
    Color? surfaceRaised,
    Color? ink,
    Color? inkMuted,
    Color? selectedRow,
    Color? separator,
    Color? controlBorder,
    Color? toastBackground,
    Color? toastForeground,
    Color? toastAction,
    Color? avatarInk,
    List<Color>? avatarColors,
    TextStyle? nameStyle,
    TextStyle? subtitleStyle,
    TextStyle? sectionStyle,
    double? avatarRadius,
    BorderRadius? avatarBorderRadius,
  }) {
    return MultiContactPickerTheme(
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      accentContainer: accentContainer ?? this.accentContainer,
      onAccentContainer: onAccentContainer ?? this.onAccentContainer,
      surface: surface ?? this.surface,
      surfaceGrouped: surfaceGrouped ?? this.surfaceGrouped,
      surfaceFill: surfaceFill ?? this.surfaceFill,
      surfaceRaised: surfaceRaised ?? this.surfaceRaised,
      ink: ink ?? this.ink,
      inkMuted: inkMuted ?? this.inkMuted,
      selectedRow: selectedRow ?? this.selectedRow,
      separator: separator ?? this.separator,
      controlBorder: controlBorder ?? this.controlBorder,
      toastBackground: toastBackground ?? this.toastBackground,
      toastForeground: toastForeground ?? this.toastForeground,
      toastAction: toastAction ?? this.toastAction,
      avatarInk: avatarInk ?? this.avatarInk,
      avatarColors: avatarColors ?? this.avatarColors,
      nameStyle: nameStyle ?? this.nameStyle,
      subtitleStyle: subtitleStyle ?? this.subtitleStyle,
      sectionStyle: sectionStyle ?? this.sectionStyle,
      avatarRadius: avatarRadius ?? this.avatarRadius,
      avatarBorderRadius: avatarBorderRadius ?? this.avatarBorderRadius,
    );
  }

  @override
  MultiContactPickerTheme lerp(MultiContactPickerTheme? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return MultiContactPickerTheme(
      accent: c(accent, other.accent),
      onAccent: c(onAccent, other.onAccent),
      accentContainer: c(accentContainer, other.accentContainer),
      onAccentContainer: c(onAccentContainer, other.onAccentContainer),
      surface: c(surface, other.surface),
      surfaceGrouped: c(surfaceGrouped, other.surfaceGrouped),
      surfaceFill: c(surfaceFill, other.surfaceFill),
      surfaceRaised: c(surfaceRaised, other.surfaceRaised),
      ink: c(ink, other.ink),
      inkMuted: c(inkMuted, other.inkMuted),
      selectedRow: c(selectedRow, other.selectedRow),
      separator: c(separator, other.separator),
      controlBorder: c(controlBorder, other.controlBorder),
      toastBackground: c(toastBackground, other.toastBackground),
      toastForeground: c(toastForeground, other.toastForeground),
      toastAction: c(toastAction, other.toastAction),
      avatarInk: c(avatarInk, other.avatarInk),
      avatarColors: t < 0.5 ? avatarColors : other.avatarColors,
      nameStyle: TextStyle.lerp(nameStyle, other.nameStyle, t),
      subtitleStyle: TextStyle.lerp(subtitleStyle, other.subtitleStyle, t),
      sectionStyle: TextStyle.lerp(sectionStyle, other.sectionStyle, t),
      avatarRadius: lerpDouble(avatarRadius, other.avatarRadius, t),
      avatarBorderRadius: BorderRadius.lerp(
        avatarBorderRadius,
        other.avatarBorderRadius,
        t,
      ),
    );
  }

  static const _iosAccentLight = Color(0xFF4B4FD6);
  static const _iosAccentDark = Color(0xFFA5A8FF);
  static const _avatarInkLight = Color(0xFF1A1C1C);
  static const _avatarInkDark = Color(0xFFF2F2F2);
  static const _avatarsLight = [
    Color(0xFFFAD8C8),
    Color(0xFFD6E4C3),
    Color(0xFFC9DDF0),
    Color(0xFFE7D3EE),
    Color(0xFFF3E3B5),
    Color(0xFFC6E9E4),
  ];
  static const _avatarsDark = [
    Color(0xFF6B3A2A),
    Color(0xFF3D5230),
    Color(0xFF2B4A66),
    Color(0xFF553863),
    Color(0xFF5E4E1F),
    Color(0xFF23524C),
  ];

  /// iOS tints are brighter than Material's muted primaries: keep the hue,
  /// lift the saturation.
  static Color _brighten(Color primary, Brightness brightness) {
    final h = HSLColor.fromColor(primary);
    if (h.saturation < 0.15) return primary; // a grey brand stays grey
    return brightness == Brightness.dark
        ? h.withSaturation(1).withLightness(0.82).toColor()
        : h
              .withSaturation(math.max(h.saturation, 0.63))
              .withLightness(0.57)
              .toColor();
  }

  /// Darkens (light) or lightens (dark) [accent] until it reads on the screen.
  static Color _readableAccent(Color accent, bool dark) {
    final surface = dark ? const Color(0xFF1C1C1E) : const Color(0xFFF2F2F7);
    var h = HSLColor.fromColor(accent);
    for (var i = 0; i < 40 && _contrast(h.toColor(), surface) < 4.5; i++) {
      h = h.withLightness(
        (h.lightness + (dark ? 0.02 : -0.02)).clamp(0.0, 1.0),
      );
    }
    return h.toColor();
  }

  static double _contrast(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
  }
}
