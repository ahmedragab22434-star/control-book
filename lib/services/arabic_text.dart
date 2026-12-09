/// أدوات تجهيز النص العربي (والإنجليزي) للفهرسة والبحث.
///
/// الفكرة: النص الأصلي بيتخزن زي ما هو للعرض، وبيتخزن جنبه نسخة "موحّدة"
/// (من غير تشكيل، والألفات والياءات موحدة، ومن غير "ال" التعريف)
/// والبحث بيحصل على النسخة الموحدة دي، فتلاقي "الكتاب" لو كتبت "كتاب"
/// وتلاقي "إسلام" لو كتبت "اسلام".
library;

// ---------------------------------------------------------------------------
// تحويل الحروف العربية "المشكّلة للعرض" (Presentation Forms) لحروف عادية.
// ملفات PDF كتير بتطلع النص بالأشكال دي فالبحث مايلاقيهاش من غير التحويل ده.
// ---------------------------------------------------------------------------

// كل عنصر: [أول كود في المدى، عدد الأشكال، الحرف الأصلي]
const List<List<Object>> _formsB = [
  [0xFE80, 1, 'ء'], [0xFE81, 2, 'آ'], [0xFE83, 2, 'أ'], [0xFE85, 2, 'ؤ'],
  [0xFE87, 2, 'إ'], [0xFE89, 4, 'ئ'], [0xFE8D, 2, 'ا'], [0xFE8F, 4, 'ب'],
  [0xFE93, 2, 'ة'], [0xFE95, 4, 'ت'], [0xFE99, 4, 'ث'], [0xFE9D, 4, 'ج'],
  [0xFEA1, 4, 'ح'], [0xFEA5, 4, 'خ'], [0xFEA9, 2, 'د'], [0xFEAB, 2, 'ذ'],
  [0xFEAD, 2, 'ر'], [0xFEAF, 2, 'ز'], [0xFEB1, 4, 'س'], [0xFEB5, 4, 'ش'],
  [0xFEB9, 4, 'ص'], [0xFEBD, 4, 'ض'], [0xFEC1, 4, 'ط'], [0xFEC5, 4, 'ظ'],
  [0xFEC9, 4, 'ع'], [0xFECD, 4, 'غ'], [0xFED1, 4, 'ف'], [0xFED5, 4, 'ق'],
  [0xFED9, 4, 'ك'], [0xFEDD, 4, 'ل'], [0xFEE1, 4, 'م'], [0xFEE5, 4, 'ن'],
  [0xFEE9, 4, 'ه'], [0xFEED, 2, 'و'], [0xFEEF, 2, 'ى'], [0xFEF1, 4, 'ي'],
  [0xFEF5, 2, 'لآ'], [0xFEF7, 2, 'لأ'], [0xFEF9, 2, 'لإ'], [0xFEFB, 2, 'لا'],
];

final Map<int, String> _presentationMap = () {
  final m = <int, String>{};
  for (final e in _formsB) {
    final start = e[0] as int;
    final count = e[1] as int;
    for (var i = 0; i < count; i++) {
      m[start + i] = e[2] as String;
    }
  }
  return m;
}();

/// تنظيف النص المستخرج من الملفات قبل حفظه (يُستخدم للعرض كمان).
String cleanExtractedText(String input) {
  final sb = StringBuffer();
  for (final rune in input.runes) {
    final mapped = _presentationMap[rune];
    if (mapped != null) {
      sb.write(mapped);
    } else if (rune >= 0xFE70 && rune <= 0xFE7F) {
      // أشكال التشكيل للعرض: نتجاهلها
      continue;
    } else if (rune == 0x00AD || rune == 0x200B || rune == 0xFEFF) {
      // حروف مخفية
      continue;
    } else {
      sb.writeCharCode(rune);
    }
  }
  return sb
      .toString()
      .replaceAll(RegExp(r'[ \t ]+'), ' ')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}

// ---------------------------------------------------------------------------
// التوحيد (Normalization)
// ---------------------------------------------------------------------------

final RegExp _diacritics =
    RegExp(r'[ؐ-ًؚ-ٰٟۖ-ۭـ]');
final RegExp _nonWord = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

const _arabicDigits = '٠١٢٣٤٥٦٧٨٩';
const _persianDigits = '۰۱۲۳۴۵۶۷۸۹';

