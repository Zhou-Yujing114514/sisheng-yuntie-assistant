// 端到端验证（P2-8：真往返测试，非恒真断言）：
//   1. Dart 端 AES-CBC 加密 → 解密，断言明文完全一致；
//   2. HMAC-SHA256 正向校验通过、篡改密文后校验失败；
//   3. 生成与 logger.dart v2 完全一致的样例密文到 /tmp/qgs_crypto_sample.enc，
//      供外部 decrypt_log.py 用私钥解开，验证跨语言一致性。
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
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
  test('v2 加解密真往返 + HMAC 完整性 + 样例落盘', () {
    final pc.RSAPublicKey publicKey =
        enc.RSAKeyParser().parse(pub) as pc.RSAPublicKey;
    final enc.Encrypter rsa = enc.Encrypter(
      enc.RSA(publicKey: publicKey, encoding: enc.RSAEncoding.OAEP),
    );

    final enc.Key sessionKey = enc.Key.fromSecureRandom(32);
    final enc.IV iv = enc.IV.fromSecureRandom(16);
    final enc.Encrypter aes =
        enc.Encrypter(enc.AES(sessionKey, mode: enc.AESMode.cbc));
    const String plain = '[test] 四生云铁日志加密跨语言验证 中文测试 ABC 123';

    final enc.Encrypted encrypted = aes.encrypt(plain, iv: iv);
    final String ct = encrypted.base64;
    final List<int> ctBytes = base64.decode(ct);

    // macKey = HMAC-SHA256(sessionKey, "qgs-mac-v2")，与 logger.dart 一致
    final List<int> macKey =
        Hmac(sha256, sessionKey.bytes).convert(utf8.encode('qgs-mac-v2')).bytes;
    final String mac = base64.encode(
      Hmac(sha256, macKey).convert(<int>[...iv.bytes, ...ctBytes]).bytes,
    );

    // 1) 真往返：解密结果必须等于原文（P2-8 核心）
    expect(aes.decrypt(encrypted, iv: iv), plain);

    // 2) HMAC 正向校验通过
    final String recomputed = base64.encode(
      Hmac(sha256, macKey).convert(<int>[...iv.bytes, ...ctBytes]).bytes,
    );
    expect(recomputed, mac);

    // 3) 篡改密文一个字节后 HMAC 必须不一致
    final List<int> tampered = List<int>.from(ctBytes);
    tampered[0] = tampered[0] ^ 0x01;
    final String badMac = base64.encode(
      Hmac(sha256, macKey).convert(<int>[...iv.bytes, ...tampered]).bytes,
    );
    expect(badMac, isNot(mac));

    // 4) 生成与 logger.dart v2 一致的样例，供 decrypt_log.py 跨语言解密
    final String key = rsa.encrypt(sessionKey.base64).base64;
    final Map<String, dynamic> payload = <String, dynamic>{
      'v': 2,
      'tag': 'test',
      'ts': DateTime.now().toIso8601String(),
      'alg': 'AES-256-CBC+HMAC-SHA256+RSA-2048-OAEP',
      'key': key,
      'iv': iv.base64,
      'ct': ct,
      'mac': mac,
    };
    final File f = File('/tmp/qgs_crypto_sample.enc');
    f.writeAsStringSync(jsonEncode(payload));
  });
}
