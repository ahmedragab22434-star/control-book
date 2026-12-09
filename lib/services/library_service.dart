/// إدارة المكتبة: إضافة الكتب، تحديثها، حذفها، ومزامنة مجلد كامل.
library;

import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3_flutter_libs/sqlite3_flutter_libs.dart';

import 'library_db.dart';
import 'text_extractor.dart';

/// دالة على المستوى الأعلى علشان الـ Isolate مايشيلش أي حاجة من الواجهة.
Future<ExtractedBook> _extractInBackground(String path) =>
    Isolate.run(() => extractBook(path));

enum ImportOutcome { added, updated, unchanged, failed }

class ImportResult {
  final String fileName;
  final ImportOutcome outcome;
  final String? message;
  const ImportResult(this.fileName, this.outcome, [this.message]);
}

class LibraryService extends ChangeNotifier {
  LibraryService._();
  static final LibraryService instance = LibraryService._();

  late LibraryDb db;
  late Directory _booksDir;

  List<Book> books = [];

  /// حالة الفهرسة الجارية (للعرض في الواجهة)
  String? busyMessage;
  double? busyProgress;
  bool get isBusy => busyMessage != null;

  Future<void> init() async {
    if (Platform.isAndroid) {
      await applyWorkaroundToOpenSqlite3OnOldAndroidVersions();
    }
    final support = await getApplicationSupportDirectory();
    _booksDir = Directory(p.join(support.path, 'books'));
    await _booksDir.create(recursive: true);
    db = LibraryDb.open(p.join(support.path, 'library.db'));
    _reload();
  }

  void _reload() {
    books = db.books();
    notifyListeners();
  }

  void _setBusy(String? msg, [double? progress]) {
    busyMessage = msg;
    busyProgress = progress;
    notifyListeners();
  }

  // ------------------------------------------------------------- الإضافة والتحديث

  /// إضافة مجموعة ملفات. لو فيه كتاب بنفس اسم الملف:
  /// - نفس المحتوى → يتساب زي ما هو
  /// - محتوى مختلف → يتحدث تلقائيًا (ده "تحديث الملفات")
  Future<List<ImportResult>> importFiles(List<String> paths) async {
    final results = <ImportResult>[];
    for (var i = 0; i < paths.length; i++) {
      final path = paths[i];
      final name = p.basename(path);
      _setBusy('جاري فهرسة: $name', i / paths.length);
      try {
        final existing = db.bookByFileName(name);
        results.add(await _importOne(path, existing: existing));
      } catch (e) {
        results.add(ImportResult(name, ImportOutcome.failed, '$e'));
      }
    }
    _setBusy(null);
    _reload();
    return results;
  }

  /// استبدال كتاب معين بملف جديد (حتى لو الاسم مختلف).
  Future<ImportResult> replaceBook(Book book, String newPath) async {
    _setBusy('جاري تحديث: ${book.title}');
    try {
      return await _importOne(newPath, existing: book, force: true);
    } catch (e) {
      return ImportResult(p.basename(newPath), ImportOutcome.failed, '$e');
    } finally {
      _setBusy(null);
      _reload();
    }
  }

  /// إعادة فهرسة كتاب من النسخة المحفوظة جوه التطبيق.
  Future<ImportResult> reindexBook(Book book) async {
    _setBusy('جاري إعادة فهرسة: ${book.title}');
    try {
      return await _importOne(book.storedPath, existing: book, force: true);
    } catch (e) {
      return ImportResult(book.fileName, ImportOutcome.failed, '$e');
    } finally {
      _setBusy(null);
      _reload();
    }
  }

  /// مزامنة مجلد: يضيف الكتب الجديدة ويحدّث اللي اتغيرت.
  Future<List<ImportResult>> syncFolder(String dirPath) async {
    final files = Directory(dirPath)
        .listSync(recursive: true)
        .whereType<File>()
        .map((f) => f.path)
        .where((f) => supportedExtensions
            .contains(p.extension(f).toLowerCase().replaceFirst('.', '')))
        .toList()
      ..sort();
    if (files.isEmpty) return [];
    return importFiles(files);
  }

  Future<ImportResult> _importOne(String sourcePath,
      {Book? existing, bool force = false}) async {
    final name = p.basename(sourcePath);
    final bytes = await File(sourcePath).readAsBytes();
    final hash = sha1.convert(bytes).toString();

    if (existing != null && !force && existing.hash == hash) {
      return ImportResult(name, ImportOutcome.unchanged);
    }

    // استخراج النص في Isolate منفصل
    final extracted = await _extractInBackground(sourcePath);

    if (extracted.totalChars < 200) {
      throw UnsupportedBookException(
          'مفيش نص يتقري في الملف ده — غالبًا الكتاب صور متصورة (Scan) ومحتاج OCR الأول');
    }

    final bookId = existing?.id ??
        db.createBook(title: p.basenameWithoutExtension(name), fileName: name);

    // نحفظ نسخة من الملف جوه التطبيق (علشان إعادة الفهرسة والفتح)
    final stored = p.join(_booksDir.path, '${bookId}_$name');
    if (p.normalize(sourcePath) != p.normalize(stored)) {
      await File(stored).writeAsBytes(bytes, flush: true);
      if (existing != null &&
          existing.storedPath.isNotEmpty &&
          existing.storedPath != stored) {
        final old = File(existing.storedPath);
        if (await old.exists()) await old.delete();
      }
    }

    try {
      db.replaceBookContent(
        bookId: bookId,
        fileName: name,
        storedPath: stored,
        hash: hash,
        book: extracted,
      );
    } catch (e) {
      if (existing == null) db.deleteBook(bookId);
      rethrow;
    }

    return ImportResult(
        name, existing == null ? ImportOutcome.added : ImportOutcome.updated);
  }

  // ------------------------------------------------------------- تعديل وحذف

  void renameBook(Book book, String title) {
    db.renameBook(book.id, title.trim());
    _reload();
  }

  Future<void> deleteBook(Book book) async {
    db.deleteBook(book.id);
    final f = File(book.storedPath);
    if (book.storedPath.isNotEmpty && await f.exists()) await f.delete();
    _reload();
  }

  // ------------------------------------------------------------- البحث
  List<SearchHit> search(String q, {Set<int>? bookIds}) =>
      db.search(q, bookIds: bookIds);

  List<SearchHit> context(SearchHit hit) => db.context(hit.bookId, hit.seq);
}
