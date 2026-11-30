import 'dart:convert';
import 'dart:io';

import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter/services.dart';
import 'package:pointycastle/asymmetric/api.dart' as pc;

/// 四生云铁助手 · 日志服务
///
/// 需求（11月30日贰次附加 ①）：
///  - 完整日志存储机制；
///  - 在安卓机 Download 目录内新建 QGS-Fe-log 文件夹存放日志；
///  - 采用非对称加密：内置 RSA 公钥加密，私钥不进 App、不进仓库，单独交用户保管（方案 2b）。
///
/// 加密方式（混合加密，规避 RSA 明文长度限制）：
///  1. 每条日志随机生成一个 AES-256 密钥；
///  2. AES 加密日志正文；
///  3. RSA-OAEP 用内置公钥加密该 AES 密钥；
///  4. 落盘文件为 JSON：{"v":1,"ts":...,"key":<base64 RSA密文>,"iv":<base64>,"ct":<base64 AES密文>}。
///  解密需私钥 QGS-Fe-log-private.pem（见交付的解密方法 TXT）。
class LogService {
  static const MethodChannel _channel = MethodChannel('com.sisheng.yuntie/bridge');
  static const String _folder = 'QGS-Fe-log';

  // 内置 RSA-2048 公钥（PEM）。与 QGS-Fe-log-public.pem 一致；
  // 对应私钥 QGS-Fe-log-private.pem 单独交付用户，不写入 App、不进仓库。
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

  /// 取 Download 目录：优先原生侧返回，失败降级到标准路径。
  static Future<String> _downloadDir() async {
    try {
      final String? dir = await _channel.invokeMethod<String>('getDownloadDir');
      if (dir != null && dir.isNotEmpty) return dir;
    } on PlatformException {
      // ignore，走降级
    }
    return '/storage/emulated/0/Download';
  }

  static Future<Directory> _logDir() async {
    final Directory dir = Directory('${await _downloadDir()}/$_folder');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// 写一条加密日志。文件名形如 20261130-221500-<random>.enc。
  /// 返回写入的文件路径，失败时返回空串（日志失败绝不影响主流程）。
  static Future<String> write(String tag, String content) async {
    try {
      final pc.RSAPublicKey publicKey =
          enc.RSAKeyParser().parse(_publicKeyPem) as pc.RSAPublicKey;
      final enc.Encrypter rsa = enc.Encrypter(
        enc.RSA(publicKey: publicKey, encoding: enc.RSAEncoding.OAEP),
      );

      // AES-256 随机密钥 + IV
      final enc.Key aesKey = enc.Key.fromSecureRandom(32);
      final enc.IV iv = enc.IV.fromSecureRandom(16);
      final enc.Encrypter aes = enc.Encrypter(enc.AES(aesKey, mode: enc.AESMode.cbc));
      final String cipherText = aes.encrypt(_format(tag, content), iv: iv).base64;

      // RSA 加密 AES 密钥（OAEP，公钥只用于加密）
      final String encryptedKey = rsa.encrypt(aesKey.base64).base64;

      final Map<String, dynamic> payload = <String, dynamic>{
        'v': 1,
        'tag': tag,
        'ts': DateTime.now().toIso8601String(),
        'alg': 'AES-256-CBC+RSA-2048-OAEP',
        'key': encryptedKey,
        'iv': iv.base64,
        'ct': cipherText,
      };

      final Directory dir = await _logDir();
      final String stamp = DateTime.now()
          .toIso8601String()
          .replaceAll(RegExp(r'[-:.T]'), '')
          .substring(0, 14);
      final String nonce = enc.Key.fromSecureRandom(4).base64.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
      final File file = File('${dir.path}/$stamp-$tag-$nonce.enc');
      await file.writeAsString(jsonEncode(payload));
      return file.path;
    } catch (_) {
      return '';
    }
  }

  static String _format(String tag, String content) {
    return '[$tag] ${DateTime.now().toIso8601String()}\n$content';
  }
}
