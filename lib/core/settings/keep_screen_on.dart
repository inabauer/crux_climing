import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// "화면 항상 켜짐" 옵션. 켜면 앱이 화면에 떠 있는 동안 화면이 꺼지지 않는다.
class KeepScreenOn {
  static const _key = 'keep_screen_on';

  static final ValueNotifier<bool> enabled = ValueNotifier(false);

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    enabled.value = prefs.getBool(_key) ?? false;
    if (enabled.value) await WakelockPlus.enable();
  }

  static Future<void> set(bool value) async {
    enabled.value = value;
    await WakelockPlus.toggle(enable: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, value);
  }
}
