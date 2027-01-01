import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui show ImageByteFormat;
import 'dart:ui' show ImageFilter;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;

// Flutter 3.50 deprecates the bundled Material library in favor of the external
// material_ui package; this project deliberately stays on Flutter's bundled API.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app/app_models.dart';
import 'player/music_island.dart';
import 'player/playback_presentation.dart';
import 'diagnostics/diagnostics_event.dart';
import 'diagnostics/diagnostics_recorder.dart';
import 'diagnostics/playback_diagnostics_mapper.dart';
import 'diagnostics/diagnostics_screen.dart';
import 'app/platform_channels.dart';
import 'app/settings_controller.dart';
import 'cue.dart';
import 'desktop/desktop_command_palette.dart';
import 'desktop/desktop_menu_bar.dart';
import 'desktop/desktop_platform.dart';
import 'desktop/desktop_playlist_tabs.dart';
import 'desktop/desktop_shell.dart';
import 'desktop/desktop_status_bar.dart';
import 'desktop/desktop_track_table.dart';
import 'online_music.dart';

// The moved models and controller keep their old public API through main.dart.
export 'app/app_models.dart';
export 'app/settings_controller.dart';

part 'player/player_home_state.dart';

const _panel = Color(0xFF111111);
const _panelHigh = Color(0xFF181818);
// The channel objects live in lib/app/platform_channels.dart; these aliases
// keep the rest of the library (and its part files) unchanged.
const _playerChannel = playerChannel;
const _dspChannel = dspChannel;
const _settingsChannel = settingsChannel;
String _appVersion = '0.0.0';

/// Visualizer styles; index is persisted in settings.vizStyle.
const _vizStyleNames = ['Bars', 'Mirrored', 'Dots', 'Wave', 'Blocks', 'Glow'];
const _repoUrl = 'https://github.com/ahmedfdfathy0-crypto/a-music-player';
const _instagramUrl = 'https://www.instagram.com/ahm._x8?fqnt=Z2gwZHdpMXloaThj';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Desktop hosts have no Media3 service: a Dart bridge answers the same
  // method channels instead. Android keeps its native implementation.
  if (!Platform.isAndroid) {
    initDesktopPlatform();
    await desktopPlatform?.window.init();
  }
  runApp(const AMusicApp());
}

/// Theme built from the user's accent, blend and font settings.
ThemeData _appTheme(AppSettings settings) {
  final accent = settings.accent;
  return ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: Colors.black,
    colorScheme: ColorScheme.dark(primary: accent, surface: _panel),
    fontFamily: 'sans-serif',
    appBarTheme: const AppBarTheme(backgroundColor: Colors.black, elevation: 0),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: ZoomPageTransitionsBuilder(),
      },
    ),
    sliderTheme: SliderThemeData(activeTrackColor: accent, thumbColor: accent),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? accent : null,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? accent.withValues(alpha: .35)
            : null,
      ),
    ),
    chipTheme: const ChipThemeData(
      side: BorderSide(color: Colors.white12),
      labelStyle: TextStyle(fontSize: 12, color: Colors.white),
    ),
  );
}

class AMusicApp extends StatefulWidget {
  const AMusicApp({super.key, this.controller});
  final SettingsController? controller;

  @override
  State<AMusicApp> createState() => _AMusicAppState();
}

class _AMusicAppState extends State<AMusicApp> {
  late final SettingsController _settings = widget.controller ?? SettingsController();

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onSettings);
    _settings.load();
  }

  void _onSettings() => setState(() {});

  @override
  void dispose() {
    _settings.removeListener(_onSettings);
    if (widget.controller == null) _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'A',
    debugShowCheckedModeBanner: false,
    theme: _appTheme(_settings.value),
    builder: (context, child) => Directionality(
      textDirection: _settings.value.language == 'ar'
          ? TextDirection.rtl
          : TextDirection.ltr,
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(
            (_settings.value.fontScale * 1.08).clamp(0.9, 1.45),
          ),
          disableAnimations: _settings.value.performanceProfile == 0,
        ),
        child: AnimatedTheme(
          data: _appTheme(_settings.value),
          duration: const Duration(milliseconds: 350),
          child: child ?? const SizedBox.shrink(),
        ),
      ),
    ),
    home: PlayerHome(settings: _settings),
  );
}

/// Black → accent gradient with a soft glow, used behind every screen.
class AppBackground extends StatelessWidget {
  const AppBackground({super.key, required this.settings, required this.child});
  final AppSettings settings;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final accent = settings.accent;
    if (settings.pureBlack || settings.blend <= 0) {
      return ColoredBox(color: Colors.black, child: child);
    }
    final tint = Color.alphaBlend(
      accent.withValues(alpha: settings.blend * .5),
      Colors.black,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.black, tint, Colors.black],
          stops: const [0, .55, 1],
        ),
      ),
      child: child,
    );
  }
}


// ---------------------------------------------------------------------------
// Small widgets
// ---------------------------------------------------------------------------

class _SettingRow extends StatelessWidget {
  const _SettingRow({required this.icon, required this.title, required this.subtitle});
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: Colors.white),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.white, height: 1.4)),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Artwork extends StatelessWidget {
  const _Artwork({
    required this.albumId,
    required this.size,
    required this.art,
    this.active = false,
    this.fallback,
  });

  final int albumId;
  final double size;
  final Future<Uint8List?> Function(int albumId) art;
  final bool active;
  final Widget? fallback;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final placeholder = fallback ??
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: active ? accent.withValues(alpha: .16) : const Color(0xFF191919),
            borderRadius: BorderRadius.circular(size * .26),
          ),
          child: Icon(
            Icons.music_note_rounded,
            color: active ? accent : Colors.white,
            size: size * .55,
          ),
        );
    if (albumId <= 0) return placeholder;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * .26),
      child: SizedBox(
        width: size,
        height: size,
        child: FutureBuilder<Uint8List?>(
          future: art(albumId),
          builder: (context, snapshot) {
            final bytes = snapshot.data;
            if (bytes == null || bytes.isEmpty) return placeholder;
            return Image.memory(
              bytes,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              cacheWidth: (size * 3).round(),
              errorBuilder: (_, __, ___) => placeholder,
            );
          },
        ),
      ),
    );
  }
}

/// Tactile press feedback: the child scales down slightly while pressed
/// and springs back on release. It only observes gestures (no onTap of its
/// own), so inner buttons and tiles keep handling every tap. Disabled
/// whenever the system/user disables animations (battery saver profile).
class _PressScale extends StatefulWidget {
  const _PressScale({required this.child});
  final Widget child;

  @override
  State<_PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<_PressScale> {
  bool _pressed = false;

  void _set(bool value) {
    if (mounted && _pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final animate = !MediaQuery.disableAnimationsOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      child: AnimatedScale(
        scale: animate && _pressed ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

class _PulseDot extends StatefulWidget {
  const _PulseDot({required this.color});
  final Color color;
  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animate = !MediaQuery.disableAnimationsOf(context);
    if (animate && !_c.isAnimating) {
      _c.repeat(reverse: true);
    } else if (!animate && _c.isAnimating) {
      _c.stop();
      _c.value = 1;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween(begin: .35, end: 1.0).animate(_c),
    child: Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
    ),
  );
}

class _Logo extends StatelessWidget {
  const _Logo({this.size = 48, this.glow = false});
  final double size;
  final bool glow;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 450),
    width: size,
    height: size,
    decoration: glow
        ? BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFE10600).withValues(alpha: .35),
                blurRadius: size * .5,
                spreadRadius: size * .08,
              ),
            ],
          )
        : null,
    child: CustomPaint(size: Size.square(size), painter: _LogoPainter()),
  );
}

class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFE10600)
      ..style = PaintingStyle.fill;
    final w = size.width;
    final h = size.height;
    final path = Path()
      // left leg
      ..moveTo(w * .08, h * .86)
      ..lineTo(w * .38, h * .16)
      ..lineTo(w * .50, h * .16)
      ..lineTo(w * .20, h * .86)
      ..close();
    // right stroke with the inner hook
    path
      ..moveTo(w * .44, h * .16)
      ..lineTo(w * .66, h * .55)
      ..lineTo(w * .56, h * .55)
      ..lineTo(w * .48, h * .70)
      ..lineTo(w * .64, h * .70)
      ..lineTo(w * .58, h * .86)
      ..lineTo(w * .38, h * .86)
      ..lineTo(w * .52, h * .55)
      ..lineTo(w * .40, h * .32)
      ..close();
    // crossbar
    path
      ..moveTo(w * .26, h * .62)
      ..lineTo(w * .54, h * .62)
      ..lineTo(w * .49, h * .74)
      ..lineTo(w * .19, h * .74)
      ..close();
    // dot
    path
      ..moveTo(w * .76, h * .62)
      ..lineTo(w * .84, h * .86)
      ..lineTo(w * .64, h * .86)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ---------------------------------------------------------------------------
// Arabic UI strings (the app is English-first; Arabic flips the layout to RTL)
// ---------------------------------------------------------------------------

