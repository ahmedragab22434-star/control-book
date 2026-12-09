/// كل بيانات الهوية في مكان واحد — لو حاجة اتغيرت عدّلها هنا بس.
library;

import 'package:flutter/material.dart';

class Brand {
  Brand._();

  static const appName = 'Auto Control';
  static const appSubtitle = 'المكتبة الهندسية';
  static const tagline = 'حلول الهندسة الكهربائية والأتمتة الصناعية';
  static const about =
      'تصميم وتنفيذ لوحات الكنترول والقدرة وبرمجة PLC وخطوط الإنتاج، '
      'بخبرة أكثر من 15 سنة في مجال الهندسة الكهربائية والأتمتة الصناعية في مصر.';

  // الألوان: الكحلي من موقع الشركة + لون كهربائي للتمييز
  static const navy = Color(0xFF0B192C);
  static const navyLight = Color(0xFF1E3E62);
  static const accent = Color(0xFFFF6500); // برتقالي كهربائي

  // التواصل
  static const phoneDisplay = '+20 106 876 0410';
  static const phone = '+201068760410';
  static const whatsapp = 'https://wa.me/201068760410';
  static const website = 'https://www.autocontrol-eg.com';
  static const facebook = 'https://www.facebook.com/ahmedragb61';

  static const services = [
    (
      Icons.architecture,
      'رسومات كهربائية EPLAN',
      'مخططات القوى والتحكم، جداول الكابلات والأطراف، وتوزيع الأحمال',
    ),
    (
      Icons.electrical_services,
      'تجميع لوحات القوى MDB • SMDB • MCC',
      'لوحات التوزيع والتحكم في المحركات مع اختبارات العزل',
    ),
    (
      Icons.precision_manufacturing,
      'برمجة PLC و HMI وصيانة الخطوط',
      'برمجة PLC، ربط الحساسات والإنفرترات VFD، وإصلاح أعطال خطوط الإنتاج',
    ),
  ];

  /// أمثلة أسئلة بتظهر في شاشة البحث
  static const sampleQuestions = [
    'إزاي أختار قاطع لموتور 15 حصان',
    'توصيل موتور ستار دلتا بتايمر',
    'مقطع الكابل المناسب لتيار 100 أمبير',
    'برمجة تايمر في PLC',
    'أعطال الإنفرتر وحلها',
  ];
}
