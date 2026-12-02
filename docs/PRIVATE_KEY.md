# 日志私钥保管与轮换说明

> 四生云铁助手的加密日志采用非对称加密：App 内置**公钥**加密，
> **私钥**只由用户本人保管，开发者与仓库都没有私钥。本文件说明私钥的保管、使用与轮换。

## 1. 密钥分工

| 材料 | 位置 | 是否公开 |
| --- | --- | --- |
| RSA-2048 公钥 | `app/lib/services/logger.dart` 内置 | 可以公开（只用于加密） |
| RSA-2048 私钥 | 交付给用户的独立 TXT / PEM | **绝不上传 GitHub、不发公开群** |
| AES-256 会话密钥 | App 运行时内存随机生成 | 不落盘；经 RSA 包裹后随每条日志保存 |

日志格式（v2，审计修复后）：

```json
{"v":2,"alg":"AES-256-CBC+HMAC-SHA256+RSA-2048-OAEP",
 "tag":"...","ts":"...","key":"...","iv":"...","ct":"...","mac":"..."}
```

`mac` 是对 `iv||ct` 的 HMAC-SHA256，用于校验密文完整性（encrypt-then-MAC）。

## 2. 解密方法

见交付文件 `日志解密方法与密钥-请妥善保管.txt` 与配套 `decrypt_log.py`：

```bash
pip install cryptography
python3 decrypt_log.py QGS-Fe-log-private.pem xxx.qgs 明文.txt
```

脚本同时兼容旧版 v1（无 `mac` 字段）日志。

## 3. 保管建议

1. 私钥 TXT 只保存在你自己的设备/加密网盘，设置强密码。
2. 需要开发者协助排查问题时，只发**私钥 + 具体那一条 `.qgs` 密文**，不要发整个私钥库给第三方。
3. 一旦怀疑私钥泄露（例如误传到公开仓库），立即按第 4 节轮换。

## 4. 轮换流程

1. 用 `openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out new_private.pem` 生成新密钥对。
2. 导出公钥：`openssl rsa -in new_private.pem -pubout -out new_public.pem`。
3. 把新公钥 PEM 文本替换 `logger.dart` 里的 `_publicKeyPem`，重新构建 APK。
4. 妥善保存新私钥；旧私钥仅用于解密**轮换前**已产生的日志，可离线归档。
5. 由于 App 使用会话级密钥，**轮换后新 App 产生的日志必须用新私钥解**，请注意版本对应关系。

## 5. 审计修复记录

- P1-10：AES-CBC 升级为 encrypt-then-MAC（AES-CBC + HMAC-SHA256）。
- P1-9：日志主存储改 App 私有目录，公共 Download 仅作尽力而为的可见副本。
- P2-12/13/14：文件名加 nonce、公钥缓存、会话级密钥复用。