const _arabic = <String, String>{
  // Performance & battery (2.0.0)
  'PERFORMANCE': 'الأداء',
  'Battery saver': 'توفير البطارية',
  'Balanced': 'متوازن',
  'Visual': 'بصري',
  'Adaptive performance': 'أداء تكيفي',
  'Falls back to battery saver on system power save or low battery':
      'يتحول لتوفير البطارية عند توفير طاقة النظام أو انخفاض البطارية',
  'Battery saver slows UI polling and stops spectrum analysis; audio quality is unchanged.':
      'توفير البطارية يبطئ تحديث الواجهة ويوقف تحليل الطيف؛ جودة الصوت لا تتغير.',
  'Exempt: Android is not restricting background playback':
      'مستثنى: أندرويد لا يقيّد التشغيل في الخلفية',
  'Optimized: Android may pause playback in the background':
      'مُحسَّن: قد يوقف أندرويد التشغيل في الخلفية',
  'BATTERY & BACKGROUND': 'البطارية والخلفية',
  'Playback notifications': 'إشعارات التشغيل',
  'Allowed: lock-screen and notification controls are visible':
      'مسموح: أزرار شاشة القفل والإشعارات ظاهرة',
  'Blocked: allow notifications to control playback from the shade':
      'محظور: اسمح بالإشعارات للتحكم من شريط الإشعارات',
  'Open': 'فتح',
  'Floating controls (overlay)': 'التحكم العائم (Overlay)',
  'Allowed: the floating music island can be shown':
      'مسموح: يمكن إظهار الجزيرة العائمة',
  'Not allowed: enable it only if you want floating controls':
      'غير مسموح: فعّلها فقط إن أردت التحكم العائم',
  'Media service': 'خدمة الوسائط',
  'Active: playback can continue in the background':
      'نشطة: يمكن للتشغيل الاستمرار في الخلفية',
  'Idle: start a song to keep the session in the background':
      'خاملة: ابدأ أغنية لإبقاء الجلسة في الخلفية',
  'On Xiaomi/Redmi (MIUI/HyperOS): enable Autostart and set Battery saver to "No restrictions" for A.':
      'على Xiaomi/Redmi (MIUI/HyperOS): فعّل التشغيل التلقائي واضبط توفير البطارية على «بدون قيود» لتطبيق A.',
  'Open battery settings': 'فتح إعدادات البطارية',
  // Music island (2.0.0)
  'MUSIC ISLAND': 'الجزيرة الموسيقية',
  'Floating music island': 'الجزيرة الموسيقية العائمة',
  'Floating player over other apps while music plays':
      'مشغّل عائم فوق التطبيقات الأخرى أثناء تشغيل الموسيقى',
  'Customize island': 'تخصيص الجزيرة',
  'Colors, size, position and animations': 'الألوان والحجم والموضع والحركات',
  'The island is a view layer over the same playback session; it never creates a second player.':
      'الجزيرة طبقة عرض فوق جلسة التشغيل نفسها؛ ولا تنشئ مشغّلًا ثانيًا أبدًا.',
  'Allow "Display over other apps" for A, then enable the island.':
      'اسمح بخيار «العرض فوق التطبيقات الأخرى» لتطبيق A ثم فعّل الجزيرة.',
  'Island studio': 'استوديو الجزيرة',
  'Enabled': 'مفعّلة',
  'Visibility': 'الظهور',
  'While playing': 'أثناء التشغيل',
  'Background only': 'في الخلفية فقط',
  'While queue exists': 'طالما توجد قائمة تشغيل',
  'Disabled': 'معطّلة',
  'Mode': 'الوضع',
  'Minimal': 'مصغّر',
  'Compact': 'مضغوط',
  'Expanded': 'موسّع',
  'Appearance': 'المظهر',
  'Color': 'اللون',
  'Width': 'العرض',
  'Corner radius': 'انحناء الزوايا',
  'Opacity': 'الشفافية',
  'Artwork size': 'حجم الغلاف',
  'Text size': 'حجم النص',
  'Border': 'الإطار',
  'Shadow': 'الظل',
  'Glow': 'التوهج',
  'Position': 'الموضع',
  'Top center': 'أعلى الوسط',
  'Top left': 'أعلى اليسار',
  'Top right': 'أعلى اليمين',
  'Custom': 'مخصص',
  'Custom text size': 'حجم نص مخصص',
  'Reset to Default': 'إعادة إلى الافتراضي',
  '80% to 140%': '80% إلى 140%',
  'Horizontal offset': 'الإزاحة الأفقية',
  'Vertical offset': 'الإزاحة الرأسية',
  'Animations': 'الحركات',
  'Unknown duration': 'المدة غير معروفة',
  'Playback progress': 'تقدّم التشغيل',
  'Collapse': 'طي',
  'Expand': 'توسيع',
  'Music Island': 'جزيرة الموسيقى',
  'Unknown track': 'مقطع غير معروف',
  'Open Now Playing': 'فتح شاشة التشغيل الآن',
  'Subtle feedback for player controls': 'استجابة لمسية خفيفة لأزرار التشغيل',
  'Touch haptics': 'اهتزاز اللمس',
  'Appearance applies inside A Music. Android lock-screen controls depend on system MediaSession support.': 'المظهر يُطبَّق داخل A Music. عناصر شاشة القفل في أندرويد تعتمد على دعم MediaSession من النظام.',
  'iOS Inspired': 'مستوحى من iOS',
  'A Music Original': 'تصميم A Music الأصلي',
  'LOCK SCREEN APPEARANCE': 'مظهر شاشة القفل',
  'More': 'المزيد',
  'Quick actions': 'إجراءات سريعة',
  'Reduced': 'مخففة',
  'Full': 'كاملة',
  'Reduce motion for a lighter feel': 'تقليل الحركة لتجربة أخف',
  'Show supported playback controls through Android media notification and lock screen': 'إظهار عناصر التحكم المدعومة عبر إشعار الوسائط وشاشة قفل أندرويد',
  'Lock screen controls': 'عناصر التحكم في شاشة القفل',
  'Equalizer bars': 'أشرطة المعادل',
  'Audio waveform': 'موجة الصوت',
  'Pulsing glow': 'توهج نابض',
  'Breathing effect': 'تأثير التنفّس',
  'Rotating artwork': 'غلاف دوّار',
  'Smooth color transitions': 'انتقالات لونية ناعمة',
  'Minimal animation': 'حركة مصغّرة',
  'Themes': 'الثيمات',
  'Crimson classic': 'القرمزي الكلاسيكي',
  'Emerald glow': 'توهج الزمرد',
  'Gold minimal': 'الذهبي المصغّر',
  'Electric wave': 'الموجة الكهربائية',
  'Purple pulse': 'النبض البنفسجي',
  'Save current as theme': 'حفظ الحالي كثيم',
  'Save theme': 'حفظ الثيم',
  'Rename theme': 'إعادة تسمية الثيم',
  'Theme name': 'اسم الثيم',
  'My theme': 'ثيمي',
  'Save island': 'حفظ الجزيرة',
  'Now playing': 'يُشغَّل الآن',
  'General': 'عام',
  'Custom color': 'لون مخصص',
  'Use six hex digits, e.g. #E10600': 'استخدم ستة أرقام hex، مثل #E10600',
  // Audio (2.0.0)
  'SUB-BASS': 'تحت الباس',
  'NOISE GATE': 'بوابة الضوضاء',
  'Sub-bass adds a 50 Hz layer; the noise gate fades hiss between phrases. Neither changes the file.':
      'تحت الباس يضيف طبقة عند 50 هرتز؛ وبوابة الضوضاء تخفّض الهسيس بين المقاطع. لا شيء منهما يغيّر الملف.',
  // Smart library & assistant (2.0.0)
  'Tracks': 'المقاطع',
  'Artists': 'الفنانون',
  'Albums': 'الألبومات',
  'Plays': 'مرات التشغيل',
  'Most played': 'الأكثر استماعًا',
  'Forgotten': 'منسيّة',
  'Long tracks': 'مقاطع طويلة',
  'Duplicates': 'مكررة',
  'Missing album': 'بدون ألبوم',
  'Nothing here yet.': 'لا يوجد شيء هنا بعد.',
  'Play all': 'تشغيل الكل',
  'A Assistant': 'مساعد A',
  'local': 'محلي',
  'Type a command…': 'اكتب أمرًا…',
  'Ask me to play something, shuffle, skip, change bass or set a sleep timer. I work fully offline on your library.':
      'اطلب مني تشغيل شيء، خلط عشوائي، تخطي، تغيير الباس أو ضبط مؤقت نوم. أعمل دون إنترنت على مكتبتك.',
  'No match for': 'لا يوجد تطابق لـ',
  'Playing all tracks.': 'تشغيل كل المقاطع.',
  'Shuffling all tracks.': 'تشغيل عشوائي لكل المقاطع.',
  'Next track.': 'المقطع التالي.',
  'Previous track.': 'المقطع السابق.',
  'Toggled playback.': 'تم تبديل التشغيل.',
  'Bass': 'الباس',
  'minutes': 'دقيقة',
  'Filtering library for': 'تصفية المكتبة حسب',
  'Try: play <name>, shuffle, next, pause, bass up, sleep 15, find <text>.':
      'جرّب: play <اسم>، shuffle، next، pause، bass up، sleep 15، find <نص>.',
  'Type a command.': 'اكتب أمرًا.',
  'Save sound profile': 'حفظ ملف صوتي',
  'Profile name': 'اسم الملف',
  'Saved': 'تم الحفظ',
  'Save current sound': 'حفظ الصوت الحالي',
  'Library': 'المكتبة',
  'Playing': 'التشغيل',
  'Sound': 'الصوت',
  'Settings': 'الإعدادات',
  'YOUR MUSIC': 'موسيقاك',
  'Search tracks, artists, albums': 'ابحث عن مقطع أو فنان أو ألبوم',
  'All': 'الكل',
  'Recent': 'الأخير',
  'Title': 'العنوان',
  'Artist': 'الفنان',
  'Album': 'الألبوم',
  'Longest': 'الأطول',
  'No music found on this device. Add audio files and refresh.': 'لا توجد موسيقى على الجهاز. أضف ملفات صوتية ثم حدّث.',
  'Retry': 'إعادة المحاولة',
  'No favorites yet. Tap the heart on a track.': 'لا مفضلات بعد. اضغط القلب على أي مقطع.',
  'Nothing played yet.': 'لم يتم تشغيل شيء بعد.',
  'No play counts yet.': 'لا توجد إحصاءات تشغيل بعد.',
  'No matching tracks.': 'لا نتائج مطابقة.',
  'Choose a track from your library to start listening.': 'اختر مقطعًا من مكتبتك لبدء الاستماع.',
  'Could not scan audio files.': 'تعذّر مسح الملفات الصوتية.',
  'Native audio module is not ready.': 'وحدة الصوت الأصلية غير جاهزة.',
  'NOW PLAYING': 'قيد التشغيل',
  'Queue': 'الطابور',
  'LOW END · 8D': 'الجهير · 8D',
  'Open controls': 'تحكم كامل',
  'Off': 'إيقاف',
  'Soft': 'ناعم',
  'Punch': 'قوي',
  'Deep': 'عميق',
  'Warm': 'دافئ',
  'Headphones': 'سماعات',
  'Clean': 'نظيف',
  'BASS LAB': 'مختبر الباس',
  'One tap': 'بلمسة واحدة',
  'Character presets that combine the bass level, frequency, harmonics and sub-bass.':
      'مسبقات طابع تجمع مستوى الباس وتردده وتوافقياته والسب-باس.',
  'Heavy': 'ثقيل',
  'Club': 'نادٍ',
  'Bass and 8D run together; each keeps its own level.': 'الباس و8D يعملان معًا ولكلٍّ مستوى مستقل.',
  'SLEEP TIMER': 'مؤقت النوم',
  'End of track': 'نهاية المقطع',
  'End of album': 'نهاية الألبوم',
  'After': 'بعد',
  'min': 'دقيقة',
  'left': 'متبقٍ',
  'Could not check for updates. Check your internet connection.':
      'تعذّر التحقق من التحديثات. تحقق من اتصال الإنترنت.',
  'On': 'مفعّل',
  'Ends with track': 'ينتهي مع المقطع',
  'Fades out over the last 10 seconds, then pauses.': 'يتلاشى الصوت في آخر 10 ثوانٍ ثم يتوقف.',
  'SOUND STUDIO': 'استوديو الصوت',
  'BASS': 'الباس',
  'BASS FREQUENCY': 'تردد الباس',
  'BASS HARMONICS': 'توافقيات الباس',
  'BALANCE': 'التوازن',
  'Center': 'الوسط',
  'Adds a low band (frequency below) with mud compensation and a matching presence lift, so the low end grows without swallowing vocals.':
      'يضيف نطاقًا منخفضًا (تردده أدناه) مع تعويض الطين ورفع حضور مقابل، فينمو الجهير دون أن يغطي الغناء.',
  'Sub-bass adds a layer an octave under the bass band; the noise gate fades hiss between phrases. Neither changes the file.':
      'السب-باس يضيف طبقة أوكتاف أسفل نطاق الباس؛ وبوابة الضوضاء تخفف الهسيس بين الجمل. كلاهما لا يغيّر الملف.',
  '8D ORBIT': 'مدار 8D',
  'SPEED': 'السرعة',
  'DEPTH · WIDTH': 'العمق · الاتساع',
  'DIRECTION': 'الاتجاه',
  'Right': 'يمين',
  'Both': 'الاثنان',
  'Left': 'يسار',
  'CLARITY': 'النقاء',
  'OUTPUT PROFILE': 'ملف الإخراج',
  'AirPods · 8D': 'إيربودز · 8D',
  'Speakers · Tight': 'سماعات · محكم',
  'PLAYBACK SPEED': 'سرعة التشغيل',
  'Lock pitch': 'تثبيت النغمة',
  'Preserve pitch while changing speed': 'حافظ على النغمة عند تغيير السرعة',
  'Reset sound settings': 'إعادة ضبط الصوت',
  'Live DSP · A/B': 'معالجة مباشرة · A/B',
  'Original': 'أصلي (نظيف)',
  'Vocal': 'غناء',
  'Bass + 8D': 'باس + 8D',
  'Live room': 'غرفة حية',
  'Podcast': 'بودكاست',
  'Adds a 105 Hz low band with mud compensation and a matching presence lift, so the low end grows without swallowing vocals.': 'يضيف نطاقًا منخفضًا عند 105 هرتز مع تعويض الطين ورفع حضور مقابل، فينمو الجهير دون أن يغطي الغناء.',
  'Rotates the stereo image around the head with micro-delay, level panning and a short room reflection. Works together with bass.': 'يدور بالصورة المجسمة حول الرأس بتأخير دقيق وتوزيع مستوى وانعكاس غرفة قصير، ويعمل مع الباس.',
  'Vocal presence around 3.2 kHz plus a gentle mud cut under 260 Hz.': 'حضور للغناء حول 3.2 كيلوهرتز مع خفض لطيف للطين تحت 260 هرتز.',
  'The profile changes tone and room depth only; Android still picks the real output device.': 'الملف يغيّر النغمة وعمق الغرفة فقط؛ Android يختار جهاز الإخراج الفعلي.',
  'SETTINGS': 'الإعدادات',
  'THEME': 'المظهر',
  'LANGUAGE': 'اللغة',
  'BACKGROUND BLEND': 'مزج الخلفية',
  'Pure OLED black': 'أسود OLED خالص',
  'No gradient tint; saves power on OLED screens': 'بدون تدرج لوني؛ يوفّر الطاقة على شاشات OLED',
  'Black base with an accent blend. Pick a color and how strongly it tints the background.': 'أساس أسود مع مزج لوني. اختر اللون وشدّة تلوين الخلفية.',
  'LIBRARY': 'المكتبة',
  'Default sort': 'الترتيب الافتراضي',
  'Favorites': 'المفضلة',
  'Rescan': 'إعادة المسح',
  'Clear favorites': 'مسح المفضلة',
  'PLAYBACK': 'التشغيل',
  'Background playback': 'التشغيل في الخلفية',
  'Media3 session keeps playing when the app is in the background; the queue is restored after a restart.': 'جلسة Media3 تستمر في الخلفية، ويُستعاد الطابور والموضع بعد إعادة التشغيل.',
  'Fast open': 'الفتح السريع',
  'Library is cached for instant startup. Tap an audio file anywhere to open it here.': 'المكتبة محفوظة مؤقتًا لفتح فوري. اضغط أي ملف صوتي من أي مكان ليُفتح هنا.',
  'Sleep timer': 'مؤقت النوم',
  'Set it from the Playing tab: 5-60 min or end of track, with a 10 s fade.': 'اضبطه من تبويب التشغيل: 5-60 دقيقة أو نهاية المقطع مع تلاشٍ 10 ثوانٍ.',
  'ABOUT': 'حول',
  'GitHub': 'GitHub',
  'Share': 'مشاركة',
  'Check updates': 'فحص التحديثات',
  'Latest release on GitHub': 'أحدث إصدار على GitHub',
  'Battery optimization': 'تحسين البطارية',
  'Exempt to keep playing in the background': 'استثناء لإكمال التشغيل في الخلفية',
  'Exempt': 'استثناء',
  'INTERNET RADIO': 'راديو الإنترنت',
  'Add a stream URL to play online radio.': 'أضف رابط بث لتشغيل راديو أون لاين.',
  'Add station': 'إضافة محطة',
  'Station name': 'اسم المحطة',
  'Cancel': 'إلغاء',
  'Save': 'حفظ',
  'Haptic bass': 'الباس الاهتزازي',
  'Vibration follows the bass line': 'الاهتزاز يتبع خط الجهير',
  'No lyrics found.': 'لم يتم العثور على كلمات.',
  'No lyrics next to this track.': 'لا توجد كلمات بجانب هذا المقطع.',
  'Download lyrics from the internet': 'تنزيل الكلمات من الإنترنت',
  'Lyrics from the internet': 'الكلمات من الإنترنت',
  'Lyrics from the file': 'الكلمات من الملف',
  'Start on boot': 'البدء عند الإقلاع',
  'Resume the last queue when the device boots': 'استئناف آخر طابور عند تشغيل الجهاز',
  'Auto play on headset connect': 'تشغيل تلقائي عند توصيل السماعة',
  'Starts music when Bluetooth or wired headphones connect': 'يبدأ الموسيقى عند توصيل سماعة البلوتوث أو السلكية',
  'Backup': 'نسخ احتياطي',
  'Restore': 'استعادة',
  'Settings restored.': 'تمت استعادة الإعدادات.',
  'Wi-Fi remote': 'التحكم عبر الواي فاي',
  'Starts with the app on the same Wi-Fi': 'يبدأ مع التطبيق على نفس شبكة الواي فاي',
  'saved': 'محفوظ',
  'English': 'English',
  'العربية': 'العربية',
  'QUEUE': 'طابور التشغيل',
  'Empty queue.': 'الطابور فارغ.',
  'Could not start playback.': 'تعذّر بدء التشغيل.',
  // Quick actions (2.0.0)
  'Assistant': 'المساعد',
  'Island': 'الجزيرة',
  'Sleep 15': 'نوم 15',
  'EQ': 'المعادل',
  'Favorite': 'المفضلة',
  'Mood theme': 'ثيم المزاج',
  'Colors the playing screen from the album art': 'يلوّن شاشة التشغيل من غلاف الألبوم',
  'Smart queue': 'طابور ذكي',
  'Play a track first.': 'شغّل مقطعًا أولًا.',
  'No similar tracks found.': 'لا توجد مقاطع مشابهة.',
  'VISUALIZER': 'المؤثر البصري',
  'Bars': 'أعمدة',
  'Mirrored': 'متناظر',
  'Dots': 'نقاط',
  // In-app updates (2.0.0)
  'UPDATES': 'التحديثات',
  'Current version': 'الإصدار الحالي',
  'Latest version': 'أحدث إصدار',
  'Install': 'تثبيت',
  'Check for updates': 'التحقق من التحديثات',
  'No APK is attached to this release.': 'لا يوجد ملف APK مرفق بهذا الإصدار.',
  'Allow "Install unknown apps" for A, then tap Install again.':
      'اسمح بـ«تثبيت تطبيقات غير معروفة» لتطبيق A ثم اضغط «تثبيت» مرة أخرى.',
  'Updates download inside the app and open the system installer; Android asks for your confirmation.':
      'تُنزَّل التحديثات داخل التطبيق ثم تُفتح مثبّت النظام؛ وسيطلب أندرويد تأكيدك.',
  'Cancel download': 'إلغاء التنزيل',
  'Skip': 'تخطٍّ',
  'Details': 'التفاصيل',
  'Release notes': 'ملاحظات الإصدار',
  'No notes for this release.': 'لا توجد ملاحظات لهذا الإصدار.',
  'remaining': 'المتبقي',
  'Improvements and fixes.': 'تحسينات وإصلاحات.',
  // Update automation (2.0.4)
  'Auto-download updates': 'تنزيل التحديثات تلقائيًا',
  'Auto-install updates': 'تثبيت التحديثات تلقائيًا',
  'Restarts the app to apply a downloaded update':
      'يعيد تشغيل التطبيق لتطبيق تحديث منزّل',
  'Update ready to install': 'التحديث جاهز للتثبيت',
  'Restart and update': 'إعادة التشغيل والتحديث',
  'Downloads a new version as soon as it is found': 'ينزّل الإصدار الجديد فور العثور عليه',
  'Last check': 'آخر فحص',
  'Never': 'أبدًا',
  'Just now': 'الآن',
  'min ago': 'دقيقة مضت',
  'h ago': 'ساعة مضت',
  'd ago': 'يوم مضى',
  'Check now': 'افحص الآن',
  'UPDATES · AUTOMATION': 'التحديثات · الأتمتة',
  // Island detail toggles (2.0.5)
  'Gradient background': 'خلفية متدرجة',
  'Show next track': 'إظهار المقطع التالي',
  'Show time': 'إظهار الوقت',
  'Static title (no marquee)': 'عنوان ثابت (بدون تحريك)',
  'Controls in compact mode': 'أزرار التحكم في الوضع المضغوط',
  'Beat pulse': 'نبض على الإيقاع',
  'Spectrum bars': 'أعمدة الطيف',
  'Smart lists': 'القوائم الذكية',
  'Media card layout': 'تصميم بطاقة الموسيقى',
  'Clear filters': 'مسح الفلاتر',
  // Focus mode & lyrics on artwork (2.0.9)
  'Focus mode': 'وضع التركيز',
  'Show controls': 'إظهار الأدوات',
  'Show lyrics on cover': 'إظهار الكلمات على الغلاف',
  'Hide lyrics on cover': 'إخفاء الكلمات عن الغلاف',
  'No lyrics': 'لا توجد كلمات',
  'Lyrics style': 'نمط الكلمات',
  'Shape': 'الشكل',
  'Rounded': 'حواف دائرية',
  'Circle': 'دائرة',
  'Square': 'مربع',
  'Pill': 'كبسولة',
  'Text color': 'لون النص',
  'Font size': 'حجم الخط',
  'Apply': 'تطبيق',
  // Visualizer styles, extra accents & device profiles (2.0.7)
  'Wave': 'موجة',
  'Blocks': 'مكعبات',
  'Coral': 'مرجاني',
  'Blush': 'وردي فاتح',
  'Lime green': 'ليموني',
  'Mint': 'نعناعي',
  'Sky': 'سماوي',
  'Periwinkle': 'بنفسجي فاتح',
  'Orchid': 'أوركيد',
  'Lavender': 'لافندر',
  'Copper': 'نحاسي',
  'Steel': 'فولاذي',
  'DEVICES': 'الأجهزة',
  'Automatic': 'تلقائي',
  'Phone speaker': 'سماعة الهاتف',
  'In-ear': 'داخل الأذن',
  'Over-ear': 'فوق الأذن',
  'AirPods / TWS': 'AirPods / لاسلكية',
  'Galaxy Buds': 'Galaxy Buds',
  'Sony WH / XM': 'Sony WH / XM',
  'Car / Bluetooth': 'السيارة / بلوتوث',
  'The sound profile follows the connected output; pick a model or keep Automatic.':
      'يتبع ملف الصوت الإخراج المتصل؛ اختر الموديل أو ابدأ بالتلقائي.',
  'Connected': 'المتصل',
  'bluetooth': 'بلوتوث',
  'wired': 'سلكي',
  'usb': 'USB',
  'speaker': 'السماعة الداخلية',
  'unknown': 'غير معروف',
  // Update inbox (bell)
  'Updates': 'التحديثات',
  'Update inbox': 'صندوق التحديثات',
  'No updates yet.': 'لا توجد تحديثات بعد.',
  'available': 'متاح',
  'downloading': 'جاري التنزيل',
  'ready': 'جاهز للتثبيت',
  'Downloading…': 'جاري التنزيل…',
  'No internet connection.': 'لا يوجد اتصال بالإنترنت.',
  'You are already on the latest version.': 'أنت على أحدث إصدار بالفعل.',
  'Full-screen lyrics': 'الكلمات بشاشة كاملة',
  'CROSSFEED': 'التغذية المتقاطعة',
  'Night mode': 'الوضع الليلي',
  'Evens out loud and quiet parts': 'يوازن الأجزاء العالية والهادئة',
  'Skip silence': 'تخطي الصمت',
  'SMART DENOISE': 'عزل الضوضاء الذكي',
  'Sub-bass adds a layer an octave under the bass band; the gate and smart denoise fade hiss between phrases. None change the file.': 'الجهير الفرعي يضيف طبقة تحت نطاق الجهير؛ البوابة وعزل الضوضاء الذكي يخففان الهسيس بين الجمل. لا شيء منها يغيّر الملف.',
  'CROSSFADE': 'التلاشي بين المقاطع',
  'Gapless playback': 'تشغيل بدون فجوات',
  'Off pauses at the end of every track': 'إيقافه يوقف التشغيل عند نهاية كل مقطع',
  'ReplayGain': 'توحيد مستوى الصوت (ReplayGain)',
  'Matches the level of every track from its tags': 'يوحّد مستوى المقاطع حسب وسوم الملف',
  'Track gain': 'مستوى المقطع',
  'Album gain': 'مستوى الألبوم',
  'Skips silent parts (audiobooks, concerts)': 'يتخطى الأجزاء الصامتة (كتب صوتية، حفلات)',
  'Import AutoEQ': 'استيراد AutoEQ',
  'No parametric filters found.': 'لم تُوجد فلاتر بارامترية.',
  'AutoEQ applied to the 10-band equalizer.': 'طُبّق AutoEQ على معادل العشرة نطاقات.',
  'Rating': 'التقييم',
  'Not rated': 'غير مُقيَّم',
  'Rated': 'مُقيَّمة',
  'Share track': 'مشاركة المقطع',
  'Sharing…': 'جاري المشاركة…',
  // Library pack: playlists, saved queues, browsing (2.0.9)
  'tracks': 'مقاطع',
  'Name': 'الاسم',
  'Rename': 'إعادة تسمية',
  'Delete': 'حذف',
  'Add to playlist': 'إضافة إلى قائمة تشغيل',
  'Add songs': 'إضافة أغاني',
  'New playlist': 'قائمة تشغيل جديدة',
  'A playlist with this name already exists.': 'توجد قائمة تشغيل بهذا الاسم بالفعل.',
  'Already in playlist': 'موجودة بالفعل في',
  'Added to': 'أُضيفت إلى',
  'PLAYLISTS': 'قوائم التشغيل',
  'Playlists': 'قوائم التشغيل',
  'No playlists yet. Create one and add tracks from a track menu.':
      'لا توجد قوائم تشغيل بعد. أنشئ واحدة وأضف المقاطع من قائمة المقطع.',
  'Playlist is empty or its tracks are gone.': 'قائمة التشغيل فارغة أو مقاطعها لم تعد موجودة.',
  'Rename playlist': 'إعادة تسمية القائمة',
  'Delete playlist?': 'حذف قائمة التشغيل؟',
  'SAVED QUEUES': 'الطوابير المحفوظة',
  'Save queue as': 'حفظ الطابور باسم',
  'Save the current queue to come back to it later.': 'احفظ الطابور الحالي للعودة إليه لاحقًا.',
  'Delete saved queue?': 'حذف الطابور المحفوظ؟',
  'Browse': 'تصفّح',
  'Recap': 'الملخّص',
  'BROWSE': 'التصفح',
  'Folders': 'المجلدات',
  'Years': 'السنوات',
  'Genres': 'الأنواع',
  // Parametric EQ (2.0.9)
  'Parametric EQ': 'المعادل البارامتري',
  'PARAMETRIC EQ': 'المعادل البارامتري',
  'Add band': 'إضافة نطاق',
  'Reset bands': 'تصفير النطاقات',
  'No bands. Add one to start.': 'لا توجد نطاقات. أضف واحدًا للبدء.',
  'Frequency': 'التردد',
  'Gain': 'الرفع',
  'Q width': 'عرض Q',
  'Apply to EQ': 'تطبيق على المعادل',
  'Bands are mapped onto the 10-band equalizer.':
      'تُحوَّل النطاقات إلى منحنى معادل العشرة نطاقات.',
  'Unknown folder': 'مجلد غير معروف',
  'Unknown album': 'ألبوم غير معروف',
  'Unknown artist': 'فنان غير معروف',
  // Optional library tools (2.0.10)
  'Library tools': 'أدوات المكتبة',
  'Playlists, browsing, tag editor and recap. Turn off for the classic library.':
      'قوائم التشغيل والتصفح ومحرر الوسوم والملخّص. أوقفها للعودة إلى المكتبة الكلاسيكية.',
  'CONTINUE LISTENING': 'أكمل الاستماع',
  'Tap to continue': 'اضغط للمتابعة',
  'Storage & cache': 'التخزين والكاش',
  'Library cache': 'كاش المكتبة',
  'Clear caches': 'مسح الكاش',
  'Lyrics and library cache are rebuilt automatically.':
      'كلمات الأغاني وكاش المكتبة يُعاد بناؤهما تلقائيًا.',
  'Caches cleared.': 'تم مسح الكاش.',
  'Manage cached lyrics and library data': 'إدارة الكلمات المحفوظة وبيانات المكتبة المؤقتة',
  // Desktop library folders
  'Music folders': 'مجلدات الموسيقى',
  'Folders scanned for local music': 'المجلدات التي تُمسح بحثًا عن الموسيقى المحلية',
  'Add folder': 'إضافة مجلد',
  'No folders yet': 'لا توجد مجلدات بعد',
  // Personal pack: listening recap (2.0.9)
  'LISTENING RECAP': 'ملخّص الاستماع',
  'Clear history': 'مسح السجل',
  'Clear listening history?': 'مسح سجل الاستماع؟',
  'OVERVIEW': 'نظرة عامة',
  'Total plays': 'إجمالي مرات التشغيل',
  'Tracks played': 'المقاطع المشغّلة',
  'Listening time': 'مدة الاستماع',
  'Listening recap': 'ملخّص الاستماع',
  'Plays, top artists and the last 14 days': 'مرات التشغيل وأعلى الفنانين وآخر 14 يومًا',
  'Favorite hour': 'الساعة المفضلة',
  'ON THIS DAY': 'في مثل هذا اليوم',
  'LAST 14 DAYS': 'آخر 14 يومًا',
  'TOP TRACKS': 'الأكثر تشغيلًا',
  'TOP ARTISTS': 'أعلى الفنانين',
  'TOP ALBUMS': 'أعلى الألبومات',
  'missing': 'مفقود',
  'Missing track': 'مقطع مفقود',
  'CUE': 'CUE',
  'Import CUE': 'استيراد CUE',
  'No CUE albums yet. Import a .cue file next to its audio file.':
      'لا توجد ألبومات CUE بعد. استورد ملف ‎.cue‎ الموجود بجانب ملف الصوت.',
  'No CUE album matched your library files.': 'لم يُطابق أي ألبوم CUE ملفات مكتبتك.',
  'BY YEAR': 'حسب السنة',
  'ACHIEVEMENTS': 'الإنجازات',
  'First play': 'أول تشغيل',
  '100 plays': '100 تشغيل',
  '500 plays': '500 تشغيل',
  'One hour': 'ساعة استماع',
  '10 hours': '10 ساعات استماع',
  '10 artists': '10 فنانين',
  'Half the library': 'نصف المكتبة',
  'Night owl': 'بومة الليل',
  // Audiobook mode (2.0.9)
  'Audiobook mode': 'وضع الكتب الصوتية',
  'Keeps skip silence on and resumes every book where you left it':
      'يُبقي تخطي الصمت مفعّلًا ويستأنف كل كتاب من حيث توقفت',
  'Resumed at': 'استُؤنف من',
  'Books': 'الكتب الصوتية',
  // Tag editor (2.0.9)
  'Edit tags': 'تعديل الوسوم',
  'Save to library': 'حفظ في المكتبة',
  'Save keeps the change inside A; Save to library writes title, artist and album to the media database.': 'حفظ يُبقي التغيير داخل A؛ حفظ في المكتبة يكتب العنوان والفنان والألبوم في قاعدة بيانات الوسائط.',
  'Tags updated in the library': 'تم تحديث الوسوم في المكتبة',
  'No changes were made.': 'لم يتم إجراء تغييرات.',
  'Could not update tags.': 'تعذّر تحديث الوسوم.',
  'Change cover': 'تغيير الغلاف',
  'Reset cover': 'إعادة الغلاف الأصلي',
  'Cover updated': 'تم تحديث الغلاف',
  'Trim and export': 'قص وتصدير',
  'Delete song': 'حذف الأغنية',
  'This removes the file from your device.': 'سيُحذف الملف من جهازك نهائيًا.',
  'Song deleted': 'تم حذف الأغنية',
  'Delete cancelled.': 'أُلغي الحذف.',
  'Could not delete the song.': 'تعذّر حذف الأغنية.',
  'Export': 'تصدير',
  'Exported': 'تم التصدير',
  'Could not export the clip.': 'تعذّر تصدير المقطع.',
  'Duration unknown for this track.': 'مدة المقطع غير معروفة.',
  'M4A keeps the original quality when the source is AAC; otherwise the clip is exported as WAV.': 'يحافظ M4A على الجودة الأصلية إن كان المصدر AAC؛ وإلا يُصدَّر المقطع بصيغة WAV.',
  'Reset': 'إعادة ضبط',
  'Changed inside A only; your audio files are not modified.':
      'التغيير داخل تطبيق A فقط؛ ملفات الصوت نفسها لا تتغيّر.',
  // Bulk lyrics (2.0.7)
  'LYRICS': 'الكلمات',
  'Auto-download lyrics': 'تنزيل الكلمات تلقائيًا',
  'For newly added tracks only, in the background': 'للمقاطع الجديدة فقط، في الخلفية',
  'Download all lyrics': 'تنزيل كلمات كل الأغاني',
  'Downloaded lyrics': 'الكلمات المنزّلة',
  'No new tracks for lyrics.': 'لا توجد مقاطع جديدة لتنزيل كلماتها.',
  'Lyrics are fetched from the internet, saved on the device and work offline afterwards.':
      'تُجلب الكلمات من الإنترنت وتُحفظ على الجهاز وتعمل دون اتصال بعد ذلك.',
  'Back 10 seconds': 'ارجع 10 ثوانٍ',
  'Forward 10 seconds': 'قدّم 10 ثوانٍ',
  'No lyrics found for this track.': 'لم تُوجد كلمات لهذا المقطع.',
  // Crash diagnostics (2.0.5)
  'Crash log': 'سجل الانهيار',
  'Diagnostics': 'التشخيص',
  'Playback and app events for debugging': 'أحداث التشغيل والتطبيق للمساعدة في التشخيص',
  'No crash was recorded.': 'لا يوجد انهيار مسجّل.',
  'Read or clear the last recorded crash': 'اقرأ أو امسح آخر انهيار مسجّل',
  // First-run welcome
  'Welcome to A': 'أهلًا بك في A',
  'Thanks for downloading the app': 'شكرًا لتنزيلك التطبيق ❤',
  'Music without ads, account or internet.': 'موسيقى بلا إعلانات، بلا حساب، وبلا إنترنت.',
  "Let's start": 'يلا نبدأ',
  // Remaining UI literals (full Arabic coverage)
  'Rescan library': 'إعادة فحص المكتبة',
  'Shuffle all': 'تشغيل عشوائي للكل',
  'Sort': 'ترتيب',
  'Lyrics': 'الكلمات',
  'Sync offset': 'إزاحة المزامنة',
  'Vinyl mode': 'وضع الأسطوانة',
  'Random': 'عشوائي',
  'Shuffle on': 'العشوائي مفعّل',
  'Shuffle off': 'العشوائي متوقف',
  'Previous': 'السابق',
  'Repeat one': 'تكرار مقطع واحد',
  'Repeat all': 'تكرار الكل',
  'Repeat off': 'بدون تكرار',
  'Copy': 'نسخ',
  'Pause': 'إيقاف مؤقت',
  'Play': 'تشغيل',
  'Paste lyrics': 'لصق الكلمات',
  'Copy lyrics': 'نسخ الكلمات',
  'Lyrics copied': 'تم نسخ الكلمات',
  'Direct audio links only (MP3, M4A, OGG, FLAC). YouTube and Spotify cannot be downloaded here.':
      'روابط صوت مباشرة فقط (MP3، M4A، OGG، FLAC). لا يمكن تنزيل يوتيوب أو سبوتيفاي هنا.',
  'Download to phone': 'تنزيل للهاتف',
  'Saved to the phone': 'حُفظ في الهاتف',
  'Play or download a link': 'تشغيل أو تنزيل رابط',
  'Search the internet': 'ابحث في الإنترنت',
  'Song or artist name': 'اسم الأغنية أو الفنان',
  'Nothing found or no internet connection.': 'لا توجد نتائج أو لا يوجد اتصال بالإنترنت.',
  'Results': 'النتائج',
  'Quran': 'القرآن',
  'Complete Quran': 'القرآن كامل',
  'suras': 'سورة',
  'recitations': 'تلاوة',
  'Search a reciter name, or tap Complete Quran': 'ابحث باسم القارئ، أو اضغط «القرآن كامل»',
  'No reciters found.': 'لم يُعثر على قرّاء.',
  'Downloading': 'جارٍ التنزيل',
  'Download all': 'تنزيل الكل',
  'files?': 'ملفًا؟',
  'This can take a while and use a lot of storage.':
      'قد يستغرق وقتًا ويستهلك مساحة كبيرة.',
  'Downloaded': 'تم التنزيل',
  'Reciter': 'قارئ',
  'Online': 'أونلاين',
  'Free music browser': 'متصفح الموسيقى الحرة',
  'Anghami, SoundCloud, Bandcamp, Jamendo and more in a built-in browser':
      'أنغامي وSoundCloud وBandcamp وJamendo وغيرها في متصفح داخلي',
  'Could not open the browser.': 'تعذّر فتح المتصفح.',
  'Songs you download there land in your library':
      'الأغاني التي تنزّلها هناك تظهر في مكتبتك',
  'Downloaded to your library.': 'تم التنزيل إلى مكتبتك.',
  'The download failed.': 'فشل التنزيل.',
  'Waiting for the download to finish…': 'بانتظار انتهاء التنزيل…',
  'The download is taking longer than expected; check the library later.':
      'التنزيل يستغرق وقتًا أطول من المتوقع؛ تحقق من المكتبة لاحقًا.',
  'Car mode': 'وضع السيارة',
  'Cast': 'البث إلى التلفاز',
  'Layout': 'التخطيط',
  'Auto': 'تلقائي',
  'Phone': 'هاتف',
  'Tablet': 'تابلت',
  'How do you listen?': 'كيف تستمع؟',
  'Bottom navigation, compact lists': 'تنقل سفلي وقوائم مضغوطة',
  'Side rail, wider lists': 'شريط جانبي وقوائم أوسع',
  'Search lyrics on Google': 'البحث عن الكلمات في Google',
  'Top': 'الأعلى',
  'Playback': 'التشغيل',
  'Remove from favorites': 'إزالة من المفضلة',
  'Playback command failed.': 'فشل أمر التشغيل.',
  'Saved settings live in app storage (a_settings).': 'الإعدادات محفوظة في تخزين التطبيق (a_settings).',
  'AUDIO ENGINE': 'محرك الصوت',
  'OUTPUT RATE': 'سرعة الإخراج',
  'Native': 'أصلي',
  'Engine quality': 'جودة المحرك',
  'Eco': 'اقتصادي',
  'Studio': 'استوديو',
  'Engine quality sets the resampler length: Eco is lightest on battery, Studio is the cleanest conversion.': 'جودة المحرك تحدد طول إعادة المعاينة: الاقتصادي أخف على البطارية، والاستوديو أنظف تحويلًا.',
  'Lookahead limiter': 'محدد استباقي للذروة',
  'Lookahead sample-peak limiting catches peaks before they clip': 'تحديد استباقي لذروة العينة يلتقط القمم قبل التشويش (ليس true-peak بين العينات)',
  'MASTER GAIN': 'الكسب الرئيسي',
  '96 kHz resampler': 'إعادة معاينة 96 كيلوهرتز',
  'SoX-style polyphase resampling for high-rate output': 'إعادة معاينة متعددة الأطوار بأسلوب SoX لمخرج عالي التردد',
  'Upmix to 7.1': 'رفع إلى 7.1',
  'Matrix upmix: center, LFE, rear and side channels': 'مزج مصفوفي: وسط، LFE، خلفي وجانبي',
  'Format options apply when the next track starts.': 'خيارات الصيغة تُطبّق عند بدء المقطع التالي.',
  'EQUALIZER': 'المعادل',
  'ON': 'مفعّل',
  'OFF': 'متوقف',
  '10-band graphic EQ with preamp, applied before the limiter.': 'معادل رسومي بعشرة نطاقات مع preamp، يُطبّق قبل المحدد.',
  'PREAMP': 'ماقبل التضخيم',
  'Flat': 'مسطح',
  'Rock': 'روك',
  'Pop': 'بوب',
  'Jazz': 'جاز',
  'Classical': 'كلاسيكي',
  'Electronic': 'إلكتروني',
  'Mono bass': 'جهير أحادي',
  'Karaoke · reduce vocals': 'كاراوكي · تقليل الغناء',
  'Cancels the centered voice while keeping the bass': 'يلغي الصوت المركزي مع الحفاظ على الجهير',
  'VOICE REMOVAL': 'إزالة الغناء',
  'Center the low end for tighter, cleaner bass': 'توسيط الترددات المنخفضة لجهير أنظف وأكثر إحكامًا',
  'STEREO WIDTH': 'اتساع الستيريو',
  'Play next': 'تشغيل تاليًا',
  'Add to favorites': 'إضافة إلى المفضلة',
  'Remove favorite': 'إزالة من المفضلة',
  'Track details': 'تفاصيل المقطع',
  'Format': 'الصيغة',
  'Advanced search': 'بحث متقدم',
  'Narrows the track list below.': 'يضيّق قائمة المقاطع أدناه.',
  'Any': 'الكل',
  'Under 2 min': 'أقل من دقيقتين',
  'Over': 'أكثر من',
  'Bitrate': 'معدل البت',
  'Year': 'السنة',
  'Before': 'قبل',
  'Newest': 'الأحدث',
  'Recent first': 'الأحدث تشغيلًا',
  'Next': 'التالي',
  'Update available': 'يوجد تحديث',
  'Up to date': 'أنت على آخر إصدار',
  'Later': 'لاحقًا',
  'Download': 'تنزيل',
  'Could not check for updates; opening GitHub.': 'تعذّر فحص التحديثات؛ سأفتح GitHub.',
  'Duration': 'المدة',
  'Close': 'إغلاق',
  'Developer': 'المطوّر',
  'Include videos (audio only)': 'ضمّن الفيديوهات (صوت فقط)',
  'Lists video files and plays only their audio': 'يعرض ملفات الفيديو ويشغّل صوتها فقط',
  'Open on YouTube': 'افتح على YouTube',
  'TEXT SIZE': 'حجم الخط',
  'Export M3U': 'تصدير M3U',
  'Import M3U': 'استيراد M3U',
  'Import playlist': 'استيراد قائمة تشغيل',
  'Imported playlist': 'قائمة مستوردة',
  'Imported': 'تم استيراد',
  'No tracks from this file were found in your library.':
      'لم يُعثر على مقاطع من هذا الملف داخل مكتبتك.',
  'OLED Black': 'أسود OLED',
  'Crimson': 'قرمزي',
  'Ocean': 'المحيط',
  'Emerald': 'زمردي',
  'Violet': 'بنفسجي',
  'Amber': 'كهرماني',
  'Mono': 'أحادي',
  'Scarlet': 'مشرق',
  'Ember': 'جمرة',
  'Midnight': 'منتصف الليل',
  'TV layout': 'تخطيط التلفاز',
  'Big buttons and remote-friendly navigation': 'أزرار كبيرة وتنقل مناسب للريموت',
  'A-B LOOP': 'تكرار A-B',
  'Set A': 'تحديد A',
  'Set B': 'تحديد B',
  'Clear': 'مسح',
  // Desktop shell.
  'File': 'ملف',
  'View': 'عرض',
  'Help': 'مساعدة',
  'Play / Pause': 'تشغيل / إيقاف مؤقت',
  'Stop': 'إيقاف',
  'Shuffle': 'عشوائي',
  'Repeat': 'تكرار',
  'Equalizer': 'المعادل',
  'Manage folders': 'إدارة المجلدات',
  'Command palette': 'لوحة الأوامر',
  'Hide side panel': 'إخفاء اللوحة الجانبية',
  'Show side panel': 'إظهار اللوحة الجانبية',
  'Browse files': 'تصفح الملفات',
  'Export backup': 'تصدير نسخة احتياطية',
  'Import backup': 'استيراد نسخة احتياطية',
  'All music': 'كل الموسيقى',
  'Top played': 'الأكثر تشغيلًا',
  'Views': 'الشاشات',
  'Time': 'المدة',
  'selected': 'محدد',
  'Nothing playing': 'لا شيء قيد التشغيل',
  'Properties': 'الخصائص',
  'Cover': 'الغلاف',
  'Spectrum': 'الطيف',
  'Filter': 'تصفية',
  'Focus the search box': 'الانتقال إلى مربع البحث',
  'No lyrics for this track.': 'لا توجد كلمات لهذا المقطع.',
  'Open lyrics': 'فتح الكلمات',
  'Volume': 'الصوت',
  'Columns': 'الأعمدة',
  'Done': 'تم',
  'Listener mode': 'وضع المستمع',
  'Studio mode': 'وضع الاستوديو',
  'Party mode': 'وضع الحفلة',
  'Default layout': 'التخطيط الافتراضي',
  'Hide sources panel': 'إخفاء لوحة المصادر',
  'Show sources panel': 'إظهار لوحة المصادر',
  'Layout modes': 'أوضاع التخطيط',
  'Add to queue': 'إضافة إلى الطابور',
  'Remove selected from favorites': 'إزالة المحدد من المفضلة',
  'Add selected to favorites': 'إضافة المحدد إلى المفضلة',
  'Copy titles': 'نسخ العناوين',
  'Remove from playlist': 'إزالة من القائمة',
  'Move left': 'تحريك لليسار',
  'Move right': 'تحريك لليمين',
  'Close tab': 'إغلاق التبويب',
  'Delete playlist': 'حذف القائمة',
};

