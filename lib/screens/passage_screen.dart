import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/library_db.dart';
import '../services/library_service.dart';
import '../widgets/highlighted_text.dart';

/// عرض النتيجة كاملة مع الفقرات اللي قبلها وبعدها (السياق).
class PassageScreen extends StatefulWidget {
  final SearchHit hit;
  final List<String> terms;
  const PassageScreen({super.key, required this.hit, required this.terms});

  @override
  State<PassageScreen> createState() => _PassageScreenState();
}

class _PassageScreenState extends State<PassageScreen> {
  late List<SearchHit> _context;
  final _mainKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _context = LibraryService.instance.context(widget.hit);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _mainKey.currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx, alignment: 0.2);
    });
  }

  void _copy() {
    final h = widget.hit;
    Clipboard.setData(ClipboardData(
        text: '${h.content}\n\n— ${h.bookTitle}، ${h.unitLabel} ${h.unit}'));
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('اتنسخ النص مع المصدر')));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final h = widget.hit;
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(h.bookTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
          Text('${h.unitLabel} ${h.unit}',
              style: TextStyle(fontSize: 13, color: scheme.outline)),
        ]),
        actions: [
          IconButton(
              onPressed: _copy,
              icon: const Icon(Icons.copy),
              tooltip: 'نسخ مع المصدر'),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final p in _context)
                _PassageBlock(
                  key: p.passageId == h.passageId ? _mainKey : null,
                  passage: p,
                  terms: widget.terms,
                  isMain: p.passageId == h.passageId,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PassageBlock extends StatelessWidget {
  final SearchHit passage;
  final List<String> terms;
  final bool isMain;
  const _PassageBlock(
      {super.key,
      required this.passage,
      required this.terms,
      required this.isMain});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = TextStyle(
      fontSize: 17,
      height: 1.9,
      color: isMain ? scheme.onSurface : scheme.onSurface.withValues(alpha: 0.6),
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isMain ? scheme.primaryContainer.withValues(alpha: 0.35) : null,
        borderRadius: BorderRadius.circular(16),
        border: isMain
            ? Border.all(color: scheme.primary.withValues(alpha: 0.6), width: 1.5)
            : null,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${passage.unitLabel} ${passage.unit}',
            style: TextStyle(fontSize: 12, color: scheme.outline)),
        const SizedBox(height: 4),
        SelectionArea(
          child: HighlightedText(passage.content,
              terms: isMain ? terms : const [], style: style),
        ),
      ]),
    );
  }
}
