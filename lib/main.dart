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

import 'cue.dart';
import 'desktop/desktop_command_palette.dart';
import 'desktop/desktop_menu_bar.dart';
import 'desktop/desktop_platform.dart';
import 'desktop/desktop_playlist_tabs.dart';
import 'desktop/desktop_shell.dart';
import 'desktop/desktop_status_bar.dart';
import 'desktop/desktop_track_table.dart';
import 'online_music.dart';

const _panel = Color(0xFF111111);
const _panelHigh = Color(0xFF181818);
const _playerChannel = MethodChannel('com.a.musicplayer/player');
const _dspChannel = MethodChannel('com.a.musicplayer/dsp');
const _settingsChannel = MethodChannel('com.a.musicplayer/settings');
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

// ---------------------------------------------------------------------------
// Settings & theme
// ---------------------------------------------------------------------------

class AppSettings {
  const AppSettings({
    this.accentIndex = 0,
    this.blend = 0.35,
    this.pureBlack = false,
    this.sortMode = 0,
    this.language = 'en',
    this.includeVideos = false,
    this.fontScale = 1.0,
    this.streams = '[]',
    this.headsetAutoPlay = true,
    this.startOnBoot = false,
    this.hapticBass = false,
    this.performanceProfile = 1,
    this.adaptivePerformance = true,
    this.ignoringBatteryOptimizations = false,
    this.notificationsEnabled = true,
    this.overlayPermission = false,
    this.soundProfiles = '{}',
    this.moodTheme = false,
    this.vizStyle = 0,
    this.themePresets = '{}',
    this.skippedUpdate = '',
    this.autoDownloadUpdates = false,
    this.autoInstallUpdates = false,
    this.lyricsArtStyle = '{}',
    this.autoLyrics = false,
    this.lyricsKnown = '',
    this.lyricsOffsetMs = 0,
    this.deviceProfile = 'Automatic',
    this.updateInbox = '[]',
    this.outputDspMemory = '{}',
    this.ratings = '{}',
    this.playlists = '[]',
    this.namedQueues = '[]',
    this.audiobookMode = false,
    this.bookPositions = '{}',
    this.tagOverrides = '{}',
    this.coverOverrides = '{}',
    this.parametricEq = '[]',
    this.libraryTools = true,
    this.cueAlbums = '[]',
    this.deviceLayout = 0,
    this.favorites = const <String>{},
  });

  final int accentIndex;
  final double blend;
  final bool pureBlack;
  final int sortMode;
  final String language;
  final bool includeVideos;
  final double fontScale;
  final String streams;
  final bool headsetAutoPlay;
  final bool startOnBoot;
  final bool hapticBass;

  /// 0 = battery saver, 1 = balanced, 2 = visual experience.
  final int performanceProfile;

  /// Falls back to the saver profile on system power save or low battery.
  final bool adaptivePerformance;

  // System status, read from the native side (not user preferences).
  final bool ignoringBatteryOptimizations;
  final bool notificationsEnabled;
  final bool overlayPermission;

  /// Named DSP profiles as a JSON object: name → DSP settings map.
  final String soundProfiles;

  /// Tints the playing screen with colors taken from the current album art.
  final bool moodTheme;

  /// Spectrum look: 0 bars, 1 mirrored, 2 dots.
  final int vizStyle;

  /// Named UI themes as a JSON object: name → theme settings map.
  final String themePresets;

  /// Version the user chose to skip in the in-app update banner.
  final String skippedUpdate;

  /// Downloads a found update without waiting for the user to tap.
  final bool autoDownloadUpdates;

  /// Applies a downloaded update automatically (the app restarts).
  final bool autoInstallUpdates;

  /// Lyrics-on-artwork look as JSON: shape, color and font size.
  final String lyricsArtStyle;

  /// Downloads lyrics for newly scanned tracks in the background.
  final bool autoLyrics;

  /// Comma-separated track ids already attempted by the auto downloader.
  final String lyricsKnown;

  /// Shifts synced lyrics in milliseconds: positive makes lines appear later.
  final int lyricsOffsetMs;

  /// Output profile: 'Automatic' or a headphone/speaker model name.
  final String deviceProfile;

  /// Notification-center history of updates as a JSON list.
  final String updateInbox;

  /// Last DSP settings per audio output, as JSON (device key → settings).
  final String outputDspMemory;

  /// Star ratings as JSON: track id → 1..5.
  final String ratings;

  /// Persistent playlists as JSON: [{name, ids: [...]}].
  final String playlists;

  /// Named saved queues as JSON: [{name, tracks: [...]}].
  final String namedQueues;

  /// Keeps skip silence on and remembers the position of every audiobook.
  final bool audiobookMode;

  /// Last position per track id for audiobook mode, as JSON.
  final String bookPositions;

  /// Display overrides per track id as JSON: {id: {title, artist, album}}.
  final String tagOverrides;

  /// Cover overrides per album id as JSON: {albumId: imagePath}.
  final String coverOverrides;

  /// Parametric EQ bands as JSON: [{freq, gain, q}].
  final String parametricEq;

  /// Shows the new library tools (playlists, browse, tag editor, recap).
  final bool libraryTools;

  /// Imported CUE albums as JSON (base track id + virtual track ranges).
  final String cueAlbums;
  /// Chosen screen layout: 0 auto by width, 1 phone, 2 tablet.
  final int deviceLayout;
  final Set<String> favorites;

  static const accents = <Color>[
    Color(0xFFE10600), // A red
    Color(0xFFFF3B30), // scarlet
    Color(0xFFFF6B00), // ember
    Color(0xFFFF1744), // rose
    Color(0xFFE91E63), // magenta
    Color(0xFFB388FF), // violet
    Color(0xFF00E5FF), // cyan
    Color(0xFFFFB300), // amber
    Color(0xFF00C853), // emerald
    Color(0xFFAEEA00), // lime
    Color(0xFFFFD600), // gold
    Color(0xFFFF9100), // tangerine
    Color(0xFF1DE9B6), // teal
    Color(0xFF2979FF), // ocean
    Color(0xFF536DFE), // indigo
    Color(0xFFAA00FF), // purple
    Color(0xFFFF4081), // pink
    Color(0xFFB0BEC5), // ice
    Color(0xFFFFFFFF), // snow
    Color(0xFFFF7043), // sunset
    Color(0xFFFF5252), // coral
    Color(0xFFFF80AB), // blush
    Color(0xFFB2FF59), // lime
    Color(0xFF64FFDA), // mint
    Color(0xFF40C4FF), // sky
    Color(0xFF82B1FF), // periwinkle
    Color(0xFFE040FB), // orchid
    Color(0xFFEA80FC), // lavender
    Color(0xFFFFAB40), // copper
    Color(0xFF90A4AE), // steel
  ];
  static const accentNames = <String>[
    'A Red', 'Scarlet', 'Ember', 'Rose', 'Magenta', 'Violet', 'Cyan', 'Amber',
    'Emerald', 'Lime', 'Gold', 'Tangerine', 'Teal', 'Ocean', 'Indigo', 'Purple',
    'Pink', 'Ice', 'Snow', 'Sunset', 'Coral', 'Blush', 'Lime green', 'Mint',
    'Sky', 'Periwinkle', 'Orchid', 'Lavender', 'Copper', 'Steel',
  ];

  Color get accent => accents[accentIndex.clamp(0, accents.length - 1)];

  AppSettings copyWith({
    int? accentIndex,
    double? blend,
    bool? pureBlack,
    int? sortMode,
    String? language,
    bool? includeVideos,
    double? fontScale,
    String? streams,
    bool? headsetAutoPlay,
    bool? startOnBoot,
    bool? hapticBass,
    int? performanceProfile,
    bool? adaptivePerformance,
    bool? ignoringBatteryOptimizations,
    bool? notificationsEnabled,
    bool? overlayPermission,
    String? soundProfiles,
    bool? moodTheme,
    int? vizStyle,
    String? themePresets,
    String? skippedUpdate,
    bool? autoDownloadUpdates,
    bool? autoInstallUpdates,
    String? lyricsArtStyle,
    bool? autoLyrics,
    String? lyricsKnown,
    int? lyricsOffsetMs,
    String? deviceProfile,
    String? updateInbox,
    String? outputDspMemory,
    String? ratings,
    String? playlists,
    String? namedQueues,
    bool? audiobookMode,
    String? bookPositions,
    String? tagOverrides,
    String? coverOverrides,
    String? parametricEq,
    bool? libraryTools,
    String? cueAlbums,
    int? deviceLayout,
    Set<String>? favorites,
  }) => AppSettings(
    accentIndex: accentIndex ?? this.accentIndex,
    blend: blend ?? this.blend,
    pureBlack: pureBlack ?? this.pureBlack,
    sortMode: sortMode ?? this.sortMode,
    language: language ?? this.language,
    includeVideos: includeVideos ?? this.includeVideos,
    fontScale: fontScale ?? this.fontScale,
    streams: streams ?? this.streams,
    headsetAutoPlay: headsetAutoPlay ?? this.headsetAutoPlay,
    startOnBoot: startOnBoot ?? this.startOnBoot,
    hapticBass: hapticBass ?? this.hapticBass,
    performanceProfile: performanceProfile ?? this.performanceProfile,
    adaptivePerformance: adaptivePerformance ?? this.adaptivePerformance,
    ignoringBatteryOptimizations:
        ignoringBatteryOptimizations ?? this.ignoringBatteryOptimizations,
    notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
    overlayPermission: overlayPermission ?? this.overlayPermission,
    soundProfiles: soundProfiles ?? this.soundProfiles,
    moodTheme: moodTheme ?? this.moodTheme,
    vizStyle: vizStyle ?? this.vizStyle,
    themePresets: themePresets ?? this.themePresets,
    skippedUpdate: skippedUpdate ?? this.skippedUpdate,
    autoDownloadUpdates: autoDownloadUpdates ?? this.autoDownloadUpdates,
    autoInstallUpdates: autoInstallUpdates ?? this.autoInstallUpdates,
    lyricsArtStyle: lyricsArtStyle ?? this.lyricsArtStyle,
    autoLyrics: autoLyrics ?? this.autoLyrics,
    lyricsKnown: lyricsKnown ?? this.lyricsKnown,
    lyricsOffsetMs: lyricsOffsetMs ?? this.lyricsOffsetMs,
    deviceProfile: deviceProfile ?? this.deviceProfile,
    updateInbox: updateInbox ?? this.updateInbox,
    outputDspMemory: outputDspMemory ?? this.outputDspMemory,
    ratings: ratings ?? this.ratings,
    playlists: playlists ?? this.playlists,
    namedQueues: namedQueues ?? this.namedQueues,
    audiobookMode: audiobookMode ?? this.audiobookMode,
    bookPositions: bookPositions ?? this.bookPositions,
    tagOverrides: tagOverrides ?? this.tagOverrides,
    coverOverrides: coverOverrides ?? this.coverOverrides,
    parametricEq: parametricEq ?? this.parametricEq,
    libraryTools: libraryTools ?? this.libraryTools,
    cueAlbums: cueAlbums ?? this.cueAlbums,
    deviceLayout: deviceLayout ?? this.deviceLayout,
    favorites: favorites ?? this.favorites,
  );

  factory AppSettings.fromMap(Map<dynamic, dynamic> map) => AppSettings(
    accentIndex: (map['accentIndex'] as num?)?.toInt() ?? 0,
    blend: ((map['blend'] as num?)?.toDouble() ?? 0.35).clamp(0.0, 1.0),
    pureBlack: map['pureBlack'] == true,
    sortMode: (map['sortMode'] as num?)?.toInt() ?? 0,
    language: '${map['language'] ?? 'en'}' == 'ar' ? 'ar' : 'en',
    includeVideos: map['includeVideos'] == true,
    fontScale: ((map['fontScale'] as num?)?.toDouble() ?? 1.0).clamp(0.85, 1.4),
    streams: '${map['streams'] ?? '[]'}',
    headsetAutoPlay: map['headsetAutoPlay'] != false,
    startOnBoot: map['startOnBoot'] == true,
    hapticBass: map['hapticBass'] == true,
    performanceProfile: ((map['performanceProfile'] as num?)?.toInt() ?? 1).clamp(0, 2).toInt(),
    adaptivePerformance: map['adaptivePerformance'] != false,
    ignoringBatteryOptimizations: map['ignoringBatteryOptimizations'] == true,
    notificationsEnabled: map['notificationsEnabled'] != false,
    overlayPermission: map['overlayPermission'] == true,
    soundProfiles: '${map['soundProfiles'] ?? '{}'}',
    moodTheme: map['moodTheme'] == true,
    vizStyle: ((map['vizStyle'] as num?)?.toInt() ?? 0).clamp(0, 5),
    themePresets: '${map['themePresets'] ?? '{}'}',
    skippedUpdate: '${map['skippedUpdate'] ?? ''}',
    autoDownloadUpdates: map['autoDownloadUpdates'] == true,
    autoInstallUpdates: map['autoInstallUpdates'] == true,
    lyricsArtStyle: '${map['lyricsArtStyle'] ?? '{}'}',
    autoLyrics: map['autoLyrics'] == true,
    lyricsKnown: '${map['lyricsKnown'] ?? ''}',
    lyricsOffsetMs: ((map['lyricsOffsetMs'] as num?)?.toInt() ?? 0).clamp(-10000, 10000).toInt(),
    deviceProfile: '${map['deviceProfile'] ?? 'Automatic'}',
    updateInbox: '${map['updateInbox'] ?? '[]'}',
    outputDspMemory: '${map['outputDspMemory'] ?? '{}'}',
    ratings: '${map['ratings'] ?? '{}'}',
    playlists: '${map['playlists'] ?? '[]'}',
    namedQueues: '${map['namedQueues'] ?? '[]'}',
    audiobookMode: map['audiobookMode'] == true,
    bookPositions: '${map['bookPositions'] ?? '{}'}',
    tagOverrides: '${map['tagOverrides'] ?? '{}'}',
    coverOverrides: '${map['coverOverrides'] ?? '{}'}',
    parametricEq: '${map['parametricEq'] ?? '[]'}',
    libraryTools: map['libraryTools'] != false,
    cueAlbums: '${map['cueAlbums'] ?? '[]'}',
    deviceLayout: ((map['deviceLayout'] as num?)?.toInt() ?? 0).clamp(0, 2),
    favorites: ((map['favorites'] as List?) ?? const [])
        .map((e) => '$e')
        .toSet(),
  );

  Map<String, dynamic> toMap() => {
    'accentIndex': accentIndex,
    'blend': blend,
    'pureBlack': pureBlack,
    'sortMode': sortMode,
    'language': language,
    'includeVideos': includeVideos,
    'fontScale': fontScale,
    'streams': streams,
    'headsetAutoPlay': headsetAutoPlay,
    'startOnBoot': startOnBoot,
    'hapticBass': hapticBass,
    'performanceProfile': performanceProfile,
    'adaptivePerformance': adaptivePerformance,
    'soundProfiles': soundProfiles,
    'moodTheme': moodTheme,
    'vizStyle': vizStyle,
    'themePresets': themePresets,
    'skippedUpdate': skippedUpdate,
    'autoDownloadUpdates': autoDownloadUpdates,
    'autoInstallUpdates': autoInstallUpdates,
    'lyricsArtStyle': lyricsArtStyle,
    'autoLyrics': autoLyrics,
    'lyricsKnown': lyricsKnown,
    'lyricsOffsetMs': lyricsOffsetMs,
    'deviceProfile': deviceProfile,
    'updateInbox': updateInbox,
    'outputDspMemory': outputDspMemory,
    'ratings': ratings,
    'playlists': playlists,
    'namedQueues': namedQueues,
    'audiobookMode': audiobookMode,
    'bookPositions': bookPositions,
    'tagOverrides': tagOverrides,
    'coverOverrides': coverOverrides,
    'parametricEq': parametricEq,
    'libraryTools': libraryTools,
    'cueAlbums': cueAlbums,
    'deviceLayout': deviceLayout,
    'favorites': favorites.toList(),
  };
}

/// Customizable settings of the floating music island (native overlay).
class IslandSettings {
  const IslandSettings({
    this.enabled = false,
    this.visibility = 0,
    this.mode = 1,
    this.color = '#E10600',
    this.width = 320,
    this.radius = 26,
    this.opacity = 0.95,
    this.artSize = 96,
    this.textSize = 14.0,
    this.border = true,
    this.shadow = 0.5,
    this.glow = 0.4,
    this.position = 0,
    this.offsetX = 0,
    this.offsetY = 28,
    this.animEqualizer = true,
    this.animWaveform = false,
    this.animPulse = true,
    this.animBreathing = false,
    this.animArtwork = false,
    this.animColor = true,
    this.animMinimal = false,
    this.gradient = true,
    this.showNext = true,
    this.showTime = true,
    this.staticTitle = false,
    this.barCount = 6,
    this.compactControls = false,
    this.beatPulse = true,
    this.cardStyle = 0,
    this.themes = '{}',
    this.activeTheme = '',
  });

  final bool enabled;

  /// 0 while playing, 1 background only, 2 while a queue exists, 3 disabled.
  final int visibility;

  /// 0 minimal, 1 compact, 2 expanded.
  final int mode;
  final String color;
  final int width;
  final int radius;
  final double opacity;
  final int artSize;
  final double textSize;
  final bool border;
  final double shadow;
  final double glow;
  final int position;
  final int offsetX;
  final int offsetY;
  final bool animEqualizer;
  final bool animWaveform;
  final bool animPulse;
  final bool animBreathing;
  final bool animArtwork;
  final bool animColor;
  final bool animMinimal;

  /// Detail toggles: gradient background, next-up line, time, marquee,
  /// controls in compact mode and beating with the bass.
  final bool gradient;
  final bool showNext;
  final bool showTime;
  final bool staticTitle;
  final int barCount;
  final bool compactControls;
  final bool beatPulse;

  /// Expanded island look: 0 = classic, 1 = media card.
  final int cardStyle;

  /// User themes as a JSON object: name → settings map.
  final String themes;
  final String activeTheme;

  static const colorPresets = <String, String>{
    'Crimson': '#E10600',
    'Deep black': '#101014',
    'Graphite': '#607D8B',
    'Emerald': '#00C853',
    'Electric blue': '#2979FF',
    'Purple': '#AA00FF',
    'Gold': '#FFB300',
  };

  Color get accentColor {
    final hex = color.replaceFirst('#', '');
    final value = int.tryParse(hex, radix: 16) ?? 0xE10600;
    return Color(0xFF000000 | (value & 0xFFFFFF));
  }

  IslandSettings copyWith({
    bool? enabled,
    int? visibility,
    int? mode,
    String? color,
    int? width,
    int? radius,
    double? opacity,
    int? artSize,
    double? textSize,
    bool? border,
    double? shadow,
    double? glow,
    int? position,
    int? offsetX,
    int? offsetY,
    bool? animEqualizer,
    bool? animWaveform,
    bool? animPulse,
    bool? animBreathing,
    bool? animArtwork,
    bool? animColor,
    bool? animMinimal,
    bool? gradient,
    bool? showNext,
    bool? showTime,
    bool? staticTitle,
    int? barCount,
    bool? compactControls,
    bool? beatPulse,
    int? cardStyle,
    String? themes,
    String? activeTheme,
  }) => IslandSettings(
    enabled: enabled ?? this.enabled,
    visibility: visibility ?? this.visibility,
    mode: mode ?? this.mode,
    color: color ?? this.color,
    width: width ?? this.width,
    radius: radius ?? this.radius,
    opacity: opacity ?? this.opacity,
    artSize: artSize ?? this.artSize,
    textSize: textSize ?? this.textSize,
    border: border ?? this.border,
    shadow: shadow ?? this.shadow,
    glow: glow ?? this.glow,
    position: position ?? this.position,
    offsetX: offsetX ?? this.offsetX,
    offsetY: offsetY ?? this.offsetY,
    animEqualizer: animEqualizer ?? this.animEqualizer,
    animWaveform: animWaveform ?? this.animWaveform,
    animPulse: animPulse ?? this.animPulse,
    animBreathing: animBreathing ?? this.animBreathing,
    animArtwork: animArtwork ?? this.animArtwork,
    animColor: animColor ?? this.animColor,
    animMinimal: animMinimal ?? this.animMinimal,
    gradient: gradient ?? this.gradient,
    showNext: showNext ?? this.showNext,
    showTime: showTime ?? this.showTime,
    staticTitle: staticTitle ?? this.staticTitle,
    barCount: barCount ?? this.barCount,
    compactControls: compactControls ?? this.compactControls,
    beatPulse: beatPulse ?? this.beatPulse,
    cardStyle: cardStyle ?? this.cardStyle,
    themes: themes ?? this.themes,
    activeTheme: activeTheme ?? this.activeTheme,
  );

  factory IslandSettings.fromMap(Map<dynamic, dynamic> m) => IslandSettings(
    enabled: m['enabled'] == true,
    visibility: ((m['visibility'] as num?)?.toInt() ?? 0).clamp(0, 3).toInt(),
    mode: ((m['mode'] as num?)?.toInt() ?? 1).clamp(0, 2).toInt(),
    color: '${m['color'] ?? '#E10600'}',
    width: ((m['width'] as num?)?.toInt() ?? 320).clamp(180, 640).toInt(),
    radius: ((m['radius'] as num?)?.toInt() ?? 26).clamp(0, 48).toInt(),
    opacity: ((m['opacity'] as num?)?.toDouble() ?? 0.95).clamp(0.2, 1.0),
    artSize: ((m['artSize'] as num?)?.toInt() ?? 96).clamp(48, 180).toInt(),
    textSize: ((m['textSize'] as num?)?.toDouble() ?? 14).clamp(10.0, 22.0),
    border: m['border'] != false,
    shadow: ((m['shadow'] as num?)?.toDouble() ?? 0.5).clamp(0.0, 1.0),
    glow: ((m['glow'] as num?)?.toDouble() ?? 0.4).clamp(0.0, 1.0),
    position: ((m['position'] as num?)?.toInt() ?? 0).clamp(0, 3).toInt(),
    offsetX: (m['offsetX'] as num?)?.toInt() ?? 0,
    offsetY: (m['offsetY'] as num?)?.toInt() ?? 28,
    animEqualizer: m['animEqualizer'] != false,
    animWaveform: m['animWaveform'] == true,
    animPulse: m['animPulse'] != false,
    animBreathing: m['animBreathing'] == true,
    animArtwork: m['animArtwork'] == true,
    animColor: m['animColor'] != false,
    animMinimal: m['animMinimal'] == true,
    gradient: m['gradient'] != false,
    showNext: m['showNext'] != false,
    showTime: m['showTime'] != false,
    staticTitle: m['staticTitle'] == true,
    barCount: ((m['barCount'] as num?)?.toInt() ?? 6).clamp(3, 10),
    compactControls: m['compactControls'] == true,
    beatPulse: m['beatPulse'] != false,
    cardStyle: ((m['cardStyle'] as num?)?.toInt() ?? 0).clamp(0, 1),
    themes: '${m['themes'] ?? '{}'}',
    activeTheme: '${m['activeTheme'] ?? ''}',
  );

  Map<String, dynamic> toMap() => {
    'enabled': enabled,
    'visibility': visibility,
    'mode': mode,
    'color': color,
    'width': width,
    'radius': radius,
    'opacity': opacity,
    'artSize': artSize,
    'textSize': textSize,
    'border': border,
    'shadow': shadow,
    'glow': glow,
    'position': position,
    'offsetX': offsetX,
    'offsetY': offsetY,
    'animEqualizer': animEqualizer,
    'animWaveform': animWaveform,
    'animPulse': animPulse,
    'animBreathing': animBreathing,
    'animArtwork': animArtwork,
    'animColor': animColor,
    'animMinimal': animMinimal,
    'gradient': gradient,
    'showNext': showNext,
    'showTime': showTime,
    'staticTitle': staticTitle,
    'barCount': barCount,
    'compactControls': compactControls,
    'beatPulse': beatPulse,
    'cardStyle': cardStyle,
    'themes': themes,
    'activeTheme': activeTheme,
  };
}

class SettingsController extends ChangeNotifier {  AppSettings value = const AppSettings();

  Future<void> load() async {
    try {
      final map = await _settingsChannel.invokeMapMethod<String, dynamic>(
        'getSettings',
      );
      if (map != null) {
        value = AppSettings.fromMap(map);
        notifyListeners();
      }
    } catch (_) {}
  }

  void update(AppSettings next) {
    value = next;
    notifyListeners();
    _persist(next);
  }

  Future<void> _persist(AppSettings settings) async {
    try {
      await _settingsChannel.invokeMethod('setSettings', settings.toMap());
    } catch (_) {}
  }
}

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
// Models
// ---------------------------------------------------------------------------

class Track {
  const Track({
    required this.id,
    required this.title,
    required this.artist,
    required this.uri,
    required this.durationMs,
    this.album = '',
    this.albumId = -1,
    this.mimeType = '',
    this.bitrateBps = 0,
    this.dateAdded = 0,
    this.folder = '',
    this.year = 0,
    this.fileName = '',
    this.cueStartMs = -1,
    this.cueEndMs = -1,
  });

  final String id, title, artist, uri, album;
  final int durationMs, bitrateBps, albumId, dateAdded;
  final String mimeType;

  /// Parent folder as reported by MediaStore ('' when unknown).
  final String folder;

  /// Release year from the media database (0 when unknown).
  final int year;

  /// File name reported by MediaStore ('' when unknown).
  final String fileName;

  /// CUE virtual track: start/end inside [uri] in milliseconds (-1 = unused).
  final int cueStartMs;
  final int cueEndMs;

  factory Track.fromMap(Map<dynamic, dynamic> m) => Track(
    id: '${m['id'] ?? m['uri']}',
    title: '${m['title'] ?? 'Unknown track'}',
    artist: '${m['artist'] ?? 'Unknown artist'}',
    uri: '${m['uri'] ?? ''}',
    durationMs: (m['durationMs'] as num?)?.toInt() ?? 0,
    album: '${m['album'] ?? ''}',
    albumId: (m['albumId'] as num?)?.toInt() ?? -1,
    mimeType: '${m['mimeType'] ?? ''}',
    bitrateBps: (m['bitrateBps'] as num?)?.toInt() ?? 0,
    dateAdded: (m['dateAdded'] as num?)?.toInt() ?? 0,
    folder: '${m['folder'] ?? ''}',
    year: (m['year'] as num?)?.toInt() ?? 0,
    fileName: '${m['fileName'] ?? ''}',
    cueStartMs: (m['cueStartMs'] as num?)?.toInt() ?? -1,
    cueEndMs: (m['cueEndMs'] as num?)?.toInt() ?? -1,
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'title': title,
    'artist': artist,
    'uri': uri,
    'durationMs': durationMs,
    'album': album,
    'albumId': albumId,
    if (cueStartMs >= 0) 'cueStartMs': cueStartMs,
    if (cueEndMs >= 0) 'cueEndMs': cueEndMs,
  };

  /// Same track with display metadata replaced (used by in-app tag edits).
  Track withTags({String? title, String? artist, String? album}) => Track(
    id: id,
    title: title ?? this.title,
    artist: artist ?? this.artist,
    uri: uri,
    durationMs: durationMs,
    album: album ?? this.album,
    albumId: albumId,
    mimeType: mimeType,
    bitrateBps: bitrateBps,
    dateAdded: dateAdded,
    folder: folder,
    year: year,
    fileName: fileName,
    cueStartMs: cueStartMs,
    cueEndMs: cueEndMs,
  );

  String get qualityLabel {
    final mime = mimeType.toLowerCase();
    final path = uri.toLowerCase().split('?').first;
    final format = mime.contains('mpeg') || path.endsWith('.mp3')
        ? 'MP3'
        : mime.contains('/')
        ? mime.split('/').last.toUpperCase()
        : '';
    if (format.isEmpty) return '';
    if (bitrateBps <= 0) return format;
    return '$format · $kbps kbps';
  }

  int get kbps => bitrateBps >= 10000 ? (bitrateBps / 1000).round() : bitrateBps;

  bool get isHighQuality => kbps >= 256;
}

// ---------------------------------------------------------------------------
// Home
// ---------------------------------------------------------------------------

class PlayerHome extends StatefulWidget {
  const PlayerHome({super.key, required this.settings});
  final SettingsController settings;

  @override
  State<PlayerHome> createState() => _PlayerHomeState();
}

class _PlayerHomeState extends State<PlayerHome> with WidgetsBindingObserver {
  final _search = TextEditingController();
  static final Map<String, Future<Uint8List?>> _artCache = {};

  List<Track> _tracks = [];
  List<Track> _rawTracks = [];
  String _lastTagOverrideSource = '';
  Map<dynamic, dynamic> _state = {};
  int _tab = 0;
  bool _isTv = false;
  bool _vinyl = false;
  bool? _tvOverride;
  // Desktop (foobar-style) shell state.
  String _desktopPlaylist = '';
  String _desktopSortId = 'title';
  bool _desktopSortAsc = true;
  String _desktopPanel = 'properties';
  bool _desktopRightOpen = true;
  bool _desktopLeftOpen = true;
  String _desktopMode = 'custom';
  List<Track> _desktopSelection = const [];
  Set<String> _desktopHiddenColumns = const {};
  Set<String> _desktopClosedTabs = const {};
  Map<String, double> _desktopColumnWidths = const {};
  Timer? _desktopSaveTimer;
  final FocusNode _desktopSearchFocus = FocusNode(debugLabel: 'desktop-search');
  bool _loading = true;
  String? _error;
  String? _lastPlayerError;
  String _lastTrackId = '';
  final Map<String, int> _bookPositionsLive = {};
  bool _wasPlaying = false;
  int _filter = 0;
  // Advanced search: 0/'' means "any".
  int _advDuration = 0;
  String _advFormat = '';
  int _advBitrate = 0;
  int _advYear = 0;
  List<Map<String, dynamic>> _recent = [];
  Map<String, int> _playCounts = {};
  Map<String, int> _dailyPlays = {};
  int _listenedMs = 0;
  Timer? _ticker;
  Timer? _updateTimer;
  Map<String, dynamic>? _availableUpdate;
  Map<String, dynamic> _updateState = {};
  Timer? _updatePoll;
  Timer? _updateInterval;
  Timer? _lyricsTimer;
  DateTime? _lastUpdateCheck;
  DateTime? _lastDownloadAt;
  int _lastDownloadedBytes = 0;
  int? _etaSeconds;
  double? _seekDrag;
  double? _volumeDrag;
  IslandSettings _islandSettings = const IslandSettings();
  bool _islandStudioOpen = false;
  bool _islandPressed = false;
  bool _welcomeShown = false;
  bool _focusMode = false;
  bool _lyricsOnArt = false;
  bool _downloadingAllLyrics = false;
  bool _lyricsCancel = false;
  int _lyricsDone = 0;
  int _lyricsTotal = 0;
  Map<String, dynamic> _output = {};
  String? _lastAutoOutput;
  String? _lastOutputKey;
  Color? _moodColor;
  Map<String, dynamic> _dsp = {
    'processed': false,
    'mode': 'airpods',
    'bass': 0.0,
    'clarity': 0.35,
    'spatial': false,
    'orbitSpeed': 1.0,
    'orbitDepth': 0.6,
    'orbitDirection': 1,
    'eqEnabled': false,
    'eqGains': <double>[0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    'eqPreamp': 0.0,
    'resample96k': false,
    'upmix71': false,
    'bassMono': false,
    'stereoWidth': 1.0,
    'karaoke': false,
    'karaokeAmount': 0.8,
    'subBass': 0.0,
    'noiseGate': 0.0,
    'denoise': 0.0,
    'crossfeed': 0.0,
    'nightMode': false,
    'skipSilence': false,
    'crossfadeMs': 0,
    'gapless': true,
    'replayGain': false,
    'replayGainAlbum': false,
    'bassFrequency': 105.0,
    'bassHarmonics': 0.0,
    'balance': 0.0,
    'speed': 1.0,
    'lockPitch': true,
  };

  AppSettings get _settings => widget.settings.value;

  /// Chosen layout: explicit phone/tablet choice, otherwise automatic.
  /// Uses Android's own tablet rule (smallest width >= 600dp), which is
  /// accurate for phones in landscape and for foldables too.
  bool get _wideLayout {
    if (_settings.deviceLayout == 1) return false;
    if (_settings.deviceLayout == 2) return true;
    return MediaQuery.sizeOf(context).shortestSide >= 600;
  }

  /// Runs on a desktop host: the lib/desktop bridge is registered and the
  /// foobar-style shell replaces the mobile chrome.
  bool get _isDesktop => desktopPlatform != null;

  /// Active performance profile: 0 saver, 1 balanced, 2 visual.
  /// Adaptive mode falls back to the saver profile on system power save or low battery.
  int get _effectiveProfile {
    if (!_settings.adaptivePerformance) return _settings.performanceProfile;
    final powerSave = _state['powerSaveMode'] == true;
    final battery = (_state['batteryPct'] as num?)?.toInt() ?? 100;
    if (powerSave || battery <= 15) return 0;
    return _settings.performanceProfile;
  }

  String _t(String en) =>
      _settings.language == 'ar' ? (_arabic[en] ?? en) : en;
  Set<String> get _favorites => _settings.favorites;

  @override
  void initState() {
    super.initState();
    _loadLibrary();
    if (_isDesktop) _restoreDesktopLayout();
    _refreshState();
    _refreshDsp();
    _loadIsland();
    _detectOutput();
    _lastTagOverrideSource = _settings.tagOverrides;
    widget.settings.addListener(_onSettingsChanged);
    WidgetsBinding.instance.addObserver(this);
    _startTicker();
    _loadTvMode();
    _updateTimer = Timer(const Duration(seconds: 4), _maybeAutoUpdateCheck);
    _updateInterval = Timer.periodic(const Duration(hours: 6), (_) => _maybeAutoUpdateCheck());
    _loadAppVersion();
    // Settings load asynchronously: check the auto-lyrics flag a bit later.
    _lyricsTimer = Timer(const Duration(seconds: 8), () {
      if (mounted && _settings.autoLyrics && _tracks.isNotEmpty) {
        _downloadAllLyrics(auto: true);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowWelcome());
  }

  Future<void> _loadTvMode() async {
    try {
      final tv = await _settingsChannel.invokeMethod<bool>('isTelevision');
      if (mounted && tv != null) setState(() => _isTv = tv);
    } catch (_) {}
  }

  void _startTicker() {
    _ticker?.cancel();
    var skip = 0;
    final intervalMs = switch (_effectiveProfile) {
      0 => 1500,
      2 => 400,
      _ => 700,
    };
    _ticker = Timer.periodic(Duration(milliseconds: intervalMs), (_) {
      // Poll fast while playing; back off while paused to save battery.
      if (_state['isPlaying'] != true && skip++ % 3 != 0) return;
      _refreshState();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshState();
      _startTicker();
      _maybeAutoUpdateCheck();
      _detectOutput();
      // Re-read system statuses (battery exemption, notifications, overlay)
      // and island settings, which the overlay may have changed by dragging.
      widget.settings.load();
      _loadIsland();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      // No polling while the UI is in the background: the native session
      // keeps playing, and the UI catches up on resume.
      if (_settings.audiobookMode) _persistBookPositions();
      _ticker?.cancel();
      _ticker = null;
    }
  }

  @override
  void dispose() {
    widget.settings.removeListener(_onSettingsChanged);
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _updateTimer?.cancel();
    _updatePoll?.cancel();
    _updateInterval?.cancel();
    _lyricsTimer?.cancel();
    _search.dispose();
    _desktopSearchFocus.dispose();
    _desktopSaveTimer?.cancel();
    super.dispose();
  }

  // -- data ----------------------------------------------------------------

  Future<void> _loadLibrary({bool force = false}) async {
    if (_tracks.isEmpty) setState(() => _loading = true);
    setState(() => _error = null);
    try {
      final rows = await _playerChannel.invokeMethod<List<dynamic>>(
            'getTracks',
            {'forceRescan': force},
          ) ??
          [];
      if (!mounted) return;
      setState(() {
        _rawTracks = rows.map((e) => Track.fromMap(e as Map)).toList();
        _tracks = _applyTagOverrides(_rawTracks);
        _loading = false;
      });
      _refreshHistory();
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message ?? 'Could not scan audio files.';
      });
    } on MissingPluginException {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Native audio module is not ready.';
      });
    }
  }

