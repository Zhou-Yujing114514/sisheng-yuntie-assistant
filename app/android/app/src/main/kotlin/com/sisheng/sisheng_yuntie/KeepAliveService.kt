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
        // P1-12 修复：Android 14(API34)+ targetSdk>=34 时必须声明 foregroundServiceType，
        // 否则 startForeground 抛 MissingForegroundServiceTypeException。
        // 用 Compat 库按系统版本自动处理（老系统忽略 type 参数）。
        // FOREGROUND_SERVICE_TYPE_DATA_SYNC 的数值为 0x40000000（API34 引入）。
        // 用数值常量而非符号，兼容 compileSdk 31；老系统上 ServiceCompat 会安全忽略。
        val typeDataSync = 0x40000000
        try {
            androidx.core.app.ServiceCompat.startForeground(
                this, NOTIFY_ID, buildNotification(), typeDataSync
            )
        } catch (e: Exception) {
            android.util.Log.w("KeepAliveService", "startForeground compat", e)
            try { startForeground(NOTIFY_ID, buildNotification()) } catch (e2: Exception) {
                android.util.Log.e("KeepAliveService", "startForeground failed", e2)
            }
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
