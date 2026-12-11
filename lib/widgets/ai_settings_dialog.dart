import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/library_service.dart';

/// نافذة إعدادات الذكاء الاصطناعي: حالة البحث الذكي + مفتاح الإجابات (على النت).
Future<void> showAiSettings(BuildContext context) async {
  final lib = LibraryService.instance;
  final controller = TextEditingController(text: lib.apiKey ?? '');
  var hidden = true;

  await showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setD) {
      final scheme = Theme.of(ctx).colorScheme;
      return AlertDialog(
        title: const Text('الذكاء الاصطناعي'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('١) البحث بالمعنى (من غير نت)',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(
                lib.aiReady
                    ? '✅ شغال. التطبيق بيفهم معنى سؤالك ويطلّع الصفحات المناسبة.'
                    : lib.aiError != null
                        ? '⚠️ مش شغال على الجهاز ده: ${lib.aiError}'
                        : '⏳ بيتجهّز…',
                style: TextStyle(color: scheme.outline, height: 1.5),
              ),
              const Divider(height: 28),
              const Text('٢) الإجابة المكتوبة (محتاجة نت)',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(
                'بيكتبلك إجابة من صفحات كتبك مع رقم الصفحة. محتاج مفتاح API من '
                'console.anthropic.com (بيتدفع حسب الاستخدام، قروش في السؤال).',
                style: TextStyle(color: scheme.outline, height: 1.5),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                obscureText: hidden,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                  labelText: 'مفتاح API',
                  hintText: 'sk-ant-...',
                  border: const OutlineInputBorder(),
                  suffixIcon: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                      tooltip: 'لصق',
                      icon: const Icon(Icons.content_paste),
                      onPressed: () async {
                        final d = await Clipboard.getData('text/plain');
                        if (d?.text != null) controller.text = d!.text!.trim();
                      },
                    ),
                    IconButton(
                      icon: Icon(hidden ? Icons.visibility : Icons.visibility_off),
                      onPressed: () => setD(() => hidden = !hidden),
                    ),
                  ]),
                ),
              ),
            ],
          ),
        ),
        actions: [
          if ((lib.apiKey ?? '').isNotEmpty)
            TextButton(
              onPressed: () {
                lib.setApiKey(null);
                Navigator.pop(ctx);
              },
              child: const Text('مسح المفتاح'),
            ),
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              lib.setApiKey(controller.text);
              Navigator.pop(ctx);
            },
            child: const Text('حفظ'),
          ),
        ],
      );
    }),
  );
}
