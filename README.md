# ⚡ Auto Control — المكتبة الهندسية

تطبيق شركة **Auto Control** (www.autocontrol-eg.com) — حلول الهندسة الكهربائية والأتمتة الصناعية.

تطبيق واحد بيشتغل على **Android و iPhone و Windows و Mac**.
تضيف كتبك، وتكتب سؤالك، فيطلعلك الفقرات اللي فيها الإجابة ومعاها **اسم الكتاب ورقم الصفحة**.
كل حاجة بتحصل على الجهاز نفسه، من غير إنترنت.

## المميزات

- يقرا: **PDF** و **Word (DOCX)** و **EPUB** و **TXT**
- بحث ذكي بالعربي: بيتجاهل التشكيل، ويوحّد (أ/إ/آ/ا) و(ة/ه) و(ى/ي)، ويشيل "ال" — فلو كتبت "صلاه" هيلاقي "الصَّلاة"
- بيفهم الأسئلة: بيشيل الكلمات العامة (إيه، ازاي، ما هي، هل…) ويدور بالكلمات المهمة
- ترتيب النتايج بالأهمية (الفقرة اللي فيها كلمات أكتر من سؤالك تطلع الأول)
- تظليل الكلمات المطابقة، وعرض الفقرات اللي قبل وبعد النتيجة
- فلترة البحث في كتاب معين أو كذا كتاب
- نسخ النص مع المصدر
- وضع ليلي تلقائي، وشكل مناسب للموبايل واللابتوب
- بألوان وهوية Auto Control، وفيه شاشة **تواصل معنا** (واتساب، تليفون، الموقع، فيسبوك) والخدمات الهندسية
- أمثلة أسئلة جاهزة (ستار دلتا، اختيار القواطع، مقطع الكابل، PLC)

## تحديث الكتب

| عاوز تعمل إيه | إزاي |
|---|---|
| تضيف كتب جديدة | زرار **إضافة / تحديث كتب** |
| تحدّث كتاب عندك نسخة أحدث منه | ضيف الملف الجديد **بنفس الاسم** ← هيتعرف عليه ويحدّثه لوحده (ولو الملف ماتغيرش بيتجاهله) |
| تبدّل كتاب بملف اسمه مختلف | قايمة الكتاب ⋮ ← **تحديث بملف جديد** |
| تحدّث مكتبة كاملة مرة واحدة | زرار 🔄 **مزامنة مجلد** (Android والكمبيوتر): اختار المجلد، فيضيف الجديد ويحدّث المتغيّر |
| تشيل كتاب | ⋮ ← **حذف** |

---

## خطوات التشغيل

### 1) نزّل الأدوات (مرة واحدة)

1. نزّل **Flutter** (إصدار 3.27 أو أحدث): https://docs.flutter.dev/get-started/install
2. لأندرويد: نزّل **Android Studio**
3. للآيفون والماك: لازم جهاز **Mac** عليه **Xcode**
4. لويندوز: **Visual Studio** مع "Desktop development with C++"

اتأكد إن كله تمام:
```bash
flutter doctor
```

### 2) جهّز المشروع

افتح الـ Terminal جوه فولدر `auto_control` (اللي فيه الملف ده) واكتب:

```bash
flutter create --org com.autocontroleg --project-name auto_control --platforms=android,ios,windows,macos,linux .
flutter pub get
dart run flutter_launcher_icons     # يركّب أيقونة Auto Control على كل الأنظمة
```

> الأمر الأول بيعمل ملفات الأنظمة (android, ios, …) ومش هيغيّر الكود اللي في `lib`.

### 3) شغّل التطبيق

```bash
flutter run                 # على الموبايل المتوصل أو المحاكي
flutter run -d windows      # على ويندوز
flutter run -d macos        # على الماك
```

### 4) اعمل نسخة للتثبيت