// ---------------------------------------------------------------------------
// Queue sheet
// ---------------------------------------------------------------------------

class _QueueEntry {
  _QueueEntry(this.key, this.data);
  final int key;
  final Map<String, dynamic> data;
}

class _QueueSheet extends StatefulWidget {
  const _QueueSheet({required this.accent, required this.tr});
  final Color accent;
  final String Function(String) tr;

  @override
  State<_QueueSheet> createState() => _QueueSheetState();
}

class _QueueSheetState extends State<_QueueSheet> {
  List<_QueueEntry> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await _playerChannel.invokeMethod<List<dynamic>>('getQueue') ?? [];
      if (!mounted) return;
      setState(() {
        _items = [
          for (var i = 0; i < rows.length; i++)
            _QueueEntry(i, Map<String, dynamic>.from(rows[i] as Map)),
        ];
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _move(int from, int to) async {
    try {
      await _playerChannel.invokeMethod('moveInQueue', {'from': from, 'to': to});
    } catch (_) {}
    await _load();
  }

  Future<void> _remove(int index) async {
    try {
      await _playerChannel.invokeMethod('removeFromQueue', index);
    } catch (_) {}
    await _load();
  }

  Future<void> _jump(int index) async {
    try {
      await _playerChannel.invokeMethod('jumpTo', index);
    } catch (_) {}
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tr;
    final accent = widget.accent;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 8, 4),
          child: Row(
            children: [
              Text(
                t('QUEUE'),
                style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.2),
              ),
              const SizedBox(width: 8),
              Text('${_items.length}', style: const TextStyle(color: Colors.white, fontSize: 12)),
              const Spacer(),
              IconButton(
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded, size: 19),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? Center(child: CircularProgressIndicator(color: accent))
              : _items.isEmpty
              ? Center(
                  child: Text(
                    t('Empty queue.'),
                    style: const TextStyle(color: Colors.white),
                  ),
                )
              : ReorderableListView.builder(
                  buildDefaultDragHandles: false,
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
                  itemCount: _items.length,
                  onReorderItem: _move,
                  itemBuilder: (context, i) {
                    final entry = _items[i];
                    final current = entry.data['isCurrent'] == true;
                    return ListTile(
                      key: ValueKey('${entry.key}-${entry.data['id']}'),
                      onTap: () => _jump(i),
                      leading: ReorderableDragStartListener(
                        index: i,
                        child: const Icon(Icons.drag_handle_rounded, color: Colors.white),
                      ),
                      title: Text(
                        entry.data['title']?.toString() ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: current ? accent : Colors.white,
                          fontWeight: current ? FontWeight.w700 : FontWeight.w500,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        entry.data['artist']?.toString() ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 12),
                      ),
                      trailing: IconButton(
                        onPressed: () => _remove(i),
                        icon: const Icon(Icons.close_rounded, size: 18, color: Colors.white),
                        visualDensity: VisualDensity.compact,
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}


class _MiniBars extends StatefulWidget {
  const _MiniBars({required this.playing, required this.color});
  final bool playing;
  final Color color;

  @override
  State<_MiniBars> createState() => _MiniBarsState();
}

class _MiniBarsState extends State<_MiniBars> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  bool _animate = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant _MiniBars old) {
    super.didUpdateWidget(old);
    _syncAnimation();
  }

  void _syncAnimation() {
    final animate = widget.playing && !MediaQuery.disableAnimationsOf(context);
    if (animate && !_c.isAnimating) _c.repeat();
    if (!animate && _c.isAnimating) _c.stop();
    _animate = animate;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, _) {
      final t = _c.value * 2 * pi;
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < 3; i++)
            Container(
              width: 3,
              height: 6 + 8 * (0.5 + 0.5 * sin(t + i * 1.2)),
              margin: const EdgeInsets.symmetric(horizontal: 1),
              decoration: BoxDecoration(
                color: widget.color.withValues(alpha: _animate ? .9 : .3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
        ],
      );
    },
  );
}


class _GlowPlayButton extends StatefulWidget {
  const _GlowPlayButton({
    required this.accent,
    required this.playing,
    required this.onPressed,
    required this.tr,
  });
  final Color accent;
  final bool playing;
  final VoidCallback onPressed;
  final String Function(String) tr;

  @override
  State<_GlowPlayButton> createState() => _GlowPlayButtonState();
}

class _GlowPlayButtonState extends State<_GlowPlayButton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant _GlowPlayButton old) {
    super.didUpdateWidget(old);
    _syncAnimation();
  }

  void _syncAnimation() {
    final animate = widget.playing && !MediaQuery.disableAnimationsOf(context);
    if (animate && !_c.isAnimating) _c.repeat(reverse: true);
    if (!animate && _c.isAnimating) {
      _c.stop();
      _c.value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, child) {
      final glow = widget.playing ? 14 + 20 * _c.value : 14.0;
      return Container(
        decoration: BoxDecoration(
          color: widget.accent,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: widget.accent.withValues(alpha: widget.playing ? .25 + .25 * _c.value : .35),
              blurRadius: glow,
              spreadRadius: 1 + 3 * (widget.playing ? _c.value : 0),
            ),
          ],
        ),
        child: child,
      );
    },
    child: IconButton(
      tooltip: widget.playing ? widget.tr('Pause') : widget.tr('Play'),
      onPressed: widget.onPressed,
      icon: Icon(widget.playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
      iconSize: 34,
      color: Colors.white,
    ),
  );
}


