// Flutter 3.47 moved Material into package:material_ui. This package keeps
// importing flutter/material.dart so it works on Flutter 3.38 and later.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../strings.dart';
import '../theme.dart';

/// What every part of the picker needs: the platform look, the colours and
/// the strings.
class PickerScope extends InheritedWidget {
  const PickerScope({
    super.key,
    required this.cupertino,
    required this.colors,
    required this.strings,
    required super.child,
  });

  final bool cupertino;
  final MultiContactPickerTheme colors;
  final MultiContactPickerStrings strings;

  static PickerScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<PickerScope>();
    assert(scope != null, 'Picker parts must be inside a PickerScope.');
    return scope!;
  }

  @override
  bool updateShouldNotify(PickerScope old) =>
      cupertino != old.cupertino ||
      colors != old.colors ||
      strings != old.strings;
}

/// The design system's type styles. iOS sizes follow Apple's text styles at
/// the default Dynamic Type size; Android uses the Material 3 scale. Both keep
/// the app's font family.
class PickerText {
  PickerText._(this._base, this._theme);

  factory PickerText.of(BuildContext context) {
    final theme = Theme.of(context);
    return PickerText._(
      theme.textTheme.bodyLarge ?? const TextStyle(),
      theme.textTheme,
    );
  }

  final TextStyle _base;
  final TextTheme _theme;

  TextStyle _ios(double size, double line, FontWeight weight, double spacing) =>
      _base.copyWith(
        fontSize: size,
        height: line / size,
        fontWeight: weight,
        letterSpacing: spacing,
      );

  TextStyle get iosNavTitle => _ios(17, 22, FontWeight.w600, -0.41);
  TextStyle get iosBody => _ios(17, 22, FontWeight.w400, -0.41);
  TextStyle get iosButton => _ios(17, 22, FontWeight.w600, -0.41);
  TextStyle get iosSubhead => _ios(15, 20, FontWeight.w400, -0.24);
  TextStyle get iosSection => _ios(15, 20, FontWeight.w600, -0.24);
  TextStyle get iosMessageTitle => _ios(20, 25, FontWeight.w600, -0.45);
  TextStyle get iosFootnote => _ios(13, 18, FontWeight.w400, -0.08);
  TextStyle get iosIndex => _ios(11, 13, FontWeight.w600, 0.07);

  TextStyle get mdTitleLarge => _theme.titleLarge ?? _base;
  TextStyle get mdTitleMedium => _theme.titleMedium ?? _base;
  TextStyle get mdTitleSmall => _theme.titleSmall ?? _base;
  TextStyle get mdBodyLarge => _theme.bodyLarge ?? _base;
  TextStyle get mdBodyMedium => _theme.bodyMedium ?? _base;
  TextStyle get mdLabelLarge => _theme.labelLarge ?? _base;
  TextStyle get mdLabelSmall => _theme.labelSmall ?? _base;
}
