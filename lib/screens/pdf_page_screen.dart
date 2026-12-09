import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';

import '../services/library_db.dart';
import 'passage_screen.dart';

/// عرض صفحة الـ PDF الأصلية زي ما هي في الملف (بالصور والجداول والتنسيق).
/// بيفتح على صفحة النتيجة، وتقدر تكبّر بإصبعين وتقلّب لباقي الصفحات.
class PdfPageScreen extends StatefulWidget {
  final SearchHit hit;
  final List<String> terms;
  const PdfPageScreen({super.key, required this.hit, required this.terms});

  @override
  State<PdfPageScreen> createState() => _PdfPageScreenState();
}

class _PdfPageScreenState extends State<PdfPageScreen> {
  final _controller = PdfViewerController();
  int _page = 1;
  int _total = 0;

  @override
  void initState() {
    super.initState();
    _page = widget.hit.unit;
  }

  void _goTo(int page) {
    if (page < 1 || (_total > 0 && page > _total)) return;
    _controller.goToPage(pageNumber: page);
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.hit;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(h.bookTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(_total > 0 ? 'صفحة $_page من $_total' : 'صفحة $_page',
              style: const TextStyle(fontSize: 13, color: Colors.white70)),
        ]),
        actions: [
          IconButton(
            tooltip: 'النص المستخرج',
            icon: const Icon(Icons.notes),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => PassageScreen(hit: h, terms: widget.terms),
            )),
          ),
        ],
      ),
      body: Directionality(
        // عارض الـ PDF بيشتغل أحسن من الشمال لليمين
        textDirection: TextDirection.ltr,
        child: PdfViewer.file(
          h.storedPath,
          controller: _controller,
          initialPageNumber: h.unit,
          params: PdfViewerParams(
            onViewerReady: (document, controller) {
              setState(() => _total = document.pages.length);
            },
            onPageChanged: (pageNumber) {
              if (pageNumber != null && mounted) {
                setState(() => _page = pageNumber);
              }
            },
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          color: scheme.surfaceContainer,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(children: [
            IconButton(
              tooltip: 'الصفحة اللي قبلها',
              icon: const Icon(Icons.chevron_right),
              onPressed: () => _goTo(_page - 1),
            ),
            Expanded(
              child: TextButton.icon(
                icon: const Icon(Icons.my_location, size: 18),
                label: Text('صفحة النتيجة (${h.unit})'),
                onPressed: () => _goTo(h.unit),
              ),
            ),
            IconButton(
              tooltip: 'الصفحة اللي بعدها',
              icon: const Icon(Icons.chevron_left),
              onPressed: () => _goTo(_page + 1),
            ),
          ]),
        ),
      ),
    );
  }
}
