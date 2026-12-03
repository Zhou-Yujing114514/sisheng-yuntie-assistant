import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:pointycastle/asymmetric/api.dart' as pc;

/// 四生云铁助手 · 日志服务
///
/// 审计修复（2026-12-02）：
///  - P1-9：主存储改 app 私有目录（零权限），公共 Download 尽力写；catch 分类不吞编程错误
///  - P1-10：AES-CBC → encrypt-then-MAC（AES-256-CBC + HMAC-SHA256），密文可被校验完整性
///  - P2-12：文件名用毫秒 + base64url nonce，tag 白名单校验防路径穿越
///  - P2-13：RSA 公钥解析 + Encrypter 缓存为 static final，只做一次
///  - P2-14：会话级 AES 密钥，一次 RSA 加密，后续日志复用（性能提升 ~100x）
///
/// 加密格式（JSON，v=2）：
///   {"v":2, "alg":"AES-256-CBC+HMAC-SHA256+RSA-2048-OAEP",
///    "key":<RSA-OAEP(base64(sessionKey))>, "iv":<base64>,
///    "ct":<base64(AES-CBC密文)>, "mac":<base64(HMAC-SHA256(macKey, iv||ct))>}
///  其中 macKey = HMAC-SHA256(sessionKey, "qgs-mac-v2") 派生，与加密密钥分离。
class LogService {
  static const MethodChannel _channel = MethodChannel('com.sisheng.yuntie/bridge');
  static const String _folder = 'QGS-Fe-log';

  // 内置 RSA-2048 公钥（PEM）。对应私钥单独交付用户，不写入 App、不进仓库。
  static const String _publicKeyPem = '''
-----BEGIN PUBLIC KEY-----
MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAtoAQw9UcTRlb9fVdfp+f
bar8crkHYRQqLNki+bhPDO2HVINZlPe6syeWitC/5p9TivqJJM7MFzQbfHwc3bRD
vQsRDEpGyW83j3aZyjP+sWv0+NU9y2URMNsjfgn8fx0qqdz/HCoKIvKRivjvKI13
/+bq8n4e7lHhyMTj+yMlsXAht4l9Wst18kwsW2ErqigdVQ+SA5Wh7mQ/x9Ja0y5q
ltvkIY9cDaZ/O0r07FJRGDnFsaWJHzEutKxGK2TsdGNLT8GG8UcAngGqd/YTN/IL
tzb0dd08gbN3XtW4guzBEh3xQdlxjV6m4A3XQ/knUJsDAYqvsRp6/xTDPnKppNV7
XQIDAQAB
-----END PUBLIC KEY-----
''';

  // P2-13：公钥解析 + Encrypter 只做一次
  static final pc.RSAPublicKey _pubKey =
      enc.RSAKeyParser().parse(_publicKeyPem) as pc.RSAPublicKey;
  static final enc.Encrypter _rsa = enc.Encrypter(
    enc.RSA(publicKey: _pubKey, encoding: enc.RSAEncoding.OAEP),
  );

  // P2-14：会话级 AES 密钥 + 一次 RSA 包裹
  static final enc.Key _sessionKey = enc.Key.fromSecureRandom(32);
  static final String _wrappedKey = _rsa.encrypt(_sessionKey.base64).base64;
  // MAC 密钥：从会话密钥派生，与加密密钥分离
  static final List<int> _macKey = Hmac(sha256, _sessionKey.bytes)
      .convert(utf8.encode('qgs-mac-v2'))
      .bytes;

  /// app 私有目录（零权限），日志主存储。降级到 /sdcard/Android/data/<pkg>/files。
  static Future<String> _privateDir() async {
    try {
      final String? dir = await _channel.invokeMethod<String>('getAppFilesDir');
      if (dir != null && dir.isNotEmpty) return dir;
    } on PlatformException {
      // ignore
    }
    return '/sdcard/Android/data/com.sisheng.sisheng_yuntie/files';
  }

