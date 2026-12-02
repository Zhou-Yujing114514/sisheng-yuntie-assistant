import 'package:shared_preferences/shared_preferences.dart';

/// 本地偏好：初始化进度、首次提示「不再提示」标记。
class Prefs {
  static const String _kInitialized = 'initialized';
  static const String _kDistro = 'distro';
  static const String _kMode = 'mode'; // 'vnc' | 'dashboard'
  static const String _kNoticePrefix = 'notice_seen_';
  static const String _kAgreement = 'agreement_accepted'; // 用户协议/隐私是否已同意

  // P2-4：缓存 Future 而非实例本身，避免并发调用各自 getInstance 造成非原子初始化。
  static Future<SharedPreferences>? _instanceFuture;

  static Future<SharedPreferences> get _prefs =>
      _instanceFuture ??= SharedPreferences.getInstance();

  static Future<bool> isInitialized() async =>
      (await _prefs).getBool(_kInitialized) ?? false;

  /// P2-4：返回持久化结果，调用方可感知写入是否成功。
  static Future<bool> setInitialized(bool v) async =>
      (await _prefs).setBool(_kInitialized, v);

  static Future<String> getDistro() async =>
      (await _prefs).getString(_kDistro) ?? 'debian';
  static Future<bool> setDistro(String v) async =>
      (await _prefs).setString(_kDistro, v);

  static Future<String> getMode() async =>
      (await _prefs).getString(_kMode) ?? 'dashboard';
  static Future<bool> setMode(String v) async =>
      (await _prefs).setString(_kMode, v);

  /// 某条提示是否已勾选「不再提示」
  static Future<bool> noticeSeen(String key) async =>
      (await _prefs).getBool(_kNoticePrefix + key) ?? false;

  static Future<bool> markNoticeSeen(String key) async =>
      (await _prefs).setBool(_kNoticePrefix + key, true);

  /// 用户是否已同意用户协议与隐私政策（需求③：进软件先同意）
  static Future<bool> agreementAccepted() async =>
      (await _prefs).getBool(_kAgreement) ?? false;
  static Future<bool> setAgreementAccepted(bool v) async =>
      (await _prefs).setBool(_kAgreement, v);
}
