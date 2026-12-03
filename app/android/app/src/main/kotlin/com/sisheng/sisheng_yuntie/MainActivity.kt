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
import java.io.File

/**
 * 四生云铁助手 · Android 原生桥接层
 *
 * 职责：
 *  - 把 APK 内置的 container/ 脚本首次解压到 Termux home（P1-5）
 *  - 通过 Termux RUN_COMMAND **Service** 执行容器脚本（P0-2/3），不接触账号密码
 *  - 命令 stdout/stderr 经公共交换目录的结果文件回传，App 轮询读取真实结果（P0-4）
 *  - 前台服务保活、权限申请回调、VNC 连接信息
 *
 * 审计修复（2026-12-03，安装链路 P0/P1）：
 *  - P0-2：startActivity → startService + setClassName(com.termux.app.RunCommandService)
 *  - P0-3：Manifest 声明 com.termux.permission.RUN_COMMAND
 *  - P0-4：结果文件回传，exec/status 不再返回假 "OK"
 *  - P1-5：deployScripts() 从 assets 把 container/ 写进 Termux home
 *  - P1-6：命令白名单 + 危险命令拦截
 *  - P1-9：VNC 密码存 Termux 私有目录，经临时交换文件读后即删
 *  - P2-13：发助手指令固定 --after-finish None
 */
class MainActivity : FlutterActivity() {

    private val channel = "com.sisheng.yuntie/bridge"
    private val tag = "YuntieBridge"
    private val permRequestCode = 2001

    private var pendingPermResult: MethodChannel.Result? = null

