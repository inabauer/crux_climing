import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppLanguage {
  ko('한국어'),
  en('English');

  const AppLanguage(this.label);

  final String label;
}

/// 앱 표시 언어. 저장된 값이 없으면 한국어.
class L10n {
  static const _key = 'language';

  static final ValueNotifier<AppLanguage> language = ValueNotifier(
    AppLanguage.ko,
  );

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    language.value = prefs.getString(_key) == AppLanguage.en.name
        ? AppLanguage.en
        : AppLanguage.ko;
  }

  static Future<void> set(AppLanguage value) async {
    language.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, value.name);
  }
}

/// 현재 언어에 맞는 문장
String tr(String ko, String en) =>
    L10n.language.value == AppLanguage.ko ? ko : en;

/// 기본 그립의 영어 이름. 저장 값(키)은 한국어 그대로 둔다.
const defaultGripEnglish = {
  '10mm 하프 크림프': '10mm Half Crimp',
  '20mm 하프 크림프': '20mm Half Crimp',
  '10mm 오픈 핸드': '10mm Open Hand',
  '20mm 오픈 핸드': '20mm Open Hand',
  '풀 크림프': 'Full Crimp',
  '핀치': 'Pinch',
  '슬로퍼': 'Sloper',
};

/// 화면에 보여줄 그립 이름. 직접 추가한 그립은 입력한 그대로.
String gripLabel(String grip) => tr(grip, defaultGripEnglish[grip] ?? grip);
