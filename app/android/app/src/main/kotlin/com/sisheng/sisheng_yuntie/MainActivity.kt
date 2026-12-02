package com.sisheng.sisheng_yuntie

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.util.Log
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * 四生云铁助手 · Android 原生桥接层
 *
 * 职责：
 *  - 通过 Termux RUN_COMMAND Intent 执行容器脚本（不接触账号密码）
 *  - 前台服务保活（防止 Termux 容器进程被杀）
 *  - 权限申请（通知/后台/存储），等待用户回调后再返回真实结果
 *  - VNC 连接信息、内置键盘按键注入的占位接口
 *
 * 审计修复（2026-12-02）：
 *  - P0-3：sendCommand 用 proot-distro login 进容器执行，不再在宿主机 cd 容器路径
 *  - P1-6：sendCommand 改为任务白名单；runInTermux 危险命令拦截
 *  - P1-7：权限申请保存 pending result，等 onRequestPermissionsResult 回调
 *  - P1-1：readInstallLog 从 app 私有目录 + 公共目录双路径读，错误分类返回
 *  - P2-1：VNC 密码不再硬编码，运行时从 app 私有配置读取
 */
class MainActivity : FlutterActivity() {

    private val channel = "com.sisheng.yuntie/bridge"
    private val tag = "YuntieBridge"
    private val permRequestCode = 2001

    // P1-7：保存待回调的权限申请结果
    private var pendingPermResult: MethodChannel.Result? = null

