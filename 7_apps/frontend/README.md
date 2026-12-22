# RetinaCare — تطبيق متابعة السكري وفحص اعتلال الشبكية (Flutter)

تطبيق للمرضى والأطباء: الطبيب يفحص صورة قاع العين بالذكاء الاصطناعي ويتابع مرضاه، والمريض يتابع سكره وفحوصاته ورسائل طبيبه.

## التشغيل لأول مرة
```bash
flutter pub get
flutter run
```
- بتحتاج Flutter حديث (`flutter --version`) و Android Studio مع إيميوليتر.
- اختار جهاز **Android** قبل Run. ويندوز (desktop) مش مضبوط مع Firebase.

### Firebase
المشروع مربوط بمشروع Firebase اسمه **Rafeeq** (الملفات موجودة: `android/app/google-services.json` و `lib/firebase_options.dart`).
- **تسجيل الدخول بـ Google على جهاز جديد:** شغّل بمجلد `android`:
  ```bash
  gradlew signingReport
  ```
  وابعت سطر **SHA1** (تحت `debug`) لصاحب مشروع Firebase ليضيفه من **Project settings ← Android app ← Add fingerprint**. الإيميل وكلمة السر ورمز الدعوة بيشتغلوا بدونه.
- **قواعد الأمان:** أي تعديل على `firestore.rules` لازم يننسخ لـ **Firestore ← Rules** بالكونسول ويتعمل **Publish**.
- **تفعيل حساب طبيب:** من **Firestore ← users ← (حساب الطبيب)** غيّر `verified` لـ `true`.

## ترتيب المشروع
```
lib/
├── main.dart                     تشغيل التطبيق + اللغتين
├── firebase_options.dart         إعدادات Firebase
├── theme/app_theme.dart          كل الألوان (AppColors) وأحجام الخطوط (AppText)
├── l10n/app_strings.dart         كل النصوص عربي/إنجليزي
├── models/
│   ├── scan_result.dart          الفحص + ألوان الدرجات 0–4
│   └── glucose_reading.dart      قراءة السكر + الحدود (GlucoseRanges)
├── services/
│   ├── auth_service.dart         تسجيل الدخول (إيميل، Google، رمز الدعوة)
│   ├── app_state.dart            اللغة + فحوصات ورسائل المستخدم الحالي
│   ├── link_service.dart         ربط الطبيب بالمريض، الرموز، الإزالة، تعديل الاسم
│   ├── scan_service.dart         حفظ وقراءة الفحوصات
│   ├── glucose_service.dart      قراءات السكر
│   ├── message_service.dart      رسائل الطبيب للمريض
│   ├── team_note_service.dart    ملاحظات الفريق الطبي
│   └── api_service.dart          الربط مع الموديل
├── widgets/                      مكونات بتنعاد (كروت، رأس ملون، رسوم السكر...)
└── screens/
    عام:     welcome → login / register / invite_login → role_select → auth_gate
    المريض:  main_shell (home / history / learn / profile), glucose, messages, protect_account
    الطبيب:  doctor_home → patient_detail → capture → analyzing → review → result
```

## قاعدة البيانات (Cloud Firestore)
```
users/{uid}                       الحسابات
patients/{pid}                    ملف المريض
  ├── scans/                      فحوصات الشبكية
  ├── glucose/                    قراءات السكر
  ├── messages/                   رسائل الطبيب (خاصة لكل طبيب)
  └── teamNotes/                  ملاحظات الفريق الطبي (للأطباء فقط)
links/{doctorId}_{pid}            الربط بين الطبيب والمريض (كثير لكثير)
patientCodes/{P-XXXXXX}           رموز المرضى
invites/{I-XXXXXX}                رموز الدعوة (استخدام واحد)
```

## اللغة
- الافتراضي عربي. بتغيّرها من **حسابي ← اللغة** أو من الزر فوق بشاشة الترحيب.
- لإضافة نص جديد: ضيفه بالقائمتين `_en` و `_ar` بملف `app_strings.dart` واستخدمه هيك: `S.of(context).t('key')`.
- الاتجاه بينقلب لحاله. استخدم `EdgeInsetsDirectional` و `AlignmentDirectional` بدل left/right.
- أحجام الخطوط من `AppText` فقط (ولا نص أصغر من 13).

## الربط مع الموديل
بملف `lib/services/api_service.dart`:
1. خلّي `useMock = false`.
2. غيّر `baseUrl` لعنوان السيرفر.
3. السيرفر لازم يكون هيك:
   - `POST /predict` والصورة بحقل اسمه `image` (multipart)
   - الرد: `{"grade": 2, "confidence": 0.88, "quality": "good"}` (ولاحقًا `heatmap` للـ XAI)

طول ما `useMock = true` التطبيق بيعطي نتائج عشوائية.

> على محاكي أندرويد: `10.0.2.2` هو الـ localhost تبع جهازك. على موبايل حقيقي: استخدم IP جهازك على نفس الواي فاي.
> إذا السيرفر `http` مش `https` على أندرويد، ضيف `android:usesCleartextTraffic="true"` لوسم `<application>` بملف `AndroidManifest.xml`.

## شو جاهز
- تسجيل الدخول بالأدوار (مريض / طبيب)، وتفعيل الطبيب من المشرف
- دخول المريض برمز الدعوة ورقم الجوال بدون إيميل، و"احمِ حسابك"
- ربط الطبيب بالمريض بطريقتين، مريض مع أكثر من طبيب، والإزالة من الجهتين
- الطبيب يعمل فحص لمريض، يعدّل الدرجة، ويكتب ملاحظة
- رسائل الطبيب للمريض، وملاحظات الفريق الطبي
- سجل السكر مع رسم بياني وتنبيهات الهبوط والارتفاع
- العربي والإنجليزي، وخطوط كبيرة لضعاف النظر

## لسا ناقص
- ربط الموديل الحقيقي و XAI heatmap
- التراكمي HbA1c، والضغط، ورسم تطور الشبكية، والسكر مع الشبكية
- المواعيد والتذكيرات (الأدوية، فحص العين)
- تقرير PDF
- حفظ الصور على Firebase Storage (حاليًا على جهاز من صوّرها)
