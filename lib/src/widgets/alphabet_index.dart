// Flutter 3.47 moved Material into package:material_ui. This package keeps
// importing flutter/material.dart so it works on Flutter 3.38 and later.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

/// A vertical strip of letters. Tapping or dragging over it calls [onLetter].
class AlphabetIndex extends StatefulWidget {
  const AlphabetIndex({
    super.key,
    required this.letters,
    required this.onLetter,
  });

  final List<String> letters;
  final ValueChanged<String> onLetter;

  @override
  State<AlphabetIndex> createState() => _AlphabetIndexState();
}

class _AlphabetIndexState extends State<AlphabetIndex> {
  static const _maxLetterHeight = 18.0;
  static const _minLetterHeight = 11.0;
  String? _active;

  void _handle(Offset local, double top, double span) {
    final letters = widget.letters;
    if (letters.isEmpty || span <= 0) return;
    final i = ((local.dy - top) / span * letters.length).floor().clamp(
      0,
      letters.length - 1,
    );
    final letter = letters[i];
    if (letter != _active) {
      setState(() => _active = letter);
      widget.onLetter(letter);
    }
  }

  void _end() => setState(() => _active = null);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        final letters = widget.letters;
        // Letters sit close together in the middle. When there isn't room
        // for all of them (landscape), every other one is drawn as a dot,
        // but dragging still reaches every letter.
        final fits = height / letters.length >= _minLetterHeight;
        final letterHeight = fits
            ? (height / letters.length).clamp(0.0, _maxLetterHeight)
            : height / letters.length;
        final span = letterHeight * letters.length;
        final top = (height - span) / 2;
        final step = fits ? 1 : (_minLetterHeight / letterHeight).ceil();

        Widget label(int i) {
          final show = i % step == 0;
          return SizedBox(
            height: letterHeight,
            child: Center(
              child: show
                  ? FittedBox(
                      child: Text(
                        letters[i],
                        textScaler: TextScaler.noScaling,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  : (i % step == step ~/ 2
                        ? Container(
                            width: 3,
                            height: 3,
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary,
                              shape: BoxShape.circle,
                            ),
                          )
                        : const SizedBox.shrink()),
            ),
          );
        }

        return Stack(
          clipBehavior: Clip.none,
          children: [
            // Screen reader users have the search field instead.
            ExcludeSemantics(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => _handle(d.localPosition, top, span),
                onTapUp: (_) => _end(),
                onVerticalDragStart: (d) => _handle(d.localPosition, top, span),
                onVerticalDragUpdate: (d) =>
                    _handle(d.localPosition, top, span),
                onVerticalDragEnd: (_) => _end(),
                onVerticalDragCancel: _end,
                child: SizedBox(
                  width: 24,
                  height: height,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < letters.length; i++) label(i),
                    ],
                  ),
                ),
              ),
            ),
            if (_active != null)
              Positioned(
                right: 40,
                top: height / 2 - 32,
                child: IgnorePointer(
                  child: Container(
                    width: 64,
                    height: 64,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      _active!,
                      textScaler: TextScaler.noScaling,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