| النظام | الأمر | الملف الناتج |
|---|---|---|
| Android | `flutter build apk --release` | `build/app/outputs/flutter-apk/app-release.apk` ← ابعته لموبايلك وثبّته |
| Windows | `flutter build windows --release` | `build/windows/x64/runner/Release/` ← انسخ الفولدر كله |
| Mac | `flutter build macos --release` | `build/macos/Build/Products/Release/auto_control.app` |
| iPhone | `flutter build ios --release` ثم افتح `ios/Runner.xcworkspace` في Xcode | محتاج حساب Apple (مجاني للتجربة على موبايلك، أو مدفوع 99$ للنشر) |

---

## إعدادات صغيرة لكل نظام (بعد خطوة `flutter create`)

### اسم التطبيق بالعربي
- **Android**: في `android/app/src/main/AndroidManifest.xml` غيّر `android:label="auto_control"` لـ `android:label="Auto Control"`
- **iOS**: في `ios/Runner/Info.plist` غيّر قيمة `CFBundleDisplayName` لـ `Auto Control`
- **Windows**: في `windows/runner/main.cpp` غيّر `L"auto_control"` لـ `L"Auto Control"`

### Android — علشان أزرار واتساب والتليفون تشتغل
في `android/app/src/main/AndroidManifest.xml` ضيف جوه `<queries>` (أو اعمله لو مش موجود، جنب `<application>`):
```xml
<queries>
    <intent><action android:name="android.intent.action.VIEW" /><data android:scheme="https" /></intent>
    <intent><action android:name="android.intent.action.DIAL" /><data android:scheme="tel" /></intent>
</queries>
```

### Mac فقط — السماح باختيار الملفات
في الملفين `macos/Runner/DebugProfile.entitlements` و `macos/Runner/Release.entitlements` ضيف جوه `<dict>`:
```xml
<key>com.apple.security.files.user-selected.read-only</key>
<true/>
```

### iPhone — علشان الملفات تظهر في تطبيق "الملفات"
في `ios/Runner/Info.plist` ضيف:
```xml
<key>UISupportsDocumentBrowser</key>
<true/>
<key>LSSupportsOpeningDocumentsInPlace</key>
<true/>
```

---

## ملاحظات مهمة

- **الكتب المتصورة (Scan)**: لو الـ PDF عبارة عن صور مش نص، التطبيق هيقولك إنه مش قادر يقراه. الحل: حوّله لـ PDF فيه نص الأول ببرنامج OCR (زي Adobe Acrobat أو ABBYY FineReader أو Google Drive: افتح الملف بـ Google Docs).
- **ملفات PDF العربي القديمة**: بعض الملفات بتطلع الحروف مقطعة أو مقلوبة بسبب طريقة إنشائها. لو كتاب معين البحث فيه مش مظبوط، جرّب نسخة Word أو EPUB منه.
- **مكتبة PDF**: التطبيق بيستخدم `syncfusion_flutter_pdf`، ودي مجانية للأفراد والشركات الصغيرة (رخصة Community)، أما الاستخدام التجاري الكبير فمحتاج رخصة منهم.
- الكتب بتتنسخ جوه التطبيق نفسه، فلو مسحت الملف الأصلي من الموبايل الكتاب هيفضل موجود.

## هيكل الكود

```
assets/icon.png                     # أيقونة التطبيق
lib/
├── main.dart                       # بداية التطبيق والألوان والتنقل (موبايل/لابتوب)
├── brand.dart                      # بيانات الشركة: الاسم، الألوان، التليفون، الخدمات ← عدّل هنا
├── services/
│   ├── arabic_text.dart            # توحيد النص العربي وتجهيز السؤال
│   ├── text_extractor.dart         # قراءة PDF / DOCX / EPUB / TXT
│   ├── library_db.dart             # قاعدة البيانات ومحرك البحث (SQLite FTS5)
│   └── library_service.dart        # إضافة / تحديث / حذف / مزامنة الكتب
├── screens/
│   ├── search_screen.dart          # شاشة البحث والنتايج
│   ├── passage_screen.dart         # عرض النتيجة مع السياق
│   ├── about_screen.dart           # عن الشركة وتواصل معنا
│   └── library_screen.dart         # إدارة الكتب
└── widgets/
    └── highlighted_text.dart       # تظليل الكلمات المطابقة
```