class _TogglePlayIntent extends Intent {
  const _TogglePlayIntent();
}

class _NextIntent extends Intent {
  const _NextIntent();
}

class _PreviousIntent extends Intent {
  const _PreviousIntent();
}

/// Seeks by [deltaMs] (arrow keys on desktop and TV layouts).
class _SeekIntent extends Intent {
  const _SeekIntent(this.deltaMs);
  final int deltaMs;
}


class _SpinningArt extends StatefulWidget {
  const _SpinningArt({required this.child, required this.spinning});
  final Widget child;
  final bool spinning;

  @override
  State<_SpinningArt> createState() => _SpinningArtState();
}

class _SpinningArtState extends State<_SpinningArt> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant _SpinningArt old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final spin = widget.spinning && !MediaQuery.disableAnimationsOf(context);
    if (spin && !_c.isAnimating) _c.repeat();
    if (!spin && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RotationTransition(turns: _c, child: widget.child);
}


// ---------------------------------------------------------------------------
// Synced lyrics
// ---------------------------------------------------------------------------

class _KaraokeWord {
  const _KaraokeWord(this.text, this.ms);
  final String text;
  final int? ms;
}

class _LyricLine {
  const _LyricLine(this.ms, this.text, [this.words]);
  final int? ms;
  final String text;

