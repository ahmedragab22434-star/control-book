/// استخراج النص من الكتب: PDF و DOCX و EPUB و TXT.
/// الكود ده بيشتغل في Isolate منفصل علشان الواجهة ماتهنجش.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;
import 'package:syncfusion_flutter_pdf/pdf.dart';

import 'arabic_text.dart';

const supportedExtensions = ['pdf', 'docx', 'epub', 'txt', 'md'];

/// وحدة من الكتاب: صفحة في PDF، أو فصل/جزء في باقي الأنواع.
class BookUnit {
  final int number;
  final String text;
  const BookUnit(this.number, this.text);
}

class ExtractedBook {
  final String format;
  final String unitLabel; // "صفحة" أو "فصل" أو "جزء"
  final List<BookUnit> units;
  const ExtractedBook(this.format, this.unitLabel, this.units);

  int get totalChars => units.fold(0, (s, u) => s + u.text.length);
}

class UnsupportedBookException implements Exception {
  final String message;
  UnsupportedBookException(this.message);
  @override
  String toString() => message;
}

/// الدالة الرئيسية: بتقرا الملف وترجع النص مقسم لوحدات.
ExtractedBook extractBook(String path) {
  final ext = p.extension(path).toLowerCase().replaceFirst('.', '');
  final bytes = File(path).readAsBytesSync();
  switch (ext) {
    case 'pdf':
      return _extractPdf(bytes);
    case 'docx':
      return _extractDocx(bytes);
    case 'epub':
      return _extractEpub(bytes);
    case 'txt':
    case 'md':
      return _splitPlain('txt', _decodeText(bytes));
    default:
      throw UnsupportedBookException('نوع الملف .$ext غير مدعوم');
  }
}

// ---------------------------------------------------------------- PDF
ExtractedBook _extractPdf(List<int> bytes) {
  final doc = PdfDocument(inputBytes: bytes);
  try {
    final extractor = PdfTextExtractor(doc);
    final units = <BookUnit>[];
    for (var i = 0; i < doc.pages.count; i++) {
      String raw;
      try {
        raw = extractor.extractText(startPageIndex: i, endPageIndex: i);
      } catch (_) {
        raw = '';
      }
      final text = fixReversedArabic(cleanExtractedText(raw));
      if (text.isNotEmpty) units.add(BookUnit(i + 1, text));
    }
    return ExtractedBook('pdf', 'صفحة', units);
  } finally {
    doc.dispose();
  }
}

/// نقطة بداية الـ Isolate اللي بيقرا PDF صفحة صفحة ويبعت كل صفحة أول ما تخلص.
/// args = [SendPort, path]
void pdfWorker(List<Object> args) {
  final send = args[0] as SendPort;
  final path = args[1] as String;
  PdfDocument? doc;
  try {
    doc = PdfDocument(inputBytes: File(path).readAsBytesSync());
    final total = doc.pages.count;
    send.send({'total': total});
    final extractor = PdfTextExtractor(doc);
    for (var i = 0; i < total; i++) {
      String raw;
      try {
        raw = extractor.extractText(startPageIndex: i, endPageIndex: i);
      } catch (_) {
        raw = '';
      }
      send.send({'i': i + 1, 't': fixReversedArabic(cleanExtractedText(raw))});
    }
    send.send({'done': true});
  } catch (e) {
    send.send({'error': '$e'});
  } finally {
    doc?.dispose();
  }
}

// ---------------------------------------------------------------- عربي مقلوب
// ملفات PDF عربي كتير بتطلع النص "بالترتيب المرئي": حروف كل كلمة مقلوبة
// (مثلاً "الكتاب" تطلع "باتكلا"). بنكتشف ده من كترة الكلمات اللي آخرها "لا"
// (يعني "ال" مقلوبة) مقارنة باللي أولها "ال"، ولو الصفحة مقلوبة نعدلها.

final RegExp _arabicChar = RegExp(r'[\u0600-\u06FF]');
final RegExp _nonArabic = RegExp(r'[^\u0600-\u06FF]');
final RegExp _latinRun =
    RegExp(r'[A-Za-z0-9][A-Za-z0-9 .,:;_\-/@%+]*[A-Za-z0-9]|[A-Za-z0-9]');

String fixReversedArabic(String text) {
  var normal = 0, reversed = 0;
  for (final w in text.split(RegExp(r'\s+'))) {
    final c = w.replaceAll(_nonArabic, '');
    if (c.length < 3) continue;
    if (c.startsWith('ال')) normal++;
    if (c.endsWith('لا')) reversed++;
  }
  if (reversed < 2 || reversed <= normal) return text;
  return text.split('\n').map(_reverseLine).join('\n');
}

String _reverseLine(String line) {
  if (!_arabicChar.hasMatch(line)) return line;
  final rev = String.fromCharCodes(line.runes.toList().reversed);
  // الكلام الإنجليزي والأرقام نرجّعهم لترتيبهم الطبيعي
  final fixed = rev.replaceAllMapped(
      _latinRun, (m) => String.fromCharCodes(m[0]!.runes.toList().reversed));
  // الأقواس بتتعكس مع القلب
  return fixed
      .replaceAll('(', '\u0000')
      .replaceAll(')', '(')
      .replaceAll('\u0000', ')');
}

