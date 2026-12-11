import 'dart:io';

import 'package:flutter/material.dart';

import '../brand.dart';
import '../services/library_db.dart';
import '../services/library_service.dart';
import '../widgets/ai_settings_dialog.dart';
import '../widgets/highlighted_text.dart';
import 'passage_screen.dart';
import 'pdf_page_screen.dart';

class SearchScreen extends StatefulWidget {
  final VoidCallback onOpenLibrary;
  const SearchScreen({super.key, required this.onOpenLibrary});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _lib = LibraryService.instance;
  final _controller = TextEditingController();
  List<SearchHit>? _results;
  List<String> _terms = [];
  final Set<int> _selectedBooks = {};
  String _lastQuery = '';
  bool _searching = false;
  int _searchToken = 0;

  // الإجابة المكتوبة (على النت)
  String? _answer;
  String? _answerError;
  bool _answering = false;

  @override
  void initState() {
    super.initState();
    _lib.addListener(_onLibraryChanged);
  }

  @override
  void dispose() {
    _lib.removeListener(_onLibraryChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onLibraryChanged() {
    // لو اتمسح كتاب كان متحدد في الفلتر
    _selectedBooks.removeWhere((id) => !_lib.books.any((b) => b.id == id));
    if (mounted) setState(() {});
  }

  Future<void> _search() async {
    final q = _controller.text.trim();
    if (q.isEmpty) return;
    FocusScope.of(context).unfocus();
    final token = ++_searchToken;
    setState(() {
      _lastQuery = q;
      _terms = LibraryDb.highlightTerms(q);
      _searching = true;
      _answer = null;
      _answerError = null;
    });
    final results = await _lib.search(q, bookIds: _selectedBooks);
    if (!mounted || token != _searchToken) return;
    setState(() {
      _results = results;
      _searching = false;
    });
  }

  Future<void> _ask() async {
    if ((_lib.apiKey ?? '').isEmpty) {
      await showAiSettings(context);
      if ((_lib.apiKey ?? '').isEmpty) return;
    }
    final results = _results;
    if (results == null || results.isEmpty) return;
    setState(() {
      _answering = true;
      _answer = null;
      _answerError = null;
    });
    try {
      final a = await _lib.askOnline(_lastQuery, results);
      if (mounted) setState(() => _answer = a);
    } catch (e) {
      if (mounted) setState(() => _answerError = '$e');
    } finally {
      if (mounted) setState(() => _answering = false);
    }
  }

  Future<void> _pickBooks() async {
    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.7),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              ListTile(
                title: const Text('ابحث في',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                trailing: TextButton(
                  onPressed: () => setSheet(() => _selectedBooks.clear()),
                  child: const Text('كل الكتب'),
                ),
              ),
              Flexible(
                child: ListView(shrinkWrap: true, children: [
                  for (final b in _lib.books)
                    CheckboxListTile(
                      value: _selectedBooks.contains(b.id),
                      title: Text(b.title),
                      onChanged: (v) => setSheet(() {
                        v == true
                            ? _selectedBooks.add(b.id)
                            : _selectedBooks.remove(b.id);
                      }),
                    ),
                ]),
              ),
            ]),
          ),
        );
      }),
    );
    setState(() {});
    if (_lastQuery.isNotEmpty) _search();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final noBooks = _lib.books.isEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(Brand.appName, style: TextStyle(fontWeight: FontWeight.bold)),
            Text(Brand.appSubtitle,
                style: TextStyle(fontSize: 13, color: Colors.white70)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'إعدادات الذكاء الاصطناعي',
            icon: const Icon(Icons.auto_awesome),
            onPressed: () => showAiSettings(context),
          ),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TextField(
            controller: _controller,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _search(),
            minLines: 1,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: 'اوصف اللي محتاجه بكلامك… مثلاً: إزاي أوصل موتور ستار دلتا بتايمر',
              filled: true,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  borderSide: BorderSide.none),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                icon: const Icon(Icons.arrow_circle_left),
                color: scheme.primary,
                tooltip: 'بحث',
                onPressed: _search,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            ActionChip(
              avatar: const Icon(Icons.filter_list, size: 18),
              label: Text(_selectedBooks.isEmpty
                  ? 'كل الكتب (${_lib.books.length})'
                  : '${_selectedBooks.length} كتاب محدد'),
              onPressed: noBooks ? null : _pickBooks,
            ),
            const Spacer(),
            if (_results != null)
              Text('${_results!.length} صفحة',
                  style: TextStyle(color: scheme.outline)),
          ]),
        ),
        if (_lib.aiStatus != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Column(children: [
              Row(children: [
                const Icon(Icons.auto_awesome, size: 16, color: Brand.accent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(_lib.aiStatus!,
                      style: TextStyle(fontSize: 12, color: scheme.outline)),
                ),
              ]),
              const SizedBox(height: 4),
              LinearProgressIndicator(value: _lib.aiProgress, minHeight: 3),
            ]),
          ),
        const SizedBox(height: 8),
        if (_searching) const LinearProgressIndicator(),
        Expanded(child: _body(noBooks)),
      ]),
    );
  }

  Widget _body(bool noBooks) {
    if (noBooks) {
      return _EmptyState(
        icon: Icons.library_add,
        title: 'المكتبة فاضية',
        subtitle: 'ضيف كتبك (PDF أو Word أو EPUB أو TXT) علشان تبدأ تسأل فيها',
        action: FilledButton.icon(
          onPressed: widget.onOpenLibrary,
          icon: const Icon(Icons.add),
          label: const Text('إضافة كتب'),
        ),
      );
    }
    if (_results == null) {
      return _EmptyState(
        icon: Icons.manage_search,
        title: 'اسأل أي سؤال هندسي',
        subtitle:
            'اوصف اللي محتاجه بكلامك، والتطبيق هيفهم المعنى ويطلعلك الصفحات المناسبة من كتبك.\nالبحث شغال من غير إنترنت، ولو فيه نت يقدر يكتبلك إجابة كمان.',
        action: Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final q in Brand.sampleQuestions)
              ActionChip(
                avatar: const Icon(Icons.bolt, size: 18, color: Brand.accent),
                label: Text(q),
                onPressed: () {
                  _controller.text = q;
                  _search();
                },
              ),
          ],
        ),
      );
    }
    if (_results!.isEmpty) {
      return const _EmptyState(
        icon: Icons.search_off,
        title: 'مالقيتش نتايج',
        subtitle: 'جرّب كلمات تانية أو كلمة أساسية واحدة من موضوع السؤال',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
      itemCount: _results!.length + 1,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        if (index == 0) return _answerCard();
        final i = index - 1;
        return _ResultCard(
        hit: _results![i],
        terms: _terms,
        onTap: () {
          final hit = _results![i];
          // كتب الـ PDF بتفتح على الصفحة الأصلية نفسها
          final Widget page = hit.isPdf && File(hit.storedPath).existsSync()
              ? PdfPageScreen(hit: hit, terms: _terms)
              : PassageScreen(hit: hit, terms: _terms);
          Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => page));
        },
      );
      },
    );
  }

  /// كارت الإجابة المكتوبة بالذكاء الاصطناعي (فوق النتايج).
  Widget _answerCard() {
    final scheme = Theme.of(context).colorScheme;
    if (_answering) {
      return Card(
        color: scheme.tertiaryContainer.withValues(alpha: 0.5),
        child: const Padding(
          padding: EdgeInsets.all(16),
          child: Row(children: [
            SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2)),
            SizedBox(width: 12),
            Expanded(child: Text('بيقرا الصفحات ويكتبلك الإجابة…')),
          ]),
        ),
      );
    }
    if (_answer != null) {
      return Card(
        color: scheme.tertiaryContainer.withValues(alpha: 0.5),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [
              Icon(Icons.auto_awesome, color: Brand.accent),
              SizedBox(width: 8),
              Text('الإجابة من كتبك',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ]),
            const SizedBox(height: 10),
            SelectableText(_answer!,
                style: const TextStyle(fontSize: 15, height: 1.8)),
            const SizedBox(height: 6),
            Text('الصفحات اللي اتاخدت منها الإجابة موجودة تحت 👇',
                style: TextStyle(fontSize: 12, color: scheme.outline)),
          ]),
        ),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_answerError != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(_answerError!,
              style: TextStyle(color: scheme.error, fontSize: 13)),
        ),
      FilledButton.tonalIcon(
        onPressed: _ask,
        icon: const Icon(Icons.auto_awesome),
        label: const Text('اكتبلي إجابة من الصفحات دي (محتاج نت)'),
      ),
    ]);
  }
}

