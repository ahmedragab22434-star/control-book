import 'dart:io';

import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

import '../services/library_db.dart';
import 'passage_screen.dart';

/// عرض صفحة الـ PDF الأصلية زي ما هي في الملف (بالصور والجداول والتنسيق).
/// بيفتح على صفحة النتيجة، وتقدر تكبّر بصباعين وتقلّب لباقي الصفحات.
class PdfPageScreen extends StatefulWidget {
  final SearchHit hit;
  final List<String> terms;
  const PdfPageScreen({super.key, required this.hit, required this.terms});

  @override
  State<PdfPageScreen> createState() => _PdfPageScreenState();
}

class _PdfPageScreenState extends State<PdfPageScreen> {
  final _controller = PdfViewerController();
  late int _page = widget.hit.unit;
  int _total = 0;

  void _goTo(int page) {
    if (page < 1 || (_total > 0 && page > _total)) return;
    _controller.jumpToPage(page);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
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
        textDirection: TextDirection.ltr,
        child: SfPdfViewer.file(
          File(h.storedPath),
          controller: _controller,
          canShowScrollHead: true,
          canShowPaginationDialog: false,
          enableDoubleTapZooming: true,
          onDocumentLoaded: (details) {
            setState(() => _total = details.document.pages.count);
            _controller.jumpToPage(h.unit);
          },
          onPageChanged: (details) {
            if (mounted) setState(() => _page = details.newPageNumber);
          },
          onDocumentLoadFailed: (details) {
            ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('مش قادر أفتح الملف: ${details.description}')));
          },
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
