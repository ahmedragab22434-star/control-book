import 'package:flutter/material.dart';

import '../services/arabic_text.dart';

/// بيعرض النص مع تظليل الكلمات اللي اتطابقت مع السؤال.
class HighlightedText extends StatelessWidget {
  final String text;
  final List<String> terms;
  final int? maxLines;
  final TextStyle? style;

  const HighlightedText(this.text,
      {super.key, required this.terms, this.maxLines, this.style});

  static final _word = RegExp(
      r'[\p{L}\p{N}ً-ٰٟـ]+',
      unicode: true);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = style ?? DefaultTextStyle.of(context).style.copyWith(height: 1.7);
    final hl = base.copyWith(
      backgroundColor: scheme.tertiaryContainer,
      color: scheme.onTertiaryContainer,
      fontWeight: FontWeight.bold,
    );

    final spans = <TextSpan>[];
    var last = 0;
    for (final m in _word.allMatches(text)) {
      if (m.start > last) spans.add(TextSpan(text: text.substring(last, m.start)));
      final w = m.group(0)!;
      final n = normalizeWord(w);
      final hit = n.isNotEmpty && terms.any((t) => n.startsWith(t));
      spans.add(TextSpan(text: w, style: hit ? hl : null));
      last = m.end;
    }
    if (last < text.length) spans.add(TextSpan(text: text.substring(last)));

    return Text.rich(
      TextSpan(style: base, children: spans),
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
    );
  }
}
