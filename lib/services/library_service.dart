/// إدارة المكتبة: إضافة الكتب، تحديثها، حذفها، ومزامنة مجلد كامل.
library;

import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3_flutter_libs/sqlite3_flutter_libs.dart';

import 'ai/claude_client.dart';
import 'ai/embedder.dart';
import 'library_db.dart';
import 'text_extractor.dart';

/// دالة على المستوى الأعلى علشان الـ Isolate مايشيلش أي حاجة من الواجهة.
Future<ExtractedBook> _extractSimple(String path) =>
    Isolate.run(() => extractBook(path));

/// استخراج PDF صفحة صفحة في Isolate منفصل، مع إرسال التقدم للواجهة.
/// كده الكتب الكبيرة (مئات الصفحات) ماتهنجش التطبيق وتشوف العداد ماشي.
Future<ExtractedBook> _extractInBackground(
    String path, void Function(int done, int total) onProgress) async {
  if (p.extension(path).toLowerCase() != '.pdf') return _extractSimple(path);

  final port = ReceivePort();
  final completer = Completer<ExtractedBook>();
  final units = <BookUnit>[];
  var total = 0;

  final isolate = await Isolate.spawn(
    pdfWorker,
    [port.sendPort, path],
    onError: port.sendPort,
    onExit: port.sendPort,
  );

  port.listen((msg) {
    if (completer.isCompleted) return;
    if (msg is Map) {
      if (msg.containsKey('total')) {
        total = msg['total'] as int;
        onProgress(0, total);
      } else if (msg.containsKey('i')) {
        final i = msg['i'] as int;
        final t = msg['t'] as String;
        if (t.isNotEmpty) units.add(BookUnit(i, t));
        onProgress(i, total);
      } else if (msg.containsKey('done')) {
        completer.complete(ExtractedBook('pdf', 'صفحة', units));
      } else if (msg.containsKey('error')) {
        completer.completeError(UnsupportedBookException(
            'مش قادر أقرا ملف الـ PDF ده: ${msg['error']}'));
      }
    } else if (msg is List) {
      // خطأ من الـ Isolate (onError)
      completer.completeError(UnsupportedBookException(
          'حصل خطأ أثناء قراءة الملف: ${msg.isNotEmpty ? msg.first : ''}'));
    } else if (msg == null) {
      // الـ Isolate قفل قبل ما يخلص (غالبًا الذاكرة خلصت)
      completer.completeError(UnsupportedBookException(
          'الملف كبير جدًا على ذاكرة الجهاز. جرّب تقسمه لملفين أو ضيفه من الكمبيوتر.'));
    }
  });

  try {
    return await completer.future;
  } finally {
    port.close();
    isolate.kill(priority: Isolate.immediate);
  }
}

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
    // تشغيل الذكاء الاصطناعي في الخلفية (مش بيأخر فتح التطبيق)
    unawaited(_startAi());
  }

  // ------------------------------------------------------------- الذكاء الاصطناعي (من غير نت)
  final embedder = Embedder();
  bool aiReady = false;
  String? aiStatus; // رسالة تجهيز البحث الذكي
  double? aiProgress;
  String? aiError;
  VectorIndex? _vectors;
  bool _building = false;

  Future<void> _startAi() async {
    aiStatus = 'جاري تشغيل البحث الذكي…';
    notifyListeners();
    final ok = await embedder.init();
    aiStatus = null;
    if (!ok) {
      aiError = embedder.error;
      notifyListeners();
      return;
    }
    aiReady = true;
    notifyListeners();
    await buildEmbeddings();
  }

  /// بيحسب "بصمة المعنى" لكل فقرة لسه ماتحسبتش (الكتب الجديدة أو المحدّثة).
  Future<void> buildEmbeddings() async {
    if (_building || !aiReady) return;
    _building = true;
    try {
      while (true) {
        final total = db.countPassages();
        final batch = db.passagesWithoutEmbedding(8);
        if (batch.isEmpty) break;
        final missing = db.countMissingEmbeddings();
        aiProgress = total == 0 ? null : (total - missing) / total;
        aiStatus =
            'تجهيز البحث الذكي: ${((aiProgress ?? 0) * 100).round()}% (${total - missing} من $total فقرة)';
        notifyListeners();
        final vectors =
            await embedder.embed([for (final b in batch) b.$2]);
        db.saveEmbeddings([for (final b in batch) b.$1], vectors);
        _vectors = null;
      }
    } catch (e) {
      aiError = 'حصل خطأ في تجهيز البحث الذكي: $e';
    } finally {
      _building = false;
      aiStatus = null;
      aiProgress = null;
      notifyListeners();
    }
  }

  // ------------------------------------------------------------- الذكاء الاصطناعي (على النت)
  static const _apiKeySetting = 'anthropic_api_key';
  String? get apiKey => db.getSetting(_apiKeySetting);
  void setApiKey(String? key) {
    db.setSetting(_apiKeySetting, key?.trim());
    notifyListeners();
  }

  /// إجابة مكتوبة من الصفحات اللي طلعت في البحث (محتاج نت + مفتاح).
  Future<String> askOnline(String question, List<SearchHit> hits) {
    final pages = <AnswerSource>[];
    for (final h in hits.take(6)) {
      var text = db.pageText(h.bookId, h.unit);
      if (text.length > 3500) text = text.substring(0, 3500);
      pages.add(AnswerSource(h.bookTitle, h.unitLabel, h.unit, text));
    }
    return ClaudeClient.answer(
        apiKey: apiKey ?? '', question: question, sources: pages);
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
        results.add(await _importOne(path, existing: existing,
            onProgress: (done, total) {
          final part = total == 0 ? 0.0 : done / total;
          final counter = paths.length > 1 ? ' (${i + 1}/${paths.length})' : '';
          _setBusy('$name$counter — صفحة $done من $total',
              (i + part) / paths.length);
        }));
      } catch (e) {
        results.add(ImportResult(name, ImportOutcome.failed, '$e'));
      }
    }
    _setBusy(null);
    _reload();
    unawaited(buildEmbeddings());
    return results;
  }

  /// استبدال كتاب معين بملف جديد (حتى لو الاسم مختلف).
  Future<ImportResult> replaceBook(Book book, String newPath) async {
    _setBusy('جاري تحديث: ${book.title}');
    try {
      return await _importOne(newPath, existing: book, force: true,
          onProgress: (d, t) => _setBusy(
              '${book.title} — صفحة $d من $t', t == 0 ? null : d / t));
    } catch (e) {
      return ImportResult(p.basename(newPath), ImportOutcome.failed, '$e');
    } finally {
      _setBusy(null);
      _reload();
      unawaited(buildEmbeddings());
    }
  }

  /// إعادة فهرسة كتاب من النسخة المحفوظة جوه التطبيق.
  Future<ImportResult> reindexBook(Book book) async {
    _setBusy('جاري إعادة فهرسة: ${book.title}');
    try {
      return await _importOne(book.storedPath, existing: book, force: true,
          onProgress: (d, t) => _setBusy(
              '${book.title} — صفحة $d من $t', t == 0 ? null : d / t));
    } catch (e) {
      return ImportResult(book.fileName, ImportOutcome.failed, '$e');
    } finally {
      _setBusy(null);
      _reload();
      unawaited(buildEmbeddings());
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
      {Book? existing,
      bool force = false,
      void Function(int done, int total)? onProgress}) async {
    final name = p.basename(sourcePath);
    // البصمة بتتحسب من غير ما نحمّل الملف كله في الذاكرة
    final hash = (await sha1.bind(File(sourcePath).openRead()).first).toString();

    if (existing != null && !force && existing.hash == hash) {
      return ImportResult(name, ImportOutcome.unchanged);
    }

    // استخراج النص في Isolate منفصل
    final extracted =
        await _extractInBackground(sourcePath, onProgress ?? (_, __) {});
    _setBusy('جاري حفظ الفهرس: $name', null);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    if (extracted.totalChars < 200) {
      throw UnsupportedBookException(
          'مفيش نص يتقري في الملف ده — غالبًا الكتاب صور متصورة (Scan) ومحتاج OCR الأول');
    }

    final bookId = existing?.id ??
        db.createBook(title: p.basenameWithoutExtension(name), fileName: name);

    // نحفظ نسخة من الملف جوه التطبيق (علشان إعادة الفهرسة والفتح)
    final stored = p.join(_booksDir.path, '${bookId}_$name');
    if (p.normalize(sourcePath) != p.normalize(stored)) {
      await File(sourcePath).copy(stored);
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
    _vectors = null;
    final f = File(book.storedPath);
    if (book.storedPath.isNotEmpty && await f.exists()) await f.delete();
    _reload();
  }

  // ------------------------------------------------------------- البحث
  /// البحث بالمعنى + الكلمات مع بعض:
  /// - الذكاء الاصطناعي بيلاقي الفقرات اللي معناها قريب من سؤالك
  /// - البحث بالكلمات/المصطلحات بيدّي دفعة للصفحات اللي فيها كلامك نفسه
  /// والنتيجة: صفحات مرتبة حسب الاتنين.
  Future<List<SearchHit>> search(String q, {Set<int>? bookIds}) async {
    final keyword = db.search(q, bookIds: bookIds, limit: 80);
    if (!aiReady) return keyword.take(40).toList();

    final index = _vectors ??= db.loadVectors();
    if (index.isEmpty) return keyword.take(40).toList();

    final Float32List qv;
    try {
      qv = (await embedder.embed([q], query: true)).first;
    } catch (_) {
      return keyword.take(40).toList();
    }

    // أقرب الفقرات في المعنى
    final near = index.nearest(qv, books: bookIds, k: 150);
    final semScore = {for (final n in near) n.$1: n.$2};
    final semHits = db.passagesByIds([for (final n in near) n.$1]);

    final pages = <String, _Ranked>{};
    void consider(SearchHit h, double sem) {
      final key = '${h.bookId}:${h.unit}';
      final cur = pages[key];
      if (cur == null || sem > cur.sem) {
        // نحتفظ بمعلومات تطابق الكلمات لو كانت موجودة
        if (cur != null && h.conceptCount == 0) {
          h
            ..matched = cur.hit.matched
            ..conceptCount = cur.hit.conceptCount
            ..matchedLabels = cur.hit.matchedLabels;
        }
        pages[key] = _Ranked(h, sem);
      } else if (h.conceptCount > 0 && cur.hit.conceptCount == 0) {
        cur.hit
          ..matched = h.matched
          ..conceptCount = h.conceptCount
          ..matchedLabels = h.matchedLabels;
      }
    }

    for (final h in semHits) {
      consider(h, semScore[h.passageId] ?? 0);
    }
    for (final h in keyword) {
      consider(h, index.similarity(h.passageId, qv));
    }

    double finalScore(_Ranked r) {
      final kw = r.hit.conceptCount == 0
          ? 0.0
          : r.hit.matched / r.hit.conceptCount;
      return r.sem + 0.06 * kw;
    }

    final ranked = pages.values.toList()
      ..sort((a, b) => finalScore(b).compareTo(finalScore(a)));
    return [for (final r in ranked.take(40)) r.hit];
  }

  List<SearchHit> context(SearchHit hit) => db.context(hit.bookId, hit.seq);
}

class _Ranked {
  final SearchHit hit;
  final double sem;
  _Ranked(this.hit, this.sem);
}