  Future<void> _refreshState() async {
    try {
      final s = await _playerChannel.invokeMapMethod<dynamic, dynamic>(
        'getState',
      );
      if (!mounted || s == null) return;
      final error = s['error']?.toString();
      final trackId = '${s['trackId'] ?? ''}';
      final playing = s['isPlaying'] == true;
      if (_settings.audiobookMode) {
        final oldId = '${_state['trackId'] ?? ''}';
        final oldPos = (_state['positionMs'] as num?)?.toInt() ?? 0;
        if (oldId.isNotEmpty && oldPos > 0) _bookPositionsLive[oldId] = oldPos;
        if (_wasPlaying && !playing) _persistBookPositions();
      }
      _wasPlaying = playing;
      // Skip the rebuild when nothing changed (typical while paused).
      if (!_sameState(_state, s)) setState(() => _state = s);
      if (s['islandStudioRequest'] == true && !_islandStudioOpen) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _openIslandStudio();
        });
      }
      if (trackId != _lastTrackId) {
        _lastTrackId = trackId;
        if (_settings.audiobookMode) _persistBookPositions();
        _refreshHistory();
        _loadMood();
        if (_settings.audiobookMode) _restoreBookPosition(trackId);
      }
      if (error != null && error.isNotEmpty && error != _lastPlayerError) {
        _lastPlayerError = error;
        _reportError('${_t('Playback')}: $error');
      }
    } catch (_) {}
  }

  /// Map equality: avoids rebuilding the whole UI when the player state is unchanged.
  bool _sameState(Map<dynamic, dynamic> a, Map<dynamic, dynamic> b) {
    if (a.length != b.length) return false;
    for (final key in a.keys) {
      if (!b.containsKey(key) || a[key] != b[key]) return false;
    }
    return true;
  }

  Future<void> _refreshHistory() async {
    try {
      final map = await _playerChannel.invokeMapMethod<String, dynamic>('getHistory');
      if (!mounted || map == null) return;
      final recent = jsonDecode('${map['recent'] ?? '[]'}') as List<dynamic>;
      final counts = jsonDecode('${map['counts'] ?? '{}'}') as Map<String, dynamic>;
      final daily = jsonDecode('${map['daily'] ?? '{}'}') as Map<String, dynamic>;
      setState(() {
        _recent = recent
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _playCounts = counts.map((k, v) => MapEntry(k, (v as num).toInt()));
        _dailyPlays = daily.map((k, v) => MapEntry(k, (v as num).toInt()));
        _listenedMs = (map['listenedMs'] as num?)?.toInt() ?? 0;
      });
    } catch (_) {}
  }

  Future<Map<String, dynamic>?> _checkForUpdates() async {
    try {
      return await _settingsChannel.invokeMapMethod<String, dynamic>('checkForUpdates');
    } catch (_) {
      return null;
    }
  }

  bool _isNewer(String latest, String current) {
    final a = latest.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final b = current.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    for (var i = 0; i < 3; i++) {
      final x = i < a.length ? a[i] : 0;
      final y = i < b.length ? b[i] : 0;
      if (x != y) return x > y;
    }
    return false;
  }

  Future<void> _showUpdateCheck() async {
    _lastUpdateCheck = DateTime.now();
    final info = await _checkForUpdates();
    if (!mounted) return;
    final latest = '${info?['latest'] ?? ''}'.replaceFirst(RegExp(r'^v'), '');
    if (info == null || info['error'] != null || latest.isEmpty) {
      _reportError(_t('Could not check for updates. Check your internet connection.'));
      return;
    }
    final hasNew = _isNewer(latest, _appVersion);
    if (hasNew) {
      setState(() => _availableUpdate = info);
      _rememberUpdate(info);
    }
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        backgroundColor: _panel,
        title: Text(hasNew ? _t('Update available') : _t('Up to date')),
        content: Text(
          hasNew ? 'v$_appVersion → v$latest' : 'v$_appVersion',
          style: const TextStyle(color: Colors.white),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(),
            child: Text(_t('Later')),
          ),
          if (hasNew)
            TextButton(
              onPressed: () {
                Navigator.of(dialog).pop();
                setState(() => _availableUpdate = info);
                _downloadUpdate();
              },
              child: Text(_t('Download')),
            ),
        ],
      ),
    );
  }

  /// One-time thank-you screen on the first app open.
  Future<void> _maybeShowWelcome() async {
    if (_welcomeShown) return;
    try {
      final seen = await _settingsChannel.invokeMethod<bool>('isWelcomeSeen');
      if (seen == true || !mounted) return;
      _welcomeShown = true;
      await showGeneralDialog<void>(
        context: context,
        barrierDismissible: false,
        barrierLabel: 'welcome',
        barrierColor: Colors.black.withValues(alpha: .82),
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (dialogContext, _, __) => _WelcomeOverlay(
          accent: _settings.accent,
          tr: _t,
          onDone: () => Navigator.of(dialogContext).pop(),
        ),
      );
      try {
        await _settingsChannel.invokeMethod('setWelcomeSeen');
      } catch (_) {}
    } catch (_) {}
  }

  Future<void> _showCrashLog() async {
    String? log;
    try {
      log = await _playerChannel.invokeMethod<String>('getCrashLog');
    } catch (_) {}
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        backgroundColor: _panel,
        title: Text(_t('Crash log'), style: const TextStyle(fontSize: 16)),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Text(
              (log == null || log.trim().isEmpty) ? _t('No crash was recorded.') : log,
              style: const TextStyle(fontSize: 11, fontFamily: 'monospace', height: 1.4),
            ),
          ),
        ),
        actions: [
          if (log != null && log.trim().isNotEmpty)
            TextButton(
              onPressed: () async {
                try {
                  await _playerChannel.invokeMethod('clearCrashLog');
                } catch (_) {}
                if (dialog.mounted) Navigator.pop(dialog);
              },
              child: Text(_t('Clear')),
            ),
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(_t('Close')),
          ),
        ],
      ),
    );
  }

  Future<void> _loadAppVersion() async {
    try {
      final v = await _settingsChannel.invokeMapMethod<String, dynamic>('getAppVersion');
      final name = '${v?['versionName'] ?? ''}';
      if (mounted && name.isNotEmpty) setState(() => _appVersion = name);
    } catch (_) {}
  }

  /// Auto-check at most every 30 minutes, on start and on resume.
  void _maybeAutoUpdateCheck() {
    final last = _lastUpdateCheck;
    if (last != null && DateTime.now().difference(last) < const Duration(minutes: 30)) {
      return;
    }
    _silentUpdateCheck();
  }

  String _lastCheckLabel() {
    final last = _lastUpdateCheck;
    if (last == null) return _t('Never');
    final diff = DateTime.now().difference(last);
    if (diff.inMinutes < 1) return _t('Just now');
    if (diff.inHours < 1) return '${diff.inMinutes} ${_t('min ago')}';
    if (diff.inDays < 1) return '${diff.inHours} ${_t('h ago')}';
    return '${diff.inDays} ${_t('d ago')}';
  }

  Future<void> _silentUpdateCheck() async {
    if (!mounted) return;
    _lastUpdateCheck = DateTime.now();
    final info = await _checkForUpdates();
    if (!mounted || info == null || info['error'] != null) return;
    final latest = '${info['latest'] ?? ''}'.replaceFirst(RegExp(r'^v'), '');
    final current = '${info['currentVersion'] ?? _appVersion}'.replaceFirst(RegExp(r'^v'), '');
    if (latest.isEmpty || !_isNewer(latest, current)) return;
    final skipped = _settings.skippedUpdate.replaceFirst(RegExp(r'^v'), '');
    if (skipped.isNotEmpty && latest == skipped) return;
    setState(() => _availableUpdate = info);
    _rememberUpdate(info);
    _showUpdateBanner(info);
    _showUpdateNotification(info);
    if (_settings.autoDownloadUpdates) _downloadUpdate();
  }

  /// System notification with a short changelog summary and a download action.
  Future<void> _showUpdateNotification(Map<String, dynamic> info) async {
    try {
      await _settingsChannel.invokeMethod('showUpdateNotification', {
        'version': '${info['latest'] ?? ''}'.replaceFirst(RegExp(r'^v'), ''),
        'summary': _updateSummary(info),
        'apkUrl': '${info['apkUrl'] ?? ''}',
      });
    } catch (_) {}
  }

  String _updateSummary(Map<String, dynamic> info) {
    final notes = '${info['notes'] ?? ''}'.trim();
    if (notes.isEmpty) return _t('Improvements and fixes.');
    final lines = notes
        .split('\n')
        .map((l) => l.replaceFirst(RegExp(r'^[#*\-\s]+'), '').trim())
        .where((l) => l.isNotEmpty && !l.startsWith('>'))
        .take(3)
        .join(' • ');
    return lines.length > 240 ? '${lines.substring(0, 240)}…' : lines;
  }

  void _showUpdateBanner(Map<String, dynamic> info) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentMaterialBanner();
    messenger.showMaterialBanner(
      MaterialBanner(
        backgroundColor: _panelHigh,
        leading: Icon(Icons.system_update_alt_rounded, color: _settings.accent),
        content: Text('${_t('Update available')}: v${info['latest']}'),
        actions: [
          TextButton(
            onPressed: () {
              messenger.hideCurrentMaterialBanner();
              _downloadUpdate();
            },
            child: Text(_t('Download')),
          ),
          TextButton(
            onPressed: () => messenger.hideCurrentMaterialBanner(),
            child: Text(_t('Later')),
          ),
        ],
      ),
    );
  }

  /// Desktop: the update file is ready - offer a one-tap restart instead of
  /// installing behind the user's back.
  void _showUpdateReadyBanner() {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentMaterialBanner();
    messenger.showMaterialBanner(
      MaterialBanner(
        backgroundColor: _panelHigh,
        leading: Icon(Icons.system_update_alt_rounded, color: _settings.accent),
        content: Text(
          '${_t('Update ready to install')}: v${_availableUpdate?['latest'] ?? ''}',
        ),
        actions: [
          TextButton(
            onPressed: () {
              messenger.hideCurrentMaterialBanner();
              _installUpdate();
            },
            child: Text(_t('Restart and update')),
          ),
          TextButton(
            onPressed: () => messenger.hideCurrentMaterialBanner(),
            child: Text(_t('Later')),
          ),
        ],
      ),
    );
  }

  Future<void> _downloadUpdate() async {
    final info = _availableUpdate;
    final url = '${info?['apkUrl'] ?? ''}';
    if (url.isEmpty) {
      _reportError(_t('No APK is attached to this release.'));
      return;
    }
    _lastDownloadedBytes = 0;
    _lastDownloadAt = null;
    _etaSeconds = null;
    _setInboxStatus('${info?['latest'] ?? ''}', 'downloading');
    try {
      final state = await _settingsChannel.invokeMapMethod<String, dynamic>(
        'downloadUpdate',
        {'url': url, 'version': '${info?['latest'] ?? ''}'},
      );
      if (mounted && state != null) setState(() => _updateState = state);
      _updatePoll?.cancel();
      _updatePoll = Timer.periodic(
        const Duration(milliseconds: 600),
        (_) => _pollUpdateState(),
      );
    } catch (e) {
      _reportError('$e');
    }
  }

  Future<void> _pollUpdateState() async {
    try {
      final state = await _settingsChannel.invokeMapMethod<String, dynamic>('getUpdateState');
      if (!mounted || state == null) return;
      _trackDownloadSpeed(state);
      setState(() => _updateState = state);
      final status = '${state['status'] ?? ''}';
      if (status == 'uptodate') {
        _updatePoll?.cancel();
        _etaSeconds = null;
        final latest = '${state['latest'] ?? _availableUpdate?['latest'] ?? ''}'
            .replaceFirst(RegExp(r'^v'), '');
        setState(() => _availableUpdate = null);
        // Remember it: the check compares version names, so without this the
        // same release would be offered again and loop forever.
        if (latest.isNotEmpty) {
          _updateSettings(_settings.copyWith(skippedUpdate: latest));
        }
        _reportError(_t('You are already on the latest version.'));
      } else if (status == 'ready' || status == 'error' || status == 'idle') {
        _updatePoll?.cancel();
        _etaSeconds = null;
        // Android hands over to the system installer as soon as the APK is
        // complete. On Windows the app restarts to apply the ZIP, so it either
        // follows the auto-install setting or asks the user first.
        if (status == 'ready') {
          _setInboxStatus('${_availableUpdate?['latest'] ?? ''}', 'ready');
          if (Platform.isAndroid || _settings.autoInstallUpdates) {
            _installUpdate();
          } else {
            _showUpdateReadyBanner();
          }
        }
      }
    } catch (_) {}
  }

  /// Estimates the remaining time from the bytes received between polls.
  void _trackDownloadSpeed(Map<String, dynamic> state) {
    final downloaded = (state['downloadedBytes'] as num?)?.toInt() ?? 0;
    final total = (state['totalBytes'] as num?)?.toInt() ?? 0;
    final now = DateTime.now();
    if (total > 0 && downloaded > 0 && _lastDownloadAt != null && _lastDownloadedBytes > 0) {
      final dt = now.difference(_lastDownloadAt!).inMilliseconds;
      final db = downloaded - _lastDownloadedBytes;
      if (dt > 250 && db > 0) {
        final perMs = db / dt;
        _etaSeconds = ((total - downloaded) / perMs / 1000).round().clamp(0, 86400);
      }
    }
    _lastDownloadedBytes = downloaded;
    _lastDownloadAt = now;
  }

  Future<void> _cancelUpdate() async {
    try {
      final state = await _settingsChannel.invokeMapMethod<String, dynamic>('cancelUpdate');
      if (mounted && state != null) setState(() => _updateState = state);
    } catch (_) {}
  }

  void _skipUpdate() {
    final latest = '${_availableUpdate?['latest'] ?? ''}'.replaceFirst(RegExp(r'^v'), '');
    setState(() => _availableUpdate = null);
    _settingsChannel.invokeMethod('hideUpdateNotification').catchError((_) => null);
    if (latest.isNotEmpty) {
      _updateSettings(_settings.copyWith(skippedUpdate: latest));
    }
  }

  Future<void> _showReleaseNotes(Map<String, dynamic> info) async {
    final notes = '${info['notes'] ?? ''}'.trim();
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        backgroundColor: _panel,
        title: Text(
          '${_t('Release notes')} · v${info['latest']}',
          style: const TextStyle(fontSize: 16),
        ),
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
          TextButton(
            onPressed: () {
              Navigator.pop(dialog);
              _downloadUpdate();
            },
            child: Text(_t('Download')),
          ),
        ],
      ),
    );
  }

  Future<void> _installUpdate() async {
    try {
      final res = await _settingsChannel.invokeMapMethod<String, dynamic>('installUpdate');
      if (res?['needsPermission'] == true) {
        _reportError(_t('Allow "Install unknown apps" for A, then tap Install again.'));
      } else if (res?['uptodate'] == true) {
        setState(() => _availableUpdate = null);
        _reportError(_t('You are already on the latest version.'));
      } else if (res?['error'] != null) {
        _reportError('${res?['error']}');
      }
    } catch (e) {
      _reportError('$e');
    }
  }

  /// Persistent in-app notification for a pending update.
  // -- update inbox --------------------------------------------------------

  List<Map<String, dynamic>> _inbox() {
    try {
      final decoded = jsonDecode(_settings.updateInbox);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => e.map((k, v) => MapEntry('$k', v)))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  int get _unreadUpdates => _inbox().where((e) => e['read'] != true).length;

  void _saveInbox(List<Map<String, dynamic>> entries) {
    _updateSettings(
      _settings.copyWith(updateInbox: jsonEncode(entries.take(30).toList())),
    );
  }

  /// Records an update in the bell center; stays even when it auto-downloads.
  void _rememberUpdate(Map<String, dynamic> info, {String status = 'available'}) {
    final version = '${info['latest'] ?? ''}'.replaceFirst(RegExp(r'^v'), '');
    if (version.isEmpty) return;
    final entries = _inbox();
    final index = entries.indexWhere((e) => '${e['version']}' == version);
    final entry = <String, dynamic>{
      'version': version,
      'summary': _updateSummary(info),
      'notes': '${info['notes'] ?? ''}',
      'url': '${info['url'] ?? ''}',
      'apkUrl': '${info['apkUrl'] ?? ''}',
      'at': DateTime.now().millisecondsSinceEpoch,
      'status': status,
      'read': false,
    };
    if (index >= 0) {
      entries[index] = {...entries[index], ...entry};
    } else {
      entries.insert(0, entry);
    }
    _saveInbox(entries);
  }

  void _setInboxStatus(String version, String status) {
    final clean = version.replaceFirst(RegExp(r'^v'), '');
    if (clean.isEmpty) return;
    final entries = _inbox();
    final index = entries.indexWhere((e) => '${e['version']}' == clean);
    if (index < 0) return;
    entries[index] = {...entries[index], 'status': status};
    _saveInbox(entries);
  }

  void _markInboxRead() {
    final entries = _inbox();
    if (entries.every((e) => e['read'] == true)) return;
    _saveInbox(entries.map((e) => {...e, 'read': true}).toList());
  }

  Future<void> _shareTrack(Track track) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF0B0B0D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _ShareTrackSheet(
        track: track,
        accent: _settings.accent,
        tr: _t,
        art: _albumArt,
      ),
    );
  }

  Future<void> _openFullLyrics(Track track) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _FullLyricsScreen(
          track: track,
          accent: _settings.accent,
          tr: _t,
          art: _albumArt,
          offsetMs: _settings.lyricsOffsetMs,
          onOffsetChanged: (v) =>
              _updateSettings(_settings.copyWith(lyricsOffsetMs: v)),
        ),
      ),
    );
  }

  Future<void> _openCarMode(Track track) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _CarModeScreen(
          track: track,
          accent: _settings.accent,
          tr: _t,
          art: _albumArt,
        ),
      ),
    );
    _refreshState();
  }

  Future<void> _openUpdateInbox() async {
    _markInboxRead();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0B0B0D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheet) => SizedBox(
        height: MediaQuery.of(context).size.height * 0.72,
        child: _UpdateInbox(
          entries: _inbox(),
          accent: _settings.accent,
          tr: _t,
          onDownload: (entry) {
            Navigator.pop(sheet);
            setState(() => _availableUpdate = {
              'latest': entry['version'],
              'apkUrl': entry['apkUrl'],
              'notes': entry['notes'],
              'url': entry['url'],
            });
            _downloadUpdate();
          },
          onInstall: () {
            Navigator.pop(sheet);
            _installUpdate();
          },
        ),
      ),
    );
  }

  Widget _updateStrip() {
    final info = _availableUpdate;
    if (info == null) return const SizedBox.shrink();
    final accent = _settings.accent;
    final status = '${_updateState['status'] ?? 'available'}';
    final progress = (_updateState['progress'] as num?)?.toInt() ?? 0;
    final downloaded = (_updateState['downloadedBytes'] as num?)?.toInt() ?? 0;
    final total = (_updateState['totalBytes'] as num?)?.toInt() ?? 0;
    final sizeText = total > 0
        ? '${(downloaded / 1048576).toStringAsFixed(1)} / ${(total / 1048576).toStringAsFixed(1)} MB'
        : '';
    final etaText = _etaSeconds != null && _etaSeconds! > 0
        ? '${_t('remaining')} ${_etaSeconds! >= 60 ? '${(_etaSeconds! / 60).ceil()} ${_t('min')}' : '${_etaSeconds!} s'}'
        : '';
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 2),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: .35)),
      ),
      child: Row(
        children: [
          Icon(Icons.system_update_alt_rounded, color: accent, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_t('Update available')} · v${info['latest']}',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                if (status == 'downloading')
                  Padding(
                    padding: const EdgeInsets.only(top: 4, right: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        LinearProgressIndicator(
                          value: progress > 0 ? progress / 100 : null,
                          minHeight: 3,
                          color: accent,
                          backgroundColor: Colors.white10,
                        ),
                        if (sizeText.isNotEmpty || etaText.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              [sizeText, etaText].where((e) => e.isNotEmpty).join(' · '),
                              style: TextStyle(fontSize: 9, color: accent),
                            ),
                          ),
                      ],
                    ),
                  ),
                if (status == 'error')
                  Text(
                    '${_updateState['error'] ?? ''}',
                    style: const TextStyle(fontSize: 11, color: Colors.redAccent),
                  ),
              ],
            ),
          ),
          if (status == 'downloading')
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$progress%', style: TextStyle(fontSize: 11, color: accent)),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: _cancelUpdate,
                  tooltip: _t('Cancel download'),
                  icon: const Icon(Icons.stop_circle_outlined, size: 18),
                ),
              ],
            )
          else if (status == 'ready')
            TextButton(onPressed: _installUpdate, child: Text(_t('Install')))
          else ...[
            TextButton(onPressed: _downloadUpdate, child: Text(_t('Download'))),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: _skipUpdate,
              tooltip: _t('Skip'),
              icon: const Icon(Icons.visibility_off_outlined, size: 17),
            ),
          ],
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: () => _showReleaseNotes(info),
            tooltip: _t('Details'),
            icon: const Icon(Icons.info_outline_rounded, size: 17),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() => _availableUpdate = null),
            icon: const Icon(Icons.close_rounded, size: 16, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Future<void> _refreshDsp() async {
    try {
      final values = await _dspChannel.invokeMapMethod<String, dynamic>(
        'getDspState',
      );
      if (mounted && values != null) setState(() => _dsp = values);
    } catch (_) {}
  }

  Future<void> _setDsp(Map<String, dynamic> changes) async {
    final next = Map<String, dynamic>.from(_dsp)..addAll(changes);
    setState(() => _dsp = next);
    try {
      final values = await _dspChannel.invokeMapMethod<String, dynamic>(
        'setDsp',
        next,
      );
      if (mounted && values != null) setState(() => _dsp = values);
    } catch (_) {}
  }

  static const _eqBandFrequencies = <double>[31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000];

  /// Evaluates peaking filters at the 10 graphic-EQ band centers, so a
  /// parametric profile can drive the existing 10-band DSP chain.
  List<double> _parametricGains(List<({double fc, double gain, double q})> filters) {
    final gains = <double>[];
    for (final f in _eqBandFrequencies) {
      var db = 0.0;
      for (final filter in filters) {
        final a = pow(10, filter.gain / 40).toDouble();
        final w0 = filter.fc;
        final sq = w0 * w0 - f * f;
        final numTerm = (sq * sq + pow(a * w0 * f / filter.q, 2)).toDouble();
        final denTerm = (sq * sq + pow(w0 * f / (a * filter.q), 2)).toDouble();
        if (denTerm <= 0) continue;
        db += 10 * log(numTerm / denTerm) / ln10;
      }
      gains.add(db.clamp(-12.0, 12.0));
    }
    return gains;
  }

  /// Applies an AutoEQ/APO parametric profile to the 10-band graphic EQ by
  /// evaluating the parametric magnitude response at each band frequency.
  List<double>? _autoEqGains(String text) {
    final reg = RegExp(
      r'Filter\s*\d+:\s*(ON|OFF)\s+(\w+)\s+Fc\s+([\d.]+)\s*Hz\s+Gain\s+(-?[\d.]+)\s*dB(?:\s+Q\s+([\d.]+))?',
      caseSensitive: false,
    );
    final filters = <({double fc, double gain, double q})>[];
    for (final line in text.split('\n')) {
      final m = reg.firstMatch(line.trim());
      if (m == null || m.group(1)!.toUpperCase() == 'OFF') continue;
      filters.add((
        fc: double.parse(m.group(3)!),
        gain: double.parse(m.group(4)!),
        q: double.parse(m.group(5) ?? '0.7'),
      ));
    }
    if (filters.isEmpty) return null;
    return _parametricGains(filters);
  }

  List<({double fc, double gain, double q})> _parametricBands() {
    try {
      final decoded = jsonDecode(_settings.parametricEq);
      if (decoded is List) {
        return [
          for (final band in decoded.whereType<Map>())
            (
              fc: ((band['freq'] as num?)?.toDouble() ?? 1000).clamp(20.0, 20000.0),
              gain: ((band['gain'] as num?)?.toDouble() ?? 0).clamp(-12.0, 12.0),
              q: ((band['q'] as num?)?.toDouble() ?? 1).clamp(0.3, 10.0),
            ),
        ];
      }
    } catch (_) {}
    return [];
  }

  String _hz(double value) => value >= 1000
      ? '${(value / 1000).toStringAsFixed(value >= 10000 ? 0 : 1)} kHz'
      : '${value.round()} Hz';

  Future<void> _openParametricEq() async {
    var bands = _parametricBands();
    final accent = _settings.accent;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0B0B0D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, setSheet) {
          final gains = _parametricGains(bands);
          return SizedBox(
            height: MediaQuery.of(context).size.height * 0.8,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 8, 2),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _t('PARAMETRIC EQ'),
                          style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.2),
                        ),
                      ),
                      IconButton(
                        tooltip: _t('Add band'),
                        onPressed: () => setSheet(() {
                          bands = [...bands, (fc: 1000.0, gain: 0.0, q: 1.0)];
                        }),
                        icon: const Icon(Icons.add_rounded, size: 20),
                      ),
                      IconButton(
                        tooltip: _t('Reset bands'),
                        onPressed: () => setSheet(() => bands = []),
                        icon: const Icon(Icons.restart_alt_rounded, size: 20),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Row(
                    children: [
                      for (final g in gains)
                        Expanded(
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 1.5),
                            height: 6 + 30 * ((g + 12) / 24),
                            decoration: BoxDecoration(
                              color: g == 0 ? Colors.white12 : accent.withValues(alpha: .75),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Expanded(
                  child: bands.isEmpty
                      ? Center(
                          child: Text(
                            _t('No bands. Add one to start.'),
                            style: const TextStyle(color: Colors.white),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
                          itemCount: bands.length,
                          itemBuilder: (_, i) {
                            final band = bands[i];
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
                              decoration: BoxDecoration(
                                color: _panel,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.white10),
                              ),
                              child: Column(
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${_hz(band.fc)} · ${band.gain >= 0 ? '+' : ''}${band.gain.toStringAsFixed(1)} dB · Q ${band.q.toStringAsFixed(2)}',
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                        ),
                                      ),
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        icon: const Icon(Icons.close_rounded, size: 16),
                                        onPressed: () => setSheet(() {
                                          bands = [...bands]..removeAt(i);
                                        }),
                                      ),
                                    ],
                                  ),
                                  Row(
                                    children: [
                                      SizedBox(
                                        width: 64,
                                        child: Text(_t('Frequency'),
                                            style: const TextStyle(fontSize: 10, color: Colors.white)),
                                      ),
                                      Expanded(
                                        child: Slider(
                                          value: (log(band.fc / 20) / log(1000)).clamp(0.0, 1.0),
                                          onChanged: (v) => setSheet(() {
                                            bands = [...bands]..[i] = (
                                              fc: (20 * pow(1000, v)).toDouble(),
                                              gain: band.gain,
                                              q: band.q,
                                            );
                                          }),
                                        ),
                                      ),
                                    ],
                                  ),
                                  Row(
                                    children: [
                                      SizedBox(
                                        width: 64,
                                        child: Text(_t('Gain'),
                                            style: const TextStyle(fontSize: 10, color: Colors.white)),
                                      ),
                                      Expanded(
                                        child: Slider(
                                          value: band.gain,
                                          min: -12,
                                          max: 12,
                                          onChanged: (v) => setSheet(() {
                                            bands = [...bands]..[i] = (
                                              fc: band.fc,
                                              gain: v,
                                              q: band.q,
                                            );
                                          }),
                                        ),
                                      ),
                                    ],
                                  ),
                                  Row(
                                    children: [
                                      SizedBox(
                                        width: 64,
                                        child: Text(_t('Q width'),
                                            style: const TextStyle(fontSize: 10, color: Colors.white)),
                                      ),
                                      Expanded(
                                        child: Slider(
                                          value: band.q,
                                          min: 0.3,
                                          max: 10,
                                          onChanged: (v) => setSheet(() {
                                            bands = [...bands]..[i] = (
                                              fc: band.fc,
                                              gain: band.gain,
                                              q: v,
                                            );
                                          }),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _t('Bands are mapped onto the 10-band equalizer.'),
                            style: const TextStyle(fontSize: 10, color: Colors.white, height: 1.3),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.icon(
                          onPressed: bands.isEmpty
                              ? null
                              : () async {
                                  await _setDsp({
                                    'eqGains': _parametricGains(bands),
                                    'eqEnabled': true,
                                    'processed': true,
                                  });
                                  _updateSettings(
                                    _settings.copyWith(
                                      parametricEq: jsonEncode([
                                        for (final b in bands)
                                          {'freq': b.fc, 'gain': b.gain, 'q': b.q},
                                      ]),
                                    ),
                                  );
                                  if (sheet.mounted) Navigator.pop(sheet);
                                },
                          icon: const Icon(Icons.tune_rounded, size: 16),
                          label: Text(_t('Apply to EQ')),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _importAutoEq() async {
    final controller = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _panel,
        title: Text(_t('Import AutoEQ'), style: const TextStyle(fontSize: 16)),
        content: SizedBox(
          width: double.maxFinite,
          child: TextField(
            controller: controller,
            maxLines: 8,
            style: const TextStyle(fontSize: 11),
            decoration: const InputDecoration(
              hintText: 'Filter 1: ON PK Fc 105 Hz Gain -3.5 dB Q 0.70',
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_t('Cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: Text(_t('Apply')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (text == null || text.trim().isEmpty) return;
    final gains = _autoEqGains(text);
    if (gains == null) {
      _reportError(_t('No parametric filters found.'));
      return;
    }
    await _setDsp({'eqGains': gains, 'eqEnabled': true, 'processed': true});
    _reportError(_t('AutoEQ applied to the 10-band equalizer.'));
  }

  Future<void> _setSkipSilence(bool value) async {
    setState(() => _dsp = {..._dsp, 'skipSilence': value});
    try {
      await _dspChannel.invokeMethod('setSkipSilence', value);
      await _refreshDsp();
    } catch (_) {}
  }

  Future<void> _setPlayback(Map<String, dynamic> changes) async {
    final next = Map<String, dynamic>.from(_dsp)..addAll(changes);
    setState(() => _dsp = next);
    try {
      final values = await _dspChannel.invokeMapMethod<String, dynamic>(
        'setPlayback',
        next,
      );
      if (mounted && values != null) setState(() => _dsp = values);
    } catch (_) {}
  }

  Future<void> _setSleepTimer(
    int minutes, {
    bool endOfTrack = false,
    int afterTracks = 0,
    bool endOfAlbum = false,
  }) async {
    try {
      await _playerChannel.invokeMethod('setSleepTimer', {
        'minutes': minutes,
        'endOfTrack': endOfTrack,
        'afterTracks': afterTracks,
        'endOfAlbum': endOfAlbum,
      });
      await _refreshState();
    } catch (_) {}
  }

  Future<void> _play(Track track, {int attempt = 0}) async {
    HapticFeedback.selectionClick();
    final queue = _visible;
    final index = queue.indexOf(track);
    try {
      await _playerChannel.invokeMethod('playQueue', {
        'tracks': queue.map((t) => t.toMap()).toList(),
        'index': index < 0 ? 0 : index,
      });
      await _refreshState();
    } on PlatformException catch (e) {
      if (e.code == 'PLAYER_NOT_READY' && attempt < 5) {
        await Future<void>.delayed(Duration(milliseconds: 400 * (attempt + 1)));
        return _play(track, attempt: attempt + 1);
      }
      _reportError(e.message ?? _t('Could not start playback.'));
    } on MissingPluginException {
      _reportError(_t('Native audio module is not ready.'));
    }
  }

  Future<void> _playAll({bool shuffle = false}) async {
    final list = _visible;
    if (list.isEmpty) return;
    if (shuffle) {
      if (_state['shuffleEnabled'] != true) await _control('toggleShuffle');
      if (!mounted) return;
      HapticFeedback.selectionClick();
      await _play(list[Random().nextInt(list.length)]);
      return;
    }
    await _play(list.first);
  }

  /// Plays an explicit list (smart lists, assistant) instead of the visible list.
  Future<void> _playTracks(List<Track> tracks, int index) async {
    if (tracks.isEmpty) return;
    HapticFeedback.selectionClick();
    try {
      await _playerChannel.invokeMethod('playQueue', {
        'tracks': tracks.map((t) => t.toMap()).toList(),
        'index': index.clamp(0, tracks.length - 1),
      });
      await _refreshState();
    } catch (_) {
      _reportError(_t('Could not start playback.'));
    }
  }

  // -- smart library -------------------------------------------------------

  List<MapEntry<String, List<Track>>> _smartPlaylists() {
    final counts = _playCounts;
    final mostPlayed = _tracks.where((t) => (counts[t.id] ?? 0) > 0).toList()
      ..sort((a, b) => (counts[b.id] ?? 0).compareTo(counts[a.id] ?? 0));
    final forgotten = _tracks.where((t) => (counts[t.id] ?? 0) == 0).toList()..shuffle();
    final long = _tracks.where((t) => t.durationMs >= 6 * 60 * 1000).toList()
      ..sort((a, b) => b.durationMs.compareTo(a.durationMs));
    final books = _tracks.where((t) => t.durationMs >= 15 * 60 * 1000).toList()
      ..sort((a, b) => b.durationMs.compareTo(a.durationMs));
    final seen = <String>{};
    final duplicates = <Track>[];
    for (final t in _tracks) {
      final key = '${t.title.toLowerCase()}|${t.artist.toLowerCase()}';
      if (!seen.add(key)) duplicates.add(t);
    }
    final missing = _tracks.where((t) => t.albumId <= 0 || t.album.trim().isEmpty).toList();
    final favorites = _tracks.where((t) => _favorites.contains(t.id)).toList();
    final ratings = _ratingMap();
    final rated = _tracks.where((t) => (ratings[t.id] ?? 0) > 0).toList()
      ..sort((a, b) => (ratings[b.id] ?? 0).compareTo(ratings[a.id] ?? 0));
    return [
      MapEntry('Most played', mostPlayed),
      MapEntry('Forgotten', forgotten),
      MapEntry('Long tracks', long),
      MapEntry('Books', books),
      MapEntry('Duplicates', duplicates),
      MapEntry('Missing album', missing),
      MapEntry('Favorites', favorites),
      MapEntry('Rated', rated),
    ];
  }

  Future<void> _openSmartList(String name, List<Track> tracks) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0B0B0D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 8, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '$name · ${tracks.length}',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (tracks.isNotEmpty)
                    TextButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        _playTracks(tracks, 0);
                      },
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: Text(_t('Play all')),
                    ),
                ],
              ),
            ),
            Expanded(
              child: tracks.isEmpty
                  ? Center(
                      child: Text(
                        _t('Nothing here yet.'),
                        style: const TextStyle(color: Colors.white),
                      ),
                    )
                  : ListView.builder(
                      itemCount: tracks.length,
                      itemBuilder: (_, i) {
                        final t = tracks[i];
                        return ListTile(
                          dense: true,
                          leading: _Artwork(albumId: t.albumId, size: 36, art: _albumArt),
                          title: Text(
                            t.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13),
                          ),
                          subtitle: Text(
                            t.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11),
                          ),
                          onTap: () {
                            Navigator.pop(sheetContext);
                            _playTracks(tracks, i);
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  // -- local assistant -----------------------------------------------------

  /// Online Quran page with the in-app browser for free music platforms.
  Future<void> _openOnlineSearch() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OnlineMusicScreen(
          tr: _t,
          accent: _settings.accent,
          initialQuery: _search.text.trim(),
          language: _settings.language,
          onDownloaded: () => _loadLibrary(force: true),
          onPlayed: () => _refreshState(),
        ),
      ),
    );
  }

  /// Opens the native WebView browser on the free music platforms.
  Future<void> _openWebBrowser() async {
    try {
      await _playerChannel.invokeMethod('openWebBrowser', {
        'url': 'https://play.anghami.com',
        'accent': _settings.accent.toARGB32(),
        'lang': _settings.language,
      });
    } catch (_) {
      _reportError(_t('Could not open the browser.'));
    }
  }

  Future<void> _openAssistant() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0B0B0D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: _AssistantSheet(
          accent: _settings.accent,
          tr: _t,
          run: _assistantRun,
        ),
      ),
    );
  }

  /// Local-first assistant: plain command parsing over the on-device library.
  String _assistantRun(String input) {
    final text = input.trim();
    final lower = text.toLowerCase();
    if (lower.isEmpty) return _t('Type a command.');

    String? after(List<String> prefixes) {
      for (final p in prefixes) {
        if (lower.startsWith(p)) return text.substring(p.length).trim();
      }
      return null;
    }

    final playQuery = after(['play ', 'شغل ', 'شغّل ']);
    if (playQuery != null) {
      if (playQuery.isEmpty) {
        _playAll();
        return _t('Playing all tracks.');
      }
      final q = playQuery.toLowerCase();
      final matches = _tracks
          .where(
            (t) =>
                t.title.toLowerCase().contains(q) ||
                t.artist.toLowerCase().contains(q) ||
                t.album.toLowerCase().contains(q),
          )
          .toList();
      if (matches.isEmpty) return '${_t('No match for')} "$playQuery".';
      _playTracks(matches, 0);
      return '${_t('Playing')} ${matches.first.title}';
    }

    if (lower == 'shuffle' || lower == 'عشوائي') {
      _playAll(shuffle: true);
      return _t('Shuffling all tracks.');
    }
    if (lower == 'next' || lower == 'التالي') {
      _control('next');
      return _t('Next track.');
    }
    if (lower == 'previous' || lower == 'السابق') {
      _control('previous');
      return _t('Previous track.');
    }
    if (lower == 'pause' || lower == 'play' || lower == 'إيقاف' || lower == 'تشغيل') {
      _control('togglePlay');
      return _t('Toggled playback.');
    }

    if (lower.startsWith('bass ') || lower.startsWith('باس ')) {
      final up = lower.contains('up') ||
          lower.contains('+') ||
          lower.contains('زيد') ||
          lower.contains('فوق');
      final current = ((_dsp['bass'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0);
      final next = (current + (up ? .25 : -.25)).clamp(0.0, 1.0);
      _setDsp({'bass': next, 'processed': true});
      return '${_t('Bass')}: ${(next * 100).round()}%';
    }

    if (lower.startsWith('sleep ') || lower.startsWith('نوم ')) {
      final minutes = int.tryParse(lower.replaceAll(RegExp(r'[^0-9]'), '')) ?? 15;
      _setSleepTimer(minutes);
      return '${_t('Sleep timer')}: $minutes ${_t('minutes')}';
    }

    if (lower.startsWith('find ') || lower.startsWith('ابحث ')) {
      final q = text.substring(text.indexOf(' ') + 1).trim();
      _search.text = q;
      setState(() {});
      return '${_t('Filtering library for')} "$q".';
    }

    if (lower == 'stats' || lower == 'إحصائيات') {
      final plays = _playCounts.values.fold<int>(0, (sum, v) => sum + v);
      return '${_t('Tracks')}: ${_tracks.length} · ${_t('Plays')}: $plays';
    }

    return _t('Try: play <name>, shuffle, next, pause, bass up, sleep 15, find <text>.');
  }

  // -- sound profiles ------------------------------------------------------

  Map<String, dynamic> _soundProfileMap() {
    try {
      final decoded = jsonDecode(_settings.soundProfiles);
      if (decoded is Map) return decoded.map((k, v) => MapEntry('$k', v));
    } catch (_) {}
    return {};
  }

  Future<void> _saveSoundProfile() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _panel,
        title: Text(_t('Save sound profile'), style: const TextStyle(fontSize: 16)),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(hintText: _t('Profile name')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_t('Cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(_t('Save')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty) return;
    final profiles = _soundProfileMap()..[name] = Map<String, dynamic>.from(_dsp);
    _updateSettings(_settings.copyWith(soundProfiles: jsonEncode(profiles)));
    _reportError('${_t('Saved')}: $name');
  }

  void _applySoundProfile(String name) {
    final profile = _soundProfileMap()[name];
    if (profile is Map) {
      _setDsp(profile.map((k, v) => MapEntry('$k', v)));
    }
  }

  void _deleteSoundProfile(String name) {
    final profiles = _soundProfileMap()..remove(name);
    _updateSettings(_settings.copyWith(soundProfiles: jsonEncode(profiles)));
  }

  // -- output / headphone profiles ----------------------------------------

  static const _deviceProfiles = <String, Map<String, dynamic>>{
    'Phone speaker': {
      'bass': .10,
      'clarity': .60,
      'spatial': false,
      'eqEnabled': true,
      'eqGains': <double>[-2, -1, 0, 1, 2, 2, 1, 0, -1, -2],
      'stereoWidth': 1.0,
    },
    'In-ear': {
      'bass': .35,
      'clarity': .45,
      'spatial': false,
      'eqEnabled': true,
      'eqGains': <double>[3, 2, 1, 0, 0, 1, 1, 0, -1, -2],
      'stereoWidth': 1.05,
    },
    'Over-ear': {
      'bass': .30,
      'clarity': .50,
      'spatial': true,
      'orbitDepth': .5,
      'eqEnabled': true,
      'eqGains': <double>[2, 1, 0, 0, 0, 0, 1, 1, 1, 0],
      'stereoWidth': 1.10,
    },
    'AirPods / TWS': {
      'bass': .28,
      'clarity': .50,
      'spatial': false,
      'eqEnabled': true,
      'eqGains': <double>[1, 1, 0, 0, 1, 1, 0, 0, 0, 0],
      'stereoWidth': 1.0,
    },
    'Galaxy Buds': {
      'bass': .40,
      'clarity': .50,
      'eqEnabled': true,
      'eqGains': <double>[2, 2, 1, 0, -1, 1, 2, 1, 0, -1],
      'stereoWidth': 1.05,
    },
    'Sony WH / XM': {
      'bass': .45,
      'clarity': .40,
      'eqEnabled': true,
      'eqGains': <double>[1, 1, 0, -1, 0, 1, 2, 2, 1, 0],
      'stereoWidth': 1.15,
    },
    'Car / Bluetooth': {
      'bass': .30,
      'clarity': .60,
      'spatial': true,
      'eqEnabled': true,
      'eqGains': <double>[2, 1, 0, 1, 2, 1, 0, -1, 0, 1],
      'stereoWidth': 1.0,
    },
  };

  Future<void> _detectOutput() async {
    try {
      final map = await _playerChannel.invokeMapMethod<String, dynamic>('getAudioOutput');
      if (!mounted || map == null) return;
      setState(() => _output = map);
      _applyOutputMemory();
    } catch (_) {}
  }

  void _maybeAutoProfile() {
    if (_settings.deviceProfile != 'Automatic') return;
    final key = _matchDeviceProfile(
      '${_output['type'] ?? ''}',
      '${_output['name'] ?? ''}'.toLowerCase(),
    );
    if (key == _lastAutoOutput) return;
    _lastAutoOutput = key;
    _applyDeviceProfile(key);
  }

  String _matchDeviceProfile(String type, String name) {
    if (type == 'speaker' || type == 'unknown') return 'Phone speaker';
    if (name.contains('airpod') || name.contains('buds') || name.contains('tws')) {
      return name.contains('galaxy') || name.contains('samsung') ? 'Galaxy Buds' : 'AirPods / TWS';
    }
    if (name.contains('sony') || name.contains('wh-') || name.contains('xm')) return 'Sony WH / XM';
    if (type == 'bluetooth' || type == 'usb') return 'Over-ear';
    return 'In-ear';
  }

  void _applyDeviceProfile(String name) {
    final profile = _deviceProfiles[name];
    if (profile == null) return;
    _setDsp({...profile, 'processed': true});
  }

  String get _outputKey => '${_output['type'] ?? ''}:${_output['name'] ?? ''}';

  Map<String, dynamic> _outputMemoryMap() {
    try {
      final decoded = jsonDecode(_settings.outputDspMemory);
      if (decoded is Map) return decoded.map((k, v) => MapEntry('$k', v));
    } catch (_) {}
    return {};
  }

  /// Each output (speaker, each headphone model) remembers its own DSP state.
  void _applyOutputMemory() {
    final key = _outputKey;
    if (key == ':' || key == _lastOutputKey) return;
    final memory = _outputMemoryMap();
    if (_lastOutputKey != null) {
      memory[_lastOutputKey!] = Map<String, dynamic>.from(_dsp);
    }
    _lastOutputKey = key;
    final saved = memory[key];
    _updateSettings(_settings.copyWith(outputDspMemory: jsonEncode(memory)));
    if (saved is Map) {
      _setDsp(saved.map((k, v) => MapEntry('$k', v)));
    } else {
      _maybeAutoProfile();
    }
  }

  // -- bulk lyrics download -----------------------------------------------

  /// Downloads lyrics for every track (manual) or only for tracks never
  /// attempted before (auto). Skips tracks that already have lyrics saved.
  Future<void> _downloadAllLyrics({bool auto = false}) async {
    if (_downloadingAllLyrics || _tracks.isEmpty) return;
    final known = _settings.lyricsKnown.split(',').where((e) => e.isNotEmpty).toSet();
    final queue = _tracks.where((t) => !auto || !known.contains(t.id)).toList();
    if (queue.isEmpty) {
      if (!auto) _reportError(_t('No new tracks for lyrics.'));
      return;
    }
    setState(() {
      _downloadingAllLyrics = true;
      _lyricsCancel = false;
      _lyricsDone = 0;
      _lyricsTotal = queue.length;
    });
    var found = 0;
    for (final track in queue) {
      if (_lyricsCancel) break;
      try {
        final existing = await _settingsChannel.invokeMethod<String>('getLyrics', track.uri);
        if (existing == null || existing.trim().isEmpty) {
          final text = await _settingsChannel
              .invokeMethod<String>('fetchLyrics', {
                'title': track.title,
                'artist': track.artist,
                'durationMs': track.durationMs,
              })
              .timeout(const Duration(seconds: 25), onTimeout: () => null);
          if (text != null && text.startsWith('__err__:')) {
            _reportError(_t('No internet connection.'));
            break;
          }
          if (text != null && text.trim().isNotEmpty) {
            await _settingsChannel.invokeMethod('saveLyrics', {
              'uri': track.uri,
              'text': text,
            });
            found++;
          }
        }
      } catch (_) {}
      known.add(track.id);
      if (mounted) setState(() => _lyricsDone++);
      // Be gentle with the public lyrics APIs.
      await Future<void>.delayed(const Duration(milliseconds: 350));
    }
    _updateSettings(_settings.copyWith(lyricsKnown: known.join(',')));
    if (mounted) {
      setState(() => _downloadingAllLyrics = false);
      if (!auto) _reportError('${_t('Downloaded lyrics')}: $found / ${queue.length}');
    }
  }

  // -- named themes --------------------------------------------------------

  Map<String, dynamic> _themePresetMap() {
    try {
      final decoded = jsonDecode(_settings.themePresets);
      if (decoded is Map) return decoded.map((k, v) => MapEntry('$k', v));
    } catch (_) {}
    return {};
  }

  Future<void> _saveThemePreset() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _panel,
        title: Text(_t('Save theme'), style: const TextStyle(fontSize: 16)),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(hintText: _t('Theme name')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_t('Cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(_t('Save')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty) return;
    final presets = _themePresetMap()
      ..[name] = {
        'accentIndex': _settings.accentIndex,
        'blend': _settings.blend,
        'pureBlack': _settings.pureBlack,
        'fontScale': _settings.fontScale,
        'moodTheme': _settings.moodTheme,
      };
    _updateSettings(_settings.copyWith(themePresets: jsonEncode(presets)));
    _reportError('${_t('Saved')}: $name');
  }

  void _applyThemePreset(String name) {
    final preset = _themePresetMap()[name];
    if (preset is! Map) return;
    _updateSettings(
      _settings.copyWith(
        accentIndex: (preset['accentIndex'] as num?)?.toInt() ?? _settings.accentIndex,
        blend: (preset['blend'] as num?)?.toDouble() ?? _settings.blend,
        pureBlack: preset['pureBlack'] == true,
        fontScale: (preset['fontScale'] as num?)?.toDouble() ?? _settings.fontScale,
        moodTheme: preset['moodTheme'] == true,
      ),
    );
  }

  void _deleteThemePreset(String name) {
    final presets = _themePresetMap()..remove(name);
    _updateSettings(_settings.copyWith(themePresets: jsonEncode(presets)));
  }

  Future<void> _setAb(int a, int b) async {
    try {
      await _playerChannel.invokeMethod('setAbRepeat', {'a': a, 'b': b});
      await _refreshState();
    } catch (_) {}
  }

  /// Seeks by [deltaMs] (e.g. ±10 s) inside the current track.
  Future<void> _seekBy(int deltaMs) async {
    final position = (_state['positionMs'] as num?)?.toInt() ?? 0;
    final duration = (_state['durationMs'] as num?)?.toInt() ?? 0;
    var target = position + deltaMs;
    if (target < 0) target = 0;
    if (duration > 0 && target > duration) target = duration;
    await _control('seekTo', target);
  }

  Future<void> _control(String method, [dynamic args]) async {
    // Optimistic feedback: the UI reacts before the next poll.
    if (mounted) {
      if (method == 'seekTo' && args is num) {
        setState(() => _state = {..._state, 'positionMs': args.toInt()});
      } else if (method == 'togglePlay') {
        final playing = _state['isPlaying'] == true;
        setState(() => _state = {..._state, 'isPlaying': !playing});
      } else if (method == 'setVolume' && args is num) {
        setState(() => _state = {..._state, 'volume': args.toDouble()});
      }
    }
    try {
      await _playerChannel.invokeMethod(method, args);
      await _refreshState();
    } on PlatformException catch (e) {
      _reportError(e.message ?? _t('Playback command failed.'));
    } catch (_) {}
  }

  void _reportError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFF2A0B0A),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// Tints the playing screen with the average color of the album art.
  Future<void> _loadMood() async {
    if (!_settings.moodTheme) return;
    final trackId = '${_state['trackId'] ?? ''}';
    final matches = _tracks.where((t) => t.id == trackId).toList();
    if (matches.isEmpty || matches.first.albumId <= 0) return;
    try {
      final value = await _playerChannel.invokeMethod<int>(
        'getAlbumMood',
        {'albumId': matches.first.albumId},
      );
      if (mounted && value != null) {
        setState(() => _moodColor = Color(value & 0xFFFFFFFF));
      }
    } catch (_) {}
  }

  /// Builds a queue from the current track's artist/album, most played first.
  Future<void> _smartQueue() async {
    final trackId = '${_state['trackId'] ?? ''}';
    final matches = _tracks.where((t) => t.id == trackId).toList();
    if (matches.isEmpty) {
      _reportError(_t('Play a track first.'));
      return;
    }
    final current = matches.first;
    final pool = _tracks
        .where(
          (t) =>
              t.id != current.id &&
              (t.artist == current.artist ||
                  (current.albumId > 0 && t.albumId == current.albumId)),
        )
        .toList()
      ..sort((a, b) => (_playCounts[b.id] ?? 0).compareTo(_playCounts[a.id] ?? 0));
    if (pool.isEmpty) {
      _reportError(_t('No similar tracks found.'));
      return;
    }
    await _playTracks([current, ...pool], 0);
  }

  void _updateSettings(AppSettings next) {
    final old = _settings;
    final restartTicker = next.performanceProfile != old.performanceProfile ||
        next.adaptivePerformance != old.adaptivePerformance;
    widget.settings.update(next);
    if (restartTicker) _startTicker();
    if (next.moodTheme != old.moodTheme) _loadMood();
  }

  // -- music island --------------------------------------------------------

  Future<void> _loadIsland() async {
    try {
      final map = await _settingsChannel
          .invokeMapMethod<String, dynamic>('getIslandSettings');
      if (map != null && mounted) {
        setState(() => _islandSettings = IslandSettings.fromMap(map));
      }
    } catch (_) {}
  }

  Future<void> _saveIsland() async {
    try {
      final map = await _settingsChannel.invokeMapMethod<String, dynamic>(
        'setIslandSettings',
        _islandSettings.toMap(),
      );
      if (map != null && mounted) {
        setState(() => _islandSettings = IslandSettings.fromMap(map));
      }
    } catch (_) {}
  }

  Future<void> _setIslandEnabled(bool value) async {
    if (value && !_settings.overlayPermission) {
      try {
        await _settingsChannel.invokeMethod('openOverlaySettings');
      } catch (_) {}
      _reportError(_t('Allow "Display over other apps" for A, then enable the island.'));
      return;
    }
    setState(() => _islandSettings = _islandSettings.copyWith(enabled: value));
    _saveIsland();
  }

  // -- lyrics on the artwork ----------------------------------------------

  Map<String, dynamic> _lyricsArtStyleMap() {
    try {
      final decoded = jsonDecode(_settings.lyricsArtStyle);
      if (decoded is Map) return decoded.map((k, v) => MapEntry('$k', v));
    } catch (_) {}
    return {'shape': 0, 'color': 0, 'font': 20.0};
  }

  Future<void> _openLyricsArtStyle() async {
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      backgroundColor: const Color(0xFF0B0B0D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _LyricsArtStyleSheet(
        initial: _lyricsArtStyleMap(),
        accent: _settings.accent,
        tr: _t,
      ),
    );
    if (result != null) {
      _updateSettings(_settings.copyWith(lyricsArtStyle: jsonEncode(result)));
    }
  }

  Future<void> _openIslandStudio() async {
    if (_islandStudioOpen) return;
    _islandStudioOpen = true;
    // Re-read first: dragging the island on screen updates the native side.
    await _loadIsland();
    if (!mounted) {
      _islandStudioOpen = false;
      return;
    }
    final result = await showModalBottomSheet<IslandSettings>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0B0B0D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SizedBox(
        height: MediaQuery.of(context).size.height * 0.92,
        child: _IslandStudio(initial: _islandSettings, tr: _t),
      ),
    );
    _islandStudioOpen = false;
    if (result != null && mounted) {
      setState(() => _islandSettings = result);
      _saveIsland();
    }
  }

  void _toggleFavorite(Track track) {
    final next = Set<String>.from(_favorites);
    if (!next.remove(track.id)) next.add(track.id);
    _updateSettings(_settings.copyWith(favorites: next));
  }

  Map<String, int> _ratingMap() {
    try {
      final decoded = jsonDecode(_settings.ratings);
      if (decoded is Map) {
        return decoded.map((k, v) => MapEntry('$k', (v as num?)?.toInt() ?? 0));
      }
    } catch (_) {}
    return {};
  }

  void _setRating(Track track, int value) {
    final map = _ratingMap();
    if (value <= 0) {
      map.remove(track.id);
    } else {
      map[track.id] = value;
    }
    _updateSettings(_settings.copyWith(ratings: jsonEncode(map)));
  }

  Future<void> _showRatingDialog(Track track) async {
    var rating = _ratingMap()[track.id] ?? 0;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: _panel,
          title: Text(_t('Rating'), style: const TextStyle(fontSize: 16)),
          content: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  onPressed: () {
                    setDialogState(() => rating = rating == i ? 0 : i);
                    _setRating(track, rating);
                  },
                  icon: Icon(
                    i <= rating ? Icons.star_rounded : Icons.star_border_rounded,
                    size: 30,
                    color: i <= rating ? _settings.accent : Colors.white,
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_t('Done'))),
          ],
        ),
      ),
    );
  }

  // -- playlists, saved queues, browsing and recap -------------------------

  void _onSettingsChanged() {
    final source = _settings.tagOverrides;
    if (source == _lastTagOverrideSource) return;
    _lastTagOverrideSource = source;
    if (!mounted || _rawTracks.isEmpty) return;
    setState(() => _tracks = _applyTagOverrides(_rawTracks));
  }

  Map<String, Map<String, String>> _tagOverrideMap() {
    try {
      final decoded = jsonDecode(_settings.tagOverrides);
      if (decoded is Map) {
        return {
          for (final entry in decoded.entries)
            if (entry.value is Map)
              '${entry.key}': {
                for (final value in (entry.value as Map).entries)
                  '${value.key}': '${value.value}',
              },
        };
      }
    } catch (_) {}
    return {};
  }

  Map<String, String> _coverOverrideMap() {
    try {
      final decoded = jsonDecode(_settings.coverOverrides);
      if (decoded is Map) {
        return {
          for (final entry in decoded.entries) '${entry.key}': '${entry.value}',
        };
      }
    } catch (_) {}
    return {};
  }

  List<Track> _applyTagOverrides(List<Track> tracks) {
    final overrides = _tagOverrideMap();
    if (overrides.isEmpty) return tracks;
    return tracks.map((track) {
      final override = overrides[track.id];
      if (override == null) return track;
      String? clean(String key) {
        final value = override[key]?.trim() ?? '';
        return value.isEmpty ? null : value;
      }
      return track.withTags(
        title: clean('title'),
        artist: clean('artist'),
        album: clean('album'),
      );
    }).toList();
  }

  Future<void> _editTags(Track track) async {
    final title = TextEditingController(text: track.title);
    final artist = TextEditingController(text: track.artist);
    final album = TextEditingController(text: track.album);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _panel,
        title: Text(_t('Edit tags'), style: const TextStyle(fontSize: 16)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: title,
                decoration: InputDecoration(labelText: _t('Title')),
              ),
              TextField(
                controller: artist,
                decoration: InputDecoration(labelText: _t('Artist')),
              ),
              TextField(
                controller: album,
                decoration: InputDecoration(labelText: _t('Album')),
              ),
              const SizedBox(height: 8),
              Text(
                _t('Save keeps the change inside A; Save to library writes title, artist and album to the media database.'),
                style: const TextStyle(fontSize: 11, color: Colors.white, height: 1.4),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'reset'),
            child: Text(_t('Reset')),
          ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_t('Cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'save'),
            child: Text(_t('Save')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'library'),
            child: Text(_t('Save to library')),
          ),
        ],
      ),
    );
    final values = {
      'title': title.text.trim(),
      'artist': artist.text.trim(),
      'album': album.text.trim(),
    };
    title.dispose();
    artist.dispose();
    album.dispose();
    if (result == null || !mounted) return;
    if (result == 'library') {
      try {
        final outcome = await _settingsChannel.invokeMethod<String>(
          'updateMediaTags',
          {
            'uri': track.uri,
            'title': values['title'],
            'artist': values['artist'],
            'album': values['album'],
          },
        );
        if (!mounted) return;
        if (outcome == 'ok' || outcome == 'unchanged') {
          final overrides = _tagOverrideMap()..remove(track.id);
          _updateSettings(_settings.copyWith(tagOverrides: jsonEncode(overrides)));
          await _loadLibrary(force: true);
          _reportError(_t('Tags updated in the library'));
        } else {
          _reportError(_t('No changes were made.'));
        }
      } catch (_) {
        _reportError(_t('Could not update tags.'));
      }
      return;
    }
    final overrides = _tagOverrideMap();
    if (result == 'reset') {
      overrides.remove(track.id);
    } else {
      final original = _rawTracks.where((t) => t.id == track.id).toList();
      final base = original.isEmpty ? track : original.first;
      final entry = <String, String>{};
      if (values['title'] != base.title) entry['title'] = values['title']!;
      if (values['artist'] != base.artist) entry['artist'] = values['artist']!;
      if (values['album'] != base.album) entry['album'] = values['album']!;
      if (entry.isEmpty) {
        overrides.remove(track.id);
      } else {
        overrides[track.id] = entry;
      }
    }
    _updateSettings(_settings.copyWith(tagOverrides: jsonEncode(overrides)));
  }

  Future<void> _changeCover(Track track) async {
    try {
      final path = await _settingsChannel.invokeMethod<String>('pickCoverImage');
      if (path == null || path.isEmpty || !mounted) return;
      final covers = _coverOverrideMap();
      covers['${track.albumId}'] = path;
      _artCache.clear();
      _updateSettings(_settings.copyWith(coverOverrides: jsonEncode(covers)));
      setState(() {});
      _reportError(_t('Cover updated'));
    } catch (_) {}
  }

  Future<void> _trimExport(Track track) async {
    final duration = track.durationMs > 0
        ? track.durationMs
        : (_state['durationMs'] as num?)?.toInt() ?? 0;
    if (duration < 1000) {
      _reportError(_t('Duration unknown for this track.'));
      return;
    }
    var range = RangeValues(0, duration.toDouble());
    var format = 'm4a';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) {
          final start = range.start.round();
          final end = range.end.round();
          return AlertDialog(
            backgroundColor: _panel,
            title: Text(_t('Trim and export'), style: const TextStyle(fontSize: 16)),
            content: SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_time(start)} – ${_time(end)} · ${_time(end - start)}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  RangeSlider(
                    values: range,
                    min: 0,
                    max: duration.toDouble(),
                    onChanged: (v) => setDialog(() => range = v),
                  ),
                  Wrap(
                    spacing: 6,
                    children: [
                      ChoiceChip(
                        label: const Text('M4A'),
                        selected: format == 'm4a',
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setDialog(() => format = 'm4a'),
                      ),
                      ChoiceChip(
                        label: const Text('WAV'),
                        selected: format == 'wav',
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setDialog(() => format = 'wav'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _t('M4A keeps the original quality when the source is AAC; otherwise the clip is exported as WAV.'),
                    style: const TextStyle(fontSize: 11, color: Colors.white, height: 1.4),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_t('Cancel'))),
              TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(_t('Export'))),
            ],
          );
        },
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final path = await _playerChannel.invokeMethod<String>('trimAudio', {
        'uri': track.uri,
        'startMs': range.start.round(),
        'endMs': range.end.round(),
        'format': format,
      });
      if (path == null || !mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: _panel,
          title: Text(_t('Exported'), style: const TextStyle(fontSize: 16)),
          content: SelectableText(path, style: const TextStyle(fontSize: 11)),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _playerChannel.invokeMethod('shareFile', path);
              },
              child: Text(_t('Share')),
            ),
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_t('Close'))),
          ],
        ),
      );
    } catch (_) {
      _reportError(_t('Could not export the clip.'));
    }
  }

  Future<void> _deleteTrack(Track track) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _panel,
        title: Text(_t('Delete song'), style: const TextStyle(fontSize: 16)),
        content: Text(
          '${_t('This removes the file from your device.')}\n\n${track.title}',
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_t('Cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(_t('Delete'), style: const TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    if (track.id == '${_state['trackId'] ?? ''}' && _state['isPlaying'] == true) {
      await _control('togglePlay');
    }
    try {
      final deleted = await _playerChannel.invokeMethod<bool>('deleteTrack', track.uri);
      if (deleted == true) {
        _reportError(_t('Song deleted'));
        await _loadLibrary(force: true);
      } else {
        _reportError(_t('Delete cancelled.'));
      }
    } catch (_) {
      _reportError(_t('Could not delete the song.'));
    }
  }

  Future<void> _removeCover(Track track) async {
    final covers = _coverOverrideMap();
    if (covers.remove('${track.albumId}') == null) return;
    _artCache.clear();
    _updateSettings(_settings.copyWith(coverOverrides: jsonEncode(covers)));
    setState(() {});
  }

  List<Map<String, dynamic>> _playlistList() {
    try {
      final decoded = jsonDecode(_settings.playlists);
      if (decoded is List) {
        return [
          for (final e in decoded.whereType<Map>())
            if ('${e['name'] ?? ''}'.trim().isNotEmpty)
              {
                'name': '${e['name']}',
                'ids': [for (final id in (e['ids'] as List? ?? const [])) '$id'],
              },
        ];
      }
    } catch (_) {}
    return [];
  }

  void _savePlaylists(List<Map<String, dynamic>> list) =>
      _updateSettings(_settings.copyWith(playlists: jsonEncode(list)));

  List<Track> _playlistTracks(Map<String, dynamic> playlist) {
    final ids = {for (final id in (playlist['ids'] as List)) '$id'};
    return _tracks.where((t) => ids.contains(t.id)).toList();
  }

  List<Map<String, dynamic>> _namedQueueList() {
    try {
      final decoded = jsonDecode(_settings.namedQueues);
      if (decoded is List) {
        return [
          for (final e in decoded.whereType<Map>())
            if ('${e['name'] ?? ''}'.trim().isNotEmpty)
              {
                'name': '${e['name']}',
                'tracks': [
                  for (final row in (e['tracks'] as List? ?? const []))
                    if (row is Map) Map<String, dynamic>.from(row),
                ],
              },
        ];
      }
    } catch (_) {}
    return [];
  }

  void _saveNamedQueues(List<Map<String, dynamic>> list) =>
      _updateSettings(_settings.copyWith(namedQueues: jsonEncode(list)));

  Future<String?> _askName(String title, {String initial = ''}) async {
    final controller = TextEditingController(text: initial);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _panel,
        title: Text(title, style: const TextStyle(fontSize: 16)),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(hintText: _t('Name')),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_t('Cancel'))),
          TextButton(onPressed: () => Navigator.pop(ctx, controller.text), child: Text(_t('Save'))),
        ],
      ),
    );
    controller.dispose();
    final trimmed = name?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }

  Future<void> _addToPlaylist(Track track) async {
    final playlists = _playlistList();
    String? choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: _panel,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              dense: true,
              title: Text(_t('Add to playlist'), style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            for (final playlist in playlists)
              ListTile(
                dense: true,
                leading: const Icon(Icons.queue_music_rounded),
                title: Text('${playlist['name']}'),
                subtitle: Text(
                  '${(playlist['ids'] as List).length} ${_t('tracks')}',
                  style: const TextStyle(fontSize: 11),
                ),
                onTap: () => Navigator.pop(sheet, '${playlist['name']}'),
              ),
            ListTile(
              dense: true,
              leading: Icon(Icons.add_rounded, color: _settings.accent),
              title: Text(_t('New playlist')),
              onTap: () => Navigator.pop(sheet, '__new__'),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    var list = _playlistList();
    if (choice == '__new__') {
      final name = await _askName(_t('New playlist'));
      if (name == null || !mounted) return;
      choice = name;
      list.add({'name': name, 'ids': <String>[]});
    }
    final index = list.indexWhere((p) => p['name'] == choice);
    if (index < 0) return;
    final ids = List<String>.from(list[index]['ids'] as List);
    if (ids.contains(track.id)) {
      _reportError('${_t('Already in playlist')}: $choice');
      return;
    }
    ids.add(track.id);
    list[index] = {'name': choice, 'ids': ids};
    _savePlaylists(list);
    _reportError('${_t('Added to')} $choice');
  }

  Future<void> _openPlaylists() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0B0B0D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, setSheet) {
          var playlists = _playlistList();
          var queues = _namedQueueList();
          Future<void> saveCurrentQueue() async {
            List<dynamic> rows = [];
            try {
              rows = await _playerChannel.invokeMethod<List<dynamic>>('getQueue') ?? [];
            } catch (_) {}
            if (rows.isEmpty) {
              _reportError(_t('Empty queue.'));
              return;
            }
            final name = await _askName(_t('Save queue as'));
            if (name == null || !mounted) return;
            final byId = {for (final t in _tracks) t.id: t};
            final tracks = [
              for (final row in rows)
                if (row is Map)
                  byId['${row['id']}']?.toMap() ?? Map<String, dynamic>.from(row),
            ];
            queues = _namedQueueList()..removeWhere((q) => q['name'] == name);
            queues.insert(0, {'name': name, 'tracks': tracks});
            _saveNamedQueues(queues);
            setSheet(() {});
          }

          return SizedBox(
            height: MediaQuery.of(context).size.height * 0.72,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 8, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _t('PLAYLISTS'),
                          style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.2),
                        ),
                      ),
                      IconButton(
                        tooltip: _t('New playlist'),
                        onPressed: () async {
                          final name = await _askName(_t('New playlist'));
                          if (name == null || !mounted) return;
                          final list = _playlistList()..add({'name': name, 'ids': <String>[]});
                          _savePlaylists(list);
                          setSheet(() {});
                        },
                        icon: const Icon(Icons.add_rounded, size: 20),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.only(bottom: 20),
                    children: [
                      if (playlists.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                          child: Text(
                            _t('No playlists yet. Create one and add tracks from a track menu.'),
                            style: const TextStyle(color: Colors.white, fontSize: 12),
                          ),
                        ),
                      for (final playlist in playlists)
                        ListTile(
                          dense: true,
                          leading: Icon(Icons.queue_music_rounded, color: _settings.accent),
                          title: Text('${playlist['name']}'),
                          subtitle: Text(
                            '${(playlist['ids'] as List).length} ${_t('tracks')}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          onTap: () async {
                            await _openPlaylistDetail('${playlist['name']}');
                            if (mounted) setSheet(() {});
                          },
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: _t('Play all'),
                                icon: const Icon(Icons.play_arrow_rounded, size: 20),
                                onPressed: () {
                                  final tracks = _playlistTracks(playlist);
                                  if (tracks.isEmpty) {
                                    _reportError(_t('Playlist is empty or its tracks are gone.'));
                                    return;
                                  }
                                  Navigator.pop(sheet);
                                  _playTracks(tracks, 0);
                                },
                              ),
                              PopupMenuButton<String>(
                                icon: const Icon(Icons.more_vert_rounded, size: 18),
                                onSelected: (action) async {
                                  final list = _playlistList();
                                  final i = list.indexWhere((p) => p['name'] == playlist['name']);
                                  if (i < 0) return;
                                  if (action == 'rename') {
                                    final name = await _askName(
                                      _t('Rename playlist'),
                                      initial: '${playlist['name']}',
                                    );
                                    if (name == null || !mounted) return;
                                    list[i] = {'name': name, 'ids': list[i]['ids']};
                                  } else if (action == 'delete') {
                                    final ok = await _confirm(_t('Delete playlist?'));
                                    if (!ok || !mounted) return;
                                    list.removeAt(i);
                                  }
                                  _savePlaylists(list);
                                  setSheet(() {});
                                },
                                itemBuilder: (_) => [
                                  PopupMenuItem(value: 'rename', child: Text(_t('Rename'))),
                                  PopupMenuItem(value: 'delete', child: Text(_t('Delete'))),
                                ],
                              ),
                            ],
                          ),
                        ),
                      const Divider(height: 18, color: Colors.white12),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 0, 8, 2),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                _t('SAVED QUEUES'),
                                style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.2),
                              ),
                            ),
                            IconButton(
                              tooltip: _t('Save queue as'),
                              onPressed: saveCurrentQueue,
                              icon: const Icon(Icons.bookmark_add_outlined, size: 20),
                            ),
                          ],
                        ),
                      ),
                      if (queues.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                          child: Text(
                            _t('Save the current queue to come back to it later.'),
                            style: const TextStyle(color: Colors.white, fontSize: 12),
                          ),
                        ),
                      for (final queue in queues)
                        ListTile(
                          dense: true,
                          leading: const Icon(Icons.bookmarks_outlined),
                          title: Text('${queue['name']}'),
                          subtitle: Text(
                            '${(queue['tracks'] as List).length} ${_t('tracks')}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          onTap: () {
                            final tracks = (queue['tracks'] as List).cast<Map<String, dynamic>>();
                            if (tracks.isEmpty) return;
                            Navigator.pop(sheet);
                            _playTracksRaw(tracks);
                          },
                          trailing: PopupMenuButton<String>(
                            icon: const Icon(Icons.more_vert_rounded, size: 18),
                            onSelected: (action) async {
                              if (action == 'rename') {
                                final name = await _askName(
                                  _t('Rename'),
                                  initial: '${queue['name']}',
                                );
                                if (name == null || !mounted) return;
                                final list = _namedQueueList();
                                final i = list.indexWhere((q) => q['name'] == queue['name']);
                                if (i < 0) return;
                                list[i] = {'name': name, 'tracks': list[i]['tracks']};
                                _saveNamedQueues(list);
                              } else {
                                final ok = await _confirm(_t('Delete saved queue?'));
                                if (!ok || !mounted) return;
                                final list = _namedQueueList()
                                  ..removeWhere((q) => q['name'] == queue['name']);
                                _saveNamedQueues(list);
                              }
                              setSheet(() {});
                            },
                            itemBuilder: (_) => [
                              PopupMenuItem(value: 'rename', child: Text(_t('Rename'))),
                              PopupMenuItem(value: 'delete', child: Text(_t('Delete'))),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _openPlaylistDetail(String name) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0B0B0D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, setSheet) {
          final list = _playlistList();
          final index = list.indexWhere((p) => p['name'] == name);
          if (index < 0) return const SizedBox.shrink();
          final ids = List<String>.from(list[index]['ids'] as List);
          final byId = {for (final t in _tracks) t.id: t};
          final playable = [for (final id in ids) if (byId[id] != null) byId[id]!];
          final missing = ids.length - playable.length;
          return SizedBox(
            height: MediaQuery.of(context).size.height * 0.7,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 8, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${ids.length} ${_t('tracks')}'
                              '${missing > 0 ? ' · $missing ${_t('missing')}' : ''}',
                              style: const TextStyle(fontSize: 11, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: _t('Export M3U'),
                        onPressed: playable.isEmpty
                            ? null
                            : () async {
                                try {
                                  await _settingsChannel.invokeMethod(
                                    'shareText',
                                    _m3uText(playable),
                                  );
                                } catch (_) {}
                              },
                        icon: const Icon(Icons.ios_share_rounded, size: 18),
                      ),
                      if (playable.isNotEmpty)
                        TextButton.icon(
                          onPressed: () {
                            Navigator.pop(sheet);
                            _playTracks(playable, 0);
                          },
                          icon: const Icon(Icons.play_arrow_rounded, size: 18),
                          label: Text(_t('Play all')),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: ids.isEmpty
                      ? Center(
                          child: Text(
                            _t('Playlist is empty or its tracks are gone.'),
                            style: const TextStyle(color: Colors.white),
                          ),
                        )
                      : ReorderableListView.builder(
                          buildDefaultDragHandles: false,
                          padding: const EdgeInsets.only(bottom: 20),
                          itemCount: ids.length,
                          onReorderItem: (from, to) {
                            final updated = _playlistList();
                            final j = updated.indexWhere((p) => p['name'] == name);
                            if (j < 0) return;
                            final next = List<String>.from(updated[j]['ids'] as List);
                            if (to > from) to -= 1;
                            final item = next.removeAt(from);
                            next.insert(to.clamp(0, next.length), item);
                            updated[j] = {'name': name, 'ids': next};
                            _savePlaylists(updated);
                            setSheet(() {});
                          },
                          itemBuilder: (_, i) {
                            final id = ids[i];
                            final track = byId[id];
                            return ListTile(
                              key: ValueKey(id),
                              dense: true,
                              leading: ReorderableDragStartListener(
                                index: i,
                                child: const Icon(
                                  Icons.drag_handle_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                              title: Text(
                                track?.title ?? _t('Missing track'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: track == null ? Colors.white54 : Colors.white,
                                ),
                              ),
                              subtitle: Text(
                                track?.artist ?? id,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11),
                              ),
                              onTap: track == null
                                  ? null
                                  : () {
                                      Navigator.pop(sheet);
                                      _playTracks(playable, playable.indexOf(track));
                                    },
                              trailing: IconButton(
                                icon: const Icon(Icons.remove_circle_outline_rounded, size: 18),
                                onPressed: () {
                                  final updated = _playlistList();
                                  final j = updated.indexWhere((p) => p['name'] == name);
                                  if (j < 0) return;
                                  final next = List<String>.from(updated[j]['ids'] as List)
                                    ..remove(id);
                                  updated[j] = {'name': name, 'ids': next};
                                  _savePlaylists(updated);
                                  setSheet(() {});
                                },
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  String _size(int bytes) {
    if (bytes >= 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    if (bytes >= 1024) return '${(bytes / 1024).round()} KB';
    return '$bytes B';
  }

  Future<void> _manageCaches() async {
    Map<String, dynamic> info = {};
    try {
      info = await _settingsChannel.invokeMapMethod<String, dynamic>('getCacheInfo') ?? {};
    } catch (_) {}
    if (!mounted) return;
    final lyricsBytes = (info['lyricsBytes'] as num?)?.toInt() ?? 0;
    final lyricsCount = (info['lyricsCount'] as num?)?.toInt() ?? 0;
    final libraryBytes = (info['libraryBytes'] as num?)?.toInt() ?? 0;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: _panel,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.cleaning_services_outlined),
              title: Text(_t('Storage & cache')),
              subtitle: Text(
                '${_t('Lyrics')}: $lyricsCount · ${_size(lyricsBytes)}\n'
                '${_t('Library cache')}: ${_size(libraryBytes)}',
                style: const TextStyle(fontSize: 11),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.delete_sweep_outlined),
              title: Text(_t('Clear caches')),
              subtitle: Text(
                _t('Lyrics and library cache are rebuilt automatically.'),
                style: const TextStyle(fontSize: 11),
              ),
              onTap: () async {
                try {
                  await _settingsChannel.invokeMethod('clearCaches');
                } catch (_) {}
                if (sheet.mounted) Navigator.pop(sheet);
                await _loadLibrary(force: true);
                if (mounted) _reportError(_t('Caches cleared.'));
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _manageLibraryFolders() async {
    List<String> folders = const [];
    Future<void> reload() async {
      try {
        final rows = await _settingsChannel.invokeMethod<List<dynamic>>('getLibraryFolders') ?? [];
        folders = rows.map((e) => '$e').toList();
      } catch (_) {
        folders = const [];
      }
    }

    await reload();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: _panel,
      showDragHandle: true,
      builder: (sheet) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.folder_open_rounded),
                title: Text(_t('Music folders')),
                subtitle: Text(
                  _t('Folders scanned for local music'),
                  style: const TextStyle(fontSize: 11),
                ),
              ),
              if (folders.isEmpty)
                ListTile(
                  dense: true,
                  title: Text(_t('No folders yet'), style: const TextStyle(fontSize: 12)),
                ),
              for (final folder in folders)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.folder_outlined, size: 18),
                  title: Text(folder, style: const TextStyle(fontSize: 12)),
                  trailing: IconButton(
                    icon: const Icon(Icons.close_rounded, size: 16),
                    onPressed: () async {
                      try {
                        final rows = await _settingsChannel.invokeMethod<List<dynamic>>(
                              'removeLibraryFolder',
                              folder,
                            ) ??
                            [];
                        folders = rows.map((e) => '$e').toList();
                      } catch (_) {}
                      await _loadLibrary(force: true);
                      if (sheet.mounted) setSheetState(() {});
                    },
                  ),
                ),
              ListTile(
                dense: true,
                leading: const Icon(Icons.create_new_folder_outlined, size: 18),
                title: Text(_t('Add folder'), style: const TextStyle(fontSize: 13)),
                onTap: () async {
                  try {
                    final rows = await _settingsChannel.invokeMethod<List<dynamic>>('addLibraryFolder') ?? [];
                    folders = rows.map((e) => '$e').toList();
                  } catch (_) {}
                  await _loadLibrary(force: true);
                  if (sheet.mounted) setSheetState(() {});
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _playTracksRaw(List<Map<String, dynamic>> tracks) async {    try {
      await _playerChannel.invokeMethod('playQueue', {
        'tracks': tracks,
        'startIndex': 0,
      });
      await _refreshState();
    } catch (_) {}
  }

  Future<bool> _confirm(String message) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _panel,
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(_t('Cancel'))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(_t('Delete'))),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<List<Map<String, dynamic>>> _loadGenres() async {
    try {
      final rows = await _playerChannel.invokeMethod<List<dynamic>>('getGenres') ?? [];
      return [
        for (final row in rows)
          if (row is Map) Map<String, dynamic>.from(row),
      ];
    } catch (_) {
      return [];
    }
  }

  // -- CUE albums ---------------------------------------------------------

  List<Map<String, dynamic>> _cueAlbumList() {
    try {
      final decoded = jsonDecode(_settings.cueAlbums);
      if (decoded is List) {
        return [
          for (final row in decoded.whereType<Map>()) Map<String, dynamic>.from(row),
        ];
      }
    } catch (_) {}
    return [];
  }

  void _saveCueAlbums(List<Map<String, dynamic>> list) =>
      _updateSettings(_settings.copyWith(cueAlbums: jsonEncode(list)));

  Track _cueTrack(Track base, Map<String, dynamic> album, Map<String, dynamic> entry) {
    final start = (entry['startMs'] as num?)?.toInt() ?? 0;
    final end = (entry['endMs'] as num?)?.toInt() ?? -1;
    final duration = end > start
        ? end - start
        : (base.durationMs > start ? base.durationMs - start : 0);
    final title = '${entry['title'] ?? ''}'.trim();
    final performer = '${entry['performer'] ?? ''}'.trim();
    return Track(
      id: '${base.id}#cue=${entry['number'] ?? start}',
      title: title.isEmpty ? base.title : title,
      artist: performer.isEmpty ? base.artist : performer,
      uri: base.uri,
      durationMs: duration,
      album: '${album['name'] ?? base.album}',
      albumId: base.albumId,
      mimeType: base.mimeType,
      bitrateBps: base.bitrateBps,
      dateAdded: base.dateAdded,
      folder: base.folder,
      year: base.year,
      fileName: base.fileName,
      cueStartMs: start,
      cueEndMs: end,
    );
  }

  /// Imports .cue sheets picked by the user and matches each FILE entry to a
  /// library track by file name.
  Future<void> _importCue() async {
    List<dynamic> rows = [];
    try {
      rows = await _settingsChannel.invokeMethod<List<dynamic>>('pickCueFiles') ?? [];
    } catch (_) {}
    if (rows.isEmpty || !mounted) return;
    final byFileName = <String, Track>{};
    for (final track in _tracks) {
      final name = track.fileName.trim().toLowerCase();
      if (name.isEmpty) continue;
      byFileName.putIfAbsent(name, () => track);
      final base = name.contains('.') ? name.substring(0, name.lastIndexOf('.')) : name;
      byFileName.putIfAbsent(base, () => track);
    }
    final albums = _cueAlbumList();
    var matched = 0;
    for (final row in rows.whereType<Map>()) {
      final text = '${row['text'] ?? ''}';
      if (text.trim().isEmpty) continue;
      for (final sheet in parseCue(text)) {
        final file = sheet.fileName.split(RegExp(r'[\\/]')).last.toLowerCase();
        final base = byFileName[file] ??
            byFileName[file.contains('.') ? file.substring(0, file.lastIndexOf('.')) : file];
        if (base == null) continue;
        final name = sheet.album.trim().isEmpty
            ? (base.album.trim().isEmpty ? base.title : base.album)
            : sheet.album;
        albums.removeWhere(
          (album) => '${album['baseId']}' == base.id && '${album['fileName']}' == file,
        );
        albums.add({
          'name': name,
          'performer': sheet.performer,
          'baseId': base.id,
          'fileName': file,
          'tracks': [
            for (final track in sheet.tracks)
              {
                'number': track.number,
                'title': track.title,
                'performer': track.performer,
                'startMs': track.startMs,
                'endMs': track.endMs,
              },
          ],
        });
        matched++;
      }
    }
    if (matched == 0) {
      _reportError(_t('No CUE album matched your library files.'));
      return;
    }
    _saveCueAlbums(albums);
    _reportError('${_t('Imported')} $matched · ${albums.length}');
  }

  Future<void> _openBrowse() async {
    var mode = 0; // 0 folders, 1 years, 2 genres, 3 albums, 4 artists, 5 CUE
    final genres = await _loadGenres();
    if (!mounted) return;
    // MediaStore ids are the last segment of every track URI.
    final byMediaId = <String, Track>{
      for (final t in _tracks)
        if (t.uri.split('/').last.isNotEmpty) t.uri.split('/').last: t,
    };
    final genreGroups = <String, List<Track>>{};
    for (final genre in genres) {
      final tracks = [
        for (final id in (genre['ids'] as List? ?? const []))
          if (byMediaId['$id'] != null) byMediaId['$id']!,
      ];
      if (tracks.isNotEmpty) genreGroups['${genre['name']}'] = tracks;
    }
    // Albums keep tracks together by MediaStore album id (name otherwise).
    final albumGroups = <String, List<Track>>{};
    for (final t in _tracks) {
      final key = t.albumId > 0
          ? 'id:${t.albumId}'
          : 'name:${t.album.trim().isEmpty ? '?' : t.album.toLowerCase()}';
      albumGroups.putIfAbsent(key, () => []).add(t);
    }
    final albums = albumGroups.values.toList()
      ..sort((a, b) {
        final an = a.first.album.trim().isEmpty ? '?' : a.first.album.toLowerCase();
        final bn = b.first.album.trim().isEmpty ? '?' : b.first.album.toLowerCase();
        return an.compareTo(bn);
      });
    final artistGroups = <String, List<Track>>{};
    for (final t in _tracks) {
      artistGroups.putIfAbsent(t.artist.trim(), () => []).add(t);
    }
    final artists = artistGroups.entries.toList()
      ..sort((a, b) => a.key.toLowerCase().compareTo(b.key.toLowerCase()));
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0B0B0D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, setSheet) {
          final groups = <String, List<Track>>{};
          if (mode == 1) {
            for (final t in _tracks) {
              if (t.year > 0) groups.putIfAbsent('$t.year', () => []).add(t);
            }
          } else if (mode == 2) {
            groups.addAll(genreGroups);
          } else if (mode == 0) {
            for (final t in _tracks) {
              final folder = t.folder.trim().isEmpty ? _t('Unknown folder') : t.folder;
              groups.putIfAbsent(folder, () => []).add(t);
            }
          }
          final entries = groups.entries.toList()
            ..sort((a, b) => mode == 1
                ? b.key.compareTo(a.key)
                : a.key.toLowerCase().compareTo(b.key.toLowerCase()));
          Widget emptyState() => Center(
            child: Text(
              _t('Nothing here yet.'),
              style: const TextStyle(color: Colors.white),
            ),
          );
          Widget albumGrid() => albums.isEmpty
              ? emptyState()
              : GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: MediaQuery.sizeOf(context).width >= 600 ? 5 : 3,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.75,
                  ),
                  itemCount: albums.length,
                  itemBuilder: (_, i) {
                    final tracks = albums[i];
                    final first = tracks.first;
                    final name = first.album.trim().isEmpty ? _t('Unknown album') : first.album;
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        Navigator.pop(sheet);
                        _openSmartList(name, tracks);
                      },
                      onLongPress: () {
                        Navigator.pop(sheet);
                        _playTracks(tracks, 0);
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                final size = min(constraints.maxWidth, constraints.maxHeight);
                                return Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: _Artwork(albumId: first.albumId, size: size, art: _albumArt),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                          Text(
                            '${tracks.length} ${_t('tracks')}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 10, color: Colors.white),
                          ),
                        ],
                      ),
                    );
                  },
                );
          Widget artistList() => artists.isEmpty
              ? emptyState()
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 20),
                  itemCount: artists.length,
                  itemBuilder: (_, i) {
                    final entry = artists[i];
                    final name = entry.key.trim().isEmpty ? _t('Unknown artist') : entry.key;
                    final albumCount = {
                      for (final t in entry.value)
                        t.albumId > 0 ? 'id:${t.albumId}' : 'name:${t.album}',
                    }.length;
                    return ListTile(
                      dense: true,
                      leading: CircleAvatar(
                        radius: 15,
                        backgroundColor: _settings.accent.withValues(alpha: .16),
                        child: Text(
                          name.substring(0, 1).toUpperCase(),
                          style: TextStyle(
                            fontSize: 12,
                            color: _settings.accent,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(
                        '${entry.value.length} ${_t('tracks')} · $albumCount ${_t('Albums')}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11),
                      ),
                      onTap: () {
                        Navigator.pop(sheet);
                        _openSmartList(name, entry.value);
                      },
                      trailing: IconButton(
                        icon: const Icon(Icons.play_arrow_rounded),
                        onPressed: () {
                          Navigator.pop(sheet);
                          _playTracks(entry.value, 0);
                        },
                      ),
                    );
                  },
                );
          Widget cueList() {
            final cueAlbums = _cueAlbumList();
            final byTrackId = {for (final t in _tracks) t.id: t};
            return cueAlbums.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Text(
                        _t('No CUE albums yet. Import a .cue file next to its audio file.'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 20),
                    itemCount: cueAlbums.length,
                    itemBuilder: (_, i) {
                      final album = cueAlbums[i];
                      final base = byTrackId['${album['baseId']}'];
                      final tracks = base == null
                          ? <Track>[]
                          : [
                              for (final entry in (album['tracks'] as List? ?? const []))
                                if (entry is Map)
                                  _cueTrack(base, album, Map<String, dynamic>.from(entry)),
                            ];
                      final performer = '${album['performer'] ?? ''}'.trim();
                      return ListTile(
                        dense: true,
                        leading: base == null
                            ? const Icon(Icons.error_outline_rounded)
                            : _Artwork(albumId: base.albumId, size: 36, art: _albumArt),
                        title: Text(
                          '${album['name'] ?? ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${performer.isEmpty ? '' : '$performer · '}'
                          '${tracks.length} ${_t('tracks')}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11),
                        ),
                        onTap: tracks.isEmpty
                            ? null
                            : () {
                                Navigator.pop(sheet);
                                _openSmartList('${album['name']}', tracks);
                              },
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.play_arrow_rounded),
                              onPressed: tracks.isEmpty
                                  ? null
                                  : () {
                                      Navigator.pop(sheet);
                                      _playTracks(tracks, 0);
                                    },
                            ),
                            IconButton(
                              icon: const Icon(Icons.close_rounded, size: 16),
                              onPressed: () {
                                final list = _cueAlbumList()..removeAt(i);
                                _saveCueAlbums(list);
                                setSheet(() {});
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  );
          }
          return SizedBox(
            height: MediaQuery.of(context).size.height * 0.7,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _t('BROWSE'),
                          style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.2),
                        ),
                      ),
                      if (mode == 5)
                        IconButton(
                          tooltip: _t('Import CUE'),
                          onPressed: () async {
                            await _importCue();
                            if (mounted) setSheet(() {});
                          },
                          icon: const Icon(Icons.playlist_add_rounded, size: 20),
                        ),
                    ],
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: SegmentedButton<int>(
                    segments: [
                      ButtonSegment(value: 0, label: Text(_t('Folders'))),
                      ButtonSegment(value: 1, label: Text(_t('Years'))),
                      ButtonSegment(value: 2, label: Text(_t('Genres'))),
                      ButtonSegment(value: 3, label: Text(_t('Albums'))),
                      ButtonSegment(value: 4, label: Text(_t('Artists'))),
                      ButtonSegment(value: 5, label: Text(_t('CUE'))),
                    ],
                    selected: {mode},
                    style: SegmentedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      selectedBackgroundColor: _settings.accent.withValues(alpha: .22),
                    ),
                    onSelectionChanged: (v) => setSheet(() => mode = v.first),
                  ),
                ),
                const SizedBox(height: 4),
                Expanded(
                  child: mode == 5
                      ? cueList()
                      : mode == 3
                      ? albumGrid()
                      : mode == 4
                      ? artistList()
                      : entries.isEmpty
                      ? Center(
                          child: Text(
                            _t('Nothing here yet.'),
                            style: const TextStyle(color: Colors.white),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.only(bottom: 20),
                          itemCount: entries.length,
                          itemBuilder: (_, i) {
                            final entry = entries[i];
                            final label = mode == 0
                                ? (entry.key.split('/').last.isEmpty
                                    ? entry.key
                                    : entry.key.split('/').last)
                                : entry.key;
                            final parent = mode != 0 || !entry.key.contains('/')
                                ? ''
                                : entry.key.substring(0, entry.key.lastIndexOf('/'));
                            return ListTile(
                              dense: true,
                              leading: Icon(
                                mode == 1
                                    ? Icons.calendar_month_rounded
                                    : mode == 2
                                    ? Icons.category_rounded
                                    : Icons.folder_rounded,
                                color: _settings.accent,
                              ),
                              title: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
                              subtitle: Text(
                                parent.isEmpty
                                    ? '${entry.value.length} ${_t('tracks')}'
                                    : '$parent · ${entry.value.length} ${_t('tracks')}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11),
                              ),
                              onTap: () {
                                Navigator.pop(sheet);
                                _openSmartList(label, entry.value);
                              },
                              trailing: IconButton(
                                icon: const Icon(Icons.play_arrow_rounded),
                                onPressed: () {
                                  Navigator.pop(sheet);
                                  _playTracks(entry.value, 0);
                                },
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _openRecap() async {
    final counts = _playCounts;
    final totalPlays = counts.values.fold<int>(0, (sum, v) => sum + v);
    final listenedMs = _listenedMs;
    final byId = {for (final t in _tracks) t.id: t};
    final artists = <String, int>{};
    final albums = <String, int>{};
    for (final entry in counts.entries) {
      final track = byId[entry.key];
      if (track == null) continue;
      artists.update(track.artist, (v) => v + entry.value, ifAbsent: () => entry.value);
      if (track.album.trim().isNotEmpty) {
        albums.update(track.album, (v) => v + entry.value, ifAbsent: () => entry.value);
      }
    }
    List<MapEntry<String, int>> top(Map<String, int> map) =>
        (map.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(5).toList();
    final topTracks = (counts.entries.where((e) => byId.containsKey(e.key)).toList()
          ..sort((a, b) => b.value.compareTo(a.value)))
        .take(5)
        .toList();
    final hours = <int, int>{};
    for (final row in _recent) {
      final at = (row['at'] as num?)?.toInt() ?? 0;
      if (at <= 0) continue;
      final hour = DateTime.fromMillisecondsSinceEpoch(at).hour;
      hours.update(hour, (v) => v + 1, ifAbsent: () => 1);
    }
    final topHour = hours.entries.isEmpty
        ? null
        : hours.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
    final today = DateTime.now();
    final onThisDay = _recent.where((row) {
      final at = (row['at'] as num?)?.toInt() ?? 0;
      if (at <= 0) return false;
      final d = DateTime.fromMillisecondsSinceEpoch(at);
      return d.month == today.month && d.day == today.day && d.year < today.year;
    }).toList();
    final days = <String, int>{};
    for (var i = 13; i >= 0; i--) {
      final d = today.subtract(Duration(days: i));
      final key = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      days[key] = _dailyPlays[key] ?? 0;
    }
    final maxDay = days.values.fold<int>(1, (m, v) => v > m ? v : m);
    final years = <String, int>{};
    for (final entry in _dailyPlays.entries) {
      final year = entry.key.length >= 4 ? entry.key.substring(0, 4) : entry.key;
      years.update(year, (v) => v + entry.value, ifAbsent: () => entry.value);
    }
    final yearRows = years.entries.toList()..sort((a, b) => b.key.compareTo(a.key));
    final libraryShare = _tracks.isEmpty ? 0.0 : counts.length / _tracks.length;
    final achievements = <MapEntry<String, bool>>[
      MapEntry(_t('First play'), totalPlays > 0),
      MapEntry(_t('100 plays'), totalPlays >= 100),
      MapEntry(_t('500 plays'), totalPlays >= 500),
      MapEntry(_t('One hour'), listenedMs >= 3600000),
      MapEntry(_t('10 hours'), listenedMs >= 36000000),
      MapEntry(_t('10 artists'), artists.length >= 10),
      MapEntry(_t('Half the library'), libraryShare >= 0.5),
      MapEntry(_t('Night owl'), topHour != null && (topHour >= 22 || topHour < 5)),
    ];
    final accent = _settings.accent;
    Widget section(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(2, 14, 2, 6),
      child: Text(
        title,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: accent, letterSpacing: 1.1),
      ),
    );
    Widget statRow(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
          Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        ],
      ),
    );
    Widget ranked(String title, List<MapEntry<String, int>> rows) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < rows.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                SizedBox(
                  width: 18,
                  child: Text(
                    '${i + 1}',
                    style: TextStyle(fontSize: 12, color: accent, fontWeight: FontWeight.w800),
                  ),
                ),
                Expanded(
                  child: Text(title == 'tracks' ? (byId[rows[i].key]?.title ?? rows[i].key) : rows[i].key,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                ),
                Text('${rows[i].value}', style: const TextStyle(fontSize: 12, color: Colors.white)),
              ],
            ),
          ),
      ],
    );
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0B0B0D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheet) => SizedBox(
        height: MediaQuery.of(context).size.height * 0.8,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
          children: [
            Row(
              children: [
                Icon(Icons.insights_rounded, color: accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _t('LISTENING RECAP'),
                    style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.2),
                  ),
                ),
                IconButton(
                  tooltip: _t('Clear history'),
                  onPressed: () async {
                    final ok = await _confirm(_t('Clear listening history?'));
                    if (!ok || !mounted) return;
                    try {
                      await _playerChannel.invokeMethod('clearHistory');
                    } catch (_) {}
                    await _refreshHistory();
                    if (sheet.mounted) Navigator.pop(sheet);
                    if (mounted) _openRecap();
                  },
                  icon: const Icon(Icons.delete_outline_rounded, size: 20),
                ),
              ],
            ),
            section(_t('OVERVIEW')),
            statRow(_t('Total plays'), '$totalPlays'),
            statRow(_t('Tracks played'), '${counts.length} / ${_tracks.length}'),
            statRow(_t('Listening time'), _duration(listenedMs)),
            if (topHour != null) statRow(_t('Favorite hour'), '${topHour.toString().padLeft(2, '0')}:00'),
            if (yearRows.isNotEmpty) ...[
              section(_t('BY YEAR')),
              for (final row in yearRows) statRow(row.key, '${row.value}'),
            ],
            section(_t('ACHIEVEMENTS')),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final achievement in achievements)
                  Chip(
                    avatar: Icon(
                      achievement.value ? Icons.check_circle_rounded : Icons.lock_outline_rounded,
                      size: 15,
                      color: achievement.value ? accent : Colors.white,
                    ),
                    label: Text(
                      achievement.key,
                      style: TextStyle(
                        fontSize: 11,
                        color: achievement.value ? Colors.white : Colors.white70,
                      ),
                    ),
                    backgroundColor: achievement.value
                        ? accent.withValues(alpha: .18)
                        : Colors.white10,
                    side: BorderSide.none,
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            if (onThisDay.isNotEmpty) ...[
              section(_t('ON THIS DAY')),
              for (final row in onThisDay)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    '${row['title'] ?? ''} · ${DateTime.fromMillisecondsSinceEpoch((row['at'] as num).toInt()).year}',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
            ],
            section(_t('LAST 14 DAYS')),
            SizedBox(
              height: 56,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final entry in days.entries)
                    Expanded(
                      child: Tooltip(
                        message: '${entry.key} · ${entry.value}',
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          height: 8 + 44 * (entry.value / maxDay),
                          decoration: BoxDecoration(
                            color: entry.value == 0 ? Colors.white12 : accent.withValues(alpha: .8),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (topTracks.isNotEmpty) ...[
              section(_t('TOP TRACKS')),
              ranked('tracks', [for (final e in topTracks) MapEntry(e.key, e.value)]),
            ],
            if (artists.isNotEmpty) ...[
              section(_t('TOP ARTISTS')),
              ranked('artists', top(artists)),
            ],
            if (albums.isNotEmpty) ...[
              section(_t('TOP ALBUMS')),
              ranked('albums', top(albums)),
            ],
          ],
        ),
      ),
    );
  }

  String _duration(int milliseconds) {
    final d = Duration(milliseconds: milliseconds.clamp(0, 1 << 31).toInt());
    if (d.inHours > 0) return '${d.inHours} h ${d.inMinutes % 60} min';
    if (d.inMinutes > 0) return '${d.inMinutes} min';
    return '${d.inSeconds} s';
  }

  // -- audiobook memory ----------------------------------------------------

  Map<String, int> _bookMap() {
    final map = <String, int>{};
    try {
      final decoded = jsonDecode(_settings.bookPositions);
      if (decoded is Map) {
        map.addAll(decoded.map((k, v) => MapEntry('$k', (v as num?)?.toInt() ?? 0)));
      }
    } catch (_) {}
    map.addAll(_bookPositionsLive);
    return map;
  }

  void _persistBookPositions() {
    final map = _bookMap();
    _updateSettings(_settings.copyWith(bookPositions: jsonEncode(map)));
  }

  Future<void> _restoreBookPosition(String trackId) async {
    if (trackId.isEmpty) return;
    final saved = _bookMap()[trackId] ?? 0;
    final current = (_state['positionMs'] as num?)?.toInt() ?? 0;
    if (saved <= 5000 || current > 3000) return;
    try {
      await _playerChannel.invokeMethod('seekTo', saved);
      _reportError('${_t('Resumed at')} ${_time(saved)}');
    } catch (_) {}
  }

  Future<Uint8List?> _albumArt(int albumId) {
    final override = _coverOverrideMap()['$albumId'];
    final key = '$albumId:${override ?? ''}';
    final existing = _artCache[key];
    if (existing != null) return existing;
    if (_artCache.length > 80) _artCache.clear();
    final future = () async {
      if (albumId <= 0) return null;
      if (override != null) {
        try {
          return await File(override).readAsBytes();
        } catch (_) {}
      }
      try {
        return await _playerChannel.invokeMethod<Uint8List>(
          'getAlbumArt',
          {'albumId': albumId},
        );
      } catch (_) {
        return null;
      }
    }();
    _artCache[key] = future;
    return future;
  }

  // -- derived -------------------------------------------------------------

  String _time(int milliseconds) {
    final d = Duration(milliseconds: milliseconds.clamp(0, 1 << 31).toInt());
    return '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
  }

  Track? get _current {
    final id = '${_state['trackId'] ?? ''}';
    if (id.isEmpty) return null;
    for (final t in _tracks) {
      if (t.id == id) return t;
    }
    // Restored queue or a file opened from outside: the library may not
    // contain it yet. Show what the playback service reports instead of
    // pretending nothing is playing.
    final title = '${_state['title'] ?? ''}';
    final artist = '${_state['artist'] ?? ''}';
    if (title.isEmpty && artist.isEmpty) return null;
    return Track(
      id: id,
      title: title,
      artist: artist,
      uri: id,
      durationMs: (_state['durationMs'] as num?)?.toInt() ?? 0,
    );
  }

  Set<String> get _recentIds => _recent.map((e) => '${e['id']}').toSet();

  int get _advActive =>
      (_advDuration > 0 ? 1 : 0) +
      (_advFormat.isNotEmpty ? 1 : 0) +
      (_advBitrate > 0 ? 1 : 0) +
      (_advYear > 0 ? 1 : 0);

  static String _formatLabel(String mime) {
    final m = mime.toLowerCase();
    if (m.contains('mpeg') || m.contains('mp3')) return 'MP3';
    if (m.contains('flac')) return 'FLAC';
    if (m.contains('opus')) return 'Opus';
    if (m.contains('ogg') || m.contains('vorbis')) return 'OGG';
    if (m.contains('wav')) return 'WAV';
    if (m.contains('aac') || m.contains('mp4a') || m.contains('m4a')) return 'AAC';
    if (m.isEmpty) return 'Other';
    return 'Other';
  }

  bool _matchesAdvanced(Track t) {
    final ms = t.durationMs;
    switch (_advDuration) {
      case 1:
        if (ms >= 120000) return false;
        break;
      case 2:
        if (ms < 120000 || ms >= 300000) return false;
        break;
      case 3:
        if (ms < 300000 || ms >= 600000) return false;
        break;
      case 4:
        if (ms < 600000) return false;
        break;
    }
    if (_advFormat.isNotEmpty && _formatLabel(t.mimeType) != _advFormat) return false;
    final bps = t.bitrateBps;
    switch (_advBitrate) {
      case 1:
        if (bps >= 128000) return false;
        break;
      case 2:
        if (bps < 128000 || bps >= 256000) return false;
        break;
      case 3:
        if (bps < 256000 || bps >= 320000) return false;
        break;
      case 4:
        if (bps < 320000) return false;
        break;
    }
    final year = t.year;
    switch (_advYear) {
      case 1:
        if (year == 0 || year >= 1990) return false;
        break;
      case 2:
        if (year < 1990 || year >= 2010) return false;
        break;
      case 3:
        if (year < 2010 || year >= 2020) return false;
        break;
      case 4:
        if (year < 2020) return false;
        break;
    }
    return true;
  }

  List<Track> get _visible {
    final q = _search.text.trim().toLowerCase();
    final list = _tracks.where((t) {
      if (_filter == 1 && !_favorites.contains(t.id)) return false;
      if (_filter == 2 && !_recentIds.contains(t.id)) return false;
      if (_filter == 3 && (_playCounts[t.id] ?? 0) == 0) return false;
      if (!_matchesAdvanced(t)) return false;
      if (q.isEmpty) return true;
      return t.title.toLowerCase().contains(q) ||
          t.artist.toLowerCase().contains(q) ||
          t.album.toLowerCase().contains(q);
    }).toList();
    if (_filter == 2) {
      final order = {for (var i = 0; i < _recent.length; i++) '${_recent[i]['id']}': i};
      list.sort((a, b) => (order[a.id] ?? 1 << 30).compareTo(order[b.id] ?? 1 << 30));
      return list;
    }
    if (_filter == 3) {
      list.sort((a, b) => (_playCounts[b.id] ?? 0).compareTo(_playCounts[a.id] ?? 0));
      return list;
    }
    switch (_settings.sortMode) {
      case 1:
        list.sort((a, b) => a.artist.toLowerCase().compareTo(b.artist.toLowerCase()));
        break;
      case 2:
        list.sort((a, b) => a.album.toLowerCase().compareTo(b.album.toLowerCase()));
        break;
      case 3:
        list.sort((a, b) => b.durationMs.compareTo(a.durationMs));
        break;
      case 4:
        list.sort((a, b) => b.dateAdded.compareTo(a.dateAdded));
        break;
      case 5:
        final ratings = _ratingMap();
        list.sort((a, b) => (ratings[b.id] ?? 0).compareTo(ratings[a.id] ?? 0));
        break;
      case 6:
        list.sort((a, b) => (_playCounts[b.id] ?? 0).compareTo(_playCounts[a.id] ?? 0));
        break;
      case 7:
        final order = {for (var i = 0; i < _recent.length; i++) '${_recent[i]['id']}': i};
        list.sort((a, b) => (order[a.id] ?? 1 << 30).compareTo(order[b.id] ?? 1 << 30));
        break;
      default:
        list.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    }
    return list;
  }

  Future<void> _openAdvancedSearch() async {
    var duration = _advDuration;
    var format = _advFormat;
    var bitrate = _advBitrate;
    var year = _advYear;
    final formats = <String>{for (final t in _tracks) _formatLabel(t.mimeType)}.toList()..sort();
    final applied = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _panel,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          Widget group(String title, List<Widget> chips) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white),
                ),
                const SizedBox(height: 5),
                Wrap(spacing: 6, runSpacing: 6, children: chips),
              ],
            ),
          );
          Widget chip(String label, bool selected, VoidCallback onTap) => ChoiceChip(
            label: Text(label),
            selected: selected,
            selectedColor: _settings.accent.withValues(alpha: .25),
            visualDensity: VisualDensity.compact,
            onSelected: (_) => onTap(),
          );
          void clearAll() => setSheet(() {
            duration = 0;
            format = '';
            bitrate = 0;
            year = 0;
          });
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _t('Advanced search'),
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      _t('Narrows the track list below.'),
                      style: const TextStyle(fontSize: 11, color: Colors.white),
                    ),
                    const SizedBox(height: 12),
                    group(_t('Duration'), [
                      chip(_t('Any'), duration == 0, () => setSheet(() => duration = 0)),
                      chip(_t('Under 2 min'), duration == 1, () => setSheet(() => duration = 1)),
                      chip('2–5 ${_t('min')}', duration == 2, () => setSheet(() => duration = 2)),
                      chip('5–10 ${_t('min')}', duration == 3, () => setSheet(() => duration = 3)),
                      chip('${_t('Over')} 10 ${_t('min')}', duration == 4, () => setSheet(() => duration = 4)),
                    ]),
                    group(_t('Format'), [
                      chip(_t('Any'), format.isEmpty, () => setSheet(() => format = '')),
                      for (final f in formats)
                        chip(f, format == f, () => setSheet(() => format = f)),
                    ]),
                    group(_t('Bitrate'), [
                      chip(_t('Any'), bitrate == 0, () => setSheet(() => bitrate = 0)),
                      chip('< 128 kbps', bitrate == 1, () => setSheet(() => bitrate = 1)),
                      chip('128–256 kbps', bitrate == 2, () => setSheet(() => bitrate = 2)),
                      chip('256–320 kbps', bitrate == 3, () => setSheet(() => bitrate = 3)),
                      chip('> 320 kbps', bitrate == 4, () => setSheet(() => bitrate = 4)),
                    ]),
                    group(_t('Year'), [
                      chip(_t('Any'), year == 0, () => setSheet(() => year = 0)),
                      chip('${_t('Before')} 1990', year == 1, () => setSheet(() => year = 1)),
                      chip('1990–2009', year == 2, () => setSheet(() => year = 2)),
                      chip('2010–2019', year == 3, () => setSheet(() => year = 3)),
                      chip('2020+', year == 4, () => setSheet(() => year = 4)),
                    ]),
                    Row(
                      children: [
                        TextButton(
                          onPressed: clearAll,
                          child: Text(_t('Clear filters')),
                        ),
                        const Spacer(),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: Text(_t('Apply')),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    if (applied != true || !mounted) return;
    setState(() {
      _advDuration = duration;
      _advFormat = format;
      _advBitrate = bitrate;
      _advYear = year;
    });
  }

  static const _sortNames = ['Title', 'Artist', 'Album', 'Longest', 'Newest', 'Rating', 'Most played', 'Recent first'];
  // Verified public streams (tap to play; no FM frequencies involved).
  static const _radioPresets = <String, String>{
    'القرآن - الشارقة': 'https://l3.itworkscdn.net/smcquranlive/quranradiolive/icecast.audio',
    'القرآن - زينو': 'https://stream.zeno.fm/pyc8kax6f2zuv',
  };

  static const _themePresets = <String, List<double>>{
    'OLED Black': [0, 0, 1],
    'Crimson': [0, .45, 0],
    'Scarlet': [1, .55, 0],
    'Ember': [2, .4, 0],
    'Midnight': [6, .3, 0],
    'Ocean': [13, .35, 0],
    'Emerald': [8, .3, 0],
    'Violet': [5, .42, 0],
    'Amber': [7, .35, 0],
    'Mono': [17, .18, 1],
  };

  // -- build ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final playing = _state['isPlaying'] == true;
    final current = _current;
    final accent = _settings.accent;
    final desktop = _isDesktop;
    return AppBackground(
      settings: _settings,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: desktop
            ? null
            : AppBar(
          backgroundColor: Colors.transparent,
          titleSpacing: 20,
          title: Row(
            children: [
              _Logo(size: 30, glow: _state['isPlaying'] == true),
              const SizedBox(width: 11),
              Text(
                'A',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2,
                  fontSize: 20,
                ),
              ),
              const Spacer(),
              if (_state['isPlaying'] == true)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: _PulseDot(color: accent),
                ),
              IconButton(
                onPressed: () => _loadLibrary(force: true),
                icon: const Icon(Icons.refresh_rounded),
                tooltip: _t('Rescan library'),
              ),
            ],
          ),
        ),
        body: SafeArea(
          child: desktop
              ? _desktopShell()
              : _withTvShell(
            Column(
            children: [
              if (current != null && _tab != 1) _island(current, playing),
              _updateStrip(),
              Expanded(
                // Only the visible tab is built: less RAM and no offstage
                // rebuilds on every player tick.
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, .035),
                        end: Offset.zero,
                      ).animate(
                        CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
                      ),
                      child: child,
                    ),
                  ),
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      // Battery saver turns off continuous decorative animations.
                      disableAnimations: _effectiveProfile == 0,
                    ),
                    child: KeyedSubtree(
                      key: ValueKey(_tab),
                      child: switch (_tab) {
                        0 => _libraryView(),
                        1 => _nowPlayingView(current, playing),
                        2 => _soundView(),
                        _ => _settingsView(),
                      },
                    ),
                  ),
                ),
              ),
              if (current != null) _miniPlayer(current, playing),
            ],
          ),
          ),
        ),
        bottomNavigationBar: (desktop || _focusMode || (_tvOverride ?? _isTv) || _wideLayout) ? null : NavigationBar(
          height: 66,
          backgroundColor: Colors.black,
          indicatorColor: accent.withValues(alpha: .16),
          selectedIndex: _tab,
          onDestinationSelected: (i) {
            HapticFeedback.selectionClick();
            if (i == 4) {
              _openOnlineSearch();
              return;
            }
            setState(() => _tab = i);
            if (i == 2) { _refreshDsp(); _detectOutput(); }
          },
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.library_music_outlined),
              selectedIcon: const Icon(Icons.library_music),
              label: _t('Library'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.album_outlined),
              selectedIcon: const Icon(Icons.album),
              label: _t('Playing'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.graphic_eq_outlined),
              selectedIcon: const Icon(Icons.graphic_eq),
              label: _t('Sound'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.tune_outlined),
              selectedIcon: const Icon(Icons.tune),
              label: _t('Settings'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.travel_explore_rounded),
              label: _t('Online'),
            ),
          ],
        ),
      ),
    );
  }

  // -- TV shell ------------------------------------------------------------

  Widget _withTvShell(Widget content) {
    if (_focusMode) return content;
    // Wide screens (tablets) get the same side rail as TV, keeping the list clear.
    final isTv = (_tvOverride ?? _isTv) || _wideLayout;
    if (!isTv) return content;
    final accent = _settings.accent;
    return Shortcuts(
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.space): _TogglePlayIntent(),
        SingleActivator(LogicalKeyboardKey.mediaPlayPause): _TogglePlayIntent(),
        SingleActivator(LogicalKeyboardKey.mediaTrackNext): _NextIntent(),
        SingleActivator(LogicalKeyboardKey.mediaTrackPrevious): _PreviousIntent(),
        SingleActivator(LogicalKeyboardKey.arrowRight): _SeekIntent(10000),
        SingleActivator(LogicalKeyboardKey.arrowLeft): _SeekIntent(-10000),
      },
      child: Actions(
        actions: {
          _TogglePlayIntent: CallbackAction<_TogglePlayIntent>(
            onInvoke: (_) {
              _control('togglePlay');
              return null;
            },
          ),
          _NextIntent: CallbackAction<_NextIntent>(
            onInvoke: (_) {
              _control('next');
              return null;
            },
          ),
          _PreviousIntent: CallbackAction<_PreviousIntent>(
            onInvoke: (_) {
              _control('previous');
              return null;
            },
          ),
          _SeekIntent: CallbackAction<_SeekIntent>(
            onInvoke: (intent) {
              final position = (_state['positionMs'] as num?)?.toInt() ?? 0;
              _control('seekTo', max(0, position + intent.deltaMs));
              return null;
            },
          ),
        },
        child: Focus(
          autofocus: true,
          child: Row(
            children: [
              NavigationRail(
                extended: true,
                backgroundColor: Colors.black,
                selectedIndex: _tab,
                indicatorColor: accent.withValues(alpha: .18),
                leading: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Row(
                    children: [
                      const _Logo(size: 34),
                      const SizedBox(width: 10),
                      const Text(
                        'A',
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: 2),
                      ),
                    ],
                  ),
                ),
                onDestinationSelected: (i) {
                  HapticFeedback.selectionClick();
                  if (i == 4) {
                    _openOnlineSearch();
                    return;
                  }
                  setState(() => _tab = i);
                  if (i == 2) { _refreshDsp(); _detectOutput(); }
                },
                destinations: [
                  NavigationRailDestination(
                    icon: const Icon(Icons.library_music_outlined),
                    selectedIcon: const Icon(Icons.library_music),
                    label: Text(_t('Library')),
                  ),
                  NavigationRailDestination(
                    icon: const Icon(Icons.album_outlined),
                    selectedIcon: const Icon(Icons.album),
                    label: Text(_t('Playing')),
                  ),
                  NavigationRailDestination(
                    icon: const Icon(Icons.graphic_eq_outlined),
                    selectedIcon: const Icon(Icons.graphic_eq),
                    label: Text(_t('Sound')),
                  ),
                  NavigationRailDestination(
                    icon: const Icon(Icons.tune_outlined),
                    selectedIcon: const Icon(Icons.tune),
                    label: Text(_t('Settings')),
                  ),
                  NavigationRailDestination(
                    icon: const Icon(Icons.travel_explore_rounded),
                    label: Text(_t('Online')),
                  ),
                ],
              ),
              const VerticalDivider(width: 1, color: Colors.white12),
              Expanded(
                child: MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: const TextScaler.linear(1.12),
                  ),
                  child: content,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // -- desktop shell --------------------------------------------------------

  Widget _desktopShell() {
    if (_focusMode) {
      return Stack(
        children: [
          Positioned.fill(child: _desktopCenter()),
          Positioned(
            top: 6,
            right: 6,
            child: IconButton(
              tooltip: _t('Show controls'),
              onPressed: () => setState(() => _focusMode = false),
              icon: const Icon(Icons.visibility_outlined),
            ),
          ),
        ],
      );
    }
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyK, control: true):
            _openCommandPalette,
        const SingleActivator(LogicalKeyboardKey.space, control: true): () =>
            _control('togglePlay'),
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): () =>
            _desktopSearchFocus.requestFocus(),
        const SingleActivator(LogicalKeyboardKey.keyO, control: true):
            _openBrowse,
        const SingleActivator(LogicalKeyboardKey.comma, control: true): () =>
            setState(() => _tab = 3),
        const SingleActivator(LogicalKeyboardKey.f5): () =>
            _loadLibrary(force: true),
      },
      child: DesktopShell(
        menuBar: _desktopMenuBar(),
        toolbar: _desktopToolbar(),
        left: _desktopLeftOpen ? _desktopSourcesPanel() : null,
        right: _desktopRightOpen ? _desktopSidePanel() : null,
        body: _desktopCenter(),
        statusBar: _desktopStatusBar(),
      ),
    );
  }

  Widget _desktopCenter() {
    final content = switch (_tab) {
      0 => _desktopLibraryView(),
      1 => _nowPlayingView(_current, _state['isPlaying'] == true),
      2 => _soundView(),
      _ => _settingsView(),
    };
    return Column(
      children: [
        _updateStrip(),
        Expanded(child: content),
      ],
    );
  }

  Widget _desktopMenuBar() {
    return DesktopMenuBar(
      accent: _settings.accent,
      menus: [
        DesktopMenu(
          label: _t('File'),
          entries: [
            DesktopMenuEntry(
              label: _t('Browse files'),
              icon: Icons.folder_open_rounded,
              shortcut: 'Ctrl+O',
              onSelected: _openBrowse,
            ),
            DesktopMenuEntry(
              label: _t('Import M3U'),
              icon: Icons.playlist_add_rounded,
              onSelected: _importM3u,
            ),
            DesktopMenuEntry(
              label: _t('Export M3U'),
              icon: Icons.playlist_play_rounded,
              onSelected: _exportM3u,
            ),
            const DesktopMenuEntry.separator(),
            DesktopMenuEntry(
              label: _t('Export backup'),
              icon: Icons.backup_outlined,
              onSelected: _exportBackup,
            ),
            DesktopMenuEntry(
              label: _t('Import backup'),
              icon: Icons.restore_rounded,
              onSelected: _importBackup,
            ),
            const DesktopMenuEntry.separator(),
            DesktopMenuEntry(
              label: _t('Settings'),
              icon: Icons.tune_rounded,
              shortcut: 'Ctrl+,',
              onSelected: () => setState(() => _tab = 3),
            ),
          ],
        ),
        DesktopMenu(
          label: _t('Playback'),
          entries: [
            DesktopMenuEntry(
              label: _t('Play / Pause'),
              icon: Icons.play_arrow_rounded,
              shortcut: 'Ctrl+Space',
              onSelected: () => _control('togglePlay'),
            ),
            DesktopMenuEntry(
              label: _t('Next'),
              icon: Icons.skip_next_rounded,
              onSelected: () => _control('next'),
            ),
            DesktopMenuEntry(
              label: _t('Previous'),
              icon: Icons.skip_previous_rounded,
              onSelected: () => _control('previous'),
            ),
            DesktopMenuEntry(
              label: _t('Stop'),
              icon: Icons.stop_rounded,
              onSelected: () => _control('stop'),
            ),
            const DesktopMenuEntry.separator(),
            DesktopMenuEntry(
              label: _t('Shuffle'),
              icon: Icons.shuffle_rounded,
              onSelected: () => _control('toggleShuffle'),
            ),
            DesktopMenuEntry(
              label: _t('Repeat'),
              icon: Icons.repeat_rounded,
              onSelected: () => _control('cycleRepeat'),
            ),
            const DesktopMenuEntry.separator(),
            DesktopMenuEntry(
              label: _t('Equalizer'),
              icon: Icons.equalizer_rounded,
              onSelected: _openParametricEq,
            ),
            DesktopMenuEntry(
              label: _t('Sleep timer'),
              icon: Icons.bedtime_outlined,
              onSelected: _openSleepTimerSheet,
            ),
          ],
        ),
        DesktopMenu(
          label: _t('Library'),
          entries: [
            DesktopMenuEntry(
              label: _t('Rescan library'),
              icon: Icons.refresh_rounded,
              shortcut: 'F5',
              onSelected: () => _loadLibrary(force: true),
            ),
            DesktopMenuEntry(
              label: _t('Playlists'),
              icon: Icons.queue_music_rounded,
              onSelected: _openPlaylists,
            ),
            DesktopMenuEntry(
              label: _t('Browse'),
              icon: Icons.folder_open_rounded,
              onSelected: _openBrowse,
            ),
            const DesktopMenuEntry.separator(),
            DesktopMenuEntry(
              label: _t('Import CUE'),
              icon: Icons.album_outlined,
              onSelected: _importCue,
            ),
            DesktopMenuEntry(
              label: _t('Manage folders'),
              icon: Icons.create_new_folder_outlined,
              onSelected: _manageLibraryFolders,
            ),
            DesktopMenuEntry(
              label: _t('Clear caches'),
              icon: Icons.cleaning_services_outlined,
              onSelected: _manageCaches,
            ),
            DesktopMenuEntry(
              label: _t('Recap'),
              icon: Icons.insights_rounded,
              onSelected: _openRecap,
            ),
          ],
        ),
        DesktopMenu(
          label: _t('View'),
          entries: [
            DesktopMenuEntry(
              label: _t('Command palette'),
              icon: Icons.bolt_rounded,
              shortcut: 'Ctrl+K',
              onSelected: _openCommandPalette,
            ),
            DesktopMenuEntry(
              label: _t('Columns'),
              icon: Icons.view_column_rounded,
              onSelected: _openColumnPicker,
            ),
            DesktopMenuEntry(
              label: _desktopRightOpen
                  ? _t('Hide side panel')
                  : _t('Show side panel'),
              icon: Icons.view_sidebar_rounded,
              onSelected: () {
                setState(() => _desktopRightOpen = !_desktopRightOpen);
                _saveDesktopLayout();
              },
            ),
            DesktopMenuEntry(
              label: _desktopLeftOpen
                  ? _t('Hide sources panel')
                  : _t('Show sources panel'),
              icon: Icons.view_list_rounded,
              onSelected: () {
                setState(() => _desktopLeftOpen = !_desktopLeftOpen);
                _saveDesktopLayout();
              },
            ),
            DesktopMenuEntry(
              label: _t('Focus mode'),
              icon: Icons.visibility_off_outlined,
              onSelected: () => setState(() => _focusMode = !_focusMode),
            ),
            const DesktopMenuEntry.separator(),
            DesktopMenuEntry(
              label: _t('Listener mode'),
              icon: Icons.headphones_rounded,
              onSelected: () => _applyDesktopMode('listener'),
            ),
            DesktopMenuEntry(
              label: _t('Studio mode'),
              icon: Icons.equalizer_rounded,
              onSelected: () => _applyDesktopMode('studio'),
            ),
            DesktopMenuEntry(
              label: _t('Party mode'),
              icon: Icons.celebration_rounded,
              onSelected: () => _applyDesktopMode('party'),
            ),
            DesktopMenuEntry(
              label: _t('Default layout'),
              icon: Icons.restart_alt_rounded,
              onSelected: () => _applyDesktopMode('custom'),
            ),
            const DesktopMenuEntry.separator(),
            DesktopMenuEntry(
              label: _t('Library'),
              icon: Icons.library_music_rounded,
              onSelected: () => setState(() => _tab = 0),
            ),
            DesktopMenuEntry(
              label: _t('Playing'),
              icon: Icons.album_rounded,
              onSelected: () => setState(() => _tab = 1),
            ),
            DesktopMenuEntry(
              label: _t('Sound'),
              icon: Icons.graphic_eq_rounded,
              onSelected: () => setState(() => _tab = 2),
            ),
            DesktopMenuEntry(
              label: _t('Settings'),
              icon: Icons.tune_rounded,
              onSelected: () => setState(() => _tab = 3),
            ),
          ],
        ),
        DesktopMenu(
          label: _t('Help'),
          entries: [
            DesktopMenuEntry(
              label: _t('Updates'),
              icon: Icons.notifications_none_rounded,
              onSelected: _openUpdateInbox,
            ),
            DesktopMenuEntry(
              label: _t('Check for updates'),
              icon: Icons.system_update_alt_rounded,
              onSelected: _showUpdateCheck,
            ),
            DesktopMenuEntry(
              label: _t('Crash log'),
              icon: Icons.bug_report_outlined,
              onSelected: _showCrashLog,
            ),
          ],
        ),
      ],
    );
  }

  Widget _desktopToolbar() {
    final playing = _state['isPlaying'] == true;
    final duration = (_state['durationMs'] as num?)?.toInt() ?? 0;
    final position =
        (_seekDrag ?? (_state['positionMs'] as num?)?.toInt() ?? 0)
            .clamp(0, duration > 0 ? duration : 0)
            .toDouble();
    final repeat = (_state['repeatMode'] as num?)?.toInt() ?? 0;
    final volume =
        ((_volumeDrag ?? (_state['volume'] as num?)?.toDouble() ?? 100)
                .clamp(0, 100))
            .toDouble();
    return Container(
      height: 44,
      color: const Color(0xFF0D0D0D),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          _desktopToolButton(
            Icons.skip_previous_rounded,
            _t('Previous'),
            () => _control('previous'),
          ),
          _desktopToolButton(
            playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
            playing ? _t('Pause') : _t('Play'),
            () => _control('togglePlay'),
            accent: true,
          ),
          _desktopToolButton(
            Icons.skip_next_rounded,
            _t('Next'),
            () => _control('next'),
          ),
          _desktopToolButton(
            Icons.stop_rounded,
            _t('Stop'),
            () => _control('stop'),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 52,
            child: Text(
              _time(position.round()),
              textAlign: TextAlign.end,
              style: _desktopTimeStyle,
            ),
          ),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 2,
                thumbShape:
                    const RoundSliderThumbShape(enabledThumbRadius: 5),
                overlayShape: SliderComponentShape.noOverlay,
              ),
              child: Slider(
                value: position,
                max: duration > 0 ? duration.toDouble() : 1,
                onChanged: duration > 0
                    ? (value) => setState(() => _seekDrag = value)
                    : null,
                onChangeEnd: duration > 0
                    ? (value) {
                        _control('seekTo', value.round());
                        setState(() => _seekDrag = null);
                      }
                    : null,
              ),
            ),
          ),
          SizedBox(
            width: 52,
            child: Text(_time(duration), style: _desktopTimeStyle),
          ),
          _desktopToolButton(
            Icons.shuffle_rounded,
            _t('Shuffle'),
            () => _control('toggleShuffle'),
            active: _state['shuffleEnabled'] == true,
          ),
          _desktopToolButton(
            repeat == 2 ? Icons.repeat_one_rounded : Icons.repeat_rounded,
            _t('Repeat'),
            () => _control('cycleRepeat'),
            active: repeat != 0,
          ),
          _desktopToolButton(
            volume <= 0 ? Icons.volume_off_rounded : Icons.volume_up_rounded,
            _t('Volume'),
            () => _control('setVolume', volume > 0 ? 0 : 100),
          ),
          SizedBox(
            width: 84,
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 2,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 4),
                overlayShape: SliderComponentShape.noOverlay,
              ),
              child: Slider(
                value: volume,
                max: 100,
                onChanged: (value) => setState(() => _volumeDrag = value),
                onChangeEnd: (value) {
                  _control('setVolume', value);
                  setState(() => _volumeDrag = null);
                },
              ),
            ),
          ),
          Container(
            width: 1,
            height: 18,
            color: Colors.white12,
            margin: const EdgeInsets.symmetric(horizontal: 5),
          ),
          _desktopToolButton(
            Icons.bolt_rounded,
            _t('Command palette'),
            _openCommandPalette,
          ),
          _desktopToolButton(
            Icons.view_sidebar_rounded,
            _desktopRightOpen
                ? _t('Hide side panel')
                : _t('Show side panel'),
            () => setState(() => _desktopRightOpen = !_desktopRightOpen),
            active: _desktopRightOpen,
          ),
          PopupMenuButton<String>(
            tooltip: _t('Layout modes'),
            color: _panelHigh,
            onSelected: _applyDesktopMode,
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'listener',
                child: Text(_t('Listener mode')),
              ),
              PopupMenuItem(
                value: 'studio',
                child: Text(_t('Studio mode')),
              ),
              PopupMenuItem(
                value: 'party',
                child: Text(_t('Party mode')),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'custom',
                child: Text(_t('Default layout')),
              ),
            ],
            child: SizedBox(
              width: 30,
              height: 30,
              child: Icon(
                _desktopMode == 'listener'
                    ? Icons.headphones_rounded
                    : _desktopMode == 'studio'
                    ? Icons.equalizer_rounded
                    : _desktopMode == 'party'
                    ? Icons.celebration_rounded
                    : Icons.dashboard_customize_rounded,
                size: 17,
                color: _desktopMode == 'custom'
                    ? Colors.white70
                    : _settings.accent,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static const _desktopTimeStyle = TextStyle(
    fontSize: 11,
    color: Colors.white54,
  );

  Widget _desktopToolButton(
    IconData icon,
    String tooltip,
    VoidCallback onTap, {
    bool active = false,
    bool accent = false,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkResponse(
        onTap: onTap,
        radius: 16,
        child: SizedBox(
          width: 30,
          height: 30,
          child: Icon(
            icon,
            size: accent ? 22 : 17,
            color: active || accent ? _settings.accent : Colors.white70,
          ),
        ),
      ),
    );
  }

  Widget _desktopSourcesPanel() {
    final accent = _settings.accent;
    final playlists = _playlistList();
    return Container(
      color: const Color(0xFF0B0B0B),
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 4),
        children: [
          _desktopSectionLabel(_t('Library')),
          _desktopSource(
            Icons.library_music_rounded,
            _t('All music'),
            '${_tracks.length}',
            active: _tab == 0 && _desktopPlaylist.isEmpty && _filter == 0,
            onTap: () => setState(() {
              _tab = 0;
              _desktopPlaylist = '';
              _filter = 0;
            }),
          ),
          _desktopSource(
            Icons.favorite_rounded,
            _t('Favorites'),
            '${_favorites.length}',
            active: _tab == 0 && _desktopPlaylist.isEmpty && _filter == 1,
            onTap: () => setState(() {
              _tab = 0;
              _desktopPlaylist = '';
              _filter = 1;
            }),
          ),
          _desktopSource(
            Icons.history_rounded,
            _t('Recent'),
            '${_recent.length}',
            active: _tab == 0 && _desktopPlaylist.isEmpty && _filter == 2,
            onTap: () => setState(() {
              _tab = 0;
              _desktopPlaylist = '';
              _filter = 2;
            }),
          ),
          _desktopSource(
            Icons.local_fire_department_rounded,
            _t('Top played'),
            '',
            active: _tab == 0 && _desktopPlaylist.isEmpty && _filter == 3,
            onTap: () => setState(() {
              _tab = 0;
              _desktopPlaylist = '';
              _filter = 3;
            }),
          ),
          _desktopSource(
            Icons.queue_music_rounded,
            _t('Queue'),
            '',
            onTap: _openQueue,
          ),
          _desktopSectionLabel(
            _t('Playlists'),
            trailing: IconButton(
              tooltip: _t('Playlists'),
              visualDensity: VisualDensity.compact,
              constraints:
                  const BoxConstraints.tightFor(width: 28, height: 24),
              onPressed: _openPlaylists,
              icon: Icon(Icons.add_rounded, size: 15, color: accent),
            ),
          ),
          for (final playlist in playlists)
            _desktopSource(
              Icons.playlist_play_rounded,
              '${playlist['name']}',
              '${(playlist['ids'] as List).length}',
              active:
                  _tab == 0 && _desktopPlaylist == '${playlist['name']}',
              onTap: () => _openDesktopPlaylist('${playlist['name']}'),
            ),
          _desktopSectionLabel(_t('Views')),
          _desktopSource(
            Icons.graphic_eq_rounded,
            _t('Sound'),
            '',
            active: _tab == 2,
            onTap: () => setState(() => _tab = 2),
          ),
          _desktopSource(
            Icons.tune_rounded,
            _t('Settings'),
            '',
            active: _tab == 3,
            onTap: () => setState(() => _tab = 3),
          ),
        ],
      ),
    );
  }

  void _openDesktopPlaylist(String name) {
    setState(() {
      _tab = 0;
      _filter = 0;
      _desktopPlaylist = name;
      _desktopClosedTabs = {..._desktopClosedTabs}..remove(name);
      _desktopSortId = '';
      _desktopSelection = const [];
    });
    _saveDesktopLayout();
  }

  /// Shell layout persisted in the desktop settings file.
  Future<void> _restoreDesktopLayout() async {
    try {
      final raw = await _settingsChannel
          .invokeMethod<String>('getDesktopValue', 'shellLayout');
      if (raw == null || !mounted) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      setState(() {
        _desktopLeftOpen = decoded['left'] != false;
        _desktopRightOpen = decoded['right'] != false;
        _desktopPanel = '${decoded['panel'] ?? 'properties'}';
        _desktopSortId = '${decoded['sortId'] ?? 'title'}';
        _desktopSortAsc = decoded['sortAsc'] != false;
        _desktopMode = '${decoded['mode'] ?? 'custom'}';
        _desktopPlaylist = '${decoded['playlist'] ?? ''}';
        final hidden = decoded['hidden'];
        if (hidden is List) {
          _desktopHiddenColumns = {for (final id in hidden) '$id'};
        }
        final closedTabs = decoded['closedTabs'];
        if (closedTabs is List) {
          _desktopClosedTabs = {for (final id in closedTabs) '$id'};
        }
        final widths = decoded['widths'];
        if (widths is Map) {
          _desktopColumnWidths = {
            for (final entry in widths.entries)
              if (entry.value is num)
                '${entry.key}': (entry.value as num).toDouble(),
          };
        }
      });
    } catch (_) {}
  }

  /// Saves after a short pause: column resizes fire on every drag update.
  void _scheduleDesktopSave() {
    _desktopSaveTimer?.cancel();
    _desktopSaveTimer =
        Timer(const Duration(milliseconds: 600), _saveDesktopLayout);
  }

  void _saveDesktopLayout() {
    if (!_isDesktop) return;
    final raw = jsonEncode({
      'left': _desktopLeftOpen,
      'right': _desktopRightOpen,
      'panel': _desktopPanel,
      'sortId': _desktopSortId,
      'sortAsc': _desktopSortAsc,
      'mode': _desktopMode,
      'playlist': _desktopPlaylist,
      'widths': _desktopColumnWidths,
      'hidden': _desktopHiddenColumns.toList(),
      'closedTabs': _desktopClosedTabs.toList(),
    });
    _settingsChannel
        .invokeMethod('setDesktopValue', {'key': 'shellLayout', 'value': raw})
        .catchError((_) => null);
  }

  /// Listener / Studio / Party arrange the shell in one click.
  void _applyDesktopMode(String mode) {
    setState(() {
      _desktopMode = mode;
      switch (mode) {
        case 'listener':
          _desktopLeftOpen = false;
          _desktopRightOpen = false;
          _tab = 0;
        case 'studio':
          _desktopLeftOpen = true;
          _desktopRightOpen = true;
          _desktopPanel = 'spectrum';
          _tab = 2;
        case 'party':
          _desktopLeftOpen = false;
          _desktopRightOpen = true;
          _desktopPanel = 'cover';
          _tab = 1;
        default:
          _desktopLeftOpen = true;
          _desktopRightOpen = true;
          _desktopPanel = 'properties';
      }
    });
    _saveDesktopLayout();
  }

  Widget _desktopSectionLabel(String label, {Widget? trailing}) => Padding(
        padding: EdgeInsets.fromLTRB(12, 10, trailing == null ? 12 : 4, 3),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label.toUpperCase(),
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                  color: Colors.white.withValues(alpha: .38),
                ),
              ),
            ),
            if (trailing != null) trailing,
          ],
        ),
      );

  Widget _desktopSource(
    IconData icon,
    String label,
    String count, {
    bool active = false,
    VoidCallback? onTap,
  }) {
    final accent = _settings.accent;
    return Material(
      color: active ? accent.withValues(alpha: .10) : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 28,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                Icon(icon,
                    size: 14,
                    color: active ? accent : Colors.white54),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: active ? Colors.white : Colors.white70,
                      fontWeight:
                          active ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
                if (count.isNotEmpty)
                  Text(
                    count,
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.white.withValues(alpha: .35),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<DesktopColumn> get _desktopColumns => _desktopAllColumns
      .where((column) => !_desktopHiddenColumns.contains(column.id))
      .toList();

  List<DesktopColumn> get _desktopAllColumns => [
        DesktopColumn(id: 'index', label: '#', width: 40, numeric: true),
        DesktopColumn(
          id: 'title',
          label: _t('Title'),
          width: 240,
          minWidth: 120,
          flex: true,
        ),
        DesktopColumn(id: 'artist', label: _t('Artist'), width: 168),
        DesktopColumn(id: 'album', label: _t('Album'), width: 156),
        DesktopColumn(
          id: 'duration',
          label: _t('Time'),
          width: 58,
          numeric: true,
        ),
        DesktopColumn(id: 'format', label: _t('Format'), width: 76),
        DesktopColumn(
          id: 'bitrate',
          label: 'kbps',
          width: 52,
          numeric: true,
        ),
        DesktopColumn(
          id: 'year',
          label: _t('Year'),
          width: 48,
          numeric: true,
        ),
        DesktopColumn(id: 'rating', label: '★', width: 38, numeric: true),
        DesktopColumn(
          id: 'plays',
          label: _t('Plays'),
          width: 46,
          numeric: true,
        ),
      ];

  /// Tracks shown by the desktop table: the filtered library or one playlist,
  /// then the table's own column sort on top.
  List<Track> get _desktopList {
    List<Track> list;
    if (_desktopPlaylist.isEmpty) {
      list = List.of(_visible);
    } else {
      Map<String, dynamic>? playlist;
      for (final candidate in _playlistList()) {
        if ('${candidate['name']}' == _desktopPlaylist) playlist = candidate;
      }
      final byId = {for (final track in _tracks) track.id: track};
      list = playlist == null
          ? <Track>[]
          : [
              for (final id in (playlist['ids'] as List))
                if (byId['$id'] != null) byId['$id']!,
            ];
      final query = _search.text.trim().toLowerCase();
      if (query.isNotEmpty) {
        list = list
            .where((t) =>
                t.title.toLowerCase().contains(query) ||
                t.artist.toLowerCase().contains(query) ||
                t.album.toLowerCase().contains(query))
            .toList();
      }
    }
    if (_desktopSortId.isNotEmpty) {
      final ratings = _ratingMap();
      list.sort((a, b) {
        final result = _desktopCompare(a, b, ratings);
        return _desktopSortAsc ? result : -result;
      });
    }
    return list;
  }

  int _desktopCompare(Track a, Track b, Map<String, int> ratings) {
    switch (_desktopSortId) {
      case 'artist':
        return a.artist.toLowerCase().compareTo(b.artist.toLowerCase());
      case 'album':
        return a.album.toLowerCase().compareTo(b.album.toLowerCase());
      case 'duration':
        return a.durationMs.compareTo(b.durationMs);
      case 'format':
        return _formatLabel(a.mimeType).compareTo(_formatLabel(b.mimeType));
      case 'bitrate':
        return a.kbps.compareTo(b.kbps);
      case 'year':
        return a.year.compareTo(b.year);
      case 'rating':
        return (ratings[a.id] ?? 0).compareTo(ratings[b.id] ?? 0);
      case 'plays':
        return (_playCounts[a.id] ?? 0).compareTo(_playCounts[b.id] ?? 0);
      default:
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    }
  }

  Future<void> _openColumnPicker() async {
    await showDialog<void>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (dialog, setDialog) => AlertDialog(
          backgroundColor: _panel,
          title: Text(_t('Columns'), style: const TextStyle(fontSize: 15)),
          contentPadding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
          content: SizedBox(
            width: 280,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final column in _desktopAllColumns)
                  CheckboxListTile(
                    dense: true,
                    value: !_desktopHiddenColumns.contains(column.id),
                    title: Text(column.label,
                        style: const TextStyle(fontSize: 13)),
                    onChanged: (value) {
                      setDialog(() {
                        setState(() {
                          final hidden = {..._desktopHiddenColumns};
                          if (value == true) {
                            hidden.remove(column.id);
                          } else {
                            hidden.add(column.id);
                          }
                          _desktopHiddenColumns = hidden;
                        });
                      });
                    },
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialog).pop(),
              child: Text(_t('Done')),
            ),
          ],
        ),
      ),
    );
  }

  void _desktopSort(String id) {
    setState(() {
      if (id == 'index') {
        _desktopSortId = '';
        return;
      }
      if (_desktopSortId == id) {
        _desktopSortAsc = !_desktopSortAsc;
      } else {
        _desktopSortId = id;
        _desktopSortAsc = true;
      }
    });
    _saveDesktopLayout();
  }

  Widget _desktopLibraryView() {
    final accent = _settings.accent;
    final list = _desktopList;
    final ratings = _ratingMap();
    final rows = [
      for (final track in list)
        DesktopTrackRow(
          id: track.id,
          cells: {
            'title': track.title,
            'artist': track.artist,
            'album': track.album,
            'duration': _time(track.durationMs),
            'format': _formatLabel(track.mimeType),
            'bitrate': track.kbps > 0 ? '${track.kbps}' : '',
            'year': track.year > 0 ? '${track.year}' : '',
            'rating': (ratings[track.id] ?? 0) > 0
                ? '★ ${ratings[track.id]}'
                : '',
            'plays': '${_playCounts[track.id] ?? 0}',
          },
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  focusNode: _desktopSearchFocus,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: const Icon(Icons.search, size: 17),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close, size: 14),
                            onPressed: () {
                              _search.clear();
                              setState(() {});
                            },
                          ),
                    hintText: _t('Search tracks, artists, albums'),
                    filled: true,
                    fillColor: _panel,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: _t('Advanced search'),
                visualDensity: VisualDensity.compact,
                onPressed: _openAdvancedSearch,
                icon: Icon(
                  Icons.tune_rounded,
                  size: 17,
                  color: _advActive > 0 ? accent : Colors.white54,
                ),
              ),
              Text(
                '${list.length}',
                style: TextStyle(
                  fontSize: 10.5,
                  color: Colors.white.withValues(alpha: .45),
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: _desktopTabs(),
        ),
        const SizedBox(height: 2),
        Expanded(
          child: DesktopTrackTable(
            rows: rows,
            columns: _desktopColumns,
            accent: accent,
            sortId: _desktopSortId,
            sortAscending: _desktopSortAsc,
            onSort: _desktopSort,
            onPlay: (row) {
              final index = list.indexWhere((t) => t.id == row.id);
              if (index >= 0) _playTracks(list, index);
            },
            onContext: (row, position) {
              Track? track;
              for (final candidate in list) {
                if (candidate.id == row.id) track = candidate;
              }
              if (track != null) _showDesktopTrackMenu(track, position);
            },
            onSelectionChanged: (selected) {
              final ids = {for (final row in selected) row.id};
              setState(() => _desktopSelection = [
                    for (final track in list)
                      if (ids.contains(track.id)) track,
                  ]);
            },
            onTogglePlay: () => _control('togglePlay'),
            widths: _desktopColumnWidths,
            onWidthsChanged: (widths) {
              _desktopColumnWidths = widths;
              _scheduleDesktopSave();
            },
            currentId: '${_state['trackId'] ?? ''}',
            playing: _state['isPlaying'] == true,
            emptyMessage: _tracks.isEmpty
                ? _t('No music found on this device. Add audio files and refresh.')
                : _t('No matching tracks.'),
          ),
        ),
      ],
    );
  }

  Widget _desktopTabs() {
    final playlists = _playlistList();
    return DesktopPlaylistTabs(
      accent: _settings.accent,
      activeId: _desktopPlaylist.isEmpty ? '__library' : _desktopPlaylist,
      tabs: [
        DesktopPlaylistTab(
          id: '__library',
          label: _t('Library'),
          icon: Icons.library_music_rounded,
          count: _tracks.length,
        ),
        for (final playlist in playlists)
          if (!_desktopClosedTabs.contains('${playlist['name']}'))
            DesktopPlaylistTab(
              id: '${playlist['name']}',
              label: '${playlist['name']}',
              icon: Icons.playlist_play_rounded,
              count: (playlist['ids'] as List).length,
            ),
      ],
      onMenu: _showDesktopTabMenu,
      onSelect: (id) {
        if (id == '__library') {
          setState(() {
            _desktopPlaylist = '';
            _desktopSortId = 'title';
          });
          _saveDesktopLayout();
        } else {
          _openDesktopPlaylist(id);
        }
      },
      onAdd: _openPlaylists,
      addTooltip: _t('Playlists'),
    );
  }

  Future<void> _showDesktopTabMenu(String id, Offset position) async {
    if (id == '__library') return;
    final overlay = Overlay.of(context).context.findRenderObject();
    if (overlay is! RenderBox) return;
    final playlists = _playlistList();
    final index = playlists.indexWhere((p) => '${p['name']}' == id);
    if (index < 0) return;
    final action = await showMenu<String>(
      context: context,
      color: _panelHigh,
      position: RelativeRect.fromLTRB(
        position.dx,
        position.dy,
        overlay.size.width - position.dx,
        overlay.size.height - position.dy,
      ),
      items: [
        PopupMenuItem(
          value: 'play',
          height: 34,
          child: _desktopMenuRow(Icons.play_arrow_rounded, _t('Play'), ''),
        ),
        PopupMenuItem(
          value: 'rename',
          height: 34,
          child: _desktopMenuRow(
              Icons.edit_rounded, _t('Rename playlist'), ''),
        ),
        PopupMenuItem(
          value: 'left',
          height: 34,
          enabled: index > 0,
          child: _desktopMenuRow(Icons.chevron_left_rounded, _t('Move left'), ''),
        ),
        PopupMenuItem(
          value: 'right',
          height: 34,
          enabled: index < playlists.length - 1,
          child: _desktopMenuRow(Icons.chevron_right_rounded, _t('Move right'), ''),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: 'close',
          height: 34,
          child: _desktopMenuRow(Icons.close_rounded, _t('Close tab'), ''),
        ),
        PopupMenuItem(
          value: 'delete',
          height: 34,
          child: _desktopMenuRow(
            Icons.delete_outline_rounded,
            _t('Delete playlist'),
            '',
            color: Colors.redAccent,
          ),
        ),
      ],
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'play':
        final tracks = _playlistTracks(playlists[index]);
        if (tracks.isNotEmpty) _playTracks(tracks, 0);
      case 'rename':
        final name = await _askName(_t('Rename playlist'), initial: id);
        if (name == null || name.trim().isEmpty || !mounted) return;
        final list = _playlistList();
        final at = list.indexWhere((p) => '${p['name']}' == id);
        if (at < 0) return;
        list[at] = {'name': name.trim(), 'ids': list[at]['ids']};
        _savePlaylists(list);
        setState(() {
          if (_desktopPlaylist == id) _desktopPlaylist = name.trim();
          _desktopClosedTabs = {..._desktopClosedTabs}..remove(id);
        });
        _saveDesktopLayout();
      case 'left':
      case 'right':
        final list = _playlistList();
        final at = list.indexWhere((p) => '${p['name']}' == id);
        final to = action == 'left' ? at - 1 : at + 1;
        if (at < 0 || to < 0 || to >= list.length) return;
        final moved = list.removeAt(at);
        list.insert(to, moved);
        _savePlaylists(list);
      case 'close':
        setState(() {
          _desktopClosedTabs = {..._desktopClosedTabs, id};
          if (_desktopPlaylist == id) {
            _desktopPlaylist = '';
            _desktopSortId = 'title';
          }
        });
        _saveDesktopLayout();
      case 'delete':
        final confirmed =
            await _confirm('${_t('Delete playlist')} "$id"?');
        if (!confirmed || !mounted) return;
        final list = _playlistList()..removeWhere((p) => '${p['name']}' == id);
        _savePlaylists(list);
        setState(() {
          if (_desktopPlaylist == id) _desktopPlaylist = '';
          _desktopClosedTabs = {..._desktopClosedTabs}..remove(id);
        });
        _saveDesktopLayout();
    }
  }

  Widget _desktopSidePanel() {
    final accent = _settings.accent;
    final track =
        _desktopSelection.isNotEmpty ? _desktopSelection.first : _current;
    final tabs = <(String, IconData, String)>[
      ('properties', Icons.info_outline_rounded, _t('Properties')),
      ('cover', Icons.album_rounded, _t('Cover')),
      ('spectrum', Icons.graphic_eq_rounded, _t('Spectrum')),
      ('lyrics', Icons.lyrics_rounded, _t('Lyrics')),
    ];
    return Container(
      color: const Color(0xFF0B0B0B),
      child: Column(
        children: [
          Container(
            height: 30,
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Colors.white12)),
            ),
            child: Row(
              children: [
                for (final (id, icon, label) in tabs)
                  Expanded(
                    child: Tooltip(
                      message: label,
                      child: InkWell(
                        onTap: () {
                          setState(() => _desktopPanel = id);
                          _saveDesktopLayout();
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                width: 2,
                                color: _desktopPanel == id
                                    ? accent
                                    : Colors.transparent,
                              ),
                            ),
                          ),
                          child: Icon(
                            icon,
                            size: 15,
                            color: _desktopPanel == id
                                ? accent
                                : Colors.white38,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: switch (_desktopPanel) {
              'cover' => _desktopCoverPanel(track),
              'spectrum' => Padding(
                  padding: const EdgeInsets.all(12),
                  child: _SpectrumBars(
                    accent: accent,
                    profile: _effectiveProfile,
                    style: _settings.vizStyle.clamp(0, 2).toInt(),
                  ),
                ),
              'lyrics' => _desktopLyricsPanel(track),
              _ => _desktopPropertiesPanel(track),
            },
          ),
        ],
      ),
    );
  }

  Widget _desktopCoverPanel(Track? track) {
    if (track == null) {
      return Center(
        child: Text(
          _t('Nothing playing'),
          style: const TextStyle(fontSize: 11, color: Colors.white38),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final size =
            (constraints.maxWidth < constraints.maxHeight
                    ? constraints.maxWidth
                    : constraints.maxHeight) -
                32;
        return Center(
          child: _Artwork(
            albumId: track.albumId,
            size: size.clamp(60, 400).toDouble(),
            art: _albumArt,
            active: track.id == '${_state['trackId'] ?? ''}',
          ),
        );
      },
    );
  }

  Widget _desktopPropertiesPanel(Track? track) {
    if (track == null) {
      return Center(
        child: Text(
          _t('Nothing playing'),
          style: const TextStyle(fontSize: 11, color: Colors.white38),
        ),
      );
    }
    final added = track.dateAdded > 0
        ? DateTime.fromMillisecondsSinceEpoch(track.dateAdded)
            .toString()
            .split(' ')
            .first
        : '';
    final rows = <(String, String)>[
      (_t('Title'), track.title),
      (_t('Artist'), track.artist),
      (_t('Album'), track.album),
      if (track.year > 0) (_t('Year'), '${track.year}'),
      (_t('Time'), _time(track.durationMs)),
      (_t('Format'), track.qualityLabel),
      (_t('File'), track.fileName),
      (_t('Folder'), track.folder),
      (_t('Added'), added),
      (_t('Path'), track.uri),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      children: [
        for (final (label, value) in rows)
          if (value.isNotEmpty) _detailRow(label, value),
      ],
    );
  }

  Widget _desktopLyricsPanel(Track? track) {
    if (track == null) {
      return Center(
        child: Text(
          _t('Nothing playing'),
          style: const TextStyle(fontSize: 11, color: Colors.white38),
        ),
      );
    }
    return _DesktopLyrics(
      track: track,
      accent: _settings.accent,
      positionMs: (_state['positionMs'] as num?)?.toInt() ?? 0,
      onOpenFull: () => _openLyrics(track),
      tr: _t,
    );
  }

  Widget _desktopStatusBar() {
    final current = _current;
    final playing = _state['isPlaying'] == true;
    final position = (_state['positionMs'] as num?)?.toInt() ?? 0;
    final duration = (_state['durationMs'] as num?)?.toInt() ?? 0;
    final selectedMs =
        _desktopSelection.fold<int>(0, (sum, t) => sum + t.durationMs);
    final sampleRate = (_state['sampleRate'] as num?)?.toInt() ?? 0;
    final channelCount = (_state['channelCount'] as num?)?.toInt() ?? 0;
    final channels = '${_state['audioChannels'] ?? ''}';
    return DesktopStatusBar(
      accent: _settings.accent,
      playing: playing,
      left: [
        current == null
            ? _t('Nothing playing')
            : '${current.title} — ${current.artist}',
      ],
      center: [
        if (current != null && current.qualityLabel.isNotEmpty)
          current.qualityLabel,
        if (sampleRate > 0)
          '${(sampleRate / 1000).toStringAsFixed(1)} kHz',
        if (channels.isNotEmpty) channels,
        if (channelCount > 0) '$channelCount ch',
        if (duration > 0) '${_time(position)} / ${_time(duration)}',
      ],
      right: [
        if (_desktopSelection.length > 1)
          '${_desktopSelection.length} ${_t('selected')} · ${_time(selectedMs)}',
        '${_tracks.length} ${_t('tracks')}',
        '${_output['name'] ?? 'Default output'}',
      ],
    );
  }

  Future<void> _openCommandPalette() async {
    await showDesktopCommandPalette(
      context,
      accent: _settings.accent,
      commands: [
        DesktopCommand(
          id: 'play-pause',
          label: _t('Play / Pause'),
          hint: _t('Playback'),
          icon: Icons.play_arrow_rounded,
          run: () => _control('togglePlay'),
        ),
        DesktopCommand(
          id: 'next',
          label: _t('Next'),
          hint: _t('Playback'),
          icon: Icons.skip_next_rounded,
          run: () => _control('next'),
        ),
        DesktopCommand(
          id: 'previous',
          label: _t('Previous'),
          hint: _t('Playback'),
          icon: Icons.skip_previous_rounded,
          run: () => _control('previous'),
        ),
        DesktopCommand(
          id: 'shuffle',
          label: _t('Shuffle'),
          hint: _t('Playback'),
          icon: Icons.shuffle_rounded,
          run: () => _control('toggleShuffle'),
        ),
        DesktopCommand(
          id: 'repeat',
          label: _t('Repeat'),
          hint: _t('Playback'),
          icon: Icons.repeat_rounded,
          run: () => _control('cycleRepeat'),
        ),
        DesktopCommand(
          id: 'equalizer',
          label: _t('Equalizer'),
          hint: _t('Sound'),
          icon: Icons.equalizer_rounded,
          run: _openParametricEq,
        ),
        DesktopCommand(
          id: 'rescan',
          label: _t('Rescan library'),
          hint: _t('Library'),
          icon: Icons.refresh_rounded,
          run: () => _loadLibrary(force: true),
        ),
        DesktopCommand(
          id: 'browse',
          label: _t('Browse'),
          hint: _t('Library'),
          icon: Icons.folder_open_rounded,
          run: _openBrowse,
        ),
        DesktopCommand(
          id: 'playlists',
          label: _t('Playlists'),
          hint: _t('Library'),
          icon: Icons.queue_music_rounded,
          run: _openPlaylists,
        ),
        DesktopCommand(
          id: 'settings',
          label: _t('Settings'),
          hint: _t('View'),
          icon: Icons.tune_rounded,
          run: () => setState(() => _tab = 3),
        ),
        DesktopCommand(
          id: 'sound',
          label: _t('Sound'),
          hint: _t('View'),
          icon: Icons.graphic_eq_rounded,
          run: () => setState(() => _tab = 2),
        ),
        DesktopCommand(
          id: 'now-playing',
          label: _t('Playing'),
          hint: _t('View'),
          icon: Icons.album_rounded,
          run: () => setState(() => _tab = 1),
        ),
        DesktopCommand(
          id: 'focus-mode',
          label: _t('Focus mode'),
          hint: _t('View'),
          icon: Icons.visibility_off_outlined,
          run: () => setState(() => _focusMode = !_focusMode),
        ),
        DesktopCommand(
          id: 'side-panel',
          label: _desktopRightOpen
              ? _t('Hide side panel')
              : _t('Show side panel'),
          hint: _t('View'),
          icon: Icons.view_sidebar_rounded,
          run: () => setState(() => _desktopRightOpen = !_desktopRightOpen),
        ),
        DesktopCommand(
          id: 'mode-listener',
          label: _t('Listener mode'),
          hint: _t('View'),
          icon: Icons.headphones_rounded,
          run: () => _applyDesktopMode('listener'),
        ),
        DesktopCommand(
          id: 'mode-studio',
          label: _t('Studio mode'),
          hint: _t('View'),
          icon: Icons.equalizer_rounded,
          run: () => _applyDesktopMode('studio'),
        ),
        DesktopCommand(
          id: 'mode-party',
          label: _t('Party mode'),
          hint: _t('View'),
          icon: Icons.celebration_rounded,
          run: () => _applyDesktopMode('party'),
        ),
        DesktopCommand(
          id: 'filter-all',
          label: '${_t('All music')} · ${_t('Library')}',
          hint: _t('Filter'),
          icon: Icons.library_music_rounded,
          run: () => setState(() {
            _tab = 0;
            _desktopPlaylist = '';
            _filter = 0;
          }),
        ),
        DesktopCommand(
          id: 'filter-favorites',
          label: _t('Favorites'),
          hint: _t('Filter'),
          icon: Icons.favorite_rounded,
          run: () => setState(() {
            _tab = 0;
            _desktopPlaylist = '';
            _filter = 1;
          }),
        ),
        DesktopCommand(
          id: 'search',
          label: _t('Search tracks, artists, albums'),
          hint: _t('Focus the search box'),
          icon: Icons.search_rounded,
          run: () {
            setState(() => _tab = 0);
            WidgetsBinding.instance.addPostFrameCallback(
              (_) => _desktopSearchFocus.requestFocus(),
            );
          },
        ),
      ],
    );
  }

  void _openSleepTimerSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _panel,
      showDragHandle: true,
      builder: (_) => SafeArea(child: _sleepTimerPanel()),
    );
  }

  Future<void> _showDesktopTrackMenu(Track track, Offset position) async {
    final overlay = Overlay.of(context).context.findRenderObject();
    if (overlay is! RenderBox) return;
    final rect = RelativeRect.fromLTRB(
      position.dx,
      position.dy,
      overlay.size.width - position.dx,
      overlay.size.height - position.dy,
    );
    if (_desktopSelection.length > 1) {
      await _showDesktopMultiMenu(_desktopSelection, rect);
      return;
    }
    final favorite = _favorites.contains(track.id);
    final action = await showMenu<String>(
      context: context,
      color: _panelHigh,
      position: rect,
      items: [
        PopupMenuItem(
          value: 'play',
          height: 34,
          child: _desktopMenuRow(Icons.play_arrow_rounded, _t('Play'), 'Enter'),
        ),
        PopupMenuItem(
          value: 'play-next',
          height: 34,
          child: _desktopMenuRow(
              Icons.playlist_play_rounded, _t('Play next'), ''),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: 'favorite',
          height: 34,
          child: _desktopMenuRow(
            favorite ? Icons.favorite : Icons.favorite_border,
            favorite ? _t('Remove favorite') : _t('Add to favorites'),
            '',
          ),
        ),
        PopupMenuItem(
          value: 'rating',
          height: 34,
          child: _desktopMenuRow(
            Icons.star_outline_rounded,
            _t('Rating'),
            (_ratingMap()[track.id] ?? 0) > 0
                ? '${_ratingMap()[track.id]} ★'
                : '',
          ),
        ),
        PopupMenuItem(
          value: 'playlist',
          height: 34,
          child: _desktopMenuRow(
              Icons.queue_music_rounded, _t('Add to playlist'), ''),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: 'tags',
          height: 34,
          child: _desktopMenuRow(Icons.edit_note_rounded, _t('Edit tags'), ''),
        ),
        PopupMenuItem(
          value: 'cover',
          height: 34,
          child: _desktopMenuRow(Icons.image_outlined, _t('Change cover'), ''),
        ),
        PopupMenuItem(
          value: 'lyrics',
          height: 34,
          child: _desktopMenuRow(Icons.lyrics_rounded, _t('Lyrics'), ''),
        ),
        PopupMenuItem(
          value: 'trim',
          height: 34,
          child: _desktopMenuRow(
              Icons.content_cut_rounded, _t('Trim and export'), ''),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: 'delete',
          height: 34,
          child: _desktopMenuRow(
            Icons.delete_outline_rounded,
            _t('Delete song'),
            '',
            color: Colors.redAccent,
          ),
        ),
      ],
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'play':
        _play(track);
      case 'play-next':
        try {
          await _playerChannel
              .invokeMethod('playNext', {'track': track.toMap()});
        } catch (_) {}
      case 'favorite':
        _toggleFavorite(track);
      case 'rating':
        _showRatingDialog(track);
      case 'playlist':
        _addToPlaylist(track);
      case 'tags':
        _editTags(track);
      case 'cover':
        _changeCover(track);
      case 'lyrics':
        _openLyrics(track);
      case 'trim':
        _trimExport(track);
      case 'delete':
        _deleteTrack(track);
    }
  }

  Future<void> _showDesktopMultiMenu(
    List<Track> tracks,
    RelativeRect rect,
  ) async {
    final allFavorite = tracks.every((t) => _favorites.contains(t.id));
    final action = await showMenu<String>(
      context: context,
      color: _panelHigh,
      position: rect,
      items: [
        PopupMenuItem(
          value: 'play',
          height: 34,
          child: _desktopMenuRow(
            Icons.play_arrow_rounded,
            '${_t('Play')} (${tracks.length})',
            '',
          ),
        ),
        PopupMenuItem(
          value: 'queue',
          height: 34,
          child: _desktopMenuRow(
              Icons.playlist_play_rounded, _t('Add to queue'), ''),
        ),
        PopupMenuItem(
          value: 'favorite',
          height: 34,
          child: _desktopMenuRow(
            allFavorite ? Icons.favorite_border : Icons.favorite,
            allFavorite
                ? _t('Remove selected from favorites')
                : _t('Add selected to favorites'),
            '',
          ),
        ),
        PopupMenuItem(
          value: 'copy',
          height: 34,
          child: _desktopMenuRow(Icons.copy_rounded, _t('Copy titles'), ''),
        ),
        if (_desktopPlaylist.isNotEmpty)
          PopupMenuItem(
            value: 'remove',
            height: 34,
            child: _desktopMenuRow(
              Icons.remove_circle_outline_rounded,
              '${_t('Remove from playlist')} (${tracks.length})',
              '',
            ),
          ),
      ],
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'play':
        _playTracks(tracks, 0);
      case 'queue':
        // playNext inserts after the current track; reversed keeps the order.
        for (final track in tracks.reversed) {
          try {
            await _playerChannel
                .invokeMethod('playNext', {'track': track.toMap()});
          } catch (_) {}
        }
      case 'favorite':
        final ids = {for (final track in tracks) track.id};
        final next = Set<String>.from(_favorites);
        if (allFavorite) {
          next.removeAll(ids);
        } else {
          next.addAll(ids);
        }
        _updateSettings(_settings.copyWith(favorites: next));
      case 'copy':
        await Clipboard.setData(
          ClipboardData(
            text: tracks
                .map((t) => '${t.title} - ${t.artist}')
                .join('\n'),
          ),
        );
      case 'remove':
        final list = _playlistList();
        for (final playlist in list) {
          if ('${playlist['name']}' != _desktopPlaylist) continue;
          final ids = {for (final id in (playlist['ids'] as List)) '$id'};
          for (final track in tracks) {
            ids.remove(track.id);
          }
          playlist['ids'] = ids.toList();
        }
        _savePlaylists(list);
        setState(() => _desktopSelection = const []);
    }
  }

  Widget _desktopMenuRow(
    IconData icon,
    String label,
    String shortcut, {
    Color? color,
  }) {
    return Row(
      children: [
        Icon(icon, size: 15, color: color ?? Colors.white70),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: TextStyle(fontSize: 12.5, color: color ?? Colors.white),
          ),
        ),
        if (shortcut.isNotEmpty)
          Text(
            shortcut,
            style: const TextStyle(fontSize: 10, color: Colors.white38),
          ),
      ],
    );
  }

  // -- library -------------------------------------------------------------

  Widget _libraryView() {
    final accent = _settings.accent;
    final list = _visible;
    final wide = _wideLayout;
    final smartLists = _smartPlaylists();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 12, 2),
          child: Row(
            children: [
              Text(
                _t('YOUR MUSIC'),
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2,
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: _focusMode ? _t('Show controls') : _t('Focus mode'),
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() => _focusMode = !_focusMode),
                icon: Icon(
                  _focusMode ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                  size: 19,
                  color: _focusMode ? accent : Colors.white,
                ),
              ),
              if (!_focusMode) ...[
                IconButton(
                  tooltip: _t('Assistant'),
                  visualDensity: VisualDensity.compact,
                  onPressed: _openAssistant,
                  icon: Icon(Icons.auto_awesome_rounded, size: 19, color: accent),
                ),
                IconButton(
                  tooltip: _t('Shuffle all'),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _playAll(shuffle: true),
                  icon: Icon(Icons.shuffle_rounded, size: 19, color: accent),
                ),
                IconButton(
                  tooltip: _t('Play all'),
                  visualDensity: VisualDensity.compact,
                  onPressed: _playAll,
                  icon: Icon(Icons.play_circle_outline_rounded, size: 21, color: accent),
                ),
                PopupMenuButton<int>(
                  tooltip: _t('Sort'),
                  icon: const Icon(Icons.sort_rounded, size: 19, color: Colors.white),
                  color: _panelHigh,
                  onSelected: (v) => _updateSettings(_settings.copyWith(sortMode: v)),
                  itemBuilder: (_) => [
                    for (var i = 0; i < _sortNames.length; i++)
                      PopupMenuItem(
                        value: i,
                        child: Row(
                          children: [
                            if (_settings.sortMode == i)
                              Icon(Icons.check, size: 16, color: accent)
                            else
                              const SizedBox(width: 16),
                            const SizedBox(width: 8),
                            Text(_t(_sortNames[i])),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
              IconButton(
                tooltip: _t('Updates'),
                visualDensity: VisualDensity.compact,
                onPressed: _openUpdateInbox,
                icon: Badge(
                  isLabelVisible: _unreadUpdates > 0,
                  label: Text('$_unreadUpdates'),
                  backgroundColor: accent,
                  textColor: Colors.black,
                  child: const Icon(Icons.notifications_none_rounded, size: 20),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search, color: Colors.white),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () {
                              _search.clear();
                              setState(() {});
                            },
                          ),
                    hintText: _t('Search tracks, artists, albums'),
                    filled: true,
                    fillColor: _panel,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: _t('Advanced search'),
                onPressed: _openAdvancedSearch,
                icon: Badge(
                  isLabelVisible: _advActive > 0,
                  label: Text('$_advActive'),
                  backgroundColor: accent,
                  textColor: Colors.black,
                  child: Icon(
                    Icons.tune_rounded,
                    size: 20,
                    color: _advActive > 0 ? accent : Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (!_focusMode)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: _dashboard(compact: !wide),
          ),
        if (!_focusMode && _settings.libraryTools && _search.text.trim().isEmpty && _filter == 0)
          _continueShelf(),
        if (!_focusMode)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        label: Text('${_tracks.length} · ${_t('All')}'),
                        selected: _filter == 0,
                        selectedColor: accent.withValues(alpha: .2),
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _filter = 0),
                        visualDensity: VisualDensity.compact,
                      ),
                      const SizedBox(width: 6),
                      FilterChip(
                        avatar: Icon(
                          _filter == 1 ? Icons.favorite : Icons.favorite_border,
                          size: 15,
                          color: _filter == 1 ? accent : Colors.white,
                        ),
                        label: Text('${_favorites.length}'),
                        selected: _filter == 1,
                        selectedColor: accent.withValues(alpha: .2),
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _filter = 1),
                        visualDensity: VisualDensity.compact,
                      ),
                      const SizedBox(width: 6),
                      FilterChip(
                        avatar: Icon(
                          Icons.history_rounded,
                          size: 15,
                          color: _filter == 2 ? accent : Colors.white,
                        ),
                        label: Text('${_t('Recent')} · ${_recent.length}'),
                        selected: _filter == 2,
                        selectedColor: accent.withValues(alpha: .2),
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _filter = 2),
                        visualDensity: VisualDensity.compact,
                      ),
                      const SizedBox(width: 6),
                      FilterChip(
                        avatar: Icon(
                          Icons.local_fire_department_rounded,
                          size: 15,
                          color: _filter == 3 ? accent : Colors.white,
                        ),
                        label: Text(_t('Top')),
                        selected: _filter == 3,
                        selectedColor: accent.withValues(alpha: .2),
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _filter = 3),
                        visualDensity: VisualDensity.compact,
                      ),
                      const SizedBox(width: 6),
                      if (_settings.libraryTools) ...[
                        ActionChip(
                          avatar: Icon(Icons.queue_music_rounded, size: 15, color: accent),
                          label: Text(_t('Playlists')),
                          onPressed: _openPlaylists,
                          visualDensity: VisualDensity.compact,
                        ),
                        const SizedBox(width: 6),
                        ActionChip(
                          avatar: Icon(Icons.folder_open_rounded, size: 15, color: accent),
                          label: Text(_t('Browse')),
                          onPressed: _openBrowse,
                          visualDensity: VisualDensity.compact,
                        ),
                        const SizedBox(width: 6),
                        ActionChip(
                          avatar: Icon(Icons.insights_rounded, size: 15, color: accent),
                          label: Text(_t('Recap')),
                          onPressed: _openRecap,
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (!wide)
                PopupMenuButton<int>(
                  tooltip: _t('Smart lists'),
                  icon: Icon(Icons.auto_awesome_motion_rounded, size: 18, color: accent),
                  color: _panelHigh,
                  onSelected: (i) => _openSmartList(smartLists[i].key, smartLists[i].value),
                  itemBuilder: (_) => [
                    for (var i = 0; i < smartLists.length; i++)
                      PopupMenuItem(
                        value: i,
                        child: Text('${smartLists[i].key} · ${smartLists[i].value.length}'),
                      ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 2),
        if (wide && !_focusMode) _smartRow(),
        Expanded(
          child: _loading
              ? _librarySkeleton()
              : _error != null
              ? _empty(_error!, Icons.error_outline)
              : list.isEmpty
              ? _empty(
                  _tracks.isEmpty
                      ? 'No music found on this device. Add audio files and refresh.'
                      : _filter == 1
                      ? 'No favorites yet. Tap the heart on a track.'
                      : _filter == 2
                      ? 'Nothing played yet.'
                      : _filter == 3
                      ? 'No play counts yet.'
                      : 'No matching tracks.',
                  Icons.music_off_outlined,
                  action: _tracks.isEmpty
                      ? TextButton(
                          onPressed: () => _loadLibrary(force: true),
                          child: Text(_t('Rescan library')),
                        )
                      : (_search.text.isNotEmpty || _filter != 0 || _advActive > 0)
                      ? TextButton(
                          onPressed: () {
                            _search.clear();
                            setState(() {
                              _filter = 0;
                              _advDuration = 0;
                              _advFormat = '';
                              _advBitrate = 0;
                              _advYear = 0;
                            });
                          },
                          child: Text(_t('Clear filters')),
                        )
                      : null,
                )
              : RefreshIndicator(
                  color: accent,
                  backgroundColor: _panel,
                  onRefresh: () => _loadLibrary(force: true),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
                    itemCount: list.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 4),
                    itemBuilder: (_, i) {
                      final t = list[i];
                      final active = t.id == '${_state['trackId'] ?? ''}';
                      final fav = _favorites.contains(t.id);
                      final rating = _ratingMap()[t.id] ?? 0;
                      return GestureDetector(
                        onSecondaryTap: () => _showTrackActions(t),
                        child: ListTile(
                          onTap: () => _play(t),
                          onLongPress: () => _showTrackActions(t),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          tileColor: active ? accent.withValues(alpha: .12) : null,
                          leading: _Artwork(
                            albumId: t.albumId,
                            size: 42,
                            active: active,
                            art: _albumArt,
                          ),
                          title: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  t.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                                    color: active ? accent : Colors.white,
                                  ),
                                ),
                              ),
                              if (active) ...[
                                const SizedBox(width: 6),
                                _MiniBars(
                                  playing: _state['isPlaying'] == true,
                                  color: accent,
                                ),
                              ],
                            ],
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                t.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white, fontSize: 12),
                              ),
                              if (t.qualityLabel.isNotEmpty)
                                Text(
                                  t.qualityLabel,
                                  maxLines: 1,
                                  style: TextStyle(
                                    color: t.isHighQuality ? accent.withValues(alpha: .8) : Colors.white,
                                    fontSize: 11,
                                    fontWeight: t.isHighQuality ? FontWeight.w700 : null,
                                  ),
                                ),
                            ],
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _time(t.durationMs),
                                style: const TextStyle(color: Colors.white, fontSize: 11),
                              ),
                              if (rating > 0) ...[
                                Icon(Icons.star_rounded, size: 13, color: accent),
                                Text('$rating', style: TextStyle(fontSize: 10, color: accent)),
                                const SizedBox(width: 2),
                              ],
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: fav ? _t('Remove from favorites') : _t('Add to favorites'),
                                onPressed: () => _toggleFavorite(t),
                                icon: Icon(
                                  fav ? Icons.favorite : Icons.favorite_border,
                                  size: 17,
                                  color: fav ? accent : Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }

  // -- smart library widgets ----------------------------------------------

  Widget _librarySkeleton() => const _SkeletonList(rows: 9);

  Widget _dashboard({bool compact = false}) {
    final plays = _playCounts.values.fold<int>(0, (sum, v) => sum + v);
    final artists = _tracks.map((t) => t.artist).where((a) => a.trim().isNotEmpty).toSet().length;
    final albums = _tracks.map((t) => t.albumId).where((id) => id > 0).toSet().length;
    final topId = _playCounts.isEmpty
        ? null
        : _playCounts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
    final topMatches = _tracks.where((t) => t.id == topId).toList();
    final topTitle = topMatches.isEmpty ? null : topMatches.first.title;
    Widget stat(String label, String value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          Text(label, style: const TextStyle(fontSize: 11, color: Colors.white)),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        children: [
          Row(
            children: [
              stat(_t('Tracks'), '${_tracks.length}'),
              stat(_t('Artists'), '$artists'),
              stat(_t('Albums'), '$albums'),
              stat(_t('Plays'), '$plays'),
            ],
          ),
          if (!compact && topTitle != null) ...[
            const SizedBox(height: 6),
            InkWell(
              onTap: () {
                final lists = _smartPlaylists();
                final most = lists.firstWhere(
                  (e) => e.key == 'Most played',
                  orElse: () => MapEntry('Most played', <Track>[]),
                );
                _openSmartList(most.key, most.value);
              },
              child: Row(
                children: [
                  Icon(Icons.local_fire_department_rounded, size: 13, color: _settings.accent),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      '${_t('Most played')}: $topTitle',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<Track> get _continueTracks {
    final byId = {for (final t in _tracks) t.id: t};
    final seen = <String>{};
    final list = <Track>[];
    for (final row in _recent) {
      final id = '${row['id'] ?? ''}';
      if (id.isEmpty || !seen.add(id)) continue;
      final track = byId[id];
      if (track == null) continue;
      list.add(track);
      if (list.length >= 10) break;
    }
    return list;
  }

  Future<void> _resumeFrom(List<Track> shelf, int index) async {
    if (index < 0 || index >= shelf.length) return;
    final track = shelf[index];
    await _playTracks(shelf, index);
    final saved = _bookMap()[track.id] ?? 0;
    if (saved > 5000) {
      try {
        await _playerChannel.invokeMethod('seekTo', saved);
        await _refreshState();
      } catch (_) {}
    }
  }

  Widget _continueShelf() {
    final shelf = _continueTracks;
    if (shelf.isEmpty) return const SizedBox.shrink();
    final positions = _bookMap();
    final currentId = '${_state['trackId'] ?? ''}';
    final accent = _settings.accent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 2, 20, 6),
          child: Text(
            _t('CONTINUE LISTENING'),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 2,
            ),
          ),
        ),
        SizedBox(
          height: 84,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: shelf.length,
            itemBuilder: (_, i) {
              final track = shelf[i];
              final saved = positions[track.id] ?? 0;
              final progress = track.durationMs > 0 ? (saved / track.durationMs).clamp(0.0, 1.0) : 0.0;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _resumeFrom(shelf, i),
                  child: Container(
                    width: 210,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _panel,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: track.id == currentId
                            ? accent.withValues(alpha: .6)
                            : Colors.white10,
                      ),
                    ),
                    child: Row(
                      children: [
                        _Artwork(
                          albumId: track.albumId,
                          size: 56,
                          art: _albumArt,
                          active: track.id == currentId,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                track.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                              Text(
                                track.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 10, color: Colors.white),
                              ),
                              const SizedBox(height: 4),
                              if (progress > 0) ...[
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(2),
                                  child: LinearProgressIndicator(
                                    value: progress,
                                    minHeight: 3,
                                    backgroundColor: Colors.white12,
                                    color: accent,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${_time(saved)} / ${_time(track.durationMs)}',
                                  style: const TextStyle(fontSize: 9, color: Colors.white),
                                ),
                              ] else
                                Text(
                                  _t('Tap to continue'),
                                  style: const TextStyle(fontSize: 9, color: Colors.white),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 6),
      ],
    );
  }

  Widget _smartRow() {
    final lists = _smartPlaylists();
    final accent = _settings.accent;
    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          for (final entry in lists)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ActionChip(
                avatar: Icon(
                  _smartIcon(entry.key),
                  size: 14,
                  color: entry.value.isEmpty ? Colors.white : accent,
                ),
                label: Text(
                  '${entry.key} · ${entry.value.length}',
                  style: const TextStyle(fontSize: 11),
                ),
                onPressed: () => _openSmartList(entry.key, entry.value),
              ),
            ),
        ],
      ),
    );
  }

  IconData _smartIcon(String name) => switch (name) {
    'Most played' => Icons.local_fire_department_rounded,
    'Forgotten' => Icons.history_toggle_off_rounded,
    'Long tracks' => Icons.timer_outlined,
    'Books' => Icons.menu_book_rounded,
    'Duplicates' => Icons.content_copy_rounded,
    'Missing album' => Icons.album_outlined,
    'Rated' => Icons.star_rounded,
    _ => Icons.favorite_rounded,
  };

  // -- now playing ---------------------------------------------------------

  Widget _nowPlayingView(Track? current, bool playing) {
    final accent = _settings.accent;
    if (current == null) {
      return _empty(
        'Choose a track from your library to start listening.',
        Icons.headphones_rounded,
      );
    }
    final rawDuration = (_state['durationMs'] as num?)?.toInt() ?? 0;
    final duration = rawDuration > 0 ? rawDuration : current.durationMs;
    final position = (_state['positionMs'] as num?)?.toInt() ?? 0;
    final shuffleEnabled = _state['shuffleEnabled'] == true;
    final repeatMode = (_state['repeatMode'] as num?)?.toInt() ?? 0;
    final shown = (_seekDrag ?? position.toDouble()).clamp(
      0.0,
      duration > 0 ? duration.toDouble() : 1.0,
    );
    final favorite = _favorites.contains(current.id);
    final artwork = _Artwork(
      albumId: current.albumId,
      size: 260,
      active: true,
      art: _albumArt,
      fallback: const Center(child: _Logo(size: 110)),
    );
    final mood = _settings.moodTheme ? _moodColor : null;
    final bass = ((_state['bassEnergy'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0);
    return Container(
      decoration: mood == null
          ? null
          : BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.topCenter,
                radius: 1.1,
                colors: [mood.withValues(alpha: .22), Colors.transparent],
              ),
            ),
      child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                _t('NOW PLAYING'),
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2,
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: _lyricsOnArt ? _t('Hide lyrics on cover') : _t('Show lyrics on cover'),
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() => _lyricsOnArt = !_lyricsOnArt),
                icon: Icon(
                  _lyricsOnArt ? Icons.album_outlined : Icons.subtitles_rounded,
                  size: 19,
                  color: _lyricsOnArt ? accent : Colors.white,
                ),
              ),
              IconButton(
                tooltip: _t('Lyrics'),
                visualDensity: VisualDensity.compact,
                onPressed: () => _openLyrics(current),
                icon: Icon(Icons.lyrics_outlined, size: 19, color: accent),
              ),
              IconButton(
                tooltip: _t('Full-screen lyrics'),
                visualDensity: VisualDensity.compact,
                onPressed: () => _openFullLyrics(current),
                icon: const Icon(Icons.fullscreen_rounded, size: 19, color: Colors.white),
              ),
              IconButton(
                tooltip: _t('Vinyl mode'),
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() => _vinyl = !_vinyl),
                icon: Icon(
                  Icons.album_rounded,
                  size: 19,
                  color: _vinyl ? accent : Colors.white,
                ),
              ),
              IconButton(
                tooltip: _t('Random'),
                visualDensity: VisualDensity.compact,
                onPressed: () => _playAll(shuffle: true),
                icon: Icon(Icons.casino_outlined, size: 19, color: accent),
              ),
              TextButton.icon(
                onPressed: _openQueue,
                icon: const Icon(Icons.queue_music_rounded, size: 17),
                label: Text(_t('Queue')),
                style: TextButton.styleFrom(
                  foregroundColor: accent,
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          GestureDetector(
            onHorizontalDragEnd: (details) {
              final velocity = details.primaryVelocity ?? 0;
              if (velocity < -250) {
                _control('next');
              } else if (velocity > 250) {
                _control('previous');
              }
            },
            child: AnimatedScale(
            scale: playing ? 1 : .95,
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutBack,
            child: AnimatedContainer(
            duration: const Duration(milliseconds: 650),
            curve: Curves.easeOut,
            height: 260,
            width: 260,
            decoration: BoxDecoration(
              color: _panel,
              borderRadius: BorderRadius.circular(_vinyl ? 130 : 28),
              border: Border.all(color: Colors.white10),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: .10 + .28 * bass),
                  blurRadius: 30 + 45 * bass,
                  spreadRadius: 2 + 8 * bass,
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: _lyricsOnArt
                ? _ArtLyrics(
                    track: current,
                    accent: accent,
                    style: _lyricsArtStyleMap(),
                    tr: _t,
                    onCustomize: _openLyricsArtStyle,
                    offsetMs: _settings.lyricsOffsetMs,
                  )
                : _vinyl
                ? ClipOval(child: _SpinningArt(spinning: playing, child: artwork))
                : artwork,
          ),
          ),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      current.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      current.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: favorite ? _t('Remove favorite') : _t('Favorite'),
                onPressed: () => _toggleFavorite(current),
                icon: Icon(
                  favorite ? Icons.favorite : Icons.favorite_border,
                  color: favorite ? accent : Colors.white,
                ),
              ),
            ],
          ),
          if (current.qualityLabel.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _panelHigh,
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Text(
                    current.qualityLabel,
                    style: TextStyle(
                      color: current.isHighQuality ? accent : Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (current.isHighQuality) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: .18),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Text(
                      'HQ',
                      style: TextStyle(
                        color: accent,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
          const SizedBox(height: 12),
          if (_seekDrag != null)
            Text(
              _time(_seekDrag!.toInt()),
              style: TextStyle(color: accent, fontSize: 20, fontWeight: FontWeight.w800),
            ),
          Slider(
            value: shown.toDouble(),
            min: 0,
            max: duration > 0 ? duration.toDouble() : 1,
            onChanged: duration > 0
                ? (v) => setState(() => _seekDrag = v)
                : null,
            onChangeEnd: (v) {
              setState(() => _seekDrag = null);
              _control('seekTo', v.toInt());
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                Text(_time(shown.toInt()), style: const TextStyle(color: Colors.white, fontSize: 12)),
                const Spacer(),
                Text(_time(duration), style: const TextStyle(color: Colors.white, fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(height: 2),
          _nextUpLine(),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(
                tooltip: shuffleEnabled ? _t('Shuffle on') : _t('Shuffle off'),
                visualDensity: VisualDensity.compact,
                onPressed: () => _control('toggleShuffle'),
                icon: Icon(
                  Icons.shuffle_rounded,
                  color: shuffleEnabled ? accent : Colors.white,
                ),
              ),
              IconButton(
                tooltip: _t('Previous'),
                visualDensity: VisualDensity.compact,
                onPressed: () => _control('previous'),
                icon: const Icon(Icons.skip_previous_rounded),
                iconSize: 34,
              ),
              IconButton(
                tooltip: _t('Back 10 seconds'),
                visualDensity: VisualDensity.compact,
                onPressed: () => _seekBy(-10000),
                icon: const Icon(Icons.replay_10_rounded),
                iconSize: 28,
              ),
              _GlowPlayButton(
                accent: accent,
                playing: playing,
                onPressed: () => _control('togglePlay'),
                tr: _t,
              ),
              IconButton(
                tooltip: _t('Forward 10 seconds'),
                visualDensity: VisualDensity.compact,
                onPressed: () => _seekBy(10000),
                icon: const Icon(Icons.forward_10_rounded),
                iconSize: 28,
              ),
              IconButton(
                tooltip: _t('Next'),
                visualDensity: VisualDensity.compact,
                onPressed: () => _control('next'),
                icon: const Icon(Icons.skip_next_rounded),
                iconSize: 34,
              ),
              IconButton(
                tooltip: repeatMode == 1
                    ? _t('Repeat one')
                    : repeatMode == 2
                    ? _t('Repeat all')
                    : _t('Repeat off'),
                visualDensity: VisualDensity.compact,
                onPressed: () => _control('cycleRepeat'),
                icon: Icon(
                  repeatMode == 1 ? Icons.repeat_one_rounded : Icons.repeat_rounded,
                  color: repeatMode == 0 ? Colors.white : accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            alignment: WrapAlignment.center,
            children: [
              _quickAction(Icons.auto_awesome_rounded, 'Assistant', _openAssistant),
              _quickAction(
                Icons.directions_car_rounded,
                'Car mode',
                () => _openCarMode(current),
              ),
              _quickAction(
                Icons.cast_rounded,
                'Cast',
                () => _playerChannel.invokeMethod('showCastDialog'),
              ),
              _quickAction(Icons.auto_awesome_motion_rounded, 'Smart queue', _smartQueue),
              _quickAction(
                Icons.picture_in_picture_alt_rounded,
                'Island',
                _openIslandStudio,
              ),
              _quickAction(Icons.bedtime_outlined, 'Sleep 15', () => _setSleepTimer(15)),
              _quickAction(
                Icons.equalizer_rounded,
                'EQ',
                () => _setDsp({
                  'eqEnabled': _dsp['eqEnabled'] != true,
                  'processed': true,
                }),
              ),
              _quickAction(
                favorite ? Icons.favorite : Icons.favorite_border,
                'Favorite',
                () => _toggleFavorite(current),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 84,
            child: _SpectrumBars(
              accent: accent,
              profile: _effectiveProfile,
              style: _settings.vizStyle,
            ),
          ),
          const SizedBox(height: 10),
          _mixPanel(),
          const SizedBox(height: 10),
          _sleepTimerPanel(),
          const SizedBox(height: 10),
          _abPanel(position),
        ],
      ),
      ),
    );
  }

  Widget _quickAction(IconData icon, String label, VoidCallback? onTap) => ActionChip(
    avatar: Icon(icon, size: 14),
    label: Text(_t(label), style: const TextStyle(fontSize: 11)),
    visualDensity: VisualDensity.compact,
    onPressed: onTap,
  );

  Widget _abPanel(int position) {
    final accent = _settings.accent;
    final a = (_state['abA'] as num?)?.toInt() ?? -1;
    final b = (_state['abB'] as num?)?.toInt() ?? -1;
    final active = a >= 0 && b > a;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.repeat_rounded, size: 16, color: Colors.white),
              const SizedBox(width: 7),
              Text(
                _t('A-B LOOP'),
                style: const TextStyle(color: Colors.white, fontSize: 11, letterSpacing: 1.5, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              Text(
                active ? '${_time(a)} → ${_time(b)}' : _t('Off'),
                style: TextStyle(color: active ? accent : Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Wrap(
            spacing: 6,
            children: [
              ChoiceChip(
                label: Text('${_t('Set A')} · ${_time(position)}'),
                selected: a >= 0,
                selectedColor: accent.withValues(alpha: .22),
                visualDensity: VisualDensity.compact,
                onSelected: (_) => _setAb(position, b),
              ),
              ChoiceChip(
                label: Text('${_t('Set B')} · ${_time(position)}'),
                selected: active,
                selectedColor: accent.withValues(alpha: .22),
                visualDensity: VisualDensity.compact,
                onSelected: (_) => _setAb(a, position),
              ),
              ChoiceChip(
                label: Text(_t('Clear')),
                selected: false,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => _setAb(-1, -1),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showTrackActions(Track track) async {
    final favorite = _favorites.contains(track.id);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: _panel,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: _Artwork(albumId: track.albumId, size: 42, art: _albumArt),
              title: Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(track.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            const Divider(height: 1, color: Colors.white12),
            ListTile(
              leading: const Icon(Icons.playlist_play_rounded),
              title: Text(_t('Play next')),
              onTap: () async {
                Navigator.of(sheet).pop();
                try {
                  await _playerChannel.invokeMethod('playNext', {'track': track.toMap()});
                } catch (_) {}
              },
            ),
            ListTile(
              leading: Icon(favorite ? Icons.favorite : Icons.favorite_border),
              title: Text(favorite ? _t('Remove favorite') : _t('Add to favorites')),
              onTap: () {
                Navigator.of(sheet).pop();
                _toggleFavorite(track);
              },
            ),
            ListTile(
              leading: const Icon(Icons.star_outline_rounded),
              title: Text(_t('Rating')),
              trailing: Text(
                (_ratingMap()[track.id] ?? 0) > 0 ? '${_ratingMap()[track.id]} ★' : _t('Not rated'),
                style: const TextStyle(fontSize: 12),
              ),
              onTap: () {
                Navigator.of(sheet).pop();
                _showRatingDialog(track);
              },
            ),
            if (_settings.libraryTools)
              ListTile(
                leading: const Icon(Icons.queue_music_rounded),
                title: Text(_t('Add to playlist')),
                onTap: () {
                  Navigator.of(sheet).pop();
                  _addToPlaylist(track);
                },
              ),
            if (_settings.libraryTools)
              ListTile(
                leading: const Icon(Icons.edit_note_rounded),
                title: Text(_t('Edit tags')),
                onTap: () {
                  Navigator.of(sheet).pop();
                  _editTags(track);
                },
              ),
            if (_settings.libraryTools)
              ListTile(
                leading: const Icon(Icons.image_outlined),
                title: Text(_t('Change cover')),
                onTap: () {
                  Navigator.of(sheet).pop();
                  _changeCover(track);
                },
              ),
            if (_settings.libraryTools && _coverOverrideMap().containsKey('${track.albumId}'))
              ListTile(
                leading: const Icon(Icons.hide_image_outlined),
                title: Text(_t('Reset cover')),
                onTap: () {
                  Navigator.of(sheet).pop();
                  _removeCover(track);
                },
              ),
            if (_settings.libraryTools)
              ListTile(
                leading: const Icon(Icons.content_cut_rounded),
                title: Text(_t('Trim and export')),
                onTap: () {
                  Navigator.of(sheet).pop();
                  _trimExport(track);
                },
              ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
              title: Text(
                _t('Delete song'),
                style: const TextStyle(color: Colors.redAccent),
              ),
              onTap: () {
                Navigator.of(sheet).pop();
                _deleteTrack(track);
              },
            ),
            ListTile(
              leading: const Icon(Icons.share_rounded),
              title: Text(_t('Share track')),
              onTap: () {
                Navigator.of(sheet).pop();
                _shareTrack(track);
              },
            ),
            ListTile(
              leading: const Icon(Icons.smart_display_outlined),
              title: Text(_t('Open on YouTube')),
              onTap: () async {
                Navigator.of(sheet).pop();
                try {
                  await _settingsChannel.invokeMethod(
                    'openUrl',
                    'https://www.youtube.com/results?search_query=${Uri.encodeComponent('${track.title} ${track.artist}')}',
                  );
                } catch (_) {}
              },
            ),
            ListTile(
              leading: const Icon(Icons.info_outline_rounded),
              title: Text(_t('Track details')),
              onTap: () {
                Navigator.of(sheet).pop();
                showDialog<void>(
                  context: context,
                  builder: (dialog) => AlertDialog(
                    backgroundColor: _panel,
                    title: Text(_t('Track details')),
                    content: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _detailRow(_t('Title'), track.title),
                        _detailRow(_t('Artist'), track.artist),
                        _detailRow(_t('Album'), track.album),
                        _detailRow(_t('Format'), track.qualityLabel),
                        _detailRow(_t('Duration'), _time(track.durationMs)),
                        _detailRow('URI', track.uri),
                      ],
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(dialog).pop(),
                        child: Text(_t('Close')),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 74,
          child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 12)),
        ),
        Expanded(
          child: Text(value.isEmpty ? '—' : value, style: const TextStyle(fontSize: 12)),
        ),
      ],
    ),
  );

  List<Map<String, String>> get _streams {
    try {
      final list = jsonDecode(_settings.streams) as List<dynamic>;
      return [
        for (final entry in list.whereType<Map>())
          {'name': '${entry['name'] ?? ''}', 'url': '${entry['url'] ?? ''}'},
      ];
    } catch (_) {
      return [];
    }
  }

  void _saveStreams(List<Map<String, String>> list) =>
      _updateSettings(_settings.copyWith(streams: jsonEncode(list)));

  Future<void> _playStream(Map<String, String> station) async {
    try {
      await _playerChannel.invokeMethod('playStream', {
        'url': station['url'],
        'title': station['name'],
      });
      await _refreshState();
    } catch (_) {}
  }

  Future<void> _addStreamDialog() async {
    final name = TextEditingController();
    final url = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        backgroundColor: _panel,
        title: Text(_t('Add station')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: InputDecoration(labelText: _t('Station name')),
            ),
            TextField(
              controller: url,
              decoration: const InputDecoration(labelText: 'URL', hintText: 'https://...'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(),
            child: Text(_t('Cancel')),
          ),
          TextButton(
            onPressed: () {
              final link = url.text.trim();
              if (link.isNotEmpty) {
                final label = name.text.trim();
                _saveStreams([
                  ..._streams,
                  {'name': label.isEmpty ? link : label, 'url': link},
                ]);
              }
              Navigator.of(dialog).pop();
            },
            child: Text(_t('Save')),
          ),
        ],
      ),
    );
    name.dispose();
    url.dispose();
  }

  Future<void> _exportBackup() async {
    try {
      await _settingsChannel.invokeMethod('exportSettings', jsonEncode(_settings.toMap()));
    } catch (_) {}
  }

  Future<void> _importBackup() async {
    try {
      final text = await _settingsChannel.invokeMethod<String>('importSettings');
      if (text == null || text.isEmpty || !mounted) return;
      final decoded = jsonDecode(text);
      if (decoded is! Map) return;
      _updateSettings(AppSettings.fromMap(decoded));
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(_t('Settings restored.')),
          behavior: SnackBarBehavior.floating,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 400));
      if (mounted) await _loadLibrary(force: true);
    } catch (_) {}
  }

  String _m3uText(List<Track> tracks) {
    final buffer = StringBuffer('#EXTM3U\n');
    for (final t in tracks) {
      final seconds = (t.durationMs / 1000).round();
      buffer.writeln('#EXTINF:$seconds,${t.artist} - ${t.title}');
      buffer.writeln(t.uri);
    }
    return buffer.toString();
  }

  Future<void> _exportM3u() async {
    final tracks = _visible;
    if (tracks.isEmpty) return;
    try {
      await _settingsChannel.invokeMethod('shareText', _m3uText(tracks));
    } catch (_) {}
  }

  /// Imports an M3U/M3U8 file as a playlist: entries are matched by MediaStore
  /// URI first, then by the EXTINF artist/title, then by file name.
  Future<void> _importM3u() async {
    String? text;
    try {
      text = await _settingsChannel.invokeMethod<String>('importPlaylistFile');
    } catch (_) {}
    if (text == null || text.trim().isEmpty || !mounted) return;
    final source = text.replaceFirst('\uFEFF', '');
    final byUri = {for (final t in _tracks) t.uri: t};
    final byId = {for (final t in _tracks) t.id: t};
    final byTitleArtist = <String, Track>{
      for (final t in _tracks) '${t.title}|${t.artist}'.toLowerCase(): t,
    };
    final byTitle = <String, Track>{};
    for (final t in _tracks) {
      byTitle.putIfAbsent(t.title.toLowerCase(), () => t);
    }
    final ids = <String>[];
    String? lastInfo;
    for (final raw in source.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      if (line.startsWith('#EXTINF')) {
        final comma = line.indexOf(',');
        lastInfo = comma >= 0 ? line.substring(comma + 1).trim() : null;
        continue;
      }
      if (line.startsWith('#')) continue;
      Track? match = byUri[line] ?? byId[line];
      if (match == null) {
        try {
          final decoded = Uri.decodeFull(line);
          match = byUri[decoded] ?? byId[decoded];
        } catch (_) {}
      }
      if (match == null && lastInfo != null) {
        final dash = lastInfo.indexOf(' - ');
        if (dash > 0) {
          final artist = lastInfo.substring(0, dash).trim().toLowerCase();
          final title = lastInfo.substring(dash + 3).trim().toLowerCase();
          match = byTitleArtist['$title|$artist'];
        }
      }
      if (match == null) {
        final name = line.split(RegExp(r'[\\/]')).last;
        final base = name.contains('.') ? name.substring(0, name.lastIndexOf('.')) : name;
        match = byTitle[base.toLowerCase()];
      }
      if (match != null && !ids.contains(match.id)) ids.add(match.id);
      lastInfo = null;
    }
    if (ids.isEmpty) {
      _reportError(_t('No tracks from this file were found in your library.'));
      return;
    }
    final name = await _askName(_t('Import playlist'), initial: _t('Imported playlist'));
    if (name == null || !mounted) return;
    final list = _playlistList()..removeWhere((p) => p['name'] == name);
    list.insert(0, {'name': name, 'ids': ids});
    _savePlaylists(list);
    _reportError('${_t('Imported')} ${ids.length} ${_t('tracks')} → $name');
  }

  Future<void> _openLyrics(Track track) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _panel,
      showDragHandle: true,
      builder: (_) => FractionallySizedBox(
        heightFactor: .92,
        child: _LyricsSheet(
          track: track,
          accent: _settings.accent,
          tr: _t,
          offsetMs: _settings.lyricsOffsetMs,
          onOffsetChanged: (v) =>
              _updateSettings(_settings.copyWith(lyricsOffsetMs: v)),
        ),
      ),
    );
  }

  Future<void> _openQueue() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: _panel,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => FractionallySizedBox(
        heightFactor: .85,
        child: _QueueSheet(accent: _settings.accent, tr: _t),
      ),
    );
    await _refreshState();
  }

  Widget _nextUpLine() {
    final title = '${_state['nextTitle'] ?? ''}';
    final artist = '${_state['nextArtist'] ?? ''}';
    if (title.isEmpty) return const SizedBox.shrink();
    return Row(
      children: [
        const Icon(Icons.skip_next_rounded, size: 14, color: Colors.white),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            '${_t('Next')}: $title${artist.isEmpty ? '' : ' · $artist'}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontSize: 11),
          ),
        ),
      ],
    );
  }

  Widget _mixPanel() {
    final accent = _settings.accent;
    final bass = ((_dsp['bass'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0);
    final spatial = _dsp['spatial'] == true;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.tune_rounded, size: 16, color: Colors.white),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  _t('LOW END · 8D'),
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    letterSpacing: 1.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => setState(() => _tab = 2),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                ),
                child: Text(_t('Open controls'), style: TextStyle(color: accent, fontSize: 11)),
              ),
            ],
          ),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (var i = 0; i < 5; i++)
                ChoiceChip(
                  label: Text([_t('Off'), _t('Soft'), _t('Punch'), _t('Heavy'), _t('Club')][i]),
                  selected: (bass * 4).round() == i,
                  selectedColor: accent.withValues(alpha: .22),
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => _setDsp({'bass': i / 4, 'processed': i > 0 || _dsp['processed'] == true}),
                ),
              ChoiceChip(
                avatar: Icon(
                  Icons.threed_rotation,
                  size: 15,
                  color: spatial ? accent : Colors.white,
                ),
                label: Text('8D'),
                selected: spatial,
                selectedColor: accent.withValues(alpha: .22),
                visualDensity: VisualDensity.compact,
                onSelected: (v) => _setDsp({'spatial': v, 'processed': v || _dsp['processed'] == true}),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            _t('Bass and 8D run together; each keeps its own level.'),
            style: TextStyle(color: Colors.white, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _sleepTimerPanel() {
    final active = _state['sleepActive'] == true;
    final endOfTrack = _state['sleepEndsAtTrackEnd'] == true;
    final minutes = (_state['sleepMinutes'] as num?)?.toInt() ?? 0;
    final afterTracks = (_state['sleepAfterTracks'] as num?)?.toInt() ?? 0;
    final endOfAlbum = _state['sleepEndsAtAlbum'] == true;
    final remaining = (_state['sleepRemainingMs'] as num?)?.toInt() ?? -1;
    final accent = _settings.accent;
    final String status;
    if (!active) {
      status = _t('Off');
    } else if (endOfTrack) {
      status = remaining >= 0
          ? '${_t('Ends with track')} · ${_time(remaining)} ${_t('left')}'
          : _t('Ends with track');
    } else if (afterTracks > 0) {
      status = remaining >= 0
          ? '${_t('After')} $afterTracks ${_t('tracks')} · ${_time(remaining)} ${_t('left')}'
          : '${_t('After')} $afterTracks ${_t('tracks')}';
    } else if (endOfAlbum) {
      status = remaining >= 0
          ? '${_t('End of album')} · ${_time(remaining)} ${_t('left')}'
          : _t('End of album');
    } else {
      status = remaining >= 0
          ? '${_time(remaining)} ${_t('left')}'
          : _t('On');
    }
    const options = [5, 10, 15, 30, 60];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bedtime_outlined, size: 16, color: Colors.white),
              const SizedBox(width: 7),
              const Expanded(
                child: Text(
                  'SLEEP TIMER',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    letterSpacing: 1.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                status,
                style: TextStyle(
                  color: active ? accent : Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              ChoiceChip(
                label: Text(_t('Off')),
                selected: !active,
                selectedColor: accent.withValues(alpha: .22),
                visualDensity: VisualDensity.compact,
                onSelected: (_) => _setSleepTimer(0),
              ),
              for (final m in options)
                ChoiceChip(
                  label: Text('$m ${_t('min')}'),
                  selected: active && !endOfTrack && minutes == m,
                  selectedColor: accent.withValues(alpha: .22),
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => _setSleepTimer(m),
                ),
              ChoiceChip(
                label: Text(_t('End of track')),
                selected: active && endOfTrack,
                selectedColor: accent.withValues(alpha: .22),
                visualDensity: VisualDensity.compact,
                onSelected: (_) => _setSleepTimer(0, endOfTrack: true),
              ),
              for (final n in const [3, 5])
                ChoiceChip(
                  label: Text('${_t('After')} $n ${_t('tracks')}'),
                  selected: active && afterTracks == n,
                  selectedColor: accent.withValues(alpha: .22),
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => _setSleepTimer(0, afterTracks: n),
                ),
              ChoiceChip(
                label: Text(_t('End of album')),
                selected: active && endOfAlbum,
                selectedColor: accent.withValues(alpha: .22),
                visualDensity: VisualDensity.compact,
                onSelected: (_) => _setSleepTimer(0, endOfAlbum: true),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            _t('Fades out over the last 10 seconds, then pauses.'),
            style: TextStyle(color: Colors.white, fontSize: 11),
          ),
        ],
      ),
    );
  }

  // -- sound ---------------------------------------------------------------

  Widget _soundView() {
    final accent = _settings.accent;
    final processed = _dsp['processed'] == true;
    final mode = '${_dsp['mode'] ?? 'airpods'}';
    final bass = ((_dsp['bass'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0);
    final clarity = ((_dsp['clarity'] as num?)?.toDouble() ?? 0.35).clamp(0.0, 1.0);
    final spatial = _dsp['spatial'] == true;
    final orbitSpeed = ((_dsp['orbitSpeed'] as num?)?.toDouble() ?? 1).clamp(0.25, 3.0);
    final orbitDepth = ((_dsp['orbitDepth'] as num?)?.toDouble() ?? 0.6).clamp(0.0, 1.0);
    final orbitDirection = (_dsp['orbitDirection'] as num?)?.toInt() ?? 1;
    final speed = ((_dsp['speed'] as num?)?.toDouble() ?? 1).clamp(0.5, 3.0);
    final lockPitch = _dsp['lockPitch'] != false;
    final eqEnabled = _dsp['eqEnabled'] == true;
    final eqRaw = ((_dsp['eqGains'] as List?) ?? const [])
        .map((e) => (e as num).toDouble())
        .toList();
    final eqGains = List<double>.generate(10, (i) => i < eqRaw.length ? eqRaw[i] : 0);
    final eqPreamp = ((_dsp['eqPreamp'] as num?)?.toDouble() ?? 0).clamp(-12.0, 12.0);
    final resample96k = _dsp['resample96k'] == true;
    final upmix71 = _dsp['upmix71'] == true;
    final bassMono = _dsp['bassMono'] == true;
    final stereoWidth = ((_dsp['stereoWidth'] as num?)?.toDouble() ?? 1).clamp(0.0, 2.0);
    final karaoke = _dsp['karaoke'] == true;
    final karaokeAmount = ((_dsp['karaokeAmount'] as num?)?.toDouble() ?? 0.8).clamp(-1.0, 1.0);
    final subBass = ((_dsp['subBass'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0);
    final noiseGate = ((_dsp['noiseGate'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0);
    final denoise = ((_dsp['denoise'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0);
    final crossfeed = ((_dsp['crossfeed'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0);
    final bassFrequency = ((_dsp['bassFrequency'] as num?)?.toDouble() ?? 105).clamp(60.0, 180.0);
    final bassHarmonics = ((_dsp['bassHarmonics'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0);
    final balance = ((_dsp['balance'] as num?)?.toDouble() ?? 0).clamp(-1.0, 1.0);
    final nightMode = _dsp['nightMode'] == true;
    final skipSilence = _dsp['skipSilence'] == true;
    final crossfadeMs = ((_dsp['crossfadeMs'] as num?)?.toInt() ?? 0).clamp(0, 12000);
    final gapless = _dsp['gapless'] != false;
    final replayGain = _dsp['replayGain'] == true;
    final replayGainAlbum = _dsp['replayGainAlbum'] == true;
    final savedProfiles = _soundProfileMap();
    final bassNames = [_t('Off'), _t('Soft'), _t('Punch'), _t('Heavy'), _t('Club')];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        Row(
          children: [
            Text(
              _t('SOUND STUDIO'),
              style: TextStyle(
                fontSize: 11,
                color: Colors.white,
                fontWeight: FontWeight.w700,
                letterSpacing: 2,
              ),
            ),
            const Spacer(),
            Text(
              'BASS ${(bass * 100).round()}% · ${spatial ? '8D ON' : '8D OFF'}',
              style: TextStyle(color: accent, fontSize: 11, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final name in _soundPresets.keys)
              ActionChip(
                label: Text(_t(name)),
                avatar: const Icon(Icons.bolt_rounded, size: 15),
                onPressed: () => _applyPreset(name),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final name in savedProfiles.keys)
              InputChip(
                label: Text(name, style: const TextStyle(fontSize: 11)),
                avatar: Icon(Icons.graphic_eq_rounded, size: 14, color: accent),
                onPressed: () => _applySoundProfile(name),
                onDeleted: () => _deleteSoundProfile(name),
                deleteIcon: const Icon(Icons.close_rounded, size: 13),
              ),
            ActionChip(
              avatar: const Icon(Icons.add_rounded, size: 15),
              label: Text(_t('Save current sound'), style: const TextStyle(fontSize: 11)),
              onPressed: _saveSoundProfile,
            ),
          ],
        ),
        const SizedBox(height: 10),
        _card(
          children: [
            Row(
              children: [
                Icon(Icons.graphic_eq_rounded, color: accent, size: 25),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    _t('Live DSP · A/B'),
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  processed ? 'B · ON' : 'A · RAW',
                  style: TextStyle(
                    color: processed ? accent : Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Switch(
                  value: processed,
                  onChanged: (v) => _setDsp({'processed': v}),
                ),
              ],
            ),
            Text(
              'A bypasses effects; B crossfades to native PCM processing.',
              style: TextStyle(height: 1.4, color: Colors.white, fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(
              Icons.surround_sound_outlined,
              _t('BASS'),
              '${(bass * 100).round()}%',
              switchValue: bass > 0,
              onSwitch: (v) => _setDsp({'bass': v ? .5 : 0, 'processed': v || processed}),
            ),
            Text(
              _t('Adds a low band (frequency below) with mud compensation and a matching presence lift, so the low end grows without swallowing vocals.'),
              style: TextStyle(height: 1.4, color: Colors.white, fontSize: 12),
            ),
            const SizedBox(height: 8),
            Slider(
              value: bass,
              onChanged: (v) => _setDsp({'bass': v, 'processed': v > 0 || processed}),
            ),
            Wrap(
              spacing: 7,
              children: [
                for (var i = 0; i < 5; i++)
                  ChoiceChip(
                    label: Text(bassNames[i]),
                    selected: (bass * 4).round() == i,
                    selectedColor: accent.withValues(alpha: .22),
                    onSelected: (_) => _setDsp({'bass': i / 4, 'processed': i > 0 || processed}),
                  ),
              ],
            ),
            _labeledSlider(
              _t('BASS FREQUENCY'),
              '${bassFrequency.round()} Hz',
              bassFrequency,
              60,
              180,
              (v) => _setDsp({'bassFrequency': v, 'processed': true}),
            ),
            _labeledSlider(
              _t('BASS HARMONICS'),
              '${(bassHarmonics * 100).round()}%',
              bassHarmonics,
              0,
              1,
              (v) => _setDsp({'bassHarmonics': v, 'processed': v > 0 || processed}),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Mono bass')),
              subtitle: Text(
                _t('Center the low end for tighter, cleaner bass'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: bassMono,
              onChanged: (v) => _setDsp({'bassMono': v, 'processed': true}),
            ),
            _labeledSlider(
              _t('SUB-BASS'),
              '${(subBass * 100).round()}%',
              subBass,
              0,
              1,
              (v) => _setDsp({'subBass': v, 'processed': v > 0 || processed}),
            ),
            _labeledSlider(
              _t('NOISE GATE'),
              '${(noiseGate * 100).round()}%',
              noiseGate,
              0,
              1,
              (v) => _setDsp({'noiseGate': v, 'processed': v > 0 || processed}),
            ),
            _labeledSlider(
              _t('SMART DENOISE'),
              '${(denoise * 100).round()}%',
              denoise,
              0,
              1,
              (v) => _setDsp({'denoise': v, 'processed': v > 0 || processed}),
            ),
            Text(
              _t('Sub-bass adds a layer an octave under the bass band; the gate and smart denoise fade hiss between phrases. None change the file.'),
              style: TextStyle(height: 1.4, color: Colors.white, fontSize: 12),
            ),
            _labeledSlider(
              _t('CROSSFEED'),
              '${(crossfeed * 100).round()}%',
              crossfeed,
              0,
              1,
              (v) => _setDsp({'crossfeed': v, 'processed': v > 0 || processed}),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Night mode')),
              subtitle: Text(
                _t('Evens out loud and quiet parts'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: nightMode,
              onChanged: (v) => _setDsp({'nightMode': v, 'processed': v || processed}),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Skip silence')),
              subtitle: Text(
                _t('Skips silent parts (audiobooks, concerts)'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: skipSilence,
              onChanged: _setSkipSilence,
            ),
            _labeledSlider(
              _t('CROSSFADE'),
              crossfadeMs == 0 ? _t('Off') : '${(crossfadeMs / 1000).toStringAsFixed(1)} s',
              crossfadeMs.toDouble(),
              0,
              12000,
              (v) => _setPlayback({'crossfadeMs': v.round()}),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Gapless playback')),
              subtitle: Text(
                _t('Off pauses at the end of every track'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: gapless,
              onChanged: (v) => _setPlayback({'gapless': v}),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('ReplayGain')),
              subtitle: Text(
                _t('Matches the level of every track from its tags'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: replayGain,
              onChanged: (v) => _setPlayback({'replayGain': v}),
            ),
            if (replayGain)
              Wrap(
                spacing: 6,
                children: [
                  ChoiceChip(
                    label: Text(_t('Track gain')),
                    selected: !replayGainAlbum,
                    selectedColor: accent.withValues(alpha: .22),
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => _setPlayback({'replayGainAlbum': false}),
                  ),
                  ChoiceChip(
                    label: Text(_t('Album gain')),
                    selected: replayGainAlbum,
                    selectedColor: accent.withValues(alpha: .22),
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => _setPlayback({'replayGainAlbum': true}),
                  ),
                ],
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Audiobook mode')),
              subtitle: Text(
                _t('Keeps skip silence on and resumes every book where you left it'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: _settings.audiobookMode,
              onChanged: (v) {
                _updateSettings(_settings.copyWith(audiobookMode: v));
                if (v) {
                  final id = '${_state['trackId'] ?? ''}';
                  final pos = (_state['positionMs'] as num?)?.toInt() ?? 0;
                  if (id.isNotEmpty && pos > 0) _bookPositionsLive[id] = pos;
                  if (!skipSilence) _setSkipSilence(true);
                }
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Karaoke · reduce vocals')),
              subtitle: Text(
                _t('Cancels the centered voice while keeping the bass'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: karaoke,
              onChanged: (v) => _setDsp({'karaoke': v, 'processed': v || processed}),
            ),
            if (karaoke)
              _labeledSlider(
                karaokeAmount < 0 ? 'VOCAL ISOLATE' : 'VOICE REMOVAL',
                '${(karaokeAmount.abs() * 100).round()}%',
                karaokeAmount,
                -1,
                1,
                (v) => _setDsp({'karaokeAmount': v}),
              ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(Icons.science_outlined, _t('BASS LAB'), _t('One tap')),
            Text(
              _t('Character presets that combine the bass level, frequency, harmonics and sub-bass.'),
              style: TextStyle(height: 1.4, color: Colors.white, fontSize: 12),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 7,
              runSpacing: 4,
              children: [
                for (final preset in _bassLabPresets.entries)
                  ChoiceChip(
                    label: Text(_t(preset.key)),
                    selected: _bassLabMatches(preset.value),
                    selectedColor: accent.withValues(alpha: .22),
                    onSelected: (_) => _setDsp({...preset.value, 'processed': true}),
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(
              Icons.threed_rotation,
              _t('8D ORBIT'),
              spatial ? 'ON' : 'OFF',
              switchValue: spatial,
              onSwitch: (v) => _setDsp({'spatial': v, 'processed': v || processed}),
            ),
            Text(
              _t('Rotates the stereo image around the head with micro-delay, level panning and a short room reflection. Works together with bass.'),
              style: TextStyle(height: 1.4, color: Colors.white, fontSize: 12),
            ),
            const SizedBox(height: 10),
            _labeledSlider(_t('SPEED'), '${orbitSpeed.toStringAsFixed(2)}×', orbitSpeed, 0.25, 3, (v) => _setDsp({'orbitSpeed': v}), enabled: spatial),
            _labeledSlider(_t('DEPTH · WIDTH'), '${(orbitDepth * 100).round()}%', orbitDepth, 0, 1, (v) => _setDsp({'orbitDepth': v}), enabled: spatial),
            const SizedBox(height: 4),
            Row(
              children: [
                Text(_t('DIRECTION'), style: TextStyle(color: Colors.white, fontSize: 11, letterSpacing: 1.4, fontWeight: FontWeight.w700)),
                const Spacer(),
                SegmentedButton<int>(
                  segments: [
                    ButtonSegment(value: 1, icon: const Icon(Icons.rotate_right, size: 16), label: Text(_t('Right'))),
                    ButtonSegment(value: 0, icon: const Icon(Icons.swap_horiz_rounded, size: 16), label: Text(_t('Both'))),
                    ButtonSegment(value: -1, icon: const Icon(Icons.rotate_left, size: 16), label: Text(_t('Left'))),
                  ],
                  selected: {orbitDirection},
                  style: SegmentedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    selectedBackgroundColor: accent.withValues(alpha: .22),
                  ),
                  onSelectionChanged: (v) => _setDsp({'orbitDirection': v.first}),
                ),
              ],
            ),
            _labeledSlider(
              'STEREO WIDTH',
              '${(stereoWidth * 100).round()}%',
              stereoWidth,
              0,
              2,
              (v) => _setDsp({'stereoWidth': v, 'processed': true}),
            ),
            _labeledSlider(
              _t('BALANCE'),
              balance == 0
                  ? _t('Center')
                  : '${(balance.abs() * 100).round()}% ${balance < 0 ? _t('Left') : _t('Right')}',
              balance,
              -1,
              1,
              (v) => _setDsp({'balance': v, 'processed': true}),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(Icons.auto_awesome_outlined, _t('CLARITY'), '${(clarity * 100).round()}%'),
            Text(
              _t('Vocal presence around 3.2 kHz plus a gentle mud cut under 260 Hz.'),
              style: TextStyle(height: 1.4, color: Colors.white, fontSize: 12),
            ),
            Slider(
              value: clarity,
              onChanged: (v) => _setDsp({'clarity': v}),
            ),
            const SizedBox(height: 4),
            Text(_t('OUTPUT PROFILE'), style: TextStyle(color: Colors.white, fontSize: 11, letterSpacing: 1.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: Text(_t('AirPods · 8D')),
                  selected: mode == 'airpods',
                  selectedColor: accent.withValues(alpha: .22),
                  onSelected: (_) => _setDsp({'mode': 'airpods'}),
                ),
                ChoiceChip(
                  label: Text(_t('Speakers · Tight')),
                  selected: mode == 'speaker',
                  selectedColor: accent.withValues(alpha: .22),
                  onSelected: (_) => _setDsp({'mode': 'speaker'}),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              _t('The profile changes tone and room depth only; Android still picks the real output device.'),
              style: TextStyle(color: Colors.white, fontSize: 11, height: 1.4),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(
              Icons.headphones_rounded,
              _t('DEVICES'),
              _t('${_output['type'] ?? 'unknown'}'),
            ),
            Text(
              _t('The sound profile follows the connected output; pick a model or keep Automatic.'),
              style: const TextStyle(height: 1.4, color: Colors.white, fontSize: 12),
            ),
            if ('${_output['name'] ?? ''}'.isNotEmpty)
              Text(
                '${_t('Connected')}: ${_output['name']}',
                style: TextStyle(color: accent, fontSize: 11),
              ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final name in ['Automatic', ..._deviceProfiles.keys])
                  ChoiceChip(
                    label: Text(_t(name), style: const TextStyle(fontSize: 11)),
                    selected: _settings.deviceProfile == name,
                    selectedColor: accent.withValues(alpha: .22),
                    onSelected: (_) {
                      _updateSettings(_settings.copyWith(deviceProfile: name));
                      if (name == 'Automatic') {
                        _lastAutoOutput = null;
                        _maybeAutoProfile();
                      } else {
                        _applyDeviceProfile(name);
                      }
                    },
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(
              Icons.bar_chart_rounded,
              _t('VISUALIZER'),
              _t(_vizStyleNames[_settings.vizStyle.clamp(0, _vizStyleNames.length - 1)]),
            ),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (var i = 0; i < _vizStyleNames.length; i++)
                  ChoiceChip(
                    label: Text(_t(_vizStyleNames[i]), style: const TextStyle(fontSize: 11)),
                    selected: _settings.vizStyle == i,
                    selectedColor: accent.withValues(alpha: .22),
                    onSelected: (_) => _updateSettings(_settings.copyWith(vizStyle: i)),
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        _eqCard(eqEnabled, eqGains, eqPreamp, processed, accent),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(Icons.multitrack_audio_rounded, _t('AUDIO ENGINE'), '96 kHz · 7.1'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('96 kHz resampler')),
              subtitle: Text(
                _t('SoX-style polyphase resampling for high-rate output'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: resample96k,
              onChanged: (v) => _setDsp({'resample96k': v}),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Upmix to 7.1')),
              subtitle: Text(
                _t('Matrix upmix: center, LFE, rear and side channels'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: upmix71,
              onChanged: (v) => _setDsp({'upmix71': v}),
            ),
            Text(
              _t('Format options apply when the next track starts.'),
              style: const TextStyle(color: Colors.white, fontSize: 11),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _t('PLAYBACK SPEED'),
                    style: TextStyle(fontSize: 11, color: Colors.white, letterSpacing: 1.4, fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  '${speed.toStringAsFixed(2)}×',
                  style: TextStyle(color: accent, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            Slider(
              value: speed,
              min: 0.5,
              max: 3,
              onChanged: (v) => _setPlayback({'speed': v}),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Lock pitch'), style: TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Preserve pitch while changing speed'),
                style: TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: lockPitch,
              onChanged: (v) => _setPlayback({'lockPitch': v}),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => _setDsp({
            'bass': 0.0,
            'clarity': 0.35,
            'spatial': false,
            'orbitSpeed': 1.0,
            'orbitDepth': 0.6,
            'orbitDirection': 1,
            'mode': 'airpods',
          }),
          icon: const Icon(Icons.restart_alt_rounded, size: 18),
          label: Text(_t('Reset sound settings')),
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: const BorderSide(color: Colors.white24),
            padding: const EdgeInsets.symmetric(vertical: 12),
          ),
        ),
      ],
    );
  }

  static const _eqFrequencies = [
    '31', '62', '125', '250', '500', '1k', '2k', '4k', '8k', '16k',
  ];
  static const _eqPresets = <String, List<double>>{
    'Flat': [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    'Rock': [4, 3, 1, -2, -1, 1, 3, 4, 4, 4],
    'Pop': [-1, 1, 3, 4, 3, 1, -1, -1, 0, 1],
    'Jazz': [3, 2, 1, 2, -1, -1, 0, 1, 2, 3],
    'Classical': [4, 3, 2, 1, 0, 0, 0, 1, 2, 3],
    'Bass': [6, 5, 4, 2, 0, 0, 0, 0, 0, 0],
    'Vocal': [-2, -1, 0, 1, 3, 4, 4, 2, 0, -1],
    'Electronic': [4, 3, 0, -2, -1, 1, 2, 3, 4, 5],
  };

  /// Bass characters: each one sets the whole low end in a single tap.
  static const _bassLabPresets = <String, Map<String, dynamic>>{
    'Deep': {
      'bass': 0.5,
      'bassFrequency': 70.0,
      'bassHarmonics': 0.15,
      'subBass': 0.35,
      'bassMono': true,
    },
    'Punch': {
      'bass': 0.6,
      'bassFrequency': 110.0,
      'bassHarmonics': 0.35,
      'subBass': 0.1,
      'bassMono': true,
    },
    'Warm': {
      'bass': 0.4,
      'bassFrequency': 90.0,
      'bassHarmonics': 0.25,
      'subBass': 0.2,
      'bassMono': false,
    },
    'Club': {
      'bass': 0.85,
      'bassFrequency': 125.0,
      'bassHarmonics': 0.3,
      'subBass': 0.4,
      'bassMono': true,
    },
    'Headphones': {
      'bass': 0.45,
      'bassFrequency': 80.0,
      'bassHarmonics': 0.2,
      'subBass': 0.15,
      'bassMono': false,
    },
    'Clean': {
      'bass': 0.0,
      'bassFrequency': 105.0,
      'bassHarmonics': 0.0,
      'subBass': 0.0,
      'bassMono': false,
    },
  };

  bool _bassLabMatches(Map<String, dynamic> preset) {
    double value(String key, double fallback) => (_dsp[key] as num?)?.toDouble() ?? fallback;
    bool near(String key, double tolerance) =>
        (value(key, preset[key] as double) - (preset[key] as num).toDouble()).abs() <= tolerance;
    return near('bass', 0.03) &&
        near('bassFrequency', 3) &&
        near('bassHarmonics', 0.03) &&
        near('subBass', 0.03) &&
        (_dsp['bassMono'] == true) == (preset['bassMono'] == true);
  }

  Widget _eqCard(bool enabled, List<double> gains, double preamp, bool processed, Color accent) => _card(
    children: [
      _cardHeader(
        Icons.equalizer_rounded,
        _t('EQUALIZER'),
        enabled ? _t('ON') : _t('OFF'),
        switchValue: enabled,
        onSwitch: (v) => _setDsp({'eqEnabled': v, 'processed': v || processed}),
      ),
      Text(
        _t('10-band graphic EQ with preamp, applied before the limiter.'),
        style: const TextStyle(height: 1.4, color: Colors.white, fontSize: 12),
      ),
      const SizedBox(height: 6),
      Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          for (final entry in _eqPresets.entries)
            ChoiceChip(
              label: Text(_t(entry.key)),
              selected: _eqMatches(gains, entry.value),
              selectedColor: accent.withValues(alpha: .22),
              visualDensity: VisualDensity.compact,
              onSelected: (_) => _setDsp({
                'eqGains': entry.value,
                'eqEnabled': true,
                'processed': true,
              }),
            ),
        ],
      ),
      const SizedBox(height: 4),
      Wrap(
        spacing: 6,
        children: [
          TextButton.icon(
            onPressed: _importAutoEq,
            icon: const Icon(Icons.upload_file_rounded, size: 16),
            label: Text(_t('Import AutoEQ'), style: const TextStyle(fontSize: 12)),
          ),
          TextButton.icon(
            onPressed: _openParametricEq,
            icon: const Icon(Icons.tune_rounded, size: 16),
            label: Text(
              '${_t('Parametric EQ')} · ${_parametricBands().length}',
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
      Row(
        children: [
          Text(_t('PREAMP'), style: const TextStyle(color: Colors.white, fontSize: 11, letterSpacing: 1.4, fontWeight: FontWeight.w700)),
          const Spacer(),
          Text('${preamp.toStringAsFixed(1)} dB', style: const TextStyle(color: Colors.white, fontSize: 11)),
        ],
      ),
      Slider(
        value: preamp,
        min: -12,
        max: 12,
        onChanged: (v) => _setDsp({'eqPreamp': v, 'processed': true}),
      ),
      SizedBox(
        height: 168,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var i = 0; i < 10; i++)
                SizedBox(
                  width: 42,
                  child: Column(
                    children: [
                      Text(
                        gains[i].round() > 0
                            ? '+${gains[i].round()}'
                            : '${gains[i].round()}',
                        style: TextStyle(
                          color: gains[i] == 0 ? Colors.white : accent,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      RotatedBox(
                        quarterTurns: 3,
                        child: SizedBox(
                          width: 96,
                          child: Slider(
                            value: gains[i],
                            min: -12,
                            max: 12,
                            onChanged: (v) {
                              final next = List<double>.from(gains)..[i] = v;
                              _setDsp({
                                'eqGains': next,
                                'eqEnabled': true,
                                'processed': true,
                              });
                            },
                          ),
                        ),
                      ),
                      Text(_eqFrequencies[i], style: const TextStyle(color: Colors.white, fontSize: 9)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    ],
  );

  bool _eqMatches(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if ((a[i] - b[i]).abs() > 0.5) return false;
    }
    return true;
  }

  static const _soundPresets = <String, Map<String, dynamic>>{
    'Vocal': {'bass': .15, 'clarity': .85, 'spatial': false, 'orbitDepth': .4},
    'Bass + 8D': {
      'bass': .8,
      'clarity': .45,
      'spatial': true,
      'orbitSpeed': 1.0,
      'orbitDepth': .8,
      'orbitDirection': 1,
    },
    'Live room': {
      'bass': .35,
      'clarity': .5,
      'spatial': true,
      'orbitSpeed': .5,
      'orbitDepth': 1.0,
    },
    'Podcast': {'bass': .1, 'clarity': .9, 'spatial': false},
  };

  void _applyPreset(String name) {
    final preset = _soundPresets[name];
    if (preset == null) return;
    _setDsp({...preset, 'processed': true});
  }

  Widget _cardHeader(
    IconData icon,
    String title,
    String value, {
    bool? switchValue,
    ValueChanged<bool>? onSwitch,
  }) {
    final accent = _settings.accent;
    return Row(
      children: [
        Icon(icon, size: 19, color: accent),
        const SizedBox(width: 8),
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, letterSpacing: .5)),
        const Spacer(),
        Text(value, style: TextStyle(color: accent, fontSize: 11, fontWeight: FontWeight.w700)),
        if (switchValue != null && onSwitch != null)
          Switch(value: switchValue, onChanged: onSwitch),
      ],
    );
  }

  Widget _labeledSlider(
    String label,
    String value,
    double current,
    double min,
    double max,
    ValueChanged<double> onChanged, {
    bool enabled = true,
  }) => Column(
    children: [
      Row(
        children: [
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 11, letterSpacing: 1.4, fontWeight: FontWeight.w700)),
          const Spacer(),
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 11)),
        ],
      ),
      Slider(
        value: current,
        min: min,
        max: max,
        onChanged: enabled ? onChanged : null,
      ),
    ],
  );

  Widget _card({required List<Widget> children}) => Material(
    color: _panel,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: Colors.white10),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
    ),
  );

  // -- settings ------------------------------------------------------------

  Widget _settingsView() {
    final accent = _settings.accent;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        Text(
          _t('SETTINGS'),
          style: TextStyle(
            fontSize: 11,
            color: Colors.white,
            fontWeight: FontWeight.w700,
            letterSpacing: 2,
          ),
        ),
        const SizedBox(height: 14),
        _card(
          children: [
            _cardHeader(Icons.palette_outlined, _t('THEME'), AppSettings.accentNames[_settings.accentIndex.clamp(0, AppSettings.accentNames.length - 1)]),
            Text(
              _t('Black base with an accent blend. Pick a color and how strongly it tints the background.'),
              style: TextStyle(height: 1.4, color: Colors.white, fontSize: 12),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (var i = 0; i < AppSettings.accents.length; i++)
                  GestureDetector(
                    onTap: () => _updateSettings(_settings.copyWith(accentIndex: i)),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: AppSettings.accents[i],
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _settings.accentIndex == i ? Colors.white : Colors.white24,
                          width: _settings.accentIndex == i ? 2.5 : 1,
                        ),
                      ),
                      child: _settings.accentIndex == i
                          ? const Icon(Icons.check, size: 18, color: Colors.white)
                          : null,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            _labeledSlider(
              _t('BACKGROUND BLEND'),
              '${(_settings.blend * 100).round()}%',
              _settings.blend,
              0,
              1,
              (v) => _updateSettings(_settings.copyWith(blend: v)),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final preset in _themePresets.entries)
                  ActionChip(
                    label: Text(_t(preset.key)),
                    onPressed: () => _updateSettings(
                      _settings.copyWith(
                        accentIndex: preset.value[0].toInt(),
                        blend: preset.value[1],
                        pureBlack: preset.value[2] == 1,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Text(_t('TEXT SIZE'), style: const TextStyle(color: Colors.white, fontSize: 11, letterSpacing: 1.4, fontWeight: FontWeight.w700)),
                const Spacer(),
                SegmentedButton<double>(
                  segments: const [
                    ButtonSegment(value: .9, label: Text('90%')),
                    ButtonSegment(value: 1.0, label: Text('100%')),
                    ButtonSegment(value: 1.15, label: Text('115%')),
                  ],
                  selected: {(_settings.fontScale * 20).round() / 20},
                  style: SegmentedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    selectedBackgroundColor: accent.withValues(alpha: .22),
                  ),
                  onSelectionChanged: (v) =>
                      _updateSettings(_settings.copyWith(fontScale: v.first)),
                ),
              ],
            ),
            Text(_t('Layout'), style: const TextStyle(fontSize: 12)),
            Wrap(
              spacing: 6,
              children: [
                for (final entry in const {0: 'Auto', 1: 'Phone', 2: 'Tablet'}.entries)
                  ChoiceChip(
                    label: Text(_t(entry.value), style: const TextStyle(fontSize: 11)),
                    selected: _settings.deviceLayout == entry.key,
                    selectedColor: accent.withValues(alpha: .22),
                    onSelected: (_) =>
                        _updateSettings(_settings.copyWith(deviceLayout: entry.key)),
                  ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('TV layout'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Big buttons and remote-friendly navigation'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: _tvOverride ?? _isTv,
              onChanged: (v) => setState(() => _tvOverride = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Pure OLED black'), style: TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('No gradient tint; saves power on OLED screens'),
                style: TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: _settings.pureBlack,
              onChanged: (v) => _updateSettings(_settings.copyWith(pureBlack: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Mood theme'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Colors the playing screen from the album art'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: _settings.moodTheme,
              onChanged: (v) => _updateSettings(_settings.copyWith(moodTheme: v)),
            ),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final name in _themePresetMap().keys)
                  InputChip(
                    label: Text(name, style: const TextStyle(fontSize: 11)),
                    avatar: Icon(Icons.palette_rounded, size: 14, color: accent),
                    onPressed: () => _applyThemePreset(name),
                    onDeleted: () => _deleteThemePreset(name),
                    deleteIcon: const Icon(Icons.close_rounded, size: 13),
                  ),
                ActionChip(
                  avatar: const Icon(Icons.add_rounded, size: 15),
                  label: Text(_t('Save theme'), style: const TextStyle(fontSize: 11)),
                  onPressed: _saveThemePreset,
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(
              Icons.translate_rounded,
              'LANGUAGE',
              _settings.language == 'ar' ? 'العربية' : 'English',
            ),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'en', label: Text('English')),
                ButtonSegment(value: 'ar', label: Text('العربية')),
              ],
              selected: {_settings.language},
              style: SegmentedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                selectedBackgroundColor: accent.withValues(alpha: .22),
              ),
              onSelectionChanged: (v) =>
                  _updateSettings(_settings.copyWith(language: v.first)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(Icons.library_music_outlined, _t('LIBRARY'), '${_tracks.length} tracks'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Library tools'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Playlists, browsing, tag editor and recap. Turn off for the classic library.'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: _settings.libraryTools,
              onChanged: (v) => _updateSettings(_settings.copyWith(libraryTools: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Include videos (audio only)'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Lists video files and plays only their audio'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: _settings.includeVideos,
              onChanged: (v) {
                _updateSettings(_settings.copyWith(includeVideos: v));
                _loadLibrary(force: true);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(_t('Default sort'), style: TextStyle(fontSize: 13)),
              subtitle: Text(_sortNames[_settings.sortMode], style: const TextStyle(fontSize: 11, color: Colors.white)),
              trailing: const Icon(Icons.sort_rounded, size: 18, color: Colors.white),
              onTap: () => _updateSettings(
                _settings.copyWith(sortMode: (_settings.sortMode + 1) % _sortNames.length),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(_t('Favorites'), style: TextStyle(fontSize: 13)),
              subtitle: Text('${_favorites.length} ${_t('saved')}', style: const TextStyle(fontSize: 11, color: Colors.white)),
              trailing: const Icon(Icons.favorite_border, size: 18, color: Colors.white),
              onTap: () => setState(() {
                _filter = 1;
                _tab = 0;
              }),
            ),
            if (_settings.libraryTools)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(_t('Playlists'), style: TextStyle(fontSize: 13)),
                subtitle: Text('${_playlistList().length}', style: const TextStyle(fontSize: 11, color: Colors.white)),
                trailing: const Icon(Icons.queue_music_rounded, size: 18, color: Colors.white),
                onTap: _openPlaylists,
              ),
            if (_settings.libraryTools)
              ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(_t('Listening recap'), style: TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Plays, top artists and the last 14 days'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              trailing: const Icon(Icons.insights_rounded, size: 18, color: Colors.white),
              onTap: _openRecap,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(_t('Storage & cache'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Manage cached lyrics and library data'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              trailing: const Icon(Icons.cleaning_services_outlined, size: 18, color: Colors.white),
              onTap: _manageCaches,
            ),
            if (!Platform.isAndroid)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(_t('Music folders'), style: const TextStyle(fontSize: 13)),
                subtitle: Text(
                  _t('Folders scanned for local music'),
                  style: const TextStyle(fontSize: 11, color: Colors.white),
                ),
                trailing: const Icon(Icons.folder_open_rounded, size: 18, color: Colors.white),
                onTap: _manageLibraryFolders,
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(_t('Free music browser'), style: TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Anghami, SoundCloud, Bandcamp, Jamendo and more in a built-in browser'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              trailing: const Icon(Icons.travel_explore_rounded, size: 18, color: Colors.white),
              onTap: _openWebBrowser,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _loadLibrary(force: true),
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: Text(_t('Rescan')),
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white24)),
                ),
                OutlinedButton.icon(
                  onPressed: () => _exportM3u(),
                  icon: const Icon(Icons.playlist_add_check_rounded, size: 17),
                  label: Text(_t('Export M3U')),
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white24)),
                ),
                if (_settings.libraryTools)
                  OutlinedButton.icon(
                    onPressed: _importM3u,
                    icon: const Icon(Icons.playlist_add_rounded, size: 17),
                    label: Text(_t('Import M3U')),
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white24)),
                  ),
                OutlinedButton.icon(
                  onPressed: _favorites.isEmpty
                      ? null
                      : () => _updateSettings(_settings.copyWith(favorites: <String>{})),
                  icon: const Icon(Icons.favorite_border, size: 17),
                  label: Text(_t('Clear favorites')),
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white24)),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(Icons.radio_rounded, _t('INTERNET RADIO'), '${_streams.length}'),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final preset in _radioPresets.entries)
                  ActionChip(
                    avatar: const Icon(Icons.play_arrow_rounded, size: 15),
                    label: Text(preset.key),
                    onPressed: () => _playStream({'name': preset.key, 'url': preset.value}),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            if (_streams.isEmpty)
              Text(
                _t('Add a stream URL to play online radio.'),
                style: const TextStyle(color: Colors.white, fontSize: 12, height: 1.4),
              ),
            for (var i = 0; i < _streams.length; i++)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(Icons.radio, size: 18, color: accent),
                title: Text(_streams[i]['name']!, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(_streams[i]['url']!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                onTap: () => _playStream(_streams[i]),
                trailing: IconButton(
                  icon: const Icon(Icons.close_rounded, size: 16),
                  onPressed: () => _saveStreams([..._streams]..removeAt(i)),
                ),
              ),
            TextButton.icon(
              onPressed: _addStreamDialog,
              icon: const Icon(Icons.add_rounded, size: 17),
              label: Text(_t('Add station')),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(
              Icons.picture_in_picture_alt_rounded,
              _t('MUSIC ISLAND'),
              _islandSettings.enabled ? _t('On') : _t('Off'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Floating music island'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Floating player over other apps while music plays'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: _islandSettings.enabled,
              onChanged: _setIslandEnabled,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.tune_rounded, size: 18, color: Colors.white),
              title: Text(_t('Customize island'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _islandSettings.activeTheme.isEmpty
                    ? _t('Colors, size, position and animations')
                    : _islandSettings.activeTheme,
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              trailing: const Icon(Icons.chevron_right_rounded, size: 18, color: Colors.white),
              onTap: _openIslandStudio,
            ),
            Text(
              _t('The island is a view layer over the same playback session; it never creates a second player.'),
              style: const TextStyle(fontSize: 11, color: Colors.white, height: 1.4),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(
              Icons.speed_rounded,
              _t('PERFORMANCE'),
              _t(const ['Battery saver', 'Balanced', 'Visual'][_settings.performanceProfile]),
            ),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (var i = 0; i < 3; i++)
                  ChoiceChip(
                    label: Text(
                      _t(const ['Battery saver', 'Balanced', 'Visual'][i]),
                      style: const TextStyle(fontSize: 11),
                    ),
                    selected: _settings.performanceProfile == i,
                    onSelected: (_) =>
                        _updateSettings(_settings.copyWith(performanceProfile: i)),
                  ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Adaptive performance'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Falls back to battery saver on system power save or low battery'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: _settings.adaptivePerformance,
              onChanged: (v) => _updateSettings(_settings.copyWith(adaptivePerformance: v)),
            ),
            Text(
              _t('Battery saver slows UI polling and stops spectrum analysis; audio quality is unchanged.'),
              style: const TextStyle(color: Colors.white, fontSize: 11, height: 1.4),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(Icons.play_circle_outline, _t('PLAYBACK'), 'MEDIA3'),
            _SettingRow(
              icon: Icons.notifications_active_outlined,
              title: _t('Background playback'),
              subtitle: _t('Media3 session keeps playing when the app is in the background; the queue is restored after a restart.'),
            ),
            _SettingRow(
              icon: Icons.open_in_new_rounded,
              title: _t('Fast open'),
              subtitle: _t('Library is cached for instant startup. Tap an audio file anywhere to open it here.'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Auto play on headset connect'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Starts music when Bluetooth or wired headphones connect'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: _settings.headsetAutoPlay,
              onChanged: (v) => _updateSettings(_settings.copyWith(headsetAutoPlay: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Start on boot'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Resume the last queue when the device boots'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: _settings.startOnBoot,
              onChanged: (v) => _updateSettings(_settings.copyWith(startOnBoot: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Haptic bass'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Vibration follows the bass line'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: _settings.hapticBass,
              onChanged: (v) => _updateSettings(_settings.copyWith(hapticBass: v)),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.wifi_tethering_rounded, size: 18, color: Colors.white),
              title: Text(_t('Wi-Fi remote'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                '${_state['remoteUrl'] ?? _t('Starts with the app on the same Wi-Fi')}',
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              trailing: _state['remoteUrl'] == null
                  ? null
                  : IconButton(
                      tooltip: _t('Copy'),
                      onPressed: () => Clipboard.setData(
                        ClipboardData(text: '${_state['remoteUrl']}'),
                      ),
                      icon: const Icon(Icons.copy_rounded, size: 16, color: Colors.white),
                    ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.battery_saver_outlined, size: 18, color: Colors.white),
              title: Text(_t('Battery optimization'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _settings.ignoringBatteryOptimizations
                    ? _t('Exempt: Android is not restricting background playback')
                    : _t('Optimized: Android may pause playback in the background'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              trailing: TextButton(
                onPressed: () async {
                  try {
                    await _settingsChannel.invokeMethod('requestBatteryExemption');
                  } catch (_) {}
                },
                child: Text(_t('Exempt')),
              ),
            ),
            _SettingRow(
              icon: Icons.bedtime_outlined,
              title: _t('Sleep timer'),
              subtitle: _t('Set it from the Playing tab: 5-60 min or end of track, with a 10 s fade.'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(Icons.battery_charging_full_rounded, _t('BATTERY & BACKGROUND'), ''),
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.notifications_active_outlined, size: 18, color: Colors.white),
              title: Text(_t('Playback notifications'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _settings.notificationsEnabled
                    ? _t('Allowed: lock-screen and notification controls are visible')
                    : _t('Blocked: allow notifications to control playback from the shade'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              trailing: TextButton(
                onPressed: () async {
                  try {
                    await _settingsChannel.invokeMethod('openNotificationSettings');
                  } catch (_) {}
                },
                child: Text(_t('Open')),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.picture_in_picture_alt_outlined, size: 18, color: Colors.white),
              title: Text(_t('Floating controls (overlay)'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _settings.overlayPermission
                    ? _t('Allowed: the floating music island can be shown')
                    : _t('Not allowed: enable it only if you want floating controls'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              trailing: TextButton(
                onPressed: () async {
                  try {
                    await _settingsChannel.invokeMethod('openOverlaySettings');
                  } catch (_) {}
                },
                child: Text(_t('Open')),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.graphic_eq_rounded, size: 18, color: Colors.white),
              title: Text(_t('Media service'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _state['isReady'] == true || _state['hasQueue'] == true
                    ? _t('Active: playback can continue in the background')
                    : _t('Idle: start a song to keep the session in the background'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _t('On Xiaomi/Redmi (MIUI/HyperOS): enable Autostart and set Battery saver to "No restrictions" for A.'),
              style: const TextStyle(fontSize: 11, color: Colors.white, height: 1.4),
            ),
            TextButton.icon(
              onPressed: () async {
                try {
                  await _settingsChannel.invokeMethod('openBatterySettings');
                } catch (_) {}
              },
              icon: const Icon(Icons.settings_rounded, size: 16),
              label: Text(_t('Open battery settings')),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(Icons.lyrics_outlined, _t('LYRICS'), '${_tracks.length}'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Auto-download lyrics'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('For newly added tracks only, in the background'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: _settings.autoLyrics,
              onChanged: (v) => _updateSettings(_settings.copyWith(autoLyrics: v)),
            ),
            if (_downloadingAllLyrics) ...[
              LinearProgressIndicator(
                value: _lyricsTotal > 0 ? _lyricsDone / _lyricsTotal : null,
                minHeight: 4,
                color: accent,
                backgroundColor: Colors.white10,
              ),
              Row(
                children: [
                  Text('$_lyricsDone / $_lyricsTotal', style: const TextStyle(fontSize: 11)),
                  const Spacer(),
                  TextButton(
                    onPressed: () => setState(() => _lyricsCancel = true),
                    child: Text(_t('Cancel')),
                  ),
                ],
              ),
            ] else
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  onPressed: () => _downloadAllLyrics(),
                  icon: const Icon(Icons.cloud_download_outlined, size: 16),
                  label: Text(_t('Download all lyrics')),
                ),
              ),
            Text(
              _t('Lyrics are fetched from the internet, saved on the device and work offline afterwards.'),
              style: const TextStyle(fontSize: 11, color: Colors.white, height: 1.4),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(Icons.system_update_alt_rounded, _t('UPDATES'), 'v$_appVersion'),
            Text(
              '${_t('Current version')}: v$_appVersion',
              style: const TextStyle(fontSize: 12, color: Colors.white),
            ),
            if (_availableUpdate != null)
              Text(
                '${_t('Latest version')}: v${_availableUpdate!['latest']}',
                style: TextStyle(fontSize: 12, color: accent),
              ),
            if ('${_updateState['status'] ?? ''}' == 'downloading')
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: LinearProgressIndicator(
                  value: ((_updateState['progress'] as num?)?.toInt() ?? 0) > 0
                      ? ((_updateState['progress'] as num).toInt() / 100)
                      : null,
                  minHeight: 4,
                  color: accent,
                  backgroundColor: Colors.white10,
                ),
              ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                OutlinedButton.icon(
                  onPressed: _showUpdateCheck,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: Text(_t('Check for updates')),
                ),
                if (_availableUpdate != null)
                  if ('${_updateState['status'] ?? ''}' == 'ready')
                    FilledButton.icon(
                      onPressed: _installUpdate,
                      icon: const Icon(Icons.install_mobile_rounded, size: 16),
                      label: Text(_t('Install')),
                    )
                  else
                    FilledButton.icon(
                      onPressed: '${_updateState['status'] ?? ''}' == 'downloading'
                          ? null
                          : _downloadUpdate,
                      icon: const Icon(Icons.download_rounded, size: 16),
                      label: Text(_t('Download')),
                    ),
              ],
            ),
            Text(
              _t('Updates download inside the app and open the system installer; Android asks for your confirmation.'),
              style: const TextStyle(fontSize: 11, color: Colors.white, height: 1.4),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(Icons.download_for_offline_outlined, _t('UPDATES · AUTOMATION'), ''),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Auto-download updates'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Downloads a new version as soon as it is found'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: _settings.autoDownloadUpdates,
              onChanged: (v) => _updateSettings(_settings.copyWith(autoDownloadUpdates: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Auto-install updates'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Restarts the app to apply a downloaded update'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: _settings.autoInstallUpdates,
              onChanged: (v) => _updateSettings(_settings.copyWith(autoInstallUpdates: v)),
            ),
            Row(
              children: [
                Icon(Icons.schedule_rounded, size: 15, color: _settings.accent),
                const SizedBox(width: 6),
                Text(
                  '${_t('Last check')}: ${_lastCheckLabel()}',
                  style: const TextStyle(fontSize: 11, color: Colors.white),
                ),
                const Spacer(),
                TextButton(
                  onPressed: _silentUpdateCheck,
                  child: Text(_t('Check now')),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(Icons.info_outline, _t('ABOUT'), 'v$_appVersion'),
            Text(
              'A · offline music player with native Media3 playback and real-time DSP.',
              style: TextStyle(height: 1.4, color: Colors.white, fontSize: 12),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.system_update_alt_rounded, size: 18, color: Colors.white),
              title: Text(_t('Check updates'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                'v$_appVersion · ${_t('Latest release on GitHub')}',
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              trailing: const Icon(Icons.open_in_new_rounded, size: 15, color: Colors.white),
              onTap: _showUpdateCheck,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.bug_report_outlined, size: 18, color: Colors.white),
              title: Text(_t('Crash log'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Read or clear the last recorded crash'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              trailing: const Icon(Icons.chevron_right_rounded, size: 15, color: Colors.white),
              onTap: _showCrashLog,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      try {
                        await _settingsChannel.invokeMethod('openUrl', _repoUrl);
                      } catch (_) {}
                    },
                    icon: const Icon(Icons.code_rounded, size: 17),
                    label: Text(_t('GitHub')),
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white24)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      try {
                        await _settingsChannel.invokeMethod(
                          'shareText',
                          jsonEncode(_settings.toMap()),
                        );
                      } catch (_) {}
                    },
                    icon: const Icon(Icons.share_rounded, size: 17),
                    label: Text(_t('Share')),
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white24)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _exportBackup,
                    icon: const Icon(Icons.backup_outlined, size: 17),
                    label: Text(_t('Backup')),
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white24)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _importBackup,
                    icon: const Icon(Icons.restore_rounded, size: 17),
                    label: Text(_t('Restore')),
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white24)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: const Color(0xFF2A0B0A),
                  child: ClipOval(
                     child: Image.asset(
                       'assets/brand/a_launcher.png',
                       width: 28,
                       height: 28,
                       fit: BoxFit.cover,
                     ),
                   ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_t('Developer'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      const Text('AhmedFathy', style: TextStyle(fontSize: 11, color: Colors.white)),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: () async {
                    try {
                      await _settingsChannel.invokeMethod('openUrl', _instagramUrl);
                    } catch (_) {}
                  },
                  icon: const Icon(Icons.camera_alt_outlined, size: 16),
                  label: const Text('Instagram'),
                  style: TextButton.styleFrom(foregroundColor: accent),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Package com.a.musicplayer · signed with the same release key across updates.',
              style: TextStyle(color: Colors.white, fontSize: 11, height: 1.4),
            ),
          ],
        ),
      ],
    );
  }

  // -- mini player & helpers ----------------------------------------------

  Widget _island(Track t, bool playing) {
    final accent = _settings.accent;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _islandPressed = true),
        onTapCancel: () => setState(() => _islandPressed = false),
        onTap: () => setState(() {
          _islandPressed = false;
          _tab = 1;
        }),
        child: AnimatedScale(
          scale: _islandPressed ? 0.96 : 1,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutCubic,
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: accent.withValues(alpha: .55), width: 1.2),
            boxShadow: [
              BoxShadow(color: accent.withValues(alpha: .18), blurRadius: 14, spreadRadius: 1),
            ],
          ),
          child: Row(
            children: [
              _Artwork(albumId: t.albumId, size: 30, active: true, art: _albumArt),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  t.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
              _MiniBars(playing: playing, color: accent),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                visualDensity: VisualDensity.compact,
                onPressed: () => _control('togglePlay'),
                icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 20, color: accent),
              ),
            ],
          ),
          ),
        ),
      ),
    );
  }

  Widget _miniPlayer(Track t, bool playing) {
    final accent = _settings.accent;
    final position = (_state['positionMs'] as num?)?.toInt() ?? 0;
    final rawDuration = (_state['durationMs'] as num?)?.toInt() ?? 0;
    final duration = rawDuration > 0 ? rawDuration : t.durationMs;
    final progress = duration > 0 ? (position / duration).clamp(0.0, 1.0) : 0.0;
    return GestureDetector(
      onVerticalDragEnd: (details) {
        if ((details.primaryVelocity ?? 0) < -250) setState(() => _tab = 1);
      },
      child: InkWell(
        onTap: () => setState(() => _tab = 1),
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 4, 12, 7),
        decoration: BoxDecoration(
          color: _panel,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white10),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LinearProgressIndicator(value: progress, minHeight: 2, color: accent, backgroundColor: Colors.white10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              child: Row(
                children: [
                  _Artwork(albumId: t.albumId, size: 38, active: true, art: _albumArt),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        Text(
                          t.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => _control('previous'),
                    icon: const Icon(Icons.skip_previous_rounded, size: 22),
                    visualDensity: VisualDensity.compact,
                  ),
                  IconButton(
                    onPressed: () => _control('togglePlay'),
                    icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                    visualDensity: VisualDensity.compact,
                  ),
                  IconButton(
                    onPressed: () => _control('next'),
                    icon: const Icon(Icons.skip_next_rounded, size: 22),
                    visualDensity: VisualDensity.compact,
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

  Widget _empty(String message, IconData icon, {Widget? action}) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 46, color: Colors.white),
          const SizedBox(height: 15),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, height: 1.45),
          ),
          if (action != null) ...[
            const SizedBox(height: 14),
            action,
          ],
        ],
      ),
    ),
  );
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
  'Horizontal offset': 'الإزاحة الأفقية',
  'Vertical offset': 'الإزاحة الرأسية',
  'Animations': 'الحركات',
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
  'No favorites yet. Tap the heart on a track.': 'لا مفضلات بعد. اضغط القلب على أي مقطع.',
  'Nothing played yet.': 'لم يتم تشغيل شيء بعد.',
  'No play counts yet.': 'لا توجد إحصاءات تشغيل بعد.',
  'No matching tracks.': 'لا نتائج مطابقة.',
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
  'New playlist': 'قائمة تشغيل جديدة',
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
