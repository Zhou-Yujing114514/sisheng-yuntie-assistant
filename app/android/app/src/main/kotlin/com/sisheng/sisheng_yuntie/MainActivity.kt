package com.sisheng.sisheng_yuntie

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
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
 *  - 权限申请（通知/后台/存储）
 *  - VNC 连接信息、内置键盘按键注入的占位接口
 *
 * 说明：真正执行容器命令依赖 Termux 已安装并授权 RUN_COMMAND；
 *      本实现为骨架，关键路径返回可执行结果，真机需按 Termux 插件约定完善。
 */
class MainActivity : FlutterActivity() {

    private val channel = "com.sisheng.yuntie/bridge"
    private val tag = "YuntieBridge"
    private val permRequestCode = 2001

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channel)
            .setMethodCallHandler { call, result -> handle(call, result) }
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getScriptsDir" -> result.success(scriptsDir())
            "getDownloadDir" -> result.success(downloadDir())
            "readInstallLog" -> {
                val lines = call.argument<Int>("lines") ?: 80
                result.success(readInstallLog(lines))
            }
            "exec" -> {
                val cmd = call.argument<String>("command") ?: ""
                result.success(runInTermux(cmd))
            }
            "startContainer" -> result.success(runInTermux("bash manage.sh start"))
            "stopContainer" -> result.success(runInTermux("bash manage.sh stop"))
            "vncInfo" -> result.success(vncInfo())
            "launchAssistant" -> result.success(runInTermux("bash manage.sh assistant"))
            "sendCommand" -> {
                val cmd = call.argument<String>("cmd") ?: ""
                result.success(runInTermux("cd /opt/march7th && uv run python main.py $cmd"))
            }
            "requestPermissions" -> {
                requestPermissions()
                result.success(true)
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

    /** 容器脚本目录：Termux home */
    private fun scriptsDir(): String = "/data/data/com.termux/files/home"

    /** 下载目录：日志写入 Download/QGS-Fe-log（兼容 Android 10 直接路径） */
    private fun downloadDir(): String =
        android.os.Environment.getExternalStoragePublicDirectory(
            android.os.Environment.DIRECTORY_DOWNLOADS
        )?.absolutePath ?: "/storage/emulated/0/Download"

    /** 读取安装日志尾部 N 行（需求⑥：实时滚动显示进度/Error） */
    private fun readInstallLog(lines: Int): String = try {
        val f = java.io.File("/sdcard/yuntie-install.log")
        if (!f.exists()) "" else f.readLines().takeLast(lines).joinToString("\n")
    } catch (e: Exception) {
        Log.e(tag, "readInstallLog failed", e)
        ""
    }

    /**
     * 通过 Termux 的 RUN_COMMAND Intent 执行命令。
     * Termux 需在设置中开启「Allow external apps to run commands」。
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

    /** VNC 连接信息（与 container/config.sh 默认值一致） */
    private fun vncInfo(): Map<String, String> = mapOf(
        "address" to "127.0.0.1:5901",
        "password" to "sswwgzs123",
        "geometry" to "1920x1080"
    )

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
        if (Build.VERSION.SDK_INT < api33 &&
            ContextCompat.checkSelfPermission(this, Manifest.permission.WRITE_EXTERNAL_STORAGE)
            != PackageManager.PERMISSION_GRANTED) {
            needed.add(Manifest.permission.WRITE_EXTERNAL_STORAGE)
        }
        if (needed.isNotEmpty()) {
            ActivityCompat.requestPermissions(this, needed.toTypedArray(), permRequestCode)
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

}