String _normalizeChars(String s) {
  var t = s.toLowerCase().replaceAll(_diacritics, '');
  t = t
      .replaceAll(RegExp('[أإآٱ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي')
      .replaceAll('ک', 'ك')
      .replaceAll('ی', 'ي');
  for (var i = 0; i < 10; i++) {
    t = t
        .replaceAll(_arabicDigits[i], '$i')
        .replaceAll(_persianDigits[i], '$i');
  }
  return t;
}

const _prefixes = ['وال', 'بال', 'كال', 'فال', 'لل', 'ال'];

/// تجذيع خفيف: نشيل "ال" التعريف وما يسبقها.
String _lightStem(String w) {
  for (final p in _prefixes) {
    if (w.startsWith(p) && w.length - p.length >= 2) {
      return w.substring(p.length);
    }
  }
  return w;
}

/// تحويل نص لقائمة كلمات موحدة.
List<String> normalizedTokens(String text) {
  return _normalizeChars(text)
      .split(_nonWord)
      .where((w) => w.isNotEmpty)
      .map(_lightStem)
      .toList();
}

/// النص الموحّد اللي بيتفهرس.
String normalizeForIndex(String text) => normalizedTokens(text).join(' ');

/// توحيد كلمة واحدة (للتظليل في النتائج).
String normalizeWord(String word) {
  final t = normalizedTokens(word);
  return t.isEmpty ? '' : t.first;
}

// ---------------------------------------------------------------------------
// كلمات شائعة بنتجاهلها في السؤال (بعد التوحيد)
// ---------------------------------------------------------------------------

final Set<String> _stopWords = {
  // عربي فصحى
  'من', 'في', 'علي', 'الي', 'عن', 'مع', 'هو', 'هي', 'هم', 'هذا', 'هذه',
  'ذلك', 'تلك', 'التي', 'الذي', 'الذين', 'ما', 'ماذا', 'لماذا', 'كيف', 'متي',
  'اين', 'هل', 'ان', 'او', 'ثم', 'كان', 'كانت', 'يكون', 'لا', 'لم', 'لن',
  'قد', 'كل', 'بعض', 'غير', 'بين', 'عند', 'حتي', 'اذا', 'لكن', 'بل', 'اي',
  'ايه', 'هناك', 'هنا', 'به', 'بها', 'له', 'لها', 'منه', 'منها', 'فيه',
  'فيها', 'عليه', 'عليها', 'كما', 'وهو', 'وهي', 'وفي', 'ومن', 'اما',
  'عليك', 'اريد', 'اعرف', 'اشرح', 'تكلم', 'معني', 'ذكر', 'قال',
  // عامية مصرية
  'ازاي', 'امتي', 'فين', 'ليه', 'مين', 'عاوز', 'عايز', 'ده',
  'دي', 'دول', 'بتاع', 'بتاعه', 'بتاعت', 'يعني', 'اللي', 'كده', 'عشان',
  'علشان', 'ممكن', 'قولي', 'قلي', 'طلعلي', 'وريني',
  // كلام الطلب نفسه (مش موضوع البحث)
  'عاوزه', 'عايزه', 'محتاج', 'نفسي', 'ابحث', 'دور', 'دورلي', 'هات', 'هاتلي',
  'جيب', 'جيبلي', 'طلع', 'صفحه', 'صفحات', 'الصفحات', 'ملف', 'ملفات', 'كتاب',
  'كتب', 'موضوع', 'حاجه', 'حاجات', 'بخصوص', 'متعلق', 'بيتكلم', 'بتتكلم',
  'يتكلم', 'تتكلم', 'تشرح', 'شرح', 'طريقه', 'معلومات', 'تفاصيل', 'فيهم',
  'المناسبه', 'تناسب', 'بيشرح', 'بتشرح', 'خطوات',
  // English
  'the', 'a', 'an', 'of', 'in', 'on', 'at', 'to', 'for', 'and', 'or', 'is',
  'are', 'was', 'were', 'be', 'what', 'who', 'how', 'why', 'when', 'where',
  'which', 'does', 'do', 'did', 'about', 'with', 'from', 'by', 'this',
  'that', 'it', 'me', 'tell', 'explain', 'can', 'you', 'i', 'my',
  'show', 'find', 'page', 'pages', 'need', 'want', 'please',
}.map((w) => normalizedTokens(w).join()).toSet();

/// استخراج الكلمات المهمة من سؤال المستخدم.
List<String> queryTerms(String question) {
  final all = normalizedTokens(question);
  final seen = <String>{};
  final important = <String>[];
  for (final w in all) {
    if (_stopWords.contains(w) || w.length < 2) continue;
    if (seen.add(w)) important.add(w);
  }
  if (important.isNotEmpty) return important;
  // لو السؤال كله كلمات شائعة، نستخدمه زي ما هو
  return all.where((w) => w.isNotEmpty).toSet().toList();
}