  /// Word-level timings from enhanced LRC (`<mm:ss.xx>`), when present.
  final List<_KaraokeWord>? words;
}

final _lyricTimestamp = RegExp(r'\[(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?\]');
final _wordTimestamp = RegExp(r'<(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?>');

int _stampMs(String minutes, String seconds, String? fraction) {
  final frac = fraction == null ? 0 : int.parse(fraction.padRight(3, '0').substring(0, 3));
  return int.parse(minutes) * 60000 + int.parse(seconds) * 1000 + frac;
}

List<_KaraokeWord>? _parseKaraokeWords(String raw, int? lineMs) {
  final matches = _wordTimestamp.allMatches(raw).toList();
  if (matches.isEmpty) return null;
  final words = <_KaraokeWord>[];
  final prefix = raw
      .substring(0, matches.first.start)
      .replaceAll(_lyricTimestamp, '')
      .trim();
  if (prefix.isNotEmpty) words.add(_KaraokeWord(prefix, lineMs));
  for (var i = 0; i < matches.length; i++) {
    final match = matches[i];
    final ms = _stampMs(match.group(1)!, match.group(2)!, match.group(3));
    final end = i + 1 < matches.length ? matches[i + 1].start : raw.length;
    final text = raw
        .substring(match.end, end)
        .replaceAll(_lyricTimestamp, '')
        .trim();
    if (text.isNotEmpty) words.add(_KaraokeWord(text, ms));
  }
  return words.isEmpty ? null : words;
}

/// Parses LRC (or plain) lyrics into timestamped lines, sorted when timed.
List<_LyricLine> _parseLyricsText(String text) {
  final result = <_LyricLine>[];
  for (final raw in text.split('\n')) {
    final matches = _lyricTimestamp.allMatches(raw).toList();
    final content = raw
        .replaceAll(_lyricTimestamp, '')
        .replaceAll(_wordTimestamp, '')
        .trim();
    if (matches.isEmpty) {
      if (raw.trim().isNotEmpty) result.add(_LyricLine(null, raw.trim()));
      continue;
    }
    final firstMs = _stampMs(matches.first.group(1)!, matches.first.group(2)!, matches.first.group(3));
    final words = _parseKaraokeWords(raw, firstMs);
    for (final match in matches) {
      result.add(_LyricLine(_stampMs(match.group(1)!, match.group(2)!, match.group(3)), content, words));
    }
  }
  if (result.every((line) => line.ms == null)) return result;
  result.sort((a, b) => (a.ms ?? 0).compareTo(b.ms ?? 0));
  return result;
}

class _LyricsSheet extends StatefulWidget {
  const _LyricsSheet({
    required this.track,
    required this.accent,
    required this.tr,
    this.onBack,
    this.offsetMs = 0,
    this.onOffsetChanged,
  });
  final Track track;
  final Color accent;
  final String Function(String) tr;
  final VoidCallback? onBack;
  final int offsetMs;
  final ValueChanged<int>? onOffsetChanged;

  @override
  State<_LyricsSheet> createState() => _LyricsSheetState();
}