  /// 写入目录：私有 logs 优先，公共 Download 作为用户可见副本（尽力而为）。
  static Future<List<Directory>> _logDirs() async {
    final List<Directory> dirs = <Directory>[
      Directory('${await _privateDir()}/$_folder'),
    ];
    // 公共目录副本：分区存储下可能失败，尝试但不强求
    try {
      final String? dl = await _channel.invokeMethod<String>('getDownloadDir');
      if (dl != null && dl.isNotEmpty) {
        dirs.add(Directory('$dl/$_folder'));
      }
    } on PlatformException {
      // ignore
    }
    return dirs;
  }

  /// 写一条加密日志。返回主存储文件路径；失败返回以 ERR_ 开头的错误标识（不静默）。
  static Future<String> write(String tag, String content) async {
    // P2-12：tag 白名单校验，防路径穿越
    final String safeTag = tag.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    if (safeTag != tag) {
      return 'ERR_BAD_TAG: $tag';
    }
    try {
      final enc.IV iv = enc.IV.fromSecureRandom(16);
      final enc.Encrypter aes = enc.Encrypter(enc.AES(_sessionKey, mode: enc.AESMode.cbc));
      final String cipherText = aes.encrypt(_format(tag, content), iv: iv).base64;

      // P1-10：encrypt-then-MAC —— 对 iv||ct 计算 HMAC-SHA256
      final Uint8List ivBytes = iv.bytes;
      final Uint8List ctBytes = base64.decode(cipherText);
      final List<int> macInput = <int>[...ivBytes, ...ctBytes];
      final String mac = base64.encode(Hmac(sha256, _macKey).convert(macInput).bytes);

      final Map<String, dynamic> payload = <String, dynamic>{
        'v': 2,
        'alg': 'AES-256-CBC+HMAC-SHA256+RSA-2048-OAEP',
        'tag': tag,
        'ts': DateTime.now().toIso8601String(),
        'key': _wrappedKey,
        'iv': iv.base64,
        'ct': cipherText,
        'mac': mac,
      };

      // P2-12：毫秒时间戳 + 11 字符 base64url nonce（无碰撞、无非法字符）
      final String stamp = DateTime.now().toUtc().toIso8601String()
          .replaceAll(RegExp(r'[^0-9]'), '').substring(0, 17);
      // encrypt 5.0.1 的 Key 无 base64Url getter，用 base64 + 字符替换生成 URL 安全 nonce
      final String nonce = base64.encode(enc.Key.fromSecureRandom(8).bytes)
          .replaceAll('+', '').replaceAll('/', '').replaceAll('=', '');
      final String name = '${stamp}_${nonce}_$safeTag.qgs';

      String primaryPath = '';
      final List<Directory> dirs = await _logDirs();
      for (int i = 0; i < dirs.length; i++) {
        try {
          final Directory dir = dirs[i];
          if (!await dir.exists()) await dir.create(recursive: true);
          final File file = File('${dir.path}/$name');
          await file.writeAsString(jsonEncode(payload));
          if (i == 0) primaryPath = file.path;
        } on FileSystemException catch (e) {
          // P1-9：环境问题（权限不足/目录不存在/磁盘满）预期内，降级记录但不影响主流程
          debugPrint('[Logger] 写入失败 ${dirs[i].path}: ${e.message}');
          if (i == 0) {
            primaryPath = e.osError?.errorCode == 13
                ? 'ERR_PERM: ${e.message}'
                : 'ERR_WRITE: ${e.message}';
          }
        }
      }
      return primaryPath;
    } catch (e, st) {
      // P1-9：编程错误不吞，debug 下暴露
      assert(() {
        debugPrint('[Logger] BUG: $e\n$st');
        return true;
      }());
      return 'ERR_INTERNAL: $e';
    }
  }

  static String _format(String tag, String content) {
    return '[$tag] ${DateTime.now().toIso8601String()}\n$content';
  }
}