// ---------------------------------------------------------------- DOCX
ExtractedBook _extractDocx(List<int> bytes) {
  final zip = ZipDecoder().decodeBytes(bytes);
  final entry = zip.findFile('word/document.xml');
  if (entry == null) throw UnsupportedBookException('ملف Word تالف');
  final xml = utf8.decode(entry.content as List<int>, allowMalformed: true);

  final paragraphs = <String>[];
  final textRun = RegExp(r'<w:t(?:\s[^>]*)?>([^<]*)</w:t>');
  for (final para in xml.split('</w:p>')) {
    final sb = StringBuffer();
    for (final m in textRun.allMatches(para)) {
      sb.write(_unescapeXml(m.group(1)!));
    }
    // فواصل الصفحات اليدوية في Word
    if (para.contains('w:type="page"')) paragraphs.add('\f');
    final t = sb.toString().trim();
    if (t.isNotEmpty) paragraphs.add(t);
  }
  return _splitPlain('docx', paragraphs.join('\n'));
}

// ---------------------------------------------------------------- EPUB
ExtractedBook _extractEpub(List<int> bytes) {
  final zip = ZipDecoder().decodeBytes(bytes);
  String read(String name) {
    final f = zip.findFile(name);
    if (f == null) return '';
    return utf8.decode(f.content as List<int>, allowMalformed: true);
  }

  // نحدد ترتيب الفصول من ملف OPF
  final container = read('META-INF/container.xml');
  final opfPath =
      RegExp(r'full-path="([^"]+)"').firstMatch(container)?.group(1) ?? '';
  final opf = read(opfPath);
  final baseDir = p.posix.dirname(opfPath);

  final manifest = <String, String>{};
  for (final m in RegExp(r'<item\s[^>]*>').allMatches(opf)) {
    final tag = m.group(0)!;
    final id = RegExp(r'\sid="([^"]+)"').firstMatch(tag)?.group(1);
    final href = RegExp(r'href="([^"]+)"').firstMatch(tag)?.group(1);
    if (id != null && href != null) manifest[id] = Uri.decodeFull(href);
  }
  final order = <String>[];
  for (final m in RegExp(r'<itemref\s[^>]*idref="([^"]+)"').allMatches(opf)) {
    final href = manifest[m.group(1)!];
    if (href != null) {
      order.add(baseDir == '.' ? href : p.posix.normalize('$baseDir/$href'));
    }
  }
  if (order.isEmpty) {
    order.addAll(zip.files
        .map((f) => f.name)
        .where((n) => n.endsWith('.xhtml') || n.endsWith('.html'))
        .toList()
      ..sort());
  }

  final units = <BookUnit>[];
  var n = 0;
  for (final name in order) {
    final text = cleanExtractedText(_htmlToText(read(name)));
    if (text.length < 20) continue;
    n++;
    units.add(BookUnit(n, text));
  }
  return ExtractedBook('epub', 'فصل', units);
}

// ---------------------------------------------------------------- Helpers

/// تقسيم نص طويل لأجزاء (حوالي 3000 حرف) علشان نقدر نقول "جزء 5".
ExtractedBook _splitPlain(String format, String text) {
  final clean = cleanExtractedText(text);
  final units = <BookUnit>[];
  final sb = StringBuffer();
  var n = 0;
  void flush() {
    final t = sb.toString().trim();
    if (t.isNotEmpty) units.add(BookUnit(++n, t));
    sb.clear();
  }

  for (final para in clean.split('\n')) {
    if (para == '\f') {
      flush();
      continue;
    }
    sb.writeln(para);
    if (sb.length > 3000) flush();
  }
  flush();
  return ExtractedBook(format, 'جزء', units);
}

String _decodeText(List<int> bytes) {
  try {
    return utf8.decode(bytes);
  } catch (_) {
    // ملفات قديمة بترميز Windows-1256: محاولة بسيطة
    return latin1.decode(bytes);
  }
}

String _htmlToText(String html) {
  var t = html
      .replaceAll(RegExp(r'<(script|style)[\s\S]*?</\1>', caseSensitive: false), ' ')
      .replaceAll(RegExp(r'<(br|/p|/div|/h\d|/li)[^>]*>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<[^>]+>'), ' ');
  return _unescapeXml(t);
}

String _unescapeXml(String s) => s
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&apos;', "'")
    .replaceAll('&nbsp;', ' ')
    .replaceAllMapped(RegExp(r'&#(x?)([0-9a-fA-F]+);'), (m) {
      final code = int.tryParse(m.group(2)!, radix: m.group(1) == 'x' ? 16 : 10);
      return code == null ? '' : String.fromCharCode(code);
    })
    .replaceAll('&amp;', '&');

// ---------------------------------------------------------------- Passages

/// تقسيم كل وحدة لفقرات صغيرة (حوالي 700 حرف) — دي اللي بتظهر كنتيجة بحث.
List<String> splitIntoPassages(String text, {int target = 700}) {
  final pieces = text.split(RegExp(r'(?<=[.!?؟。\n])\s+'));
  final out = <String>[];
  final sb = StringBuffer();
  for (final piece in pieces) {
    if (sb.length + piece.length > target && sb.length > target ~/ 3) {
      out.add(sb.toString().trim());
      sb.clear();
    }
    // جملة طويلة جدًا من غير نقط: نقطعها
    if (piece.length > target * 2) {
      if (sb.toString().trim().isNotEmpty) out.add(sb.toString().trim());
      sb.clear();
      for (var i = 0; i < piece.length; i += target) {
        final end = (i + target).clamp(0, piece.length);
        out.add(piece.substring(i, end).trim());
      }
      continue;
    }
    sb.write(piece);
    sb.write(' ');
  }
  if (sb.toString().trim().isNotEmpty) out.add(sb.toString().trim());
  return out.where((s) => s.isNotEmpty).toList();
}