class _LyricsSheetState extends State<_LyricsSheet> {
  final ScrollController _scroll = ScrollController();
  List<_LyricLine> _lines = [];
  String? _raw;
  bool _loading = true;
  bool _online = false;
  bool _triedOnline = false;
  bool _fetching = false;
  double _fontSize = 22;
  bool _centered = true;
  int _current = -1;
  int _wordIndex = -1;
  int _offset = 0;
  bool _showOffset = false;
  final GlobalKey _activeKey = GlobalKey();
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _offset = widget.offsetMs;
    _loadLocal();
    // 250 ms keeps the highlighted line tight with the audio.
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) => _sync());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadLocal() async {
    try {
      final text = await _settingsChannel.invokeMethod<String>('getLyrics', widget.track.uri);
      if (!mounted) return;
      setState(() {
        _raw = text;
        _lines = _parse(text ?? '');
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _searchOnline() async {
    try {
      await _settingsChannel.invokeMethod(
        'openUrl',
        'https://www.google.com/search?q=${Uri.encodeComponent('${widget.track.title} ${widget.track.artist} lyrics')}',
      );
    } catch (_) {}
  }

  Future<void> _seekTo(int ms) async {
    try {
      await _playerChannel.invokeMethod('seekTo', ms);
      setState(() => _current = -1);
    } catch (_) {}
  }

  String _offsetLabel(int ms) =>
      '${ms > 0 ? '+' : ''}${(ms / 1000).toStringAsFixed(1)} s';

  void _setOffset(int ms) {
    final value = ((ms / 100).round() * 100).clamp(-5000, 5000).toInt();
    setState(() => _offset = value);
    widget.onOffsetChanged?.call(value);
  }

  Future<void> _pasteLyrics() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text;
      if (text == null || text.trim().isEmpty || !mounted) return;
      final lines = _spreadIfPlain(_parse(text));
      setState(() {
        _raw = text;
        _online = false;
        _lines = lines;
        _current = -1;
      });
      _saveLyrics(text);
    } catch (_) {}
  }

  /// Plain lyrics (no timestamps) are spread across the track so the
  /// highlight still follows the audio.
  List<_LyricLine> _spreadIfPlain(List<_LyricLine> lines) {
    if (lines.isEmpty || lines.any((line) => line.ms != null)) return lines;
    final duration = widget.track.durationMs > 0 ? widget.track.durationMs : 180000;
    return [
      for (var i = 0; i < lines.length; i++)
        _LyricLine(i * duration ~/ lines.length, lines[i].text),
    ];
  }

  Future<void> _saveLyrics(String text) async {
    try {
      await _settingsChannel.invokeMethod('saveLyrics', {
        'uri': widget.track.uri,
        'text': text,
      });
    } catch (_) {}
  }

  Future<void> _fetchOnline() async {
    if (_fetching) return;
    setState(() {
      _fetching = true;
      _triedOnline = true;
    });
    try {
      final text = await _settingsChannel
          .invokeMethod<String>('fetchLyrics', {
            'title': widget.track.title,
            'artist': widget.track.artist,
            'durationMs': widget.track.durationMs,
          })
          .timeout(const Duration(seconds: 25), onTimeout: () => null);
      if (!mounted) return;
      if (text != null && text.startsWith('__err__:')) {
        setState(() => _fetching = false);
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(widget.tr('No internet connection.')),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
      if (text == null || text.trim().isEmpty) {
        setState(() => _fetching = false);
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(widget.tr('No lyrics found for this track.')),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
      final lines = _spreadIfPlain(_parse(text));
      setState(() {
        _raw = text;
        _online = true;
        _lines = lines;
        _current = -1;
        _fetching = false;
      });
      _saveLyrics(text);
    } catch (_) {
      if (mounted) setState(() => _fetching = false);
    }
  }

  List<_LyricLine> _parse(String text) => _parseLyricsText(text);

  Future<void> _sync() async {
    if (_lines.isEmpty || !_lines.any((line) => line.ms != null)) return;
    try {
      final state = await _playerChannel.invokeMapMethod<dynamic, dynamic>('getState');
      final position = (state?['positionMs'] as num?)?.toInt() ?? 0;
      // A positive offset delays the lyrics, so compare against an earlier
      // playback position.
      final shifted = position - _offset;
      var index = -1;
      for (var i = 0; i < _lines.length; i++) {
        final ms = _lines[i].ms;
        if (ms != null && ms <= shifted + 150) index = i;
      }
      final words = index >= 0 && index < _lines.length ? _lines[index].words : null;
      final wordIndex = words == null
          ? -1
          : words.lastIndexWhere((w) => (w.ms ?? 0) <= shifted + 150);
      final lineChanged = index != _current;
      if ((lineChanged || wordIndex != _wordIndex) && mounted) {
        setState(() {
          _current = index;
          _wordIndex = wordIndex;
        });
        if (lineChanged) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            final ctx = _activeKey.currentContext;
            if (ctx == null) return;
            Scrollable.ensureVisible(
              ctx,
              alignment: .4,
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOut,
            );
          });
        }
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tr;
    final accent = widget.accent;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 8, 6),
          child: Row(
            children: [
              if (widget.onBack != null)
                IconButton(
                  onPressed: widget.onBack,
                  icon: const Icon(Icons.arrow_back_rounded, size: 20),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    Text(widget.track.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12)),
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: widget.tr('Download lyrics from the internet'),
                onPressed: _fetching ? null : _fetchOnline,
                icon: _fetching
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: accent),
                      )
                    : Icon(Icons.cloud_download_outlined, size: 19, color: accent),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() => _fontSize = (_fontSize - 2).clamp(14, 40)),
                icon: const Icon(Icons.text_decrease_rounded, size: 19),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() => _fontSize = (_fontSize + 2).clamp(14, 40)),
                icon: const Icon(Icons.text_increase_rounded, size: 19),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() => _centered = !_centered),
                icon: Icon(_centered ? Icons.format_align_center : Icons.format_align_left, size: 19),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: widget.tr('Paste lyrics'),
                onPressed: _pasteLyrics,
                icon: const Icon(Icons.content_paste_rounded, size: 19),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: widget.tr('Copy lyrics'),
                onPressed: () {
                  final text = _raw ?? _lines.map((l) => l.text).join('\n');
                  if (text.trim().isEmpty) return;
                  Clipboard.setData(ClipboardData(text: text));
                  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                    SnackBar(
                      content: Text(widget.tr('Lyrics copied')),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                },
                icon: const Icon(Icons.copy_rounded, size: 19),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: widget.tr('Search lyrics on Google'),
                onPressed: _searchOnline,
                icon: Icon(Icons.travel_explore_rounded, size: 19, color: accent),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: Colors.white12),
        Expanded(
          child: _loading
              ? Center(child: CircularProgressIndicator(color: accent))
              : _lines.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.lyrics_outlined, size: 46, color: Colors.white),
                        const SizedBox(height: 12),
                        Text(
                          _triedOnline ? t('No lyrics found.') : t('No lyrics next to this track.'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: _fetching ? null : _fetchOnline,
                          icon: _fetching
                              ? SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                                )
                              : const Icon(Icons.cloud_download_outlined, size: 18),
                          label: Text(
                            _fetching
                                ? t('Downloading…')
                                : t('Download lyrics from the internet'),
                          ),
                          style: FilledButton.styleFrom(backgroundColor: accent),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 40),
                  itemCount: _lines.length,
                  itemBuilder: (_, i) {
                    final line = _lines[i];
                    final active = i == _current;
                    return InkWell(
                      key: active ? _activeKey : null,
                      onTap: line.ms == null ? null : () => _seekTo(line.ms! + _offset),
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: _fontSize * .22),
                        child: AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 220),
                          textAlign: _centered ? TextAlign.center : TextAlign.start,
                          style: TextStyle(
                            fontSize: active ? _fontSize * 1.12 : _fontSize,
                            height: 1.35,
                            fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                            color: active ? accent : Colors.white,
                          ),
                          child: line.words != null && active
                              ? Text.rich(
                                  TextSpan(
                                    children: [
                                      for (var w = 0; w < line.words!.length; w++)
                                        TextSpan(
                                          text: '${line.words![w].text} ',
                                          style: TextStyle(
                                            color: w <= _wordIndex ? accent : Colors.white,
                                          ),
                                        ),
                                    ],
                                  ),
                                  textAlign: _centered ? TextAlign.center : TextAlign.start,
                                )
                              : Text(
                                  line.text.isEmpty ? '♪' : line.text,
                                  textAlign: _centered ? TextAlign.center : TextAlign.start,
                                ),
                        ),
                      ),
                    );
                  },
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: Column(
            children: [
              if (_showOffset)
                Row(
                  children: [
                    Icon(Icons.sync_alt_rounded, size: 16, color: accent),
                    const SizedBox(width: 6),
                    Text(
                      t('Sync offset'),
                      style: const TextStyle(color: Colors.white, fontSize: 11),
                    ),
                    Expanded(
                      child: Slider(
                        min: -5000,
                        max: 5000,
                        divisions: 100,
                        value: _offset.toDouble().clamp(-5000.0, 5000.0).toDouble(),
                        label: _offsetLabel(_offset),
                        onChanged: (v) => _setOffset(v.round()),
                      ),
                    ),
                    SizedBox(
                      width: 46,
                      child: Text(
                        _offsetLabel(_offset),
                        textAlign: TextAlign.end,
                        style: TextStyle(color: accent, fontSize: 11),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: t('Reset'),
                      onPressed: _offset == 0 ? null : () => _setOffset(0),
                      icon: const Icon(Icons.restart_alt_rounded, size: 18),
                    ),
                  ],
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_raw != null) ...[
                    Text(
                      '${_online ? t('Lyrics from the internet') : t('Lyrics from the file')} · ${t('Saved')}',
                      style: const TextStyle(color: Colors.white, fontSize: 11),
                    ),
                    const SizedBox(width: 4),
                  ],
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: t('Sync offset'),
                    onPressed: _lines.any((line) => line.ms != null)
                        ? () => setState(() => _showOffset = !_showOffset)
                        : null,
                    icon: Icon(
                      Icons.sync_alt_rounded,
                      size: 16,
                      color: _showOffset ? accent : Colors.white70,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}


/// Compact synced lyrics for the desktop side panel.
class _DesktopLyrics extends StatefulWidget {
  const _DesktopLyrics({
    required this.track,
    required this.accent,
    required this.positionMs,
    required this.onOpenFull,
    required this.tr,
  });

  final Track track;
  final Color accent;
  final int positionMs;
  final VoidCallback onOpenFull;
  final String Function(String) tr;

  @override
  State<_DesktopLyrics> createState() => _DesktopLyricsState();
}

class _DesktopLyricsState extends State<_DesktopLyrics> {
  List<_LyricLine> _lines = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _DesktopLyrics old) {
    super.didUpdateWidget(old);
    if (old.track.id != widget.track.id) {
      _loading = true;
      _lines = const [];
      _load();
    }
  }

  Future<void> _load() async {
    final id = widget.track.id;
    try {
      final text = await _settingsChannel
          .invokeMethod<String>('getLyrics', widget.track.uri);
      if (!mounted || widget.track.id != id) return;
      setState(() {
        _lines = _parseLyricsText(text ?? '');
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  int get _current {
    if (_lines.every((line) => line.ms == null)) return -1;
    var index = -1;
    for (var i = 0; i < _lines.length; i++) {
      final ms = _lines[i].ms;
      if (ms != null && ms <= widget.positionMs) index = i;
    }
    return index;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
        child: SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    if (_lines.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.tr('No lyrics for this track.'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11, color: Colors.white38),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: widget.onOpenFull,
                child: Text(widget.tr('Open lyrics')),
              ),
            ],
          ),
        ),
      );
    }
    final current = _current;
    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            itemCount: _lines.length,
            itemBuilder: (context, i) {
              final line = _lines[i];
              final active = i == current;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Text(
                  line.text,
                  style: TextStyle(
                    fontSize: active ? 12.5 : 11.5,
                    height: 1.35,
                    color: active
                        ? widget.accent
                        : Colors.white.withValues(alpha: .55),
                    fontWeight:
                        active ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: SizedBox(
            width: double.infinity,
            child: TextButton.icon(
              onPressed: widget.onOpenFull,
              icon: const Icon(Icons.open_in_full_rounded, size: 14),
              label: Text(
                widget.tr('Open lyrics'),
                style: const TextStyle(fontSize: 11),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SpectrumBars extends StatefulWidget {
  const _SpectrumBars({required this.accent, required this.profile, required this.style});
  final Color accent;

  /// 0 saver, 1 balanced, 2 visual: controls the polling rate.
  final int profile;

  /// 0 bars, 1 mirrored, 2 dots.
  final int style;

  @override
  State<_SpectrumBars> createState() => _SpectrumBarsState();
}

class _SpectrumBarsState extends State<_SpectrumBars> {
  List<double> _bands = List<double>.filled(16, 0);
  Timer? _timer;

  int get _intervalMs => switch (widget.profile) {
    0 => 600,
    2 => 80,
    _ => 120,
  };

  @override
  void initState() {
    super.initState();
    _start();
    _setNativeSpectrum(true);
  }

  @override
  void didUpdateWidget(covariant _SpectrumBars old) {
    super.didUpdateWidget(old);
    if (old.profile != widget.profile) _start();
  }

  void _start() {
    _timer?.cancel();
    _timer = Timer.periodic(Duration(milliseconds: _intervalMs), (_) => _poll());
  }

  void _setNativeSpectrum(bool enabled) {
    // Stops the native FFT on the audio thread when nobody displays it.
    try {
      _playerChannel.invokeMethod('setSpectrumEnabled', enabled);
    } catch (_) {}
  }

  Future<void> _poll() async {
    // No work while the app is in the background.
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return;
    try {
      final values = await _playerChannel.invokeMethod<List<dynamic>>('getSpectrum');
      if (!mounted || values == null) return;
      setState(() {
        _bands = [
          for (var i = 0; i < 16; i++)
            i < values.length ? ((values[i] as num).toDouble()).clamp(0.0, 1.0) : 0.0,
        ];
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _timer?.cancel();
    _setNativeSpectrum(false);
    super.dispose();
  }

  Color get _secondary {
    final hsl = HSLColor.fromColor(widget.accent);
    return hsl.withHue((hsl.hue + 42) % 360).toColor();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.style == 3) {
      return CustomPaint(
        painter: _WavePainter(levels: _bands, color: widget.accent, secondary: _secondary),
        size: Size.infinite,
      );
    }
    final levels = widget.style == 1 ? [..._bands, ..._bands.reversed] : _bands;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        for (var i = 0; i < levels.length; i++)
          Expanded(
            child: switch (widget.style) {
              2 => Center(
                  child: Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: widget.accent.withValues(alpha: .25 + .75 * levels[i]),
                    ),
                  ),
                ),
              4 => _blocks(levels[i]),
              5 => _bar(levels[i], glow: true),
              _ => _bar(levels[i], mirrored: widget.style == 1),
            },
          ),
      ],
    );
  }

  Widget _bar(double level, {bool mirrored = false, bool glow = false}) {
    final maxHeight = mirrored ? 40.0 : 72.0;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 1),
      height: 8 + maxHeight * level,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [widget.accent, _secondary.withValues(alpha: .3)],
        ),
        borderRadius: BorderRadius.circular(4),
        boxShadow: glow
            ? [
                BoxShadow(
                  color: widget.accent.withValues(alpha: .5 * level),
                  blurRadius: 8,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
    );
  }

  Widget _blocks(double level) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (var b = 5; b >= 0; b--)
        Container(
          width: 6,
          height: 7,
          margin: const EdgeInsets.symmetric(vertical: 2),
          decoration: BoxDecoration(
            color: (b / 6) < level ? widget.accent : widget.accent.withValues(alpha: .12),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
    ],
  );
}

// ---------------------------------------------------------------------------
// Music island studio
// ---------------------------------------------------------------------------

/// Filled, mirrored waveform for the "Wave" visualizer style.
class _WavePainter extends CustomPainter {
  _WavePainter({required this.levels, required this.color, required this.secondary});
  final List<double> levels;
  final Color color;
  final Color secondary;

  @override
  void paint(Canvas canvas, Size size) {
    if (levels.isEmpty || size.width <= 0 || size.height <= 0) return;
    final count = levels.length;
    final step = size.width / (count > 1 ? count - 1 : 1);
    final path = Path();
    for (var i = 0; i < count; i++) {
      final x = i * step;
      final y = size.height * (0.5 - 0.45 * levels[i].clamp(0.0, 1.0));
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    final fill = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: .75), secondary.withValues(alpha: .12)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _WavePainter old) =>
      old.levels != levels || old.color != color;
}

Color _hexColor(String hex) {
  final value = int.tryParse(hex.replaceFirst('#', ''), radix: 16) ?? 0xE10600;
  return Color(0xFF000000 | (value & 0xFFFFFF));
}

class _IslandStudio extends StatefulWidget {
  const _IslandStudio({required this.initial, required this.tr});
  final IslandSettings initial;
  final String Function(String) tr;

  @override
  State<_IslandStudio> createState() => _IslandStudioState();
}

class _IslandStudioState extends State<_IslandStudio> {
  late IslandSettings _s = widget.initial;
  late Map<String, dynamic> _userThemes = _decodeThemes(widget.initial.themes);
  late String _activeTheme = widget.initial.activeTheme;

  static const _visibilityOptions = {
    'While playing': 0,
    'Background only': 1,
    'While queue exists': 2,
    'Disabled': 3,
  };
  static const _modeOptions = {'Minimal': 0, 'Compact': 1, 'Expanded': 2};
  static const _positionOptions = {
    'Top center': 0,
    'Top left': 1,
    'Top right': 2,
    'Custom': 3,
  };

  static final Map<String, IslandSettings> _builtInThemes = {
    'Crimson classic': const IslandSettings(color: '#E10600'),
    'Emerald glow': const IslandSettings(
      color: '#00C853',
      glow: .8,
      animBreathing: true,
    ),
    'Gold minimal': const IslandSettings(
      color: '#FFB300',
      mode: 0,
      animMinimal: true,
      animEqualizer: false,
    ),
    'Electric wave': const IslandSettings(
      color: '#2979FF',
      animWaveform: true,
      animEqualizer: false,
    ),
    'Purple pulse': const IslandSettings(
      color: '#AA00FF',
      animPulse: true,
      mode: 2,
    ),
  };

  String _t(String en) => widget.tr(en);
  Color get _accent => _s.accentColor;

  static Map<String, dynamic> _decodeThemes(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return decoded.map((k, v) => MapEntry('$k', v));
      }
    } catch (_) {}
    return {};
  }

  void _applyTheme(IslandSettings theme, String name) {
    setState(() {
      _s = theme.copyWith(
        enabled: _s.enabled,
        themes: jsonEncode(_userThemes),
        activeTheme: name,
      );
      _activeTheme = name;
    });
  }

  Future<String?> _askName(String title, String initial) async {
    final controller = TextEditingController(text: initial);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF17171A),
        title: Text(title, style: const TextStyle(fontSize: 16)),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(fontSize: 14),
          decoration: InputDecoration(hintText: _t('Theme name')),
          onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(_t('Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(_t('Save')),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _saveTheme() async {
    final name = await _askName(
      _t('Save theme'),
      _activeTheme.isEmpty ? _t('My theme') : _activeTheme,
    );
    if (name == null || name.isEmpty) return;
    setState(() {
      _userThemes = {
        ..._userThemes,
        name: _s.copyWith(themes: '{}', activeTheme: '').toMap(),
      };
      _activeTheme = name;
      _s = _s.copyWith(themes: jsonEncode(_userThemes), activeTheme: name);
    });
  }

  Future<void> _renameTheme(String name) async {
    final next = await _askName(_t('Rename theme'), name);
    if (next == null || next.isEmpty || next == name) return;
    setState(() {
      final value = _userThemes.remove(name);
      _userThemes[next] = value ?? const <String, dynamic>{};
      if (_activeTheme == name) _activeTheme = next;
      _s = _s.copyWith(themes: jsonEncode(_userThemes), activeTheme: _activeTheme);
    });
  }

  void _deleteTheme(String name) {
    setState(() {
      _userThemes.remove(name);
      if (_activeTheme == name) _activeTheme = '';
      _s = _s.copyWith(themes: jsonEncode(_userThemes), activeTheme: _activeTheme);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 8, 6),
          child: Row(
            children: [
              Icon(Icons.picture_in_picture_alt_rounded, color: _accent, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _t('Island studio'),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
            children: [
              _preview(),
              _section(_t('General'), [
                _switchRow(
                  'Enabled',
                  _s.enabled,
                  (v) => setState(() => _s = _s.copyWith(enabled: v)),
                ),
                _label(_t('Visibility')),
                _chips(
                  _visibilityOptions,
                  _s.visibility,
                  (v) => setState(() => _s = _s.copyWith(visibility: v)),
                ),
                _label(_t('Mode')),
                _chips(
                  _modeOptions,
                  _s.mode,
                  (v) => setState(() => _s = _s.copyWith(mode: v)),
                ),
                _switchRow(
                  'Media card layout',
                  _s.cardStyle == 1,
                  (v) => setState(() => _s = _s.copyWith(cardStyle: v ? 1 : 0)),
                ),
              ]),
              _section(_t('Appearance'), [
                _label(_t('Color')),
                _colorRow(),
                _slider(
                  _t('Width'),
                  _s.width.toDouble(),
                  220,
                  520,
                  (v) => setState(() => _s = _s.copyWith(width: v.round())),
                  valueText: (v) => '${v.round()}',
                ),
                _slider(
                  _t('Corner radius'),
                  _s.radius.toDouble(),
                  0,
                  48,
                  (v) => setState(() => _s = _s.copyWith(radius: v.round())),
                  valueText: (v) => '${v.round()}',
                ),
                _slider(
                  _t('Opacity'),
                  _s.opacity,
                  0.2,
                  1,
                  (v) => setState(() => _s = _s.copyWith(opacity: v)),
                ),
                _slider(
                  _t('Artwork size'),
                  _s.artSize.toDouble(),
                  48,
                  160,
                  (v) => setState(() => _s = _s.copyWith(artSize: v.round())),
                  valueText: (v) => '${v.round()}',
                ),
                _slider(
                  _t('Text size'),
                  _s.textSize,
                  10,
                  22,
                  (v) => setState(() => _s = _s.copyWith(textSize: v)),
                ),
                _switchRow(
                  'Border',
                  _s.border,
                  (v) => setState(() => _s = _s.copyWith(border: v)),
                ),
                _slider(
                  _t('Shadow'),
                  _s.shadow,
                  0,
                  1,
                  (v) => setState(() => _s = _s.copyWith(shadow: v)),
                ),
                _slider(
                  _t('Glow'),
                  _s.glow,
                  0,
                  1,
                  (v) => setState(() => _s = _s.copyWith(glow: v)),
                ),
                _switchRow(
                  'Gradient background',
                  _s.gradient,
                  (v) => setState(() => _s = _s.copyWith(gradient: v)),
                ),
                _switchRow(
                  'Show next track',
                  _s.showNext,
                  (v) => setState(() => _s = _s.copyWith(showNext: v)),
                ),
                _switchRow(
                  'Show time',
                  _s.showTime,
                  (v) => setState(() => _s = _s.copyWith(showTime: v)),
                ),
                _switchRow(
                  'Static title (no marquee)',
                  _s.staticTitle,
                  (v) => setState(() => _s = _s.copyWith(staticTitle: v)),
                ),
                _switchRow(
                  'Controls in compact mode',
                  _s.compactControls,
                  (v) => setState(() => _s = _s.copyWith(compactControls: v)),
                ),
                _switchRow(
                  'Beat pulse',
                  _s.beatPulse,
                  (v) => setState(() => _s = _s.copyWith(beatPulse: v)),
                ),
                _slider(
                  _t('Spectrum bars'),
                  _s.barCount.toDouble(),
                  3,
                  10,
                  (v) => setState(() => _s = _s.copyWith(barCount: v.round())),
                  valueText: (v) => '${v.round()}',
                ),
              ]),
              _section(_t('Position'), [
                _chips(
                  _positionOptions,
                  _s.position,
                  (v) => setState(() => _s = _s.copyWith(position: v)),
                ),
                if (_s.position == 3) ...[
                  _slider(
                    _t('Horizontal offset'),
                    _s.offsetX.toDouble(),
                    0,
                    1000,
                    (v) => setState(() => _s = _s.copyWith(offsetX: v.round())),
                    valueText: (v) => '${v.round()}',
                  ),
                  _slider(
                    _t('Vertical offset'),
                    _s.offsetY.toDouble(),
                    0,
                    1800,
                    (v) => setState(() => _s = _s.copyWith(offsetY: v.round())),
                    valueText: (v) => '${v.round()}',
                  ),
                ],
              ]),
              _section(_t('Animations'), [
                _switchRow(
                  'Equalizer bars',
                  _s.animEqualizer,
                  (v) => setState(() => _s = _s.copyWith(animEqualizer: v)),
                ),
                _switchRow(
                  'Audio waveform',
                  _s.animWaveform,
                  (v) => setState(() => _s = _s.copyWith(animWaveform: v)),
                ),
                _switchRow(
                  'Pulsing glow',
                  _s.animPulse,
                  (v) => setState(() => _s = _s.copyWith(animPulse: v)),
                ),
                _switchRow(
                  'Breathing effect',
                  _s.animBreathing,
                  (v) => setState(() => _s = _s.copyWith(animBreathing: v)),
                ),
                _switchRow(
                  'Rotating artwork',
                  _s.animArtwork,
                  (v) => setState(() => _s = _s.copyWith(animArtwork: v)),
                ),
                _switchRow(
                  'Smooth color transitions',
                  _s.animColor,
                  (v) => setState(() => _s = _s.copyWith(animColor: v)),
                ),
                _switchRow(
                  'Minimal animation',
                  _s.animMinimal,
                  (v) => setState(() => _s = _s.copyWith(animMinimal: v)),
                ),
              ]),
              _section(_t('Themes'), [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final entry in _builtInThemes.entries)
                      ActionChip(
                        label: Text(
                          _t(entry.key),
                          style: const TextStyle(fontSize: 11),
                        ),
                        onPressed: () => _applyTheme(entry.value, entry.key),
                      ),
                  ],
                ),
                for (final name in _userThemes.keys.toList())
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    dense: true,
                    leading: Icon(
                      Icons.palette_outlined,
                      size: 16,
                      color: _activeTheme == name ? _accent : Colors.white,
                    ),
                    title: Text(name, style: const TextStyle(fontSize: 12)),
                    onTap: () => _applyTheme(
                      IslandSettings.fromMap(_userThemes[name] as Map),
                      name,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 16),
                          onPressed: () => _renameTheme(name),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, size: 16),
                          onPressed: () => _deleteTheme(name),
                        ),
                      ],
                    ),
                  ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: _saveTheme,
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: Text(
                      _t('Save current as theme'),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              ]),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(_t('Cancel')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _accent,
                      foregroundColor: Colors.black,
                    ),
                    onPressed: () => Navigator.pop(
                      context,
                      _s.copyWith(
                        themes: jsonEncode(_userThemes),
                        activeTheme: _activeTheme,
                      ),
                    ),
                    child: Text(_t('Save island')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _preview() => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: _s.opacity),
      borderRadius: BorderRadius.circular(_s.radius.toDouble()),
      border: _s.border ? Border.all(color: _accent.withValues(alpha: .6)) : null,
      boxShadow: [
        BoxShadow(
          color: _accent.withValues(alpha: _s.glow * .35),
          blurRadius: 6 + 18 * _s.glow,
        ),
      ],
    ),
    child: Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: _accent.withValues(alpha: .3),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(Icons.music_note, size: 18, color: _accent),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _t('Now playing'),
                style: TextStyle(
                  fontSize: _s.textSize.clamp(10, 16),
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              LinearProgressIndicator(
                value: 0.4,
                color: _accent,
                backgroundColor: Colors.white12,
                minHeight: 2,
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Icon(Icons.graphic_eq, size: 16, color: _accent),
      ],
    ),
  );

  Widget _section(String title, List<Widget> children) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    decoration: BoxDecoration(
      color: const Color(0xFF151518),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: Colors.white10),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 2),
          child: Text(
            title,
            style: TextStyle(
              color: _accent,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
            ),
          ),
        ),
        ...children,
        const SizedBox(height: 8),
      ],
    ),
  );

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 6, 14, 4),
    child: Text(
      text,
      style: const TextStyle(fontSize: 11, color: Colors.white),
    ),
  );

  Widget _chips(Map<String, int> options, int selected, ValueChanged<int> onSelected) =>
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final entry in options.entries)
              ChoiceChip(
                label: Text(
                  _t(entry.key),
                  style: const TextStyle(fontSize: 11),
                ),
                selected: selected == entry.value,
                onSelected: (_) => onSelected(entry.value),
              ),
          ],
        ),
      );

  Widget _switchRow(String label, bool value, ValueChanged<bool> onChanged) =>
      SwitchListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
        dense: true,
        title: Text(_t(label), style: const TextStyle(fontSize: 12)),
        value: value,
        onChanged: onChanged,
      );

  Widget _slider(
    String label,
    double value,
    double min,
    double max,
    ValueChanged<double> onChanged, {
    String Function(double)? valueText,
  }) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontSize: 12, color: Colors.white),
              ),
            ),
            Text(
              valueText?.call(value) ?? value.toStringAsFixed(2),
              style: TextStyle(fontSize: 11, color: _accent),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 2,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
            overlayShape: SliderComponentShape.noOverlay,
          ),
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            onChanged: onChanged,
          ),
        ),
      ],
    ),
  );

  Future<void> _pickCustomColor() async {
    final controller = TextEditingController(text: _s.color);
    var error = '';
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF17171A),
          title: Text(_t('Custom color'), style: const TextStyle(fontSize: 16)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 36,
                decoration: BoxDecoration(
                  color: _hexColor(controller.text),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white24),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: controller,
                autofocus: true,
                style: const TextStyle(fontSize: 14),
                decoration: InputDecoration(
                  hintText: '#E10600',
                  errorText: error.isEmpty ? null : error,
                ),
                onChanged: (_) => setDialogState(() => error = ''),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(_t('Cancel')),
            ),
            TextButton(
              onPressed: () {
                final raw = controller.text.trim().replaceFirst('#', '');
                if (RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(raw)) {
                  Navigator.pop(ctx, '#${raw.toUpperCase()}');
                } else {
                  setDialogState(() => error = _t('Use six hex digits, e.g. #E10600'));
                }
              },
              child: Text(_t('Save')),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (result != null) setState(() => _s = _s.copyWith(color: result));
  }

  Widget _colorRow() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14),
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final entry in IslandSettings.colorPresets.entries)
          GestureDetector(
            onTap: () => setState(() => _s = _s.copyWith(color: entry.value)),
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: _hexColor(entry.value),
                shape: BoxShape.circle,
                border: Border.all(
                  color: _s.color.toUpperCase() == entry.value.toUpperCase()
                      ? Colors.white
                      : Colors.white24,
                  width: _s.color.toUpperCase() == entry.value.toUpperCase() ? 2.5 : 1,
                ),
              ),
            ),
          ),
        GestureDetector(
          onTap: _pickCustomColor,
          child: Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white24),
              gradient: const SweepGradient(
                colors: [
                  Colors.red,
                  Colors.yellow,
                  Colors.green,
                  Colors.cyan,
                  Colors.blue,
                  Colors.purple,
                  Colors.red,
                ],
              ),
            ),
            child: const Icon(Icons.add, size: 16, color: Colors.white),
          ),
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// Local assistant
// ---------------------------------------------------------------------------

