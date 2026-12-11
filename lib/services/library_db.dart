/// قاعدة البيانات: الكتب + الفقرات + فهرس البحث FTS5.
library;

import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';

import 'ai/embedder.dart';

import 'arabic_text.dart';
import 'smart_query.dart';
import 'text_extractor.dart';

class Book {
  final int id;
  final String title;
  final String fileName;
  final String storedPath;
  final String hash;
  final String format;
  final String unitLabel;
  final int units;
  final int passages;
  final DateTime addedAt;
  final DateTime updatedAt;

  Book.fromRow(Row r)
      : id = r['id'] as int,
        title = r['title'] as String,
        fileName = r['file_name'] as String,
        storedPath = r['stored_path'] as String,
        hash = r['hash'] as String,
        format = r['format'] as String,
        unitLabel = r['unit_label'] as String,
        units = r['units'] as int,
        passages = r['passages'] as int,
        addedAt = DateTime.fromMillisecondsSinceEpoch(r['added_at'] as int),
        updatedAt = DateTime.fromMillisecondsSinceEpoch(r['updated_at'] as int);
}

class SearchHit {
  final int passageId;
  final int bookId;
  final String bookTitle;
  final String unitLabel;
  final int unit;
  final int seq;
  final String content;
  final double score;
  final String storedPath;
  final String format;

  bool get isPdf => format == 'pdf';

  /// كام مفهوم من طلبك موجود في الصفحة دي (من إجمالي المفاهيم)
  int matched = 0;
  int conceptCount = 0;
  List<String> matchedLabels = const [];

  SearchHit.fromRow(Row r)
      : passageId = r['id'] as int,
        bookId = r['book_id'] as int,
        bookTitle = r['title'] as String,
        unitLabel = r['unit_label'] as String,
        unit = r['unit'] as int,
        seq = r['seq'] as int,
        content = r['content'] as String,
        score = (r['score'] as num).toDouble(),
        storedPath = r['stored_path'] as String,
        format = r['format'] as String;
}

class LibraryDb {
  final Database _db;
  LibraryDb._(this._db);

  factory LibraryDb.open(String path) {
    final db = sqlite3.open(path);
    db.execute('PRAGMA journal_mode = WAL;');
    db.execute('PRAGMA foreign_keys = ON;');
    db.execute('''
      CREATE TABLE IF NOT EXISTS books(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        file_name TEXT NOT NULL,
        stored_path TEXT NOT NULL,
        hash TEXT NOT NULL,
        format TEXT NOT NULL,
        unit_label TEXT NOT NULL,
        units INTEGER NOT NULL DEFAULT 0,
        passages INTEGER NOT NULL DEFAULT 0,
        added_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      );
      CREATE TABLE IF NOT EXISTS passages(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        book_id INTEGER NOT NULL REFERENCES books(id) ON DELETE CASCADE,
        unit INTEGER NOT NULL,
        seq INTEGER NOT NULL,
        content TEXT NOT NULL
      );
      CREATE INDEX IF NOT EXISTS idx_passages_book ON passages(book_id, seq);
      CREATE VIRTUAL TABLE IF NOT EXISTS passages_fts USING fts5(
        norm, tokenize = 'unicode61 remove_diacritics 2'
      );
      CREATE TABLE IF NOT EXISTS settings(
        key TEXT PRIMARY KEY,
        value TEXT
      );
    ''');
    // عمود بصمة المعنى (للبحث الذكي) — بيتضاف للقواعد القديمة لو مش موجود
    final cols = db.select('PRAGMA table_info(passages)');
    if (!cols.any((c) => c['name'] == 'emb')) {
      db.execute('ALTER TABLE passages ADD COLUMN emb BLOB');
    }
    return LibraryDb._(db);
  }

  // ------------------------------------------------------------- الكتب
  List<Book> books() => _db
      .select('SELECT * FROM books ORDER BY title COLLATE NOCASE')
      .map(Book.fromRow)
      .toList();

  Book? bookById(int id) {
    final r = _db.select('SELECT * FROM books WHERE id = ?', [id]);
    return r.isEmpty ? null : Book.fromRow(r.first);
  }

  Book? bookByFileName(String fileName) {
    final r = _db.select(
        'SELECT * FROM books WHERE lower(file_name) = lower(?)', [fileName]);
    return r.isEmpty ? null : Book.fromRow(r.first);
  }

