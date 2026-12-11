/// الذكاء الاصطناعي اللي على النت (Claude من Anthropic):
/// بياخد سؤالك + نص الصفحات اللي البحث لقاها، ويكتبلك إجابة منها بس
/// مع ذكر اسم الكتاب ورقم الصفحة.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

class AnswerSource {
  final String bookTitle;
  final String unitLabel;
  final int unit;
  final String text;
  const AnswerSource(this.bookTitle, this.unitLabel, this.unit, this.text);
}

class ClaudeException implements Exception {
  final String message;
  ClaudeException(this.message);
  @override
  String toString() => message;
}

class ClaudeClient {
  static const model = 'claude-sonnet-5-5';
  static const _url = 'https://api.anthropic.com/v1/messages';

  static const _system =
      'إنت مساعد هندسي لشركة Auto Control (هندسة كهربائية وأتمتة صناعية في مصر). '
      'جاوب على سؤال المهندس بالعربي المصري المهني الواضح، '
      'واعتمد بس على المقتطفات اللي من الكتب المرفقة. '
      'بعد كل معلومة اكتب مصدرها بالشكل [اسم الكتاب – صفحة رقم]. '
      'لو فيه خطوات أو أرقام أو قيم، اكتبها مرتبة ونقط. '
      'لو المقتطفات مافيهاش إجابة كفاية، قول كده بوضوح وماتألفش. '
      'ملحوظة: النص مستخرج آليًا من PDF، فممكن يكون فيه كلام مقلوب أو متقطع؛ افهمه على قد ما تقدر.';

  static Future<String> answer({
    required String apiKey,
    required String question,
    required List<AnswerSource> sources,
  }) async {
    if (apiKey.isEmpty) {
      throw ClaudeException('لازم تحط مفتاح الذكاء الاصطناعي الأول من الإعدادات.');
    }
    final excerpts = StringBuffer();
    for (final s in sources) {
      excerpts
        ..writeln('### [${s.bookTitle} – ${s.unitLabel} ${s.unit}]')
        ..writeln(s.text)
        ..writeln();
    }

    final body = jsonEncode({
      'model': model,
      'max_tokens': 1500,
      'system': _system,
      'messages': [
        {
          'role': 'user',
          'content': 'المقتطفات من الكتب:\n\n$excerpts\n---\nسؤالي: $question',
        }
      ],
    });

    http.Response res;
    try {
      res = await http
          .post(
            Uri.parse(_url),
            headers: {
              'x-api-key': apiKey,
              'anthropic-version': '2023-06-01',
              'content-type': 'application/json',
            },
            body: body,
          )
          .timeout(const Duration(seconds: 90));
    } on SocketException {
      throw ClaudeException('مفيش إنترنت. الإجابة المكتوبة محتاجة نت، لكن البحث في الكتب شغال عادي.');
    } on TimeoutException {
      throw ClaudeException('النت بطيء والطلب أخد وقت كبير. جرّب تاني.');
    } on http.ClientException {
      throw ClaudeException('مش قادر أوصل للسيرفر. اتأكد من النت وجرّب تاني.');
    }

    final text = utf8.decode(res.bodyBytes);
    if (res.statusCode != 200) {
      String detail = '';
      try {
        detail = (jsonDecode(text)['error']?['message'] ?? '').toString();
      } catch (_) {}
      throw ClaudeException(switch (res.statusCode) {
        401 => 'مفتاح الذكاء الاصطناعي غلط. راجعه من الإعدادات.',
        402 || 403 => 'الحساب محتاج رصيد أو صلاحية. ادخل على console.anthropic.com واتأكد. $detail',
        429 => 'طلبات كتير ورا بعض. استنى دقيقة وجرّب تاني.',
        >= 500 => 'السيرفر مشغول دلوقتي. جرّب كمان شوية.',
        _ => 'حصل خطأ (${res.statusCode}): $detail',
      });
    }

    final data = jsonDecode(text) as Map<String, dynamic>;
    final blocks = (data['content'] as List?) ?? [];
    final answer = blocks
        .whereType<Map>()
        .where((b) => b['type'] == 'text')
        .map((b) => b['text'] as String)
        .join('\n')
        .trim();
    if (answer.isEmpty) throw ClaudeException('مارجعش إجابة. جرّب تاني.');
    return answer;
  }
}