class _AssistantSheet extends StatefulWidget {
  const _AssistantSheet({
    required this.accent,
    required this.tr,
    required this.run,
  });
  final Color accent;
  final String Function(String) tr;
  final String Function(String) run;

  @override
  State<_AssistantSheet> createState() => _AssistantSheetState();
}

class _AssistantSheetState extends State<_AssistantSheet> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  final _history = <MapEntry<String, String>>[];

  String _t(String en) => widget.tr(en);

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _send([String? value]) {
    final command = (value ?? _controller.text).trim();
    if (command.isEmpty) return;
    final response = widget.run(command);
    setState(() => _history.insert(0, MapEntry(command, response)));
    _controller.clear();
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    const quick = ['play ', 'shuffle', 'bass up', 'sleep 15', 'find '];
    return SizedBox(
      height: 430,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 10, 4),
            child: Row(
              children: [
                Icon(Icons.auto_awesome_rounded, color: widget.accent, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${_t('A Assistant')} · ${_t('local')}',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ],
            ),
          ),
          Expanded(
            child: _history.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: Text(
                        _t('Ask me to play something, shuffle, skip, change bass or set a sleep timer. I work fully offline on your library.'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 12, height: 1.5),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _history.length,
                    itemBuilder: (_, i) {
                      final entry = _history[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '› ${entry.key}',
                              style: TextStyle(
                                color: widget.accent,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              entry.value,
                              style: const TextStyle(color: Colors.white, fontSize: 12),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final q in quick)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ActionChip(
                      label: Text(q.trim(), style: const TextStyle(fontSize: 11)),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _send(q),
                    ),
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 10, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      focusNode: _focus,
                      autofocus: true,
                      style: const TextStyle(fontSize: 13),
                      decoration: InputDecoration(
                        hintText: _t('Type a command…'),
                        filled: true,
                        fillColor: const Color(0xFF17171A),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onSubmitted: _send,
                    ),
                  ),
                  IconButton(
                    onPressed: _send,
                    icon: Icon(Icons.send_rounded, color: widget.accent, size: 20),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// First-run welcome
// ---------------------------------------------------------------------------

/// Thank-you screen shown once after the first install, with a soft reveal,
/// a glowing logo and floating music notes.
class _WelcomeOverlay extends StatefulWidget {
  const _WelcomeOverlay({
    required this.accent,
    required this.tr,
    required this.onDone,
  });
  final Color accent;
  final String Function(String) tr;
  final VoidCallback onDone;

  @override
  State<_WelcomeOverlay> createState() => _WelcomeOverlayState();
}

class _WelcomeOverlayState extends State<_WelcomeOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..forward();

  String _t(String en) => widget.tr(en);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final v = _c.value.clamp(0.0, 1.0);
          final fade = Curves.easeOutCubic.transform(v.clamp(0.0, 0.6) / 0.6);
          final pop = Curves.elasticOut.transform(v.clamp(0.0, 0.8) / 0.8);
          return Opacity(
            opacity: fade,
            child: Transform.scale(
              scale: 0.86 + 0.14 * pop,
              child: _card(v),
            ),
          );
        },
      ),
    );
  }

  Widget _card(double v) {
    final accent = widget.accent;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 28),
      padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
      decoration: BoxDecoration(
        color: const Color(0xFF0B0B0D),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: accent.withValues(alpha: .5)),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: .18 + .14 * (0.5 + 0.5 * sin(v * 6))),
            blurRadius: 36,
            spreadRadius: 4,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 150,
            child: Stack(
              alignment: Alignment.center,
              children: [
                for (var i = 0; i < 6; i++)
                  Positioned(
                    left: 10.0 + i * 44,
                    bottom: 20 + 120 * ((v * 0.9 + i * 0.17) % 1.0),
                    child: Opacity(
                      opacity: (1 - ((v * 0.9 + i * 0.17) % 1.0)) * .65,
                      child: Icon(
                        Icons.music_note_rounded,
                        size: 14 + (i % 3) * 5,
                        color: accent,
                      ),
                    ),
                  ),
                const _Logo(size: 78, glow: true),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _t('Welcome to A'),
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            _t('Thanks for downloading the app'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, height: 1.5, color: Colors.white),
          ),
          const SizedBox(height: 6),
          Text(
            _t('Music without ads, account or internet.'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, height: 1.5, color: Colors.white),
          ),
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: widget.onDone,
              child: Text(
                _t("Let's start"),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shimmering placeholder rows while the library loads.
class _SkeletonList extends StatefulWidget {
  const _SkeletonList({this.rows = 8});
  final int rows;

  @override
  State<_SkeletonList> createState() => _SkeletonListState();
}

class _SkeletonListState extends State<_SkeletonList>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView.builder(
    padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
    itemCount: widget.rows,
    itemBuilder: (_, i) => FadeTransition(
      opacity: Tween(begin: .35, end: .8).animate(_c),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: const Color(0xFF1B1B1E),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FractionallySizedBox(
                    widthFactor: i.isEven ? .7 : .55,
                    child: Container(
                      height: 12,
                      decoration: BoxDecoration(
                        color: const Color(0xFF1B1B1E),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ),
                  const SizedBox(height: 7),
                  FractionallySizedBox(
                    widthFactor: .4,
                    child: Container(
                      height: 9,
                      decoration: BoxDecoration(
                        color: const Color(0xFF141416),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Lyrics over the artwork
// ---------------------------------------------------------------------------

class _ArtLyrics extends StatefulWidget {
  const _ArtLyrics({
    required this.track,
    required this.accent,
    required this.style,
    required this.tr,
    required this.onCustomize,
    this.offsetMs = 0,
  });
  final Track track;
  final Color accent;
  final Map<String, dynamic> style;
  final String Function(String) tr;
  final VoidCallback onCustomize;
  final int offsetMs;

  @override
  State<_ArtLyrics> createState() => _ArtLyricsState();
}

class _ArtLyricsState extends State<_ArtLyrics> {
  static const _palette = <Color>[
    Color(0xFFE10600),
    Colors.white,
    Color(0xFFFFD600),
    Color(0xFF00E5FF),
    Color(0xFF69F0AE),
  ];

  List<_LyricLine> _lines = [];
  int _current = -1;
  bool _loading = true;
  bool _fetching = false;
  Timer? _ticker;

  Map<String, dynamic> get _style => widget.style;
  int get _shape => (_style['shape'] as num?)?.toInt() ?? 0;
  int get _colorIndex => (_style['color'] as num?)?.toInt() ?? 0;
  double get _font => ((_style['font'] as num?)?.toDouble() ?? 20).clamp(13.0, 30.0);

  Color get _activeColor =>
      _colorIndex == 0 ? widget.accent : _palette[_colorIndex.clamp(0, _palette.length - 1)];

  BorderRadius get _radius => switch (_shape) {
    1 => BorderRadius.circular(130),
    2 => BorderRadius.circular(10),
    3 => BorderRadius.circular(60),
    _ => BorderRadius.circular(28),
  };

  @override
  void initState() {
    super.initState();
    _load();
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) => _sync());
  }

  @override
  void didUpdateWidget(covariant _ArtLyrics old) {
    super.didUpdateWidget(old);
    if (old.track.id != widget.track.id) {
      _lines = [];
      _current = -1;
      _loading = true;
      _load();
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final text = await _settingsChannel.invokeMethod<String>('getLyrics', widget.track.uri);
      if (!mounted) return;
      setState(() {
        _lines = _spread(_parseLyricsText(text ?? ''));
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<_LyricLine> _spread(List<_LyricLine> lines) {
    if (lines.isEmpty || lines.any((line) => line.ms != null)) return lines;
    final duration = widget.track.durationMs > 0 ? widget.track.durationMs : 180000;
    return [
      for (var i = 0; i < lines.length; i++)
        _LyricLine(i * duration ~/ lines.length, lines[i].text),
    ];
  }

  Future<void> _fetch() async {
    if (_fetching) return;
    setState(() => _fetching = true);
    try {
      final text = await _settingsChannel
          .invokeMethod<String>('fetchLyrics', {
            'title': widget.track.title,
            'artist': widget.track.artist,
            'durationMs': widget.track.durationMs,
          })
          .timeout(const Duration(seconds: 25), onTimeout: () => null);
      if (!mounted) return;
      if (text != null && text.startsWith('__err__:')) {
        setState(() => _fetching = false);
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(widget.tr('No internet connection.')),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
      if (text != null && text.trim().isNotEmpty) {
        setState(() => _lines = _spread(_parseLyricsText(text)));
        try {
          await _settingsChannel.invokeMethod('saveLyrics', {
            'uri': widget.track.uri,
            'text': text,
          });
        } catch (_) {}
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _fetching = false);
    }
  }

  Future<void> _sync() async {
    if (_lines.isEmpty || !_lines.any((line) => line.ms != null)) return;
    try {
      final state = await _playerChannel.invokeMapMethod<dynamic, dynamic>('getState');
      final position = ((state?['positionMs'] as num?)?.toInt() ?? 0) - widget.offsetMs;
      var index = -1;
      for (var i = 0; i < _lines.length; i++) {
        final ms = _lines[i].ms;
        if (ms != null && ms <= position + 150) index = i;
      }
      if (index != _current && mounted) setState(() => _current = index);
    } catch (_) {}
  }

  List<({String text, bool active, int distance})> _window() {
    if (_lines.isEmpty) return const [];
    if (_current < 0) {
      return [
        for (final line in _lines.take(5))
          (text: line.text.isEmpty ? '♪' : line.text, active: false, distance: 9),
      ];
    }
    final result = <({String text, bool active, int distance})>[];
    for (var d = -2; d <= 2; d++) {
      final i = _current + d;
      if (i < 0 || i >= _lines.length) continue;
      result.add((
        text: _lines[i].text.isEmpty ? '♪' : _lines[i].text,
        active: d == 0,
        distance: d.abs(),
      ));
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final window = _window();
    return Container(
      decoration: BoxDecoration(
        borderRadius: _radius,
        gradient: RadialGradient(
          center: Alignment.topCenter,
          radius: 1.25,
          colors: [_activeColor.withValues(alpha: .22), Colors.black],
        ),
        border: Border.all(color: _activeColor.withValues(alpha: .40)),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 30),
              child: _loading
                  ? Center(child: CircularProgressIndicator(color: _activeColor, strokeWidth: 2))
                  : _lines.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.tr('No lyrics'),
                            style: const TextStyle(fontSize: 13, color: Colors.white),
                          ),
                          const SizedBox(height: 8),
                          IconButton(
                            onPressed: _fetching ? null : _fetch,
                            icon: _fetching
                                ? SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: _activeColor),
                                  )
                                : Icon(Icons.cloud_download_outlined, color: _activeColor),
                          ),
                        ],
                      ),
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (final line in window)
                          AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 220),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: line.active ? _font * 1.12 : _font * .82,
                              height: 1.3,
                              fontWeight: line.active ? FontWeight.w800 : FontWeight.w500,
                              color: line.active
                                  ? _activeColor
                                  : Colors.white.withValues(
                                      alpha: line.distance >= 9
                                          ? .35
                                          : (line.distance == 1 ? .55 : .3),
                                    ),
                            ),
                            child: Text(
                              line.text,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                            ),
                          ),
                      ],
                    ),
            ),
          ),
          Positioned(
            top: 2,
            right: 2,
            child: IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: widget.tr('Lyrics style'),
              onPressed: widget.onCustomize,
              icon: Icon(Icons.tune_rounded, size: 15, color: _activeColor),
            ),
          ),
        ],
      ),
    );
  }
}

