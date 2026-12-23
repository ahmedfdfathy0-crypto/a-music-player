# A — مشغّل موسيقى Android

مشغّل موسيقى Flutter بواجهة OLED سوداء وشعار A أحمر، مع خدمة تشغيل Android أصلية مبنية على Media3/ExoPlayer. معرّف الحزمة: `com.a.musicplayer`.

المطوّر: **Ahmed** · Instagram: [ahm._x8](https://www.instagram.com/ahm._x8) · الكود: [a-music-player](https://github.com/ahmedfdfathy0-crypto/a-music-player) · التنزيل: [Releases](https://github.com/ahmedfdfathy0-crypto/a-music-player/releases).

## الإصدار الحالي: 3.0.3+63

## الميزات

- **مكتبة محلية** من MediaStore: أغانٍ وألبومات وفنانون وأنواع، مفضلة، قوائم تشغيل، بحث وترتيب، وأغلفة الألبومات.
- **تشغيل في الخلفية** عبر خدمة Media3: إشعار وسائط بأزرار السابق/تشغيل/التالي، شاشة قفل، واستمرار التشغيل عند الخروج من التطبيق.
- **معالجة صوت أصلية (DSP)**: باس بخمسة مستويات، 8D/AirPods، معادل عشرة نطاقات مع presets، إعادة معاينة إلى 96 kHz، رفع ستيريو إلى 7.1، Mono Bass، عرض ستيريو، وسرعة تشغيل مع قفل النغمة.
- **طابور وسجل**: طابور قابل لإعادة الترتيب والحذف، سجل تشغيل والأكثر استماعًا، تشغيل الكل وعشوائي.
- **مؤقّت نوم** مع تلاشٍ تدريجي وخيار نهاية المقطع.
- **واجهة متكاملة**: واجهة عربية RTL مع مبدّل لغة، ثيمات مخصصة، جزيرة ديناميكية، ويدجت الشاشة الرئيسية، وضع سيارة، Cast وAndroid Auto، ودعم Android TV.
- **صفحة أونلاين للقرآن الكريم**: بحث القرّاء وتلاواتهم، كل تلاوات عبدالرحمن مسعد، القرآن كامل، مع التشغيل والتنزيل.
- **متصفح داخلي (WebView)** للمنصات المجانية مثل أنغامي وSoundCloud وBandcamp وJamendo، مع شريط عنوان وأزرار تنقل وقائمة مواقع سريعة واستمرار الصوت في الخلفية قدر ما يسمح به الموقع.

## نسخة الكمبيوتر (Windows)

تعمل نفس واجهة Flutter على Windows بمحرك صوت libmpv (media_kit) عبر شيم قنوات في `lib/desktop/`، مع سلسلة فلاتر DSP لمعادل الصوت والباس و8D و96kHz و7.1. خطوات البناء والتشغيل والحالة الحالية في [WINDOWS_DESKTOP.md](WINDOWS_DESKTOP.md).

## البناء

```bash
flutter pub get
flutter analyze --no-pub
flutter test --no-pub
flutter build apk --release
```

كل Release ينشر أربع نسخ APK: `arm64-v8a` و`armeabi-v7a` و`x86_64` و`universal` عبر `.github/workflows/build-apk.yml` عند دفع وسم `v*`.

## بنية المشروع

```text
lib/main.dart                                      واجهة Flutter وقناة التشغيل وDSP
lib/online_music.dart                              صفحة القرآن أونلاين
android/app/src/main/kotlin/com/a/musicplayer/     Activity وخدمة Media3 ومعالج DSP
android/app/src/main/kotlin/com/a/musicplayer/WebBrowserActivity.kt   المتصفح الداخلي
android/app/src/main/AndroidManifest.xml           أذونات الوسائط وخدمة التشغيل
android/app/build.gradle.kts                       هوية التطبيق وMedia3 والتوقيع
assets/brand/                                       شعار وأيقونات A
```

## التحكم من تطبيقات الأتمتة (Tasker/MacroDroid/adb)

يدعم التطبيق مستقبل بث:

```bash
adb shell am broadcast -a com.a.musicplayer.CONTROL --es command next
```

الأوامر: `play`, `pause`, `toggle`, `next`, `prev`, `bass_up`, `bass_down`,
`spatial`, `eq`, `shuffle`, `repeat`, `sleep_15`, `sleep_30`, `sleep_60`,
`sleep_off`, `sleep_track`.