    // P1-6：sendCommand 只接受预定义任务 ID，杜绝命令注入
    private val allowedTasks = setOf("daily", "power", "weekly", "currencywars", "main", "reset")
    // P1-6：终端命令危险模式拦截（二次确认由 UI 层负责，这里直接拒绝最危险的）
    private val dangerousCmd = Regex("""(rm\s+-rf|mkfs|dd\s+if=|:\(\)\{|>\s*/dev/|chmod\s+-R\s+777\s+/)""", RegexOption.IGNORE_CASE)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channel)
            .setMethodCallHandler { call, result -> handle(call, result) }
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getScriptsDir" -> result.success(scriptsDir())
            "getDownloadDir" -> result.success(downloadDir())
            // P1-9：app 私有目录，零权限可写，作为日志主存储位置
            "getAppFilesDir" -> result.success(filesDir.absolutePath)
            "readInstallLog" -> {
                val lines = call.argument<Int>("lines") ?: 80
                result.success(readInstallLog(lines))
            }
            "exec" -> {
                val cmd = call.argument<String>("command") ?: ""
                // P1-6：终端输入直通 shell，拦截明显危险命令
                if (dangerousCmd.containsMatchIn(cmd)) {
                    result.success("ERR: 检测到危险命令，已拒绝执行: $cmd")
                    return
                }
                result.success(runInTermux(cmd))
            }
            "startContainer" -> result.success(runInTermux("bash manage.sh start"))
            "stopContainer" -> result.success(runInTermux("bash manage.sh stop"))
            "vncInfo" -> result.success(vncInfo())
            "launchAssistant" -> result.success(runInTermux("bash manage.sh assistant"))
            "sendCommand" -> {
                val cmd = call.argument<String>("cmd") ?: ""
                // P1-6：白名单校验。非法任务 ID 直接拒绝，绝不拼进 shell。
                if (cmd !in allowedTasks) {
                    result.success("ERR: 未知任务 ID: $cmd")
                    return
                }
                // P0-3：进容器执行。manage.sh assistant 的形态才是正确的——
                // 之前在 Termux 宿主机 cd /opt/march7th（只存在于容器内），&& 直接短路。
                val full = "proot-distro login $DEFAULT_DISTRO -- bash -lc " +
                    "'cd ${M7A_DIR} && export DISPLAY=$VNC_DISPLAY && uv run python main.py $cmd'"
                result.success(runInTermux(full))
            }
            "requestPermissions" -> {
                // P1-7：不立即返回 true，保存 result 等用户点完系统弹窗
                pendingPermResult = result
                requestPermissions()
            }
            "startForegroundService" -> {
                KeepAliveService.start(this@MainActivity)
                result.success(true)
            }
            "sendKey" -> {
                val key = call.argument<String>("key") ?: ""
                Log.d(tag, "sendKey: $key （VNC 原生层注入待实现）")
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    // P1-7：接收权限申请结果，返回给用户真实值
    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == permRequestCode) {
            val allGranted = grantResults.isNotEmpty() &&
                grantResults.all { it == PackageManager.PERMISSION_GRANTED }
            pendingPermResult?.success(allGranted)
            pendingPermResult = null
        }
    }

    /** 容器脚本目录：Termux home */
    private fun scriptsDir(): String = "/data/data/com.termux/files/home"

    /** 下载目录：日志写入 Download/QGS-Fe-log（兼容 Android 10 直接路径） */
    private fun downloadDir(): String =
        android.os.Environment.getExternalStoragePublicDirectory(
            android.os.Environment.DIRECTORY_DOWNLOADS
        )?.absolutePath ?: "/storage/emulated/0/Download"

    /**
     * P1-1：读取安装日志。先读 app 私有目录（无需权限），再读公共目录（需 READ_EXTERNAL_STORAGE）。
     * 错误分类返回，不再静默吞掉。
     */
    private fun readInstallLog(lines: Int): String {
        val candidates = listOf(
            java.io.File(filesDir, "yuntie-install.log"),           // app 私有，零权限
            java.io.File("/sdcard/Android/data/$packageName/files/yuntie-install.log"),
            java.io.File("/sdcard/yuntie-install.log")              // 公共目录兜底
        )
        for (f in candidates) {
            try {
                if (f.exists()) {
                    return f.readLines().takeLast(lines).joinToString("\n")
                }
            } catch (e: SecurityException) {
                Log.e(tag, "readInstallLog: 无读权限 ${f.path}", e)
                return "ERR: 缺少存储读权限，请在设置中授予"
            } catch (e: Exception) {
                Log.e(tag, "readInstallLog failed ${f.path}", e)
            }
        }
        return "" // 文件还没生成，正常等待
    }

    /**
     * 通过 Termux 的 RUN_COMMAND Intent 执行命令。
     * Termux 需在设置中开启「Allow external apps to run commands」。
     * 注意：返回的是「已下发」语义，不代表命令真的执行成功（RUN_COMMAND_BACKGROUND=true）。
     */
    private fun runInTermux(command: String): String {
        return try {
            val dir = scriptsDir()
            val intent = Intent("com.termux.RUN_COMMAND").apply {
                setPackage("com.termux")
                putExtra("com.termux.RUN_COMMAND_PATH", "/data/data/com.termux/files/usr/bin/bash")
                putExtra("com.termux.RUN_COMMAND_ARGUMENTS", arrayOf("-c", "cd $dir && $command"))
                putExtra("com.termux.RUN_COMMAND_WORKDIR", dir)
                putExtra("com.termux.RUN_COMMAND_BACKGROUND", true)
            }
            startActivity(intent)
            "OK: 已下发命令到 Termux"
        } catch (e: Exception) {
            Log.e(tag, "runInTermux failed", e)
            "ERR: ${e.message}"
        }
    }

    /**
     * P2-1 / P1-8：VNC 信息不再硬编码密码。
     * 地址固定回环（容器 VNC 应 -localhost yes），密码由 install 时写入 app 私有文件 vnc.info，
     * 这里读取；读不到时返回空串，UI 提示去向导查看。
     */
    private fun vncInfo(): Map<String, String> {
        var password = ""
        // 容器脚本 install.sh 把 vnc.info 写到公共 Download 目录，这里按候选路径读
        val candidates = listOf(
            java.io.File("/sdcard/Download/QGS-Fe-log/vnc.info"),
            java.io.File(filesDir, "vnc.info")
        )
        for (f in candidates) {
            try {
                if (f.exists()) {
                    f.readLines().forEach { line ->
                        val kv = line.split("=", limit = 2)
                        if (kv.size == 2 && kv[0].trim() == "password") password = kv[1].trim()
                    }
                    if (password.isNotEmpty()) break
                }
            } catch (e: Exception) {
                Log.e(tag, "vncInfo read failed ${f.path}", e)
            }
        }
        return mapOf(
            "address" to "127.0.0.1:5901",
            "password" to password,
            "geometry" to "1920x1080"
        )
    }

    private fun requestPermissions() {
        val needed = mutableListOf<String>()
        // 用数值/字符串常量，避免依赖高版本 compileSdk 才有的 TIRAMISU/POST_NOTIFICATIONS 符号
        val api33 = 33
        val postNotifications = "android.permission.POST_NOTIFICATIONS"
        if (Build.VERSION.SDK_INT >= api33 &&
            ContextCompat.checkSelfPermission(this, postNotifications)
            != PackageManager.PERMISSION_GRANTED) {
            needed.add(postNotifications)
        }
        // P1-1：补 READ_EXTERNAL_STORAGE（之前只申请了 WRITE）
        if (Build.VERSION.SDK_INT < 33 &&
            ContextCompat.checkSelfPermission(this, Manifest.permission.READ_EXTERNAL_STORAGE)
            != PackageManager.PERMISSION_GRANTED) {
            needed.add(Manifest.permission.READ_EXTERNAL_STORAGE)
        }
        if (Build.VERSION.SDK_INT < api33 &&
            ContextCompat.checkSelfPermission(this, Manifest.permission.WRITE_EXTERNAL_STORAGE)
            != PackageManager.PERMISSION_GRANTED) {
            needed.add(Manifest.permission.WRITE_EXTERNAL_STORAGE)
        }
        if (needed.isNotEmpty()) {
            ActivityCompat.requestPermissions(this, needed.toTypedArray(), permRequestCode)
        } else {
            // 没有需要申请的，直接回 true，避免 pending result 永远悬着
            pendingPermResult?.success(true)
            pendingPermResult = null
        }
        // 需求⑨：请求加入电池优化白名单，防止后台容器被杀
        if (Build.VERSION.SDK_INT >= 23) {
            try {
                val pm = getSystemService(Context.POWER_SERVICE) as android.os.PowerManager
                if (!pm.isIgnoringBatteryOptimizations(packageName)) {
                    val intent = Intent(
                        android.provider.Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS
                    ).apply {
                        data = android.net.Uri.parse("package:$packageName")
                    }
                    startActivity(intent)
                }
            } catch (e: Exception) {
                Log.w(tag, "电池优化白名单请求跳过", e)
            }
        }
    }

    companion object {
        private const val DEFAULT_DISTRO = "debian"
        private const val M7A_DIR = "/opt/march7th"
        private const val VNC_DISPLAY = ":1"
    }
}
