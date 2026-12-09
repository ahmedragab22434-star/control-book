import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../services/library_db.dart';
import '../services/library_service.dart';
import '../services/text_extractor.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final _lib = LibraryService.instance;

  @override
  void initState() {
    super.initState();
    _lib.addListener(_refresh);
  }

  @override
  void dispose() {
    _lib.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  // ------------------------------------------------------------- الأوامر

  Future<List<String>> _pickFiles({bool multiple = true}) async {
    final res = await FilePicker.platform.pickFiles(
      allowMultiple: multiple,
      type: FileType.custom,
      allowedExtensions: supportedExtensions,
    );
    if (res == null) return [];
    return res.files.map((f) => f.path).whereType<String>().toList();
  }

  Future<void> _addBooks() async {
    final paths = await _pickFiles();
    if (paths.isEmpty) return;
    final results = await _lib.importFiles(paths);
    _showResults(results);
  }

  Future<void> _syncFolder() async {
    final dir = await FilePicker.platform.getDirectoryPath(
        dialogTitle: 'اختار المجلد اللي فيه الكتب');
    if (dir == null) return;
    final results = await _lib.syncFolder(dir);
    if (results.isEmpty) {
      _snack('مالقيتش كتب مدعومة في المجلد ده');
      return;
    }
    _showResults(results);
  }

  Future<void> _replace(Book book) async {
    final paths = await _pickFiles(multiple: false);
    if (paths.isEmpty) return;
    final r = await _lib.replaceBook(book, paths.first);
    _showResults([r]);
  }

  Future<void> _reindex(Book book) async {
    final r = await _lib.reindexBook(book);
    _showResults([r]);
  }

  Future<void> _rename(Book book) async {
    final c = TextEditingController(text: book.title);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('اسم الكتاب'),
        content: TextField(controller: c, autofocus: true),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, c.text),
              child: const Text('حفظ')),
        ],
      ),
    );
    if (name != null && name.trim().isNotEmpty) _lib.renameBook(book, name);
  }

  Future<void> _delete(Book book) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف الكتاب؟'),
        content: Text('هيتمسح "${book.title}" من المكتبة ومن البحث.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(ctx).colorScheme.error),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('حذف')),
        ],
      ),
    );
    if (ok == true) await _lib.deleteBook(book);
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _showResults(List<ImportResult> results) {
    if (!mounted || results.isEmpty) return;
    final added = results.where((r) => r.outcome == ImportOutcome.added).length;
    final updated =
        results.where((r) => r.outcome == ImportOutcome.updated).length;
    final same =
        results.where((r) => r.outcome == ImportOutcome.unchanged).length;
    final failed =
        results.where((r) => r.outcome == ImportOutcome.failed).toList();

    if (failed.isEmpty) {
      final parts = [
        if (added > 0) 'اتضاف $added',
        if (updated > 0) 'اتحدث $updated',
        if (same > 0) '$same من غير تغيير',
      ];
      _snack('تم ✓  ${parts.join(' • ')}');
      return;
    }
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('نتيجة الإضافة'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('اتضاف: $added   •   اتحدث: $updated   •   زي ما هو: $same'),
              const SizedBox(height: 12),
              const Text('ملفات فيها مشكلة:',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              for (final f in failed)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('• ${f.fileName}\n   ${f.message ?? ''}'),
                ),
            ],
          ),
        ),
        actions: [
          FilledButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('تمام')),
        ],
      ),
    );
  }

  // ------------------------------------------------------------- الواجهة

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final books = _lib.books;
    final totalPassages = books.fold<int>(0, (s, b) => s + b.passages);
    final canPickFolder = !Platform.isIOS;

    return Scaffold(
      appBar: AppBar(
        title: const Text('المكتبة'),
        actions: [
          if (canPickFolder)
            IconButton(
              tooltip: 'مزامنة مجلد (يضيف الجديد ويحدّث المتغيّر)',
              icon: const Icon(Icons.sync),
              onPressed: _lib.isBusy ? null : _syncFolder,
            ),
        ],
        bottom: _lib.isBusy
            ? PreferredSize(
                preferredSize: const Size.fromHeight(40),
                child: Column(children: [
                  Text(_lib.busyMessage!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white)),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(value: _lib.busyProgress),
                ]),
              )
            : null,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _lib.isBusy ? null : _addBooks,
        icon: const Icon(Icons.add),
        label: const Text('إضافة / تحديث كتب'),
      ),
      body: books.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  'لسه مفيش كتب.\nدوس "إضافة / تحديث كتب" واختار ملفاتك.\n\n'
                  'الأنواع المدعومة: PDF • Word (DOCX) • EPUB • TXT\n\n'
                  'لتحديث كتاب: ضيف النسخة الجديدة بنفس اسم الملف، '
                  'وهو هيتعرف عليها ويحدّثها لوحده.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.outline, height: 1.7),
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Text(
                      '${books.length} كتاب  •  $totalPassages فقرة مفهرسة',
                      style: TextStyle(color: scheme.outline)),
                ),
                for (final b in books) _bookTile(b, scheme),
              ],
            ),
    );
  }

  Widget _bookTile(Book b, ColorScheme scheme) {
    final icon = switch (b.format) {
      'pdf' => Icons.picture_as_pdf,
      'docx' => Icons.description,
      'epub' => Icons.chrome_reader_mode,
      _ => Icons.article,
    };
    final d = b.updatedAt;
    final date = '${d.year}/${d.month}/${d.day}';
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: scheme.primaryContainer,
        child: Icon(icon, color: scheme.onPrimaryContainer),
      ),
      title: Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
          '${b.format.toUpperCase()} • ${b.units} ${b.unitLabel} • آخر تحديث $date'),
      trailing: PopupMenuButton<String>(
        enabled: !_lib.isBusy,
        onSelected: (v) {
          switch (v) {
            case 'replace':
              _replace(b);
            case 'reindex':
              _reindex(b);
            case 'rename':
              _rename(b);
            case 'delete':
              _delete(b);
          }
        },
        itemBuilder: (_) => const [
          PopupMenuItem(
              value: 'replace',
              child: ListTile(
                  leading: Icon(Icons.upload_file),
                  title: Text('تحديث بملف جديد'))),
          PopupMenuItem(
              value: 'reindex',
              child: ListTile(
                  leading: Icon(Icons.refresh), title: Text('إعادة فهرسة'))),
          PopupMenuItem(
              value: 'rename',
              child: ListTile(
                  leading: Icon(Icons.edit), title: Text('تغيير الاسم'))),
          PopupMenuItem(
              value: 'delete',
              child: ListTile(
                  leading: Icon(Icons.delete_outline), title: Text('حذف'))),
        ],
      ),
    );
  }
}