    private val allowedTasks = setOf("daily", "power", "weekly", "currencywars", "main", "reset")
    private val dangerousCmd = Regex(
        """(rm\s+-rf|mkfs|dd\s+if=|:\(\)\{|>\s*/dev/|chmod\s+-R\s+777\s+/)""",
        RegexOption.IGNORE_CASE
    )

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channel)
            .setMethodCallHandler { call, result -> handle(call, result) }
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getScriptsDir" -> result.success(scriptsDir())
            "getDownloadDir" -> result.success(downloadDir())
            "getAppFilesDir" -> result.success(filesDir.absolutePath)
            // P1-5：首次安装把 APK 内的 container/ 脚本解压到 Termux home
            "deployScripts" -> result.success(deployScripts())
            "readInstallLog" -> result.success(
                readInstallLog(call.argument<Int>("lines") ?: 80)
            )
            // P0-4：读取命令结果文件（真实 stdout/stderr）
            "readCommandResult" -> result.success(
                readCommandResult(call.argument<String>("name") ?: "cmd")
            )
            // 安装完成标志（install.done）
            "installDone" -> result.success(installDone())
            // P1-9：VNC 连接信息（密码经临时交换文件读后即删）
            "vncInfo" -> result.success(vncInfo())

            "exec" -> {
                val cmd = call.argument<String>("command") ?: ""
                if (dangerousCmd.containsMatchIn(cmd)) {
                    result.success("ERR: 检测到危险命令，已拒绝执行: $cmd")
                    return
                }
                result.success(runInTermux(cmd, "cmd"))
            }
            "status" -> result.success(runInTermux("bash container/manage.sh status", "status"))
            // P1-6：安装命令带 DISTRO/USE_MIRROR 透传，结果写 install_result.txt
            "startInstall" -> {
                val distro = if (call.argument<String>("distro") in setOf("debian","ubuntu","alpine"))
                    call.argument<String>("distro") else DEFAULT_DISTRO
                val mirror = if (call.argument<String>("mirror") in setOf("tuna","aliyun"))
                    call.argument<String>("mirror") else "tuna"
                val cmd = "DISTRO=$distro USE_MIRROR=$mirror bash container/install.sh"
                result.success(runInTermux(cmd, "install"))
            }
            "startContainer" -> result.success(
                runInTermux("bash container/manage.sh start", "cmd")
            )
            "stopContainer" -> result.success(
                runInTermux("bash container/manage.sh stop", "cmd")
            )
            "launchAssistant" -> result.success(
                runInTermux("bash container/manage.sh assistant", "cmd")
            )
            "sendCommand" -> {
                val cmd = call.argument<String>("cmd") ?: ""
                if (cmd !in allowedTasks) {
                    result.success("ERR: 未知任务 ID: $cmd")
                    return
                }
                // P0-3 + P1-7 + P2-13：读取已安装发行版（默认 debian），
                // Alpine 用 sh；固定 --after-finish None 防误关机/睡眠。
                val distro = readCurrentDistro()
                val shell = if (distro == "alpine") "sh" else "bash"
                val full = "proot-distro login $distro -- $shell -lc " +
                    "'cd ${M7A_DIR} && export DISPLAY=$VNC_DISPLAY && " +
                    "uv run python main.py $cmd --after-finish None'"
                result.success(runInTermux(full, "cmd"))
            }
            "requestPermissions" -> {
                pendingPermResult = result
                requestPermissions()
            }
            "startForegroundService" -> {
                KeepAliveService.start(this@MainActivity)
                result.success(true)
            }
            "sendKey" -> {
                Log.d(tag, "sendKey: ${call.argument<String>("key")} （原生注入待实现）")
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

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

    /** Termux home：脚本下发目标目录 */
    private fun scriptsDir(): String = "/data/data/com.termux/files/home"

    /** 公共交换目录：只放命令结果/完成标志等**非敏感**数据 */
    private fun exchangeDir(): String = "/sdcard/Download/QGS-Fe-log"

    private fun downloadDir(): String =
        android.os.Environment.getExternalStoragePublicDirectory(
            android.os.Environment.DIRECTORY_DOWNLOADS
        )?.absolutePath ?: "/storage/emulated/0/Download"

    /**
     * P1-5：把 APK assets/container/ 下的脚本写到 Termux home/container/。
     * Termux 与 App 都是普通应用，无法直接写对方私有目录，因此这里通过
     * RUN_COMMAND 让 Termux 自己从公共交换目录复制；先把 assets 解到 App 私有目录，
     * 再复制到公共交换目录的 staging 区，最后由 Termux 命令搬到 home。
     * 为简化链路且避免敏感信息，脚本本身不含密码，可安全放公共 staging。
     */
    private fun deployScripts(): String {
        return try {
            val staging = File(cacheDir, "container-staging")
            staging.mkdirs()
            var count = 0
            // assets/container/ 由 Flutter pubspec 声明
            assets.list("container")?.forEach { name ->
                if (name.endsWith(".sh")) {
                    val input = assets.open("container/$name")
                    File(staging, name).outputStream().use { out -> input.copyTo(out) }
                    input.close()
                    count++
                }
            }
            // assets/container/lib/
            val libStaging = File(staging, "lib")
            libStaging.mkdirs()
            assets.list("container/lib")?.forEach { name ->
                if (name.endsWith(".sh")) {
                    val input = assets.open("container/lib/$name")
                    File(libStaging, name).outputStream().use { out -> input.copyTo(out) }
                    input.close()
                    count++
                }
            }
            if (count == 0) return "ERR: APK 内未找到 container 脚本 assets"

            // 写到公共 staging（脚本无密码，可安全放公共区），再让 Termux 搬到 home
            val pubStaging = File(exchangeDir(), "scripts-staging")
            pubStaging.mkdirs()
            copyTree(staging, pubStaging)

            // 提取到局部变量：Kotlin 字符串里 $scriptsDir 是函数引用（编译错误），需具体值
            val home = scriptsDir()
            val stagingPath = pubStaging.absolutePath
            val cmd = "mkdir -p $home/container/lib && " +
                "cp -f $stagingPath/*.sh $home/container/ 2>/dev/null; " +
                "cp -f $stagingPath/lib/*.sh $home/container/lib/ 2>/dev/null; " +
                "chmod +x $home/container/*.sh $home/container/lib/*.sh 2>/dev/null; " +
                "echo SCRIPTS_DEPLOYED_$count"
            runInTermux(cmd, "deploy")
            "OK: 已下发脚本部署（$count 个），请轮询 deploy_result.txt 确认"
        } catch (e: Exception) {
            Log.e(tag, "deployScripts failed", e)
            "ERR: ${e.message}"
        }
    }

    private fun copyTree(from: File, to: File) {
        if (from.isDirectory) {
            to.mkdirs()
            from.listFiles()?.forEach { copyTree(it, File(to, it.name)) }
        } else {
            from.copyTo(File(to, from.name), overwrite = true)
        }
    }

    /**
     * P0-2/4：经 Termux RUN_COMMAND **Service** 执行命令。
     * stdout/stderr 重定向到公共交换目录的结果文件，App 轮询读取真实结果。
     * 返回「已下发」语义（startService 本身异步，无法同步拿结果）。
     */
    private fun runInTermux(command: String, resultName: String): String {
        return try {
            val dir = scriptsDir()
            val ex = exchangeDir()
            // 结果文件先清旧值，避免读到上一次的残留
            val resultPath = "$ex/${resultName}_result.txt"
            val codePath = "$ex/${resultName}_code.txt"
            // 注意：Kotlin 字符串里 $? 会当插值，必须写成 \$?
            val wrapped = "mkdir -p '$ex'; : > '$resultPath'; " +
                "{ $command; } > '$resultPath' 2>&1; echo \$? > '$codePath'"

            val intent = Intent("com.termux.RUN_COMMAND").apply {
                // P0-2：RUN_COMMAND 是 Service，必须显式组件 com.termux.app.RunCommandService
                setClassName("com.termux", "com.termux.app.RunCommandService")
                putExtra("com.termux.RUN_COMMAND_PATH", "/data/data/com.termux/files/usr/bin/bash")
                putExtra("com.termux.RUN_COMMAND_ARGUMENTS", arrayOf("-c", wrapped))
                putExtra("com.termux.RUN_COMMAND_WORKDIR", dir)
                // P0-4：前台执行，命令跑完再结束（输出由结果文件回收）
                putExtra("com.termux.RUN_COMMAND_BACKGROUND", false)
            }
            // P0-2：Android 8+ 用 startForegroundService 规避后台 startService 限制
            if (Build.VERSION.SDK_INT >= 26) startForegroundService(intent) else startService(intent)
            "OK: 已下发命令到 Termux（结果文件: ${resultName}_result.txt）"
        } catch (e: Exception) {
            Log.e(tag, "runInTermux failed", e)
            "ERR: ${e.message}"
        }
    }

    /** P0-4：读取命令真实输出 */
    private fun readCommandResult(name: String): String {
        val f = File(exchangeDir(), "${name}_result.txt")
        val code = File(exchangeDir(), "${name}_code.txt")
        return try {
            if (!f.exists()) return "" // 尚未产生，正常等待
            val body = f.readText().trimEnd()
            val exit = if (code.exists()) code.readText().trim() else ""
            if (body.isEmpty() && exit.isEmpty()) return ""
            "$body${if (exit.isNotEmpty()) "\n[exit=$exit]" else ""}"
        } catch (e: SecurityException) {
            "ERR: 缺少存储读权限"
        } catch (e: Exception) {
            Log.e(tag, "readCommandResult failed", e)
            "ERR: ${e.message}"
        }
    }

    /** 安装完成标志（由 install.sh 在跑完全部步骤后写公共交换目录） */
    private fun installDone(): Boolean = File(exchangeDir(), "install.done").exists()

    /** 读取已安装发行版（install.sh 写入 distro.txt），默认 debian */
    private fun readCurrentDistro(): String = try {
        val f = File(exchangeDir(), "distro.txt")
        val d = if (f.exists()) f.readText().trim() else ""
        if (d in setOf("debian", "ubuntu", "alpine")) d else DEFAULT_DISTRO
    } catch (e: Exception) {
        DEFAULT_DISTRO
    }

    /** P1-1：读取安装日志（多候选路径） */
    private fun readInstallLog(lines: Int): String {
        val candidates = listOf(
            File(filesDir, "yuntie-install.log"),
            File("/sdcard/Android/data/$packageName/files/yuntie-install.log"),
            File("/sdcard/yuntie-install.log"),
            File(exchangeDir(), "install.log")
        )
        for (f in candidates) {
            try {
                if (f.exists()) return f.readLines().takeLast(lines).joinToString("\n")
            } catch (e: SecurityException) {
                return "ERR: 缺少存储读权限，请在设置中授予"
            } catch (e: Exception) {
                Log.e(tag, "readInstallLog failed ${f.path}", e)
            }
        }
        return ""
    }

    /**
     * P1-9：VNC 密码存 Termux 私有目录 $HOME/.yuntie/vnc.info。
     * App 通过命令把它复制到公共交换目录的临时文件，读后立即删除，
     * 避免长期明文暴露在公共 Download。
     */
    private fun vncInfo(): Map<String, String> {
        var password = ""
        val privateInfo = "/data/data/com.termux/files/home/.yuntie/vnc.info"
        val tmp = "${exchangeDir()}/vnc_exchange.tmp"
        try {
            // 让 Termux 把私有 vnc.info 复制到公共临时文件
            val intent = Intent("com.termux.RUN_COMMAND").apply {
                setClassName("com.termux", "com.termux.app.RunCommandService")
                putExtra("com.termux.RUN_COMMAND_PATH", "/data/data/com.termux/files/usr/bin/bash")
                putExtra("com.termux.RUN_COMMAND_ARGUMENTS", arrayOf("-c",
                    "mkdir -p '${exchangeDir()}'; cp '$privateInfo' '$tmp' 2>/dev/null || true"))
                putExtra("com.termux.RUN_COMMAND_BACKGROUND", false)
            }
            // P0-2：Android 8+ 用 startForegroundService
            if (Build.VERSION.SDK_INT >= 26) startForegroundService(intent) else startService(intent)
            // 服务异步：本次可能还没复制好。若 tmp 已存在（上次触发已完成）就读后即删。
            // 不 sleep 主线程；由 Flutter 侧轮询 vncInfo() 重试直到拿到密码。
            val f = File(tmp)
            if (f.exists()) {
                f.readLines().forEach { line ->
                    val kv = line.split("=", limit = 2)
                    if (kv.size == 2 && kv[0].trim() == "password") password = kv[1].trim()
                }
                f.delete() // 读后即删，最小化公共目录暴露窗口
                // 清空结果缓存，避免下次读到旧值
                File(exchangeDir(), "vnc_result.txt").writeText("")
            }
        } catch (e: Exception) {
            Log.e(tag, "vncInfo failed", e)
        }
        return mapOf(
            "address" to "127.0.0.1:5901",
            "password" to password,
            "geometry" to "1920x1080"
        )
    }

    private fun requestPermissions() {
        val needed = mutableListOf<String>()
        val api33 = 33
        val postNotifications = "android.permission.POST_NOTIFICATIONS"
        if (Build.VERSION.SDK_INT >= api33 &&
            ContextCompat.checkSelfPermission(this, postNotifications)
            != PackageManager.PERMISSION_GRANTED) {
            needed.add(postNotifications)
        }
        // RUN_COMMAND 权限（Termux 自定义权限，需动态申请）
        val runCommand = "com.termux.permission.RUN_COMMAND"
        if (ContextCompat.checkSelfPermission(this, runCommand)
            != PackageManager.PERMISSION_GRANTED) {
            needed.add(runCommand)
        }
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
            pendingPermResult?.success(true)
            pendingPermResult = null
        }
        if (Build.VERSION.SDK_INT >= 23) {
            try {
                val pm = getSystemService(Context.POWER_SERVICE) as android.os.PowerManager
                if (!pm.isIgnoringBatteryOptimizations(packageName)) {
                    startActivity(Intent(
                        android.provider.Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS
                    ).apply { data = android.net.Uri.parse("package:$packageName") })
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
