/// البحث "بالمعنى": بيفهم وصفك بكلامك العادي ويحوّله لمفاهيم.
///
/// كل مفهوم ليه أسماء كتير (فصحى + عامية + إنجليزي + اختصارات)،
/// فلو كتبت "تايمر" هيدور كمان على "مؤقت" و"Timer" و"TON".
/// وبعدين الصفحات بتترتب حسب عدد المفاهيم اللي في طلبك والموجودة فيها.
///
/// تقدر تزود مصطلحات جديدة في القاموس اللي تحت بسهولة.
library;

import 'arabic_text.dart';

/// قاموس المصطلحات الهندسية: كل سطر = مفهوم واحد بكل أسمائه.
const List<List<String>> engineeringDictionary = [
  ['تايمر', 'مؤقت', 'timer', 'ton', 'tof', 'تاخير زمني', 'time delay', 'on delay', 'off delay'],
  ['عداد', 'كاونتر', 'counter', 'ctu', 'ctd'],
  ['موتور', 'محرك', 'ماتور', 'motor', 'motors'],
  ['قاطع', 'بريكر', 'breaker', 'mcb', 'mccb', 'acb', 'circuit breaker', 'قاطع تيار'],
  ['كونتاكتور', 'كونتكتور', 'كنتاكتور', 'contactor', 'ملامس'],
  ['اوفرلود', 'overload', 'thermal relay', 'ريليه حراري', 'حمل زائد', 'زيادة الحمل'],
  ['ريليه', 'ريلاي', 'relay', 'مرحل'],
  ['ستار دلتا', 'star delta', 'نجمة مثلث', 'stardelta', 'y delta', 'ستار', 'دلتا'],
  ['انفرتر', 'inverter', 'vfd', 'درايف', 'drive', 'variable frequency', 'مغير سرعة', 'مغير تردد'],
  ['سوفت ستارتر', 'soft starter', 'softstarter', 'بادئ ناعم'],
  ['حساس', 'سنسور', 'sensor', 'مستشعر', 'proximity', 'بروكسيميتي', 'photocell', 'فوتوسيل', 'limit switch', 'ليمت سويتش'],
  ['كابل', 'كيبل', 'cable', 'سلك', 'wire', 'wiring', 'مقطع الكابل', 'cross section'],
  ['تيار', 'امبير', 'current', 'ampere', 'amps', 'amp'],
  ['جهد', 'فولت', 'voltage', 'volt', 'volts'],
  ['قدرة', 'باور', 'power', 'kw', 'كيلو وات', 'حصان', 'hp'],
  ['ارضي', 'تاريض', 'earth', 'earthing', 'ground', 'grounding'],
  ['plc', 'بي ال سي', 'كنترولر', 'controller', 'متحكم منطقي'],
  ['hmi', 'اتش ام اي', 'touch panel', 'شاشة تحكم', 'شاشة لمس'],
  ['لادر', 'ladder', 'lad'],
  ['مدخل', 'مدخلات', 'input', 'inputs', 'انبوت'],
  ['مخرج', 'مخرجات', 'output', 'outputs', 'اوتبوت'],
  ['انالوج', 'analog', 'analogue', 'تناظري', '4 20'],
  ['اتصال', 'communication', 'شبكة', 'network', 'profinet', 'بروفينت', 'profibus', 'modbus', 'مودباص', 'ethernet', 'ايثرنت'],
  ['لوحة', 'بانل', 'panel', 'تابلوه', 'mdb', 'smdb', 'mcc', 'switchboard'],
  ['عطل', 'اعطال', 'مشكلة', 'fault', 'error', 'خطا', 'alarm', 'انذار', 'troubleshooting'],
  ['صيانة', 'maintenance'],
  ['توصيل', 'اوصل', 'وصل', 'يوصل', 'توصيلات', 'تركيب', 'اركب', 'connection', 'connect', 'diagram', 'مخطط', 'schematic', 'رسمة'],
  ['حماية', 'protection'],
  ['فيوز', 'fuse', 'مصهر'],
  ['زرار', 'بوش بوتن', 'push button', 'pushbutton', 'ضاغط'],
  ['لمبة اشارة', 'pilot lamp', 'indicator', 'indication'],
  ['محول', 'ترانس', 'transformer'],
  ['مكثف', 'كاباسيتور', 'capacitor', 'معامل القدرة', 'power factor', 'باور فاكتور'],
  ['سرعة', 'speed', 'rpm', 'تردد', 'frequency', 'hz', 'هيرتز'],
  ['عزل', 'insulation', 'ميجر', 'megger'],
  ['انكودر', 'encoder'],
  ['سيرفو', 'servo'],
  ['نيوماتيك', 'هوائي', 'pneumatic', 'صمام', 'بلف', 'valve', 'سولينويد', 'solenoid'],
  ['داتا بلوك', 'data block', 'db'],
  ['فانكشن', 'function block', 'function', 'fb', 'fc'],
  ['تشغيل', 'start', 'ستارت', 'بدء'],
  ['ايقاف', 'stop', 'ستوب', 'وقف', 'emergency', 'طوارئ'],
  ['مقارنة', 'compare', 'comparator', 'cmp'],
  ['عملية حسابية', 'math', 'add', 'sub', 'جمع', 'طرح'],
  ['ضغط', 'pressure', 'بار', 'bar', 'psi'],
  ['حرارة', 'temperature', 'درجة الحرارة', 'pt100', 'thermocouple', 'ثرموكبل'],
  ['مستوى', 'level', 'منسوب', 'تانك', 'tank'],
  ['مضخة', 'طلمبة', 'بمب', 'pump'],
];

