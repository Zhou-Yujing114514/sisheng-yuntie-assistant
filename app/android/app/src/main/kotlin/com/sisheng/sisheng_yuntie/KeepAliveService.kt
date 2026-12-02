package com.sisheng.sisheng_yuntie

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import androidx.core.app.NotificationCompat
// P1-12：不使用 androidx.core.app.ServiceCompat（其 4 参数 startForeground 在旧 core 不存在）

/**
 * 四生云铁助手 · 前台保活服务（需求⑧⑨：初始化下载过久/日常使用时防止容器进程被杀）
 *
 * 通过在通知栏常驻一条低优先级通知，提升进程优先级，降低被系统回收的概率。
 * 真正保活 Termux 容器仍依赖 Termux 自身的后台机制与本服务协同；
 * 本服务不执行容器命令，仅维持 App 前台优先级。
 */
class KeepAliveService : Service() {

    companion object {
        private const val CHANNEL_ID = "yuntie_keepalive"
        private const val NOTIFY_ID = 1001

        fun start(context: Context) {
            val intent = Intent(context, KeepAliveService::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }
    }

    override fun onCreate() {
        super.onCreate()
        // P1-12 修复：使用 Service 自带的 startForeground(id, notification)（全 API 存在）。
        // foregroundServiceType 已在 AndroidManifest.xml 通过 android:foregroundServiceType="dataSync"
        // 声明；本项目 targetSdk 31（Flutter 3.0.5），不会触发 Android 14 的强制类型校验。
        // 注意：androidx.core ServiceCompat 的 4 参数 startForeground 重载在旧 core 版本不存在，
        // 直接调用会编译失败，故不用它。
        try {
            startForeground(NOTIFY_ID, buildNotification())
        } catch (e: Exception) {
            android.util.Log.e("KeepAliveService", "startForeground failed", e)
        }
        logBatteryOptimizationState()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        // 被系统杀掉后自动重启，维持保活
        return START_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun buildNotification(): Notification {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID, "四生云铁保活", NotificationManager.IMPORTANCE_LOW
            )
            getSystemService(NotificationManager::class.java)?.createNotificationChannel(channel)
        }
        // P1-12 修复：getLaunchIntentForPackage 可能返回 null（包被禁用/定制 ROM），
        // PendingIntent.getActivity 不接受 null，会 NPE 导致服务启动即崩。加兜底 Intent。
        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)
            ?: Intent(this, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            }
        val pi = PendingIntent.getActivity(
            this, 0, launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or
                (if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0)
        )
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentTitle("四生云铁助手运行中")
            .setContentText("保持容器与 VNC 后台运行，点击返回应用")
            .setContentIntent(pi)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()
    }

    /** P1-12：只检查并记录电池优化状态（真正的申请在 MainActivity.requestPermissions），不再误导性命名 */
    private fun logBatteryOptimizationState() {
        try {
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            if (!pm.isIgnoringBatteryOptimizations(packageName)) {
                // 真正加白名单需用户授权，这里仅记录；App 侧申请权限时引导用户手动设置
                android.util.Log.d("KeepAliveService", "未加入电池优化白名单，需在系统设置中手动允许")
            }
        } catch (e: Exception) {
            android.util.Log.e("KeepAliveService", "检查电池优化失败", e)
        }
    }
}
