// 端到端验证：Dart(encrypt 5.0.1) 加密 → 落 JSON → 供 Python 私钥解密。
// 用与 logger.dart 完全相同的算法，生成一份测试密文到 /tmp/qgs_crypto_sample.enc，
// 由外部 decrypt_log.py 解开以验证跨语言一致性。
import 'dart:convert';
import 'dart:io';

import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter_test/flutter_test.dart';
import 'package:pointycastle/asymmetric/api.dart' as pc;

const String pub = '''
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

void main() {
  test('生成供 Python 解密的样例密文', () {
    final pc.RSAPublicKey publicKey = enc.RSAKeyParser().parse(pub) as pc.RSAPublicKey;
    final enc.Encrypter rsa = enc.Encrypter(
      enc.RSA(publicKey: publicKey, encoding: enc.RSAEncoding.OAEP),
    );
    final enc.Key aesKey = enc.Key.fromSecureRandom(32);
    final enc.IV iv = enc.IV.fromSecureRandom(16);
    final enc.Encrypter aes = enc.Encrypter(enc.AES(aesKey, mode: enc.AESMode.cbc));
    const String plain = '[test] 四生云铁日志加密跨语言验证 中文测试 ABC 123';
    final String ct = aes.encrypt(plain, iv: iv).base64;
    final String key = rsa.encrypt(aesKey.base64).base64;
    final Map<String, dynamic> payload = <String, dynamic>{
      'v': 1,
      'tag': 'test',
      'ts': DateTime.now().toIso8601String(),
      'alg': 'AES-256-CBC+RSA-2048-OAEP',
      'key': key,
      'iv': iv.base64,
      'ct': ct,
    };
    final File f = File('/tmp/qgs_crypto_sample.enc');
    f.writeAsStringSync(jsonEncode(payload));
    expect(plain, contains('中文测试'));
  });
}
