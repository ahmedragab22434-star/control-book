/// قاعدة البيانات: الكتب + الفقرات + فهرس البحث FTS5.
library;

import 'package:sqlite3/sqlite3.dart';

import 'arabic_text.dart';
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
    ''');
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
  /// بيدور على الفقرات الأقرب للسؤال، مرتبة بالأهمية (BM25).
  List<SearchHit> search(String question, {Set<int>? bookIds, int limit = 40}) {
    final terms = queryTerms(question);
    if (terms.isEmpty) return [];

    // كل كلمة بتتطابق مع أولها (prefix) علشان "كتاب" تلاقي "كتابه" و"كتابات"
    final match = terms
        .map((t) => t.length <= 2 ? '"$t"' : '"$t"*')
        .join(' OR ');

    final filter = (bookIds == null || bookIds.isEmpty)
        ? ''
        : 'AND p.book_id IN (${bookIds.join(',')})';

    final rows = _db.select('''
      SELECT p.id, p.book_id, p.unit, p.seq, p.content,
             b.title, b.unit_label, b.stored_path, b.format, bm25(passages_fts) AS score
      FROM passages_fts
      JOIN passages p ON p.id = passages_fts.rowid
      JOIN books b ON b.id = p.book_id
      WHERE passages_fts MATCH ? $filter
      ORDER BY score
      LIMIT ?
    ''', [match, limit * 3]);

    // نرفع الفقرات اللي فيها كلمات أكتر من السؤال، ولو الكلمات جنب بعض
    final hits = rows.map(SearchHit.fromRow).toList();
    final scored = <(SearchHit, double)>[];
    for (final h in hits) {
      final norm = normalizeForIndex(h.content);
      final words = norm.split(' ');
      var covered = 0;
      for (final t in terms) {
        if (words.any((w) => w.startsWith(t))) covered++;
      }
      final coverage = covered / terms.length;
      final phraseBonus =
          terms.length > 1 && norm.contains(terms.join(' ')) ? 2.0 : 0.0;
      // bm25 بيرجع رقم سالب: كل ما يقل كل ما يبقى أحسن
      final finalScore = -h.score + coverage * 5 + phraseBonus;
      scored.add((h, finalScore));
    }
    scored.sort((a, b) => b.$2.compareTo(a.$2));
    return scored.take(limit).map((e) => e.$1).toList();
  }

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

  void dispose() => _db.dispose();
}
