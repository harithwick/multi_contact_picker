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
  String? _active;

  void _handle(Offset local, double height) {
    if (widget.letters.isEmpty || height <= 0) return;
    final i = (local.dy / height * widget.letters.length).floor().clamp(
      0,
      widget.letters.length - 1,
    );
    final letter = widget.letters[i];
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
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Semantics(
              label: 'Alphabet index',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => _handle(d.localPosition, height),
                onTapUp: (_) => _end(),
                onVerticalDragStart: (d) => _handle(d.localPosition, height),
                onVerticalDragUpdate: (d) => _handle(d.localPosition, height),
                onVerticalDragEnd: (_) => _end(),
                onVerticalDragCancel: _end,
                child: SizedBox(
                  width: 24,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      for (final l in widget.letters)
                        Flexible(
                          child: FittedBox(
                            child: Text(
                              l,
                              textScaler: TextScaler.noScaling,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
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