class _LyricsArtStyleSheet extends StatefulWidget {
  const _LyricsArtStyleSheet({
    required this.initial,
    required this.accent,
    required this.tr,
  });
  final Map<String, dynamic> initial;
  final Color accent;
  final String Function(String) tr;

  @override
  State<_LyricsArtStyleSheet> createState() => _LyricsArtStyleSheetState();
}

class _LyricsArtStyleSheetState extends State<_LyricsArtStyleSheet> {
  static const _shapeNames = ['Rounded', 'Circle', 'Square', 'Pill'];
  static const _palette = <Color>[
    Color(0xFFE10600),
    Colors.white,
    Color(0xFFFFD600),
    Color(0xFF00E5FF),
    Color(0xFF69F0AE),
  ];

  late int _shape;
  late int _color;
  late double _font;

  String _t(String en) => widget.tr(en);
  Color get _active =>
      _color == 0 ? widget.accent : _palette[_color.clamp(0, _palette.length - 1)];

  @override
  void initState() {
    super.initState();
    _shape = (widget.initial['shape'] as num?)?.toInt() ?? 0;
    _color = (widget.initial['color'] as num?)?.toInt() ?? 0;
    _font = ((widget.initial['font'] as num?)?.toDouble() ?? 20).clamp(13.0, 30.0);
  }

  Map<String, dynamic> get _result => {'shape': _shape, 'color': _color, 'font': _font};

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.subtitles_rounded, size: 18, color: _active),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _t('Lyrics style'),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, _result),
                  child: Text(_t('Apply')),
                ),
              ],
            ),
            _label(_t('Shape')),
            Wrap(
              spacing: 6,
              children: [
                for (var i = 0; i < _shapeNames.length; i++)
                  ChoiceChip(
                    label: Text(_t(_shapeNames[i]), style: const TextStyle(fontSize: 11)),
                    selected: _shape == i,
                    selectedColor: _active.withValues(alpha: .22),
                    onSelected: (_) => setState(() => _shape = i),
                  ),
              ],
            ),
            _label(_t('Text color')),
            Wrap(
              spacing: 8,
              children: [
                for (var i = 0; i < _palette.length; i++)
                  GestureDetector(
                    onTap: () => setState(() => _color = i),
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: i == 0 ? widget.accent : _palette[i],
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _color == i ? Colors.white : Colors.white24,
                          width: _color == i ? 2.5 : 1,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            _label('${_t('Font size')} · ${_font.round()}'),
            Slider(
              value: _font,
              min: 13,
              max: 30,
              onChanged: (v) => setState(() => _font = v),
            ),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _active,
                  foregroundColor: Colors.black,
                ),
                onPressed: () => Navigator.pop(context, _result),
                child: Text(_t('Apply')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 6),
    child: Text(text, style: const TextStyle(fontSize: 11, color: Colors.white70)),
  );
}

// ---------------------------------------------------------------------------
// Update inbox (bell)
// ---------------------------------------------------------------------------

class _UpdateInbox extends StatelessWidget {
  const _UpdateInbox({
    required this.entries,
    required this.accent,
    required this.tr,
    required this.onDownload,
    required this.onInstall,
  });
  final List<Map<String, dynamic>> entries;
  final Color accent;
  final String Function(String) tr;
  final void Function(Map<String, dynamic> entry) onDownload;
  final VoidCallback onInstall;

  String _t(String en) => tr(en);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 8, 4),
          child: Row(
            children: [
              Icon(Icons.notifications_none_rounded, color: accent, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _t('Update inbox'),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: Colors.white12),
        Expanded(
          child: entries.isEmpty
              ? Center(
                  child: Text(
                    _t('No updates yet.'),
                    style: const TextStyle(color: Colors.white),
                  ),
                )
              : ListView.separated(
                  itemCount: entries.length,
                  separatorBuilder: (_, __) => const Divider(height: 1, color: Colors.white10),
                  itemBuilder: (_, i) {
                    final entry = entries[i];
                    final status = '${entry['status'] ?? 'available'}';
                    return ListTile(
                      leading: Icon(
                        status == 'ready'
                            ? Icons.install_mobile_rounded
                            : status == 'downloading'
                            ? Icons.downloading_rounded
                            : Icons.system_update_alt_rounded,
                        color: accent,
                      ),
                      title: Text(
                        'v${entry['version']} · ${_t(status)}',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${entry['summary'] ?? ''}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, color: Colors.white),
                      ),
                      trailing: status == 'ready'
                          ? TextButton(onPressed: onInstall, child: Text(_t('Install')))
                          : status == 'downloading'
                          ? null
                          : TextButton(
                              onPressed: () => onDownload(entry),
                              child: Text(_t('Download')),
                            ),
                      onTap: () => _showDetails(context, entry),
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _showDetails(BuildContext context, Map<String, dynamic> entry) {
    final notes = '${entry['notes'] ?? ''}'.trim();
    showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        backgroundColor: const Color(0xFF17171A),
        title: Text('v${entry['version']}', style: const TextStyle(fontSize: 16)),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Text(
              notes.isEmpty ? _t('No notes for this release.') : notes,
              style: const TextStyle(fontSize: 12, height: 1.5),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(_t('Close')),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Full-screen lyrics
// ---------------------------------------------------------------------------

class _FullLyricsScreen extends StatelessWidget {
  const _FullLyricsScreen({
    required this.track,
    required this.accent,
    required this.tr,
    required this.art,
    this.offsetMs = 0,
    this.onOffsetChanged,
  });
  final Track track;
  final Color accent;
  final String Function(String) tr;
  final Future<Uint8List?> Function(int albumId) art;
  final int offsetMs;
  final ValueChanged<int>? onOffsetChanged;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(child: _BlurredArtwork(albumId: track.albumId, art: art)),
          Positioned.fill(child: ColoredBox(color: Colors.black.withValues(alpha: .62))),
          SafeArea(
            child: _LyricsSheet(
              track: track,
              accent: accent,
              tr: tr,
              onBack: () => Navigator.of(context).pop(),
              offsetMs: offsetMs,
              onOffsetChanged: onOffsetChanged,
            ),
          ),
        ],
      ),
    );
  }
}

/// Album artwork blurred as a full-screen lyrics backdrop.
class _BlurredArtwork extends StatelessWidget {
  const _BlurredArtwork({required this.albumId, required this.art});
  final int albumId;
  final Future<Uint8List?> Function(int albumId) art;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: art(albumId),
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null) return const ColoredBox(color: Color(0xFF0B0B0D));
        return ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 38, sigmaY: 38),
          child: Image.memory(
            bytes,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            gaplessPlayback: true,
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Share the now-playing card as an image
// ---------------------------------------------------------------------------

class _ShareTrackSheet extends StatefulWidget {
  const _ShareTrackSheet({
    required this.track,
    required this.accent,
    required this.tr,
    required this.art,
  });
  final Track track;
  final Color accent;
  final String Function(String) tr;
  final Future<Uint8List?> Function(int albumId) art;

  @override
  State<_ShareTrackSheet> createState() => _ShareTrackSheetState();
}

class _ShareTrackSheetState extends State<_ShareTrackSheet> {
  final GlobalKey _boundary = GlobalKey();
  bool _busy = false;

  String _t(String en) => widget.tr(en);

  Future<void> _share() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final boundary = _boundary.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 2.4);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return;
      await _settingsChannel.invokeMethod('shareImage', {
        'bytes': data.buffer.asUint8List(),
        'text': '${widget.track.title} — ${widget.track.artist}',
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RepaintBoundary(
              key: _boundary,
              child: Container(
                width: 320,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      const Color(0xFF141414),
                      widget.accent.withValues(alpha: .28),
                      Colors.black,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: widget.accent.withValues(alpha: .5)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: SizedBox(
                        width: 200,
                        height: 200,
                        child: _ShareArt(albumId: widget.track.albumId, art: widget.art),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      widget.track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.track.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: Colors.white),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const _Logo(size: 24),
                        const SizedBox(width: 6),
                        Text(
                          _t('A Music Player'),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: widget.accent,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: widget.accent,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
                onPressed: _busy ? null : _share,
                icon: _busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.share_rounded, size: 18),
                label: Text(_t(_busy ? 'Sharing…' : 'Share')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShareArt extends StatelessWidget {
  const _ShareArt({required this.albumId, required this.art});
  final int albumId;
  final Future<Uint8List?> Function(int albumId) art;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: art(albumId),
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes != null) {
          return Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true);
        }
        return Container(
          color: const Color(0xFF1B1B1E),
          child: const Center(child: _Logo(size: 64)),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Car mode
// ---------------------------------------------------------------------------

/// High-contrast, large-target playback screen for use in the car.
class _CarModeScreen extends StatefulWidget {
  const _CarModeScreen({
    required this.track,
    required this.accent,
    required this.tr,
    required this.art,
  });

  final Track track;
  final Color accent;
  final String Function(String) tr;
  final Future<Uint8List?> Function(int albumId) art;

  @override
  State<_CarModeScreen> createState() => _CarModeScreenState();
}

class _CarModeScreenState extends State<_CarModeScreen> {
  Map<dynamic, dynamic> _state = {};
  Timer? _ticker;
  double? _seekDrag;

  String _t(String text) => widget.tr(text);

  @override
  void initState() {
    super.initState();
    _refresh();
    _ticker = Timer.periodic(const Duration(milliseconds: 800), (_) => _refresh());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final state = await _playerChannel.invokeMapMethod<dynamic, dynamic>('getState');
      if (!mounted || state == null) return;
      setState(() => _state = state);
    } catch (_) {}
  }

  Future<void> _control(String method, [dynamic args]) async {
    try {
      await _playerChannel.invokeMethod(method, args);
    } catch (_) {}
    await _refresh();
  }

  Future<void> _skip(int deltaMs) async {
    final position = (_state['positionMs'] as num?)?.toInt() ?? 0;
    await _control('seekTo', max(0, position + deltaMs));
  }

  String _clock(int ms) {
    final seconds = (ms / 1000).floor().clamp(0, 86400);
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  Widget _button(IconData icon, double size, VoidCallback onTap, {bool filled = false}) =>
      Material(
        color: filled ? widget.accent : Colors.white12,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: size + 20,
            height: size + 20,
            child: Icon(icon, size: size, color: filled ? Colors.black : Colors.white),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final accent = widget.accent;
    final playing = _state['isPlaying'] == true;
    final position = (_state['positionMs'] as num?)?.toInt() ?? 0;
    final duration =
        (_state['durationMs'] as num?)?.toInt() ?? widget.track.durationMs;
    final shown = (_seekDrag ?? position.toDouble()).clamp(
      0.0,
      duration > 0 ? duration.toDouble() : 1.0,
    );
    final title = '${_state['title'] ?? widget.track.title}';
    final artist = '${_state['artist'] ?? widget.track.artist}';
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth > constraints.maxHeight;
            final artSize = wide
                ? min(constraints.maxHeight * .55, constraints.maxWidth * .36)
                : min(constraints.maxWidth * .68, constraints.maxHeight * .32);
            final artwork = Center(
              child: _Artwork(
                albumId: widget.track.albumId,
                size: artSize,
                art: widget.art,
                active: playing,
              ),
            );
            final details = Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: wide ? 26 : 24,
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16, color: Colors.white70),
                ),
                const SizedBox(height: 10),
                Slider(
                  value: shown,
                  min: 0,
                  max: duration > 0 ? duration.toDouble() : 1,
                  onChanged: duration > 0
                      ? (value) => setState(() => _seekDrag = value)
                      : null,
                  onChangeEnd: (value) {
                    setState(() => _seekDrag = null);
                    _control('seekTo', value.toInt());
                  },
                ),
                Row(
                  children: [
                    Text(_clock(position), style: const TextStyle(fontSize: 12)),
                    const Spacer(),
                    Text(_clock(duration), style: const TextStyle(fontSize: 12)),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _button(Icons.skip_previous_rounded, 32, () => _control('previous')),
                    _button(Icons.replay_10_rounded, 26, () => _skip(-10000)),
                    _button(
                      playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      44,
                      () => _control('togglePlay'),
                      filled: true,
                    ),
                    _button(Icons.forward_10_rounded, 26, () => _skip(10000)),
                    _button(Icons.skip_next_rounded, 32, () => _control('next')),
                  ],
                ),
              ],
            );
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 10, 0),
                  child: Row(
                    children: [
                      Icon(Icons.directions_car_rounded, color: accent, size: 22),
                      const SizedBox(width: 8),
                      Text(
                        _t('Car mode'),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: _t('Close'),
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: wide
                      ? Row(
                          children: [
                            Expanded(child: artwork),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.all(18),
                                child: Center(child: details),
                              ),
                            ),
                          ],
                        )
                      : Column(
                          children: [
                            Expanded(child: artwork),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                              child: details,
                            ),
                          ],
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