  int createBook({
    required String title,
    required String fileName,
  }) {
    final now = DateTime.now().millisecondsSinceEpoch;
    _db.execute(
      'INSERT INTO books(title, file_name, stored_path, hash, format, unit_label, added_at, updated_at) '
      "VALUES(?, ?, '', '', '', '', ?, ?)",
      [title, fileName, now, now],
    );
    return _db.lastInsertRowId;
  }

  void renameBook(int id, String title) =>
      _db.execute('UPDATE books SET title = ? WHERE id = ?', [title, id]);

  void deleteBook(int id) {
    _db.execute('BEGIN');
    try {
      _clearPassages(id);
      _db.execute('DELETE FROM books WHERE id = ?', [id]);
      _db.execute('COMMIT');
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }

  void _clearPassages(int bookId) {
    _db.execute(
        'DELETE FROM passages_fts WHERE rowid IN (SELECT id FROM passages WHERE book_id = ?)',
        [bookId]);
    _db.execute('DELETE FROM passages WHERE book_id = ?', [bookId]);
  }

  /// يمسح فهرس الكتاب القديم ويكتب الجديد — في عملية واحدة.
  void replaceBookContent({
    required int bookId,
    required String fileName,
    required String storedPath,
    required String hash,
    required ExtractedBook book,
  }) {
    _db.execute('BEGIN');
    try {
      _clearPassages(bookId);
      final insP = _db.prepare(
          'INSERT INTO passages(book_id, unit, seq, content) VALUES(?, ?, ?, ?)');
      final insF =
          _db.prepare('INSERT INTO passages_fts(rowid, norm) VALUES(?, ?)');
      var seq = 0;
      for (final u in book.units) {
        for (final passage in splitIntoPassages(u.text)) {
          insP.execute([bookId, u.number, seq++, passage]);
          insF.execute([_db.lastInsertRowId, normalizeForIndex(passage)]);
        }
      }
      insP.dispose();
      insF.dispose();
      _db.execute(
        'UPDATE books SET file_name = ?, stored_path = ?, hash = ?, format = ?, unit_label = ?, '
        'units = ?, passages = ?, updated_at = ? WHERE id = ?',
        [
          fileName,
          storedPath,
          hash,
          book.format,
          book.unitLabel,
          book.units.length,
          seq,
          DateTime.now().millisecondsSinceEpoch,
          bookId,
        ],
      );
      _db.execute('COMMIT');
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }

  // ------------------------------------------------------------- البحث
  /// بحث بالمعنى: بيفهم وصفك، ويرجّع الصفحات الأنسب مرتبة.
  /// كل نتيجة = صفحة واحدة (أحسن فقرة فيها) + كام مفهوم من طلبك موجود فيها.
  List<SearchHit> search(String question, {Set<int>? bookIds, int limit = 40}) {
    final q = SmartQuery.parse(question);
    if (q.isEmpty) return [];

    final filter = (bookIds == null || bookIds.isEmpty)
        ? ''
        : 'AND p.book_id IN (${bookIds.join(',')})';

    final rows = _db.select('''
      SELECT p.id, p.book_id, p.unit, p.seq, p.content,
             b.title, b.unit_label, b.stored_path, b.format,
             bm25(passages_fts) AS score
      FROM passages_fts
      JOIN passages p ON p.id = passages_fts.rowid
      JOIN books b ON b.id = p.book_id
      WHERE passages_fts MATCH ? $filter
      ORDER BY score
      LIMIT 400
    ''', [q.ftsMatch]);

    // نجمّع الفقرات حسب الصفحة
    final pages = <String, _PageAgg>{};
    for (final r in rows) {
      final h = SearchHit.fromRow(r);
      final found = q.matchedIn(normalizeForIndex(h.content));
      final key = '${h.bookId}:${h.unit}';
      final agg = pages.putIfAbsent(key, () => _PageAgg());
      agg.concepts.addAll(found);
      agg.relevance += -h.score;
      final passageScore = found.length * 10 - h.score;
      if (agg.best == null || passageScore > agg.bestScore) {
        agg.best = h;
        agg.bestScore = passageScore;
      }
    }

    final total = q.concepts.length;
    final list = pages.values.toList()
      ..sort((a, b) {
        // الأول: الصفحة اللي فيها مفاهيم أكتر من طلبك
        final c = b.concepts.length.compareTo(a.concepts.length);
        if (c != 0) return c;
        return b.relevance.compareTo(a.relevance);
      });

    return [
      for (final agg in list.take(limit))
        agg.best!
          ..matched = agg.concepts.length
          ..conceptCount = total
          ..matchedLabels = [
            for (final i in (agg.concepts.toList()..sort())) q.concepts[i].label
          ],
    ];
  }

  /// الكلمات اللي تتظلل في النتايج
  static List<String> highlightTerms(String question) =>
      SmartQuery.parse(question).highlightTerms;

  /// الفقرات اللي قبل وبعد فقرة معينة (لعرض السياق).
  List<SearchHit> context(int bookId, int seq, {int radius = 2}) => _db
      .select('''
        SELECT p.id, p.book_id, p.unit, p.seq, p.content,
               b.title, b.unit_label, b.stored_path, b.format, 0 AS score
        FROM passages p JOIN books b ON b.id = p.book_id
        WHERE p.book_id = ? AND p.seq BETWEEN ? AND ?
        ORDER BY p.seq
      ''', [bookId, seq - radius, seq + radius])
      .map(SearchHit.fromRow)
      .toList();

  // ------------------------------------------------------------- الإعدادات
  String? getSetting(String key) {
    final r = _db.select('SELECT value FROM settings WHERE key = ?', [key]);
    return r.isEmpty ? null : r.first['value'] as String?;
  }

  void setSetting(String key, String? value) {
    if (value == null || value.isEmpty) {
      _db.execute('DELETE FROM settings WHERE key = ?', [key]);
    } else {
      _db.execute(
          'INSERT INTO settings(key, value) VALUES(?, ?) '
          'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
          [key, value]);
    }
  }

  // ------------------------------------------------------------- بصمات المعنى
  int countPassages() =>
      _db.select('SELECT COUNT(*) AS n FROM passages').first['n'] as int;

  int countMissingEmbeddings() => _db
      .select('SELECT COUNT(*) AS n FROM passages WHERE emb IS NULL')
      .first['n'] as int;

  List<(int, String)> passagesWithoutEmbedding(int limit) => [
        for (final r in _db.select(
            'SELECT id, content FROM passages WHERE emb IS NULL ORDER BY id LIMIT ?',
            [limit]))
          (r['id'] as int, r['content'] as String)
      ];

  void saveEmbeddings(List<int> ids, List<Float32List> vectors) {
    _db.execute('BEGIN');
    try {
      final st = _db.prepare('UPDATE passages SET emb = ? WHERE id = ?');
      for (var i = 0; i < ids.length; i++) {
        st.execute([vectors[i].buffer.asUint8List(), ids[i]]);
      }
      st.dispose();
      _db.execute('COMMIT');
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }

  VectorIndex loadVectors() {
    final rows = _db
        .select('SELECT id, book_id, emb FROM passages WHERE emb IS NOT NULL');
    final n = rows.length;
    final ids = Int32List(n);
    final books = Int32List(n);
    final data = Float32List(n * Embedder.dim);
    var k = 0;
    for (final r in rows) {
      final blob = r['emb'] as Uint8List;
      if (blob.length != Embedder.dim * 4) continue;
      final v = Uint8List.fromList(blob).buffer.asFloat32List();
      ids[k] = r['id'] as int;
      books[k] = r['book_id'] as int;
      data.setRange(k * Embedder.dim, (k + 1) * Embedder.dim, v);
      k++;
    }
    return VectorIndex(
      Int32List.sublistView(ids, 0, k),
      Int32List.sublistView(books, 0, k),
      Float32List.sublistView(data, 0, k * Embedder.dim),
    );
  }

  /// فقرات بأرقامها (بنفس شكل نتايج البحث).
  List<SearchHit> passagesByIds(List<int> ids) {
    if (ids.isEmpty) return [];
    return _db
        .select('''
          SELECT p.id, p.book_id, p.unit, p.seq, p.content,
                 b.title, b.unit_label, b.stored_path, b.format, 0 AS score
          FROM passages p JOIN books b ON b.id = p.book_id
          WHERE p.id IN (${ids.join(',')})
        ''')
        .map(SearchHit.fromRow)
        .toList();
  }

  /// نص صفحة كاملة (كل فقراتها) — بيتبعت للذكاء الاصطناعي اللي على النت.
  String pageText(int bookId, int unit) => _db
      .select(
          'SELECT content FROM passages WHERE book_id = ? AND unit = ? ORDER BY seq',
          [bookId, unit])
      .map((r) => r['content'] as String)
      .join('\n');

  void dispose() => _db.dispose();
}

class _PageAgg {
  final Set<int> concepts = {};
  double relevance = 0;
  SearchHit? best;
  double bestScore = double.negativeInfinity;
}
