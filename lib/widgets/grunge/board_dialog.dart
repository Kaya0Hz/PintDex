import 'package:flutter/material.dart';

import 'board.dart';
import 'grunge_assets.dart';
import 'grunge_widgets.dart';

/// Red that reads as text on a board, for things that can't be undone.
const Color _dangerRed = Color(0xFFF0503F);

/// A small window on a dark board, like the ones in Settings. It scrolls when
/// the screen or the keyboard leaves too little room.
class BoardDialog extends StatelessWidget {
  const BoardDialog({super.key, required this.title, required this.content, this.actions = const [], this.tone = NeonTone.green, this.danger = false});

  final String title;
  final Widget content;

  /// [PaintStrip]s, the main choice last.
  final List<Widget> actions;
  final NeonTone tone;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    // Three choices, or large text, don't fit side by side: the main one is
    // then on top.
    final stacked = actions.length > 2 || MediaQuery.textScalerOf(context).scale(10) > 13;
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Stack(
          children: [
            Positioned.fill(child: BoardBackdrop(BoardArt.boards[danger ? 3 : 4])),
            Padding(
              padding: const EdgeInsets.fromLTRB(26, 26, 26, 24),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        title.toUpperCase(),
                        style: TextStyle(
                          fontFamily: stencilFontFamily,
                          fontFamilyFallback: stencilFontFallback,
                          fontSize: 22,
                          height: 1.2,
                          letterSpacing: 1.5,
                          color: danger ? _dangerRed : (tone == NeonTone.green ? tone.color : boardPurple),
                          shadows: const [Shadow(color: Colors.black, blurRadius: 2, offset: Offset(0, 2))],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    DefaultTextStyle.merge(style: boardText(color: boardInk, size: 15.5), child: content),
                    if (actions.isNotEmpty) const SizedBox(height: 20),
                    if (stacked)
                      for (final (index, action) in actions.reversed.indexed) ...[if (index > 0) const SizedBox(height: 8), action]
                    else
                      Row(
                        children: [
                          for (final (index, action) in actions.indexed) ...[if (index > 0) const SizedBox(width: 10), Expanded(child: action)],
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A text field on a [BoardDialog]: words on a painted line.
InputDecoration boardFieldDecoration({required String label, String? error}) {
  UnderlineInputBorder line(Color color, double width) => UnderlineInputBorder(borderSide: BorderSide(color: color, width: width));
  final green = NeonTone.green.color;
  return InputDecoration(
    labelText: label,
    labelStyle: boardText(),
    errorText: error,
    errorStyle: boardText(color: _dangerRed, size: 13),
    filled: false,
    enabledBorder: line(green.withValues(alpha: 0.6), 1.5),
    focusedBorder: line(green, 2),
    errorBorder: line(_dangerRed, 1.5),
    focusedErrorBorder: line(_dangerRed, 2),
  );
}
