// App data models shared by the Android and desktop UIs.
//
// This is part of the first modular slice of lib/main.dart: the classes
// moved here unchanged, and main.dart re-exports them so existing
// imports keep working.

import 'dart:ui' show Color;

// ---------------------------------------------------------------------------
// Settings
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
    this.lockScreenControls = true,
    this.lockScreenStyle = 0,
    this.touchHaptics = true,
    this.animationMode = 0,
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
    this.companionSettings = '{}',
    this.deviceLayout = 0,
    this.advDuration = 0,
    this.advFormat = '',
    this.advBitrate = 0,
    this.advYear = 0,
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
  /// Show supported playback controls via Android media notification/lock screen.
  final bool lockScreenControls;
  /// 0 = A Music Original, 1 = iOS Inspired.
  final int lockScreenStyle;
  /// Touch feedback for player controls.
  final bool touchHaptics;
  /// 0 = full, 1 = reduced, 2 = off.
  final int animationMode;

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

  /// JSON object: persisted Companion settings (Phase 05). Missing/invalid => defaults.
  final String companionSettings;
  /// Chosen screen layout: 0 auto by width, 1 phone, 2 tablet.
  final int deviceLayout;
  // Advanced search filters (0/'' = any). Persisted.
  final int advDuration;
  final String advFormat;
  final int advBitrate;
  final int advYear;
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
    bool? lockScreenControls,
    int? lockScreenStyle,
    bool? touchHaptics,
    int? animationMode,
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
    String? companionSettings,
    int? deviceLayout,
    int? advDuration,
    String? advFormat,
    int? advBitrate,
    int? advYear,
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
    lockScreenControls: lockScreenControls ?? this.lockScreenControls,
    lockScreenStyle: lockScreenStyle ?? this.lockScreenStyle,
    touchHaptics: touchHaptics ?? this.touchHaptics,
    animationMode: animationMode ?? this.animationMode,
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
    companionSettings: companionSettings ?? this.companionSettings,
    deviceLayout: deviceLayout ?? this.deviceLayout,
    advDuration: advDuration ?? this.advDuration,
    advFormat: advFormat ?? this.advFormat,
    advBitrate: advBitrate ?? this.advBitrate,
    advYear: advYear ?? this.advYear,
    favorites: favorites ?? this.favorites,
  );

  factory AppSettings.fromMap(Map<dynamic, dynamic> map) => AppSettings(
    accentIndex: (map['accentIndex'] as num?)?.toInt() ?? 0,
    blend: ((map['blend'] as num?)?.toDouble() ?? 0.35).clamp(0.0, 1.0),
    pureBlack: map['pureBlack'] == true,
    sortMode: (map['sortMode'] as num?)?.toInt() ?? 0,
    language: '${map['language'] ?? 'en'}' == 'ar' ? 'ar' : 'en',
    includeVideos: map['includeVideos'] == true,
    fontScale: ((map['fontScale'] as num?)?.toDouble() ?? 1.0).clamp(0.8, 1.4),
    streams: '${map['streams'] ?? '[]'}',
    headsetAutoPlay: map['headsetAutoPlay'] != false,
    startOnBoot: map['startOnBoot'] == true,
    hapticBass: map['hapticBass'] == true,
    lockScreenControls: map['lockScreenControls'] != false,
    lockScreenStyle: ((map['lockScreenStyle'] as num?)?.toInt() ?? 0).clamp(0, 1),
    touchHaptics: map['touchHaptics'] != false,
    animationMode: ((map['animationMode'] as num?)?.toInt() ?? 0).clamp(0, 2),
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
    companionSettings: '${map['companionSettings'] ?? '{}'}',
    deviceLayout: ((map['deviceLayout'] as num?)?.toInt() ?? 0).clamp(0, 2),
    advDuration: ((map['advDuration'] as num?)?.toInt() ?? 0).clamp(0, 4),
    advFormat: (() {
      final v = '${map['advFormat'] ?? ''}'.trim();
      if (v.isEmpty) return '';
      // Allow known format labels; reject oversized/garbage values safely.
      return v.length <= 16 ? v : '';
    })(),
    advBitrate: ((map['advBitrate'] as num?)?.toInt() ?? 0).clamp(0, 4),
    advYear: ((map['advYear'] as num?)?.toInt() ?? 0).clamp(0, 5),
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
    'lockScreenControls': lockScreenControls,
    'lockScreenStyle': lockScreenStyle,
    'touchHaptics': touchHaptics,
    'animationMode': animationMode,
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
    'companionSettings': companionSettings,
    'deviceLayout': deviceLayout,
    'advDuration': advDuration,
    'advFormat': advFormat,
    'advBitrate': advBitrate,
    'advYear': advYear,
    'favorites': favorites.toList(),
  };
}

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
