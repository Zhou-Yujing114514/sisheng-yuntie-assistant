import 'package:shared_preferences/shared_preferences.dart';

/// 本地偏好：初始化进度、首次提示「不再提示」标记。
class Prefs {
  static const String _kInitialized = 'initialized';
  static const String _kDistro = 'distro';
  static const String _kMode = 'mode'; // 'vnc' | 'dashboard'
  static const String _kNoticePrefix = 'notice_seen_';
  static const String _kAgreement = 'agreement_accepted'; // 用户协议/隐私是否已同意

  static SharedPreferences? _instance;
  static Future<SharedPreferences> get _prefs async =>
      _instance ??= await SharedPreferences.getInstance();

  static Future<bool> isInitialized() async =>
      (await _prefs).getBool(_kInitialized) ?? false;
  static Future<void> setInitialized(bool v) async =>
      (await _prefs).setBool(_kInitialized, v);

  static Future<String> getDistro() async =>
      (await _prefs).getString(_kDistro) ?? 'debian';
  static Future<void> setDistro(String v) async =>
      (await _prefs).setString(_kDistro, v);

  static Future<String> getMode() async =>
      (await _prefs).getString(_kMode) ?? 'dashboard';
  static Future<void> setMode(String v) async =>
      (await _prefs).setString(_kMode, v);

  /// 某条提示是否已勾选「不再提示」
  static Future<bool> noticeSeen(String key) async =>
      (await _prefs).getBool(_kNoticePrefix + key) ?? false;

  static Future<void> markNoticeSeen(String key) async =>
      (await _prefs).setBool(_kNoticePrefix + key, true);

  /// 用户是否已同意用户协议与隐私政策（需求③：进软件先同意）
  static Future<bool> agreementAccepted() async =>
      (await _prefs).getBool(_kAgreement) ?? false;
  static Future<void> setAgreementAccepted(bool v) async =>
      (await _prefs).setBool(_kAgreement, v);
}