/// مفهوم واحد من طلب المستخدم وكل الطرق اللي ممكن يتكتب بيها.
class Concept {
  final String label; // الكلمة زي ما المستخدم كتبها
  final List<List<String>> alternatives; // كل بديل = كلمة أو عبارة (كلمات موحدة)
  const Concept(this.label, this.alternatives);
}

class SmartQuery {
  final List<Concept> concepts;
  const SmartQuery(this.concepts);

  bool get isEmpty => concepts.isEmpty;

  /// كل الكلمات اللي هتتظلل في النتايج.
  List<String> get highlightTerms => {
        for (final c in concepts)
          for (final alt in c.alternatives) ...alt.where((w) => w.length >= 2),
      }.toList();

  /// استعلام FTS5: أي بديل لأي مفهوم.
  String get ftsMatch {
    final parts = <String>{};
    for (final c in concepts) {
      for (final alt in c.alternatives) {
        if (alt.length == 1) {
          final w = alt.first;
          parts.add(w.length <= 2 ? '"$w"' : '"$w"*');
        } else {
          parts.add('"${alt.join(' ')}"');
        }
      }
    }
    return parts.join(' OR ');
  }

  /// أرقام المفاهيم الموجودة في نص (موحّد).
  Set<int> matchedIn(String normalizedText) {
    final words = normalizedText.split(' ');
    final found = <int>{};
    for (var i = 0; i < concepts.length; i++) {
      for (final alt in concepts[i].alternatives) {
        final hit = alt.length == 1
            ? words.any((w) => _wordMatches(w, alt.first))
            : normalizedText.contains(alt.join(' '));
        if (hit) {
          found.add(i);
          break;
        }
      }
    }
    return found;
  }

  /// كلمة من السؤال تطابق مصطلح من القاموس؟
  /// بتسمح بلواحق قصيرة (موتورات) وبحرف جر/عطف في الأول (بتايمر، وموتور).
  static bool _tokenMatches(String t, String d) {
    bool core(String x) => d.length <= 2
        ? x == d
        : (x == d || (x.startsWith(d) && x.length - d.length <= 3));
    if (core(t)) return true;
    if (t.length >= 4 && 'وبلفك'.contains(t[0])) return core(t.substring(1));
    return false;
  }

  static bool _wordMatches(String word, String term) =>
      term.length <= 2 ? word == term : word.startsWith(term);

  // ------------------------------------------------------------------ التحليل

  static List<List<List<String>>>? _dict;

  static List<List<List<String>>> get _normalizedDict => _dict ??= [
        for (final group in engineeringDictionary)
          [
            for (final term in group)
              normalizedTokens(term).where((w) => w.isNotEmpty).toList()
          ]..removeWhere((t) => t.isEmpty),
      ];

  /// تحويل وصف المستخدم لمفاهيم.
  static SmartQuery parse(String question) {
    final tokens = queryTerms(question);
    final used = List<bool>.filled(tokens.length, false);
    final concepts = <Concept>[];

    // 1) نلاقي مصطلحات القاموس (الأطول الأول علشان "ستار دلتا" قبل "ستار")
    final entries = <(int, List<String>)>[];
    final dict = _normalizedDict;
    for (var g = 0; g < dict.length; g++) {
      for (final term in dict[g]) {
        entries.add((g, term));
      }
    }
    entries.sort((a, b) => b.$2.length.compareTo(a.$2.length));

    final groupsTaken = <int>{};
    for (final (g, term) in entries) {
      for (var i = 0; i + term.length <= tokens.length; i++) {
        var ok = true;
        for (var k = 0; k < term.length; k++) {
          final t = tokens[i + k];
          final d = term[k];
          final match = used[i + k] == false && _tokenMatches(t, d);
          if (!match) {
            ok = false;
            break;
          }
        }
        if (!ok) continue;
        for (var k = 0; k < term.length; k++) {
          used[i + k] = true;
        }
        if (groupsTaken.add(g)) {
          concepts.add(Concept(tokens.sublist(i, i + term.length).join(' '), dict[g]));
        }
      }
    }

    // 2) باقي الكلمات: كل كلمة مفهوم لوحدها
    for (var i = 0; i < tokens.length; i++) {
      if (!used[i]) concepts.add(Concept(tokens[i], [[tokens[i]]]));
    }
    return SmartQuery(concepts);
  }
}