class _ResultCard extends StatelessWidget {
  final SearchHit hit;
  final List<String> terms;
  final VoidCallback onTap;
  const _ResultCard(
      {required this.hit, required this.terms, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.menu_book, size: 18, color: scheme.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(hit.bookTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontWeight: FontWeight.bold, color: scheme.primary)),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: scheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                    '${hit.isPdf ? '📄 ' : ''}${hit.unitLabel} ${hit.unit}',
                    style: TextStyle(
                        fontSize: 12, color: scheme.onSecondaryContainer)),
              ),
            ]),
            if (hit.conceptCount > 1) ...[
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 4, children: [
                Text('فيها ${hit.matched} من ${hit.conceptCount}:',
                    style: TextStyle(fontSize: 12, color: scheme.outline)),
                for (final l in hit.matchedLabels)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                      color: scheme.tertiaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(l,
                        style: TextStyle(
                            fontSize: 12,
                            color: scheme.onTertiaryContainer)),
                  ),
              ]),
            ],
            const SizedBox(height: 8),
            HighlightedText(hit.content, terms: terms, maxLines: 6),
          ]),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? action;
  const _EmptyState(
      {required this.icon,
      required this.title,
      required this.subtitle,
      this.action});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 72, color: scheme.primary.withValues(alpha: 0.6)),
          const SizedBox(height: 16),
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.outline, height: 1.6)),
          if (action != null) ...[const SizedBox(height: 20), action!],
        ]),
      ),
    );
  }
}
