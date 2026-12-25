package com.hekzapot.umrerehberim

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.WallpaperManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import kotlin.concurrent.thread

/**
 * Vakit ayetleri: Flutter tarafı (AyetDuvarService) her vaktin görselini önceden çizip
 * dosya olarak kaydeder ve buraya {zaman, dosya} listesi verir. Burada yalnız sıradaki
 * vakit için TEK bir alarm kurulur; alarm çalınca dosya duvar kâğıdı yapılır ve bir
 * sonraki alarm kurulur (zincir). Cihaz yeniden başlarsa AyetDuvarAlici zinciri yeniden kurar.
 */
object AyetDuvar {
    private const val KANAL = "rihven/ayet_duvar"
    private const val PREF = "ayet_duvar_native"
    private const val K_PLAN = "plan"
    private const val K_HEDEF = "hedef"
    private const val K_BIL_BASLIK = "bildirim_baslik"
    private const val K_BIL_METIN = "bildirim_metin"
    private const val K_BILDIRILDI = "bildirildi"
    const val ACTION = "com.hekzapot.umrerehberim.AYET_DUVAR"
    private const val ISTEK = 7301
    private const val BILDIRIM_ID = 7302
    private const val BILDIRIM_KANAL = "ayet_duvar"
    private const val TAG = "AyetDuvar"

