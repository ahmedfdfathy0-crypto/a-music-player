import 'package:flutter/services.dart';

/// Method channels shared with the Android native bridge.
///
/// The desktop build answers them in Dart (see lib/desktop), Android
/// answers them in Kotlin.
const MethodChannel playerChannel = MethodChannel('com.a.musicplayer/player');
const MethodChannel dspChannel = MethodChannel('com.a.musicplayer/dsp');
const MethodChannel settingsChannel =
    MethodChannel('com.a.musicplayer/settings');
