// Loads and persists the app settings through the native bridge.

import 'package:flutter/foundation.dart';

import 'app_models.dart';
import 'platform_channels.dart';

class SettingsController extends ChangeNotifier {
  AppSettings value = const AppSettings();

  Future<void> load() async {
    try {
      final map = await settingsChannel.invokeMapMethod<String, dynamic>(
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
      await settingsChannel.invokeMethod('setSettings', settings.toMap());
    } catch (_) {}
  }
}