    fun attach(ctx: Context, messenger: BinaryMessenger) {
        val app = ctx.applicationContext
        MethodChannel(messenger, KANAL).setMethodCallHandler { call, result ->
            when (call.method) {
                "planla" -> {
                    val plan = call.argument<List<Map<String, Any>>>("plan") ?: emptyList()
                    val dizi = JSONArray()
                    for (m in plan) {
                        val t = (m["t"] as Number).toLong()
                        dizi.put(JSONObject().put("t", t).put("f", m["f"] as String))
                    }
                    prefs(app).edit()
                        .putString(K_PLAN, dizi.toString())
                        .putString(K_HEDEF, call.argument<String>("hedef") ?: "ikisi")
                        .putString(K_BIL_BASLIK, call.argument<String>("bildirimBaslik") ?: "")
                        .putString(K_BIL_METIN, call.argument<String>("bildirimMetin") ?: "")
                        .putBoolean(K_BILDIRILDI, false)
                        .apply()
                    sonrakiniKur(app)
                    result.success(null)
                }
                "iptal" -> {
                    alarmiIptal(app)
                    prefs(app).edit().remove(K_PLAN).apply()
                    result.success(null)
                }
                "uygula" -> {
                    val f = call.argument<String>("f") ?: ""
                    val hedef = call.argument<String>("hedef") ?: "ikisi"
                    val ana = Handler(Looper.getMainLooper())
                    thread {
                        val ok = uygula(app, f, hedef)
                        ana.post { result.success(ok) }
                    }
                }
                "tamAlarmIzni" -> result.success(tamAlarmVar(app))
                "tamAlarmIzniIste" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        ac(app, Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:${app.packageName}")))
                    }
                    result.success(null)
                }
                "pilMuaf" -> {
                    val pm = app.getSystemService(Context.POWER_SERVICE) as PowerManager
                    result.success(pm.isIgnoringBatteryOptimizations(app.packageName))
                }
                "pilAyarlari" -> {
                    ac(app, Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun ac(ctx: Context, i: Intent) {
        try {
            ctx.startActivity(i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        } catch (e: Exception) {
            // Bazı üreticilerde ekran yok: uygulama ayrıntılarına düş.
            try {
                ctx.startActivity(
                    Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:${ctx.packageName}"))
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                )
            } catch (_: Exception) {
            }
        }
    }

    private fun prefs(ctx: Context) = ctx.getSharedPreferences(PREF, Context.MODE_PRIVATE)

    private fun tamAlarmVar(ctx: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        return am.canScheduleExactAlarms()
    }

    private fun planOku(ctx: Context): MutableList<Pair<Long, String>> {
        val raw = prefs(ctx).getString(K_PLAN, null) ?: return mutableListOf()
        val dizi = JSONArray(raw)
        val l = mutableListOf<Pair<Long, String>>()
        for (i in 0 until dizi.length()) {
            val o = dizi.getJSONObject(i)
            l.add(o.getLong("t") to o.getString("f"))
        }
        l.sortBy { it.first }
        return l
    }

    private fun planYaz(ctx: Context, l: List<Pair<Long, String>>) {
        val dizi = JSONArray()
        for ((t, f) in l) dizi.put(JSONObject().put("t", t).put("f", f))
        prefs(ctx).edit().putString(K_PLAN, dizi.toString()).apply()
    }

    private fun pending(ctx: Context): PendingIntent {
        val i = Intent(ctx, AyetDuvarAlici::class.java).setAction(ACTION)
        return PendingIntent.getBroadcast(
            ctx, ISTEK, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun alarmiIptal(ctx: Context) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        am.cancel(pending(ctx))
    }

    /** Sıradaki (gelecekteki) vakit için alarm kurar. Plan boşsa alarm kurulmaz. */
    fun sonrakiniKur(ctx: Context) {
        val simdi = System.currentTimeMillis()
        val sonraki = planOku(ctx).firstOrNull { it.first > simdi }
        alarmiIptal(ctx)
        if (sonraki == null) return
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = pending(ctx)
        try {
            if (tamAlarmVar(ctx)) {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, sonraki.first, pi)
            } else {
                // İzin yoksa: birkaç dakika sapabilir.
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, sonraki.first, pi)
            }
        } catch (e: SecurityException) {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, sonraki.first, pi)
        }
    }

    /** Alarm çaldı: zamanı gelmiş en son dosyayı uygular, eskileri siler, sıradakini kurar. */
    fun vakitGeldi(ctx: Context) {
        val simdi = System.currentTimeMillis()
        val plan = planOku(ctx)
        // Erken tetiklenmeye karşı 90 sn pay.
        val gelen = plan.lastOrNull { it.first <= simdi + 90_000 }
        if (gelen != null) {
            uygula(ctx, gelen.second, prefs(ctx).getString(K_HEDEF, "ikisi") ?: "ikisi")
            val kalan = plan.filter { it.first > gelen.first }
            for ((t, f) in plan) if (t < gelen.first) File(f).delete()
            planYaz(ctx, plan.filter { it.first >= gelen.first })
            if (kalan.size <= 2) azaldiBildir(ctx)
        }
        sonrakiniKur(ctx)
    }

    fun uygula(ctx: Context, yol: String, hedef: String): Boolean {
        return try {
            val bmp = BitmapFactory.decodeFile(yol) ?: return false
            val wm = WallpaperManager.getInstance(ctx)
            val bayrak = when (hedef) {
                "ana" -> WallpaperManager.FLAG_SYSTEM
                "kilit" -> WallpaperManager.FLAG_LOCK
                else -> WallpaperManager.FLAG_SYSTEM or WallpaperManager.FLAG_LOCK
            }
            wm.setBitmap(bmp, null, true, bayrak)
            bmp.recycle()
            true
        } catch (e: Exception) {
            Log.w(TAG, "duvar kağıdı ayarlanamadı", e)
            false
        }
    }

    private fun azaldiBildir(ctx: Context) {
        val p = prefs(ctx)
        if (p.getBoolean(K_BILDIRILDI, false)) return
        val baslik = p.getString(K_BIL_BASLIK, "") ?: ""
        val metin = p.getString(K_BIL_METIN, "") ?: ""
        if (baslik.isEmpty()) return
        try {
            val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU && !nm.areNotificationsEnabled()) return
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                nm.createNotificationChannel(
                    NotificationChannel(BILDIRIM_KANAL, baslik, NotificationManager.IMPORTANCE_LOW)
                )
            }
            val acIntent = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName)
            val pi = acIntent?.let {
                PendingIntent.getActivity(ctx, BILDIRIM_ID, it, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            }
            @Suppress("DEPRECATION")
            val b = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                android.app.Notification.Builder(ctx, BILDIRIM_KANAL)
            } else {
                android.app.Notification.Builder(ctx)
            }
            val n = b.setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(baslik)
                .setContentText(metin)
                .setStyle(android.app.Notification.BigTextStyle().bigText(metin))
                .setAutoCancel(true)
                .apply { if (pi != null) setContentIntent(pi) }
                .build()
            nm.notify(BILDIRIM_ID, n)
            p.edit().putBoolean(K_BILDIRILDI, true).apply()
        } catch (e: Exception) {
            Log.w(TAG, "bildirim gösterilemedi", e)
        }
    }
}

/** Vakit alarmı ve cihaz açılışı / saat değişimi. */
class AyetDuvarAlici : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val ctx = context.applicationContext
        val sonuc = goAsync()
        thread {
            try {
                // Açılışta / saat değişince de kaçırılan vakit uygulanır, zincir yeniden kurulur.
                AyetDuvar.vakitGeldi(ctx)
            } finally {
                sonuc.finish()
            }
        }
    }
}
