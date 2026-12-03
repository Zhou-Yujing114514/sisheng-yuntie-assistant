import 'package:flutter/services.dart';

/// 与 Android 原生层通信的桥接层。
/// 原生侧负责：调用 Termux RUN_COMMAND Intent / 前台服务 / VNC 连接 / 权限申请。
/// App 侧只发指令、拿状态，不接触账号密码。
class Bridge {
  static const MethodChannel _channel = MethodChannel('com.sisheng.yuntie/bridge');

  /// 容器脚本目录（由原生侧解析 Termux 文件目录）
  static Future<String> get scriptsDir async {
    try {
      return await _channel.invokeMethod<String>('getScriptsDir') ?? '';
    } on PlatformException {
      return '';
    }
  }

  /// 执行容器脚本命令，返回输出。例如 "bash manage.sh status"
  static Future<String> exec(String command) async {
    try {
      return await _channel.invokeMethod<String>('exec', {'command': command}) ?? '';
    } on PlatformException catch (e) {
      return 'ERR: ${e.message}';
    }
  }

  /// P0-2 修复：原生侧 runInTermux 返回的是 String（"OK: ..." / "ERR: ..."），
  /// 之前按 bool 接收会抛 CastError（不是 PlatformException，catch 不住），
  /// 导致调用链中断且不刷新状态。改为按 String 接收，并兜住类型不匹配。
  static Future<String> _invokeString(String method, [Map<String, dynamic>? args]) async {
    try {
      return await _channel.invokeMethod<String>(method, args) ?? '';
    } on PlatformException catch (e) {
      return 'ERR: ${e.message}';
    } on TypeError catch (_) {
      return 'ERR: 桥接返回类型不匹配';
    }
  }

  /// 启动容器 + VNC（对应 install.sh 完成后的日常启动）
  static Future<String> startContainer() async =>
      _invokeString('startContainer');

  static Future<String> stopContainer() async =>
      _invokeString('stopContainer');

  /// 获取容器/助手/VNC 状态。
  /// P0-4：先下发 status 命令，再读取真实结果文件（轮询由调用方负责）。
  static Future<String> requestStatus() async => _invokeString('status');

  /// P0-4：读取命令真实 stdout/stderr（由原生侧从公共交换目录读取）。
  /// name 对应下发时使用的结果文件名：cmd / status / deploy / install。
  static Future<String> readCommandResult(String name) async =>
      _invokeString('readCommandResult', {'name': name});

  /// P0-4：安装是否真正完成（读取 install.done 标志）。
  static Future<bool> installDone() async {
    try {
      return await _channel.invokeMethod<bool>('installDone') ?? false;
    } on PlatformException {
      return false;
    }
  }

  /// P1-5：把 APK 内置的 container/ 脚本部署到 Termux home（首次安装前调用）。
  static Future<String> deployScripts() async => _invokeString('deployScripts');

  /// P1-6：下发安装命令（DISTRO/USE_MIRROR 透传），真实结果写 install_result.txt。
  static Future<String> startInstall(String distro, String mirror) async =>
      _invokeString('startInstall', {'distro': distro, 'mirror': mirror});

  /// 读取安装日志尾部（需求⑥：实时滚动显示进度/Error）。
  /// 原生侧从 /sdcard/yuntie-install.log 读取最后 N 行；失败返回空串。
  static Future<String> readInstallLog({int lines = 80}) async {
    try {
      return await _channel.invokeMethod<String>('readInstallLog', {'lines': lines}) ?? '';
    } on PlatformException {
      return '';
    }
  }

  /// VNC 连接信息
  static Future<Map<String, dynamic>> vncInfo() async {
    try {
      final m = await _channel.invokeMethod<Map<dynamic, dynamic>>('vncInfo');
      return m?.cast<String, dynamic>() ?? <String, dynamic>{};
    } on PlatformException {
      return <String, dynamic>{};
    }
  }

  /// 在 VNC 内启动助手图形界面
  static Future<String> launchAssistant() async =>
      _invokeString('launchAssistant');

  /// 向容器内助手发送代理指令（模式 B）。cmd 必须是任务白名单 ID。
  static Future<String> sendCommand(String cmd) async =>
      _invokeString('sendCommand', {'cmd': cmd});

  /// 申请权限（通知/后台/存储）
  static Future<bool> requestPermissions() async {
    try {
      return await _channel.invokeMethod<bool>('requestPermissions') ?? false;
    } on PlatformException {
      return false;
    }
  }

  /// 启动前台保活服务
  static Future<bool> startForegroundService() async {
    try {
      return await _channel.invokeMethod<bool>('startForegroundService') ?? false;
    } on PlatformException {
      return false;
    }
  }

  /// 内置电脑键盘：发送一个按键到 VNC（原生侧注入）
  static Future<void> sendKey(String key) async {
    try {
      await _channel.invokeMethod<void>('sendKey', {'key': key});
    } on PlatformException {
      // ignore
    }
  }
}
