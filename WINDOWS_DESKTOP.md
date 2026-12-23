# A Music على Windows

نسخة سطح المكتب من A في نفس المستودع. واجهة Flutter نفسها مع بدائل سطح مكتب
للمحرك الأصلي الأندرويدي.

## الحالة

- M1 — التأسيس: ملفات منصة Windows، شيم القنوات الأصلية في Dart، CI. ✅
- M2 — محرك الصوت (media_kit/libmpv): مربوط بالطابور والحالة والسرعة. 🟡 يحتاج تشغيل على Windows للتأكيد.
- M3 — المكتبة والمسح والتخزين. ⏳
- M4 — دمج سطح المكتب (نافذة، شريط نظام، ميني مشغل، اختصارات). ⏳
- M5 — Audio Lab: المعادل الموسّع، سلسلة الباس، 96kHz، 7.1، السرعة. 🟡 سلسلة فلاتر mpv (باس/معادل/8D/كاريوكي/96k/7.1/WASAPI) مطبقة مع اختبارات وحدة؛ محرر الباندات الإضافية في الواجهة المشتركة لسه.
- M6 — واجهة سطح المكتب المحسّنة. ⏳
- M7 — وضع الأفراح: شاشة كاملة، ريموت من الموبايل، Crossfade، فيديو. ⏳
- M8 — صقل الأداء لأجهزة 2GB. ⏳
- M9 — التحديث التلقائي والتوزيع (ZIP + مثبت). ⏳
- M10 — جرد التكافؤ مع الأندرويد والاختبار النهائي. ⏳

## البناء والتشغيل

على كمبيوتر Windows فيه Flutter 3.50.3 وVisual Studio 2022 (workload
"Desktop development with C++"):

```powershell
flutter pub get
flutter analyze
flutter test
flutter build windows --release --dart-define=APP_VERSION=3.0.3 --dart-define=APP_BUILD=63
```

الناتج في `build\windows\x64\runner\Release\`.

البديل الأسرع على الأجهزة الضعيفة: ارفع الفرع وشغّل وظيفة
**Build Windows** من GitHub Actions ونزّل الـZIP من الـArtifacts.

## البنية

```
lib/desktop/
  desktop_platform.dart   # تسجيل معالجات القنوات الثلاثة
  desktop_player.dart     # بديل قناة com.a.musicplayer/player
  desktop_settings.dart   # بديل قناة com.a.musicplayer/settings
  desktop_dsp.dart        # بديل قناة com.a.musicplayer/dsp
  desktop_paths.dart      # مجلدات البيانات على سطح المكتب
windows/                  # قالب منصة Flutter الرسمي
scripts/generate_windows_icon.py  # يولد windows/runner/resources/app_icon.ico
```

على Android تظل القنوات الثلاثة مربوطة بالتنفيذ الأصلي (Media3/Kotlin) كما هي؛
الشيم يعمل فقط عندما لا يكون النظام أندرويد.

## إعدادات سطح المكتب

- `%APPDATA%\A Music\settings.json` — الإعدادات (نفس مخطط الأندرويد) + حالة DSP
- `%APPDATA%\A Music\lyrics\` — كلمات الأغاني
- `%APPDATA%\A Music\library_cache.json` — كاش المكتبة
- `%APPDATA%\A Music\crash.log` — سجل الأعطال
