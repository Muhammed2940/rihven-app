package com.hekzapot.umrerehberim

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.provider.Settings
import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import kotlin.concurrent.thread

/**
 * Ezan vakti hatırlatıcısı. Flutter tarafı (EzanAlarmService) önümüzdeki günlerin uyarılarını
 * {t, b (başlık), m (metin), tur (bildirim | ezan | kisa), s (ses dosyası)} listesi olarak verir.
 * Burada yalnız sıradaki uyarı için TEK bir tam zamanlı alarm kurulur; alarm çalınca uyarı
 * gösterilir / ezan okunur ve bir sonraki kurulur (zincir). Açılış ve saat değişiminde
 * EzanAlarmAlici zinciri yeniden kurar. Yapı AyetDuvar.kt ile aynıdır.
 */
object EzanAlarm {
    private const val KANAL = "rihven/ezan_alarm"
    private const val PREF = "ezan_alarm_native"
    private const val K_PLAN = "plan"
    private const val K_SES = "ses"
    private const val K_SESSIZDE = "sessizde"
    private const val K_TITRESIM = "titresim"
    private const val K_DURDUR = "durdur"
    private const val K_KANAL_BIL = "kanal_bildirim"
    private const val K_KANAL_EZAN = "kanal_ezan"
    private const val K_YENILE_B = "yenile_baslik"
    private const val K_YENILE_M = "yenile_metin"
    private const val K_YENILE_BILDIRILDI = "yenile_bildirildi"

    const val ACTION = "com.hekzapot.umrerehberim.EZAN_ALARM"
    private const val ISTEK = 7401
    private const val YENILE_ID = 7402
    const val BILDIRIM_KANAL = "ezan_vakit_bildirim"
    const val EZAN_KANAL = "ezan_okunuyor"
    private const val TAG = "EzanAlarm"

    /** Geç tetiklenen (ör. telefon kapalıyken geçen) uyarı en fazla bu kadar gecikmeyle gösterilir. */
    private const val GEC_PAY = 10 * 60_000L

    fun attach(ctx: Context, messenger: BinaryMessenger) {
        val app = ctx.applicationContext
        MethodChannel(messenger, KANAL).setMethodCallHandler { call, result ->
            when (call.method) {
                "planla" -> {
                    val plan = call.argument<List<Map<String, Any>>>("plan") ?: emptyList()
                    val dizi = JSONArray()
                    for (m in plan) {
                        dizi.put(
                            JSONObject()
                                .put("t", (m["t"] as Number).toLong())
                                .put("b", m["b"] as? String ?: "")
                                .put("m", m["m"] as? String ?: "")
                                .put("tur", m["tur"] as? String ?: "bildirim")
                                .put("s", m["s"] as? String ?: "")
                        )
                    }
                    prefs(app).edit()
                        .putString(K_PLAN, dizi.toString())
                        .putFloat(K_SES, (call.argument<Number>("ses") ?: 0.8).toFloat())
                        .putBoolean(K_SESSIZDE, call.argument<Boolean>("sessizde") ?: true)
                        .putBoolean(K_TITRESIM, call.argument<Boolean>("titresim") ?: true)
                        .putString(K_DURDUR, call.argument<String>("durdur") ?: "Durdur")
                        .putString(K_KANAL_BIL, call.argument<String>("kanalBildirim") ?: "Vakit bildirimleri")
                        .putString(K_KANAL_EZAN, call.argument<String>("kanalEzan") ?: "Ezan")
                        .putString(K_YENILE_B, call.argument<String>("yenileBaslik") ?: "")
                        .putString(K_YENILE_M, call.argument<String>("yenileMetin") ?: "")
                        .putBoolean(K_YENILE_BILDIRILDI, false)
                        .apply()
                    sonrakiniKur(app)
                    result.success(null)
                }
                "iptal" -> {
                    alarmiIptal(app)
                    prefs(app).edit().remove(K_PLAN).apply()
                    result.success(null)
                }
                "dene" -> {
                    val p = prefs(app)
                    if (call.argument<String>("kanalEzan") != null) {
                        p.edit().putString(K_KANAL_EZAN, call.argument<String>("kanalEzan")).apply()
                    }
                    ezanOkut(
                        app,
                        baslik = call.argument<String>("b") ?: "",
                        metin = call.argument<String>("m") ?: "",
                        ses = call.argument<String>("s") ?: "",
                        kisa = false,
                        seviye = (call.argument<Number>("ses") ?: 0.8).toFloat(),
                        titresim = call.argument<Boolean>("titresim") ?: true,
                        durdurYazi = call.argument<String>("durdur") ?: "Durdur",
                    )
                    result.success(null)
                }
                "durdur" -> {
                    app.stopService(Intent(app, EzanServisi::class.java))
                    result.success(null)
                }
                "caliyor" -> result.success(EzanServisi.caliyor)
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
                "bildirimIzni" -> {
                    val nm = app.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                    result.success(nm.areNotificationsEnabled())
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun ac(ctx: Context, i: Intent) {
        try {
            ctx.startActivity(i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        } catch (e: Exception) {
            try {
                ctx.startActivity(
                    Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:${ctx.packageName}"))
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                )
            } catch (_: Exception) {
            }
        }
    }

    fun prefs(ctx: Context) = ctx.getSharedPreferences(PREF, Context.MODE_PRIVATE)

    private fun tamAlarmVar(ctx: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        return am.canScheduleExactAlarms()
    }

    private fun planOku(ctx: Context): MutableList<JSONObject> {
        val raw = prefs(ctx).getString(K_PLAN, null) ?: return mutableListOf()
        return try {
            val dizi = JSONArray(raw)
            val l = mutableListOf<JSONObject>()
            for (i in 0 until dizi.length()) l.add(dizi.getJSONObject(i))
            l.sortBy { it.getLong("t") }
            l
        } catch (e: Exception) {
            mutableListOf()
        }
    }

    private fun planYaz(ctx: Context, l: List<JSONObject>) {
        val dizi = JSONArray()
        for (o in l) dizi.put(o)
        prefs(ctx).edit().putString(K_PLAN, dizi.toString()).apply()
    }

    private fun pending(ctx: Context): PendingIntent {
        val i = Intent(ctx, EzanAlarmAlici::class.java).setAction(ACTION)
        return PendingIntent.getBroadcast(ctx, ISTEK, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }

    private fun alarmiIptal(ctx: Context) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        am.cancel(pending(ctx))
    }

    fun sonrakiniKur(ctx: Context) {
        val simdi = System.currentTimeMillis()
        val sonraki = planOku(ctx).firstOrNull { it.getLong("t") > simdi }
        alarmiIptal(ctx)
        if (sonraki == null) return
        val t = sonraki.getLong("t")
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = pending(ctx)
        try {
            if (tamAlarmVar(ctx)) {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, t, pi)
            } else {
                // İzin yoksa birkaç dakika sapabilir; ezan sesi yerine bildirim gelebilir.
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, t, pi)
            }
        } catch (e: SecurityException) {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, t, pi)
        }
    }

    /** Alarm çaldı (ya da açılış): zamanı gelmiş uyarıları gösterir, sıradakini kurar. */
    fun vakitGeldi(ctx: Context) {
        val simdi = System.currentTimeMillis()
        val plan = planOku(ctx)
        // Erken tetiklenmeye karşı 60 sn pay.
        val gelenler = plan.filter { it.getLong("t") <= simdi + 60_000 }
        val taze = gelenler.filter { it.getLong("t") >= simdi - GEC_PAY }
        if (taze.isNotEmpty()) {
            // Aynı anda birden çok uyarı düştüyse yalnız sonuncusu sesli; öncekiler bildirim.
            for (o in taze.dropLast(1)) bildir(ctx, o)
            uyar(ctx, taze.last())
        }
        val kalan = plan.filter { it.getLong("t") > simdi + 60_000 }
        planYaz(ctx, kalan)
        if (kalan.size <= 3 && plan.isNotEmpty()) yenileBildir(ctx)
        sonrakiniKur(ctx)
    }

    private fun uyar(ctx: Context, o: JSONObject) {
        val tur = o.optString("tur", "bildirim")
        if (tur == "bildirim") {
            bildir(ctx, o)
            return
        }
        val p = prefs(ctx)
        val am = ctx.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        val sessiz = am.ringerMode != AudioManager.RINGER_MODE_NORMAL
        val gorusmede = am.mode == AudioManager.MODE_IN_CALL || am.mode == AudioManager.MODE_IN_COMMUNICATION
        val dosya = o.optString("s", "")
        if ((sessiz && p.getBoolean(K_SESSIZDE, true)) || gorusmede || dosya.isEmpty() || !File(dosya).exists()) {
            bildir(ctx, o)
            return
        }
        val ok = ezanOkut(
            ctx,
            baslik = o.optString("b"),
            metin = o.optString("m"),
            ses = dosya,
            kisa = tur == "kisa",
            seviye = p.getFloat(K_SES, 0.8f),
            titresim = p.getBoolean(K_TITRESIM, true),
            durdurYazi = p.getString(K_DURDUR, "Durdur") ?: "Durdur",
        )
        if (!ok) bildir(ctx, o)
    }

    /** Ezanı ön plan servisinde okutur. Servis başlatılamazsa (arka plan kısıtı) false. */
    fun ezanOkut(
        ctx: Context,
        baslik: String,
        metin: String,
        ses: String,
        kisa: Boolean,
        seviye: Float,
        titresim: Boolean,
        durdurYazi: String,
    ): Boolean {
        val i = Intent(ctx, EzanServisi::class.java)
            .putExtra("b", baslik)
            .putExtra("m", metin)
            .putExtra("s", ses)
            .putExtra("kisa", kisa)
            .putExtra("ses", seviye)
            .putExtra("titresim", titresim)
            .putExtra("durdur", durdurYazi)
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) ctx.startForegroundService(i) else ctx.startService(i)
            true
        } catch (e: Exception) {
            Log.w(TAG, "ezan servisi başlatılamadı", e)
            false
        }
    }

    fun kanallariKur(ctx: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val p = prefs(ctx)
        nm.createNotificationChannel(
            NotificationChannel(
                BILDIRIM_KANAL,
                p.getString(K_KANAL_BIL, "Vakit bildirimleri"),
                NotificationManager.IMPORTANCE_HIGH
            ).apply { enableVibration(true) }
        )
        // Ezan sesi servisten çalar; kanal sessiz.
        nm.createNotificationChannel(
            NotificationChannel(EZAN_KANAL, p.getString(K_KANAL_EZAN, "Ezan"), NotificationManager.IMPORTANCE_HIGH).apply {
                setSound(null, null)
                enableVibration(false)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            }
        )
    }

    fun acmaIntenti(ctx: Context, istek: Int): PendingIntent? {
        val ac = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName) ?: return null
        return PendingIntent.getActivity(ctx, istek, ac, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
    }

    @Suppress("DEPRECATION")
    fun olustur(ctx: Context, kanal: String): Notification.Builder =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) Notification.Builder(ctx, kanal) else Notification.Builder(ctx)

    fun bildir(ctx: Context, o: JSONObject) {
        bildir(ctx, o.optString("b"), o.optString("m"), (o.getLong("t") / 60_000).toInt())
    }

    fun bildir(ctx: Context, baslik: String, metin: String, id: Int) {
        try {
            val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (!nm.areNotificationsEnabled()) return
            kanallariKur(ctx)
            val b = olustur(ctx, BILDIRIM_KANAL)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(baslik)
                .setContentText(metin)
                .setStyle(Notification.BigTextStyle().bigText(metin))
                .setAutoCancel(true)
                .setCategory(Notification.CATEGORY_REMINDER)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
            @Suppress("DEPRECATION")
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
                b.setPriority(Notification.PRIORITY_HIGH).setDefaults(Notification.DEFAULT_ALL)
            }
            acmaIntenti(ctx, id)?.let { b.setContentIntent(it) }
            nm.notify(id, b.build())
        } catch (e: Exception) {
            Log.w(TAG, "bildirim gösterilemedi", e)
        }
    }

    private fun yenileBildir(ctx: Context) {
        val p = prefs(ctx)
        if (p.getBoolean(K_YENILE_BILDIRILDI, false)) return
        val b = p.getString(K_YENILE_B, "") ?: ""
        if (b.isEmpty()) return
        bildir(ctx, b, p.getString(K_YENILE_M, "") ?: "", YENILE_ID)
        p.edit().putBoolean(K_YENILE_BILDIRILDI, true).apply()
    }
}

/** Uyarı alarmı ve cihaz açılışı / saat değişimi. */
class EzanAlarmAlici : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val ctx = context.applicationContext
        val sonuc = goAsync()
        thread {
            try {
                EzanAlarm.vakitGeldi(ctx)
            } finally {
                sonuc.finish()
            }
        }
    }
}

/**
 * Ezanı okutan ön plan servisi: bildirimde "Durdur" düğmesi, alarm ses kanalı (telefon zil
 * sesinden bağımsız), ses odağı (müzik / video duraklar). Kısa uyarıda ezanın başı çalınır.
 */
class EzanServisi : Service() {
    companion object {
        private const val ID = 7403
        private const val DURDUR = "com.hekzapot.umrerehberim.EZAN_DURDUR"
        private const val KISA_MS = 20_000L

        @Volatile
        var caliyor = false
    }

    private var oynatici: MediaPlayer? = null
    private var odak: AudioFocusRequest? = null
    private val ana = Handler(Looper.getMainLooper())

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == DURDUR) {
            bitir()
            return START_NOT_STICKY
        }
        val baslik = intent?.getStringExtra("b") ?: ""
        val metin = intent?.getStringExtra("m") ?: ""
        val dosya = intent?.getStringExtra("s") ?: ""
        val kisa = intent?.getBooleanExtra("kisa", false) ?: false
        val seviye = intent?.getFloatExtra("ses", 0.8f) ?: 0.8f
        val titresim = intent?.getBooleanExtra("titresim", true) ?: true
        val durdurYazi = intent?.getStringExtra("durdur") ?: "Durdur"

        EzanAlarm.kanallariKur(this)
        val durdurPi = PendingIntent.getService(
            this, ID, Intent(this, EzanServisi::class.java).setAction(DURDUR),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val b = EzanAlarm.olustur(this, EzanAlarm.EZAN_KANAL)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(baslik)
            .setContentText(metin)
            .setOngoing(true)
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setDeleteIntent(durdurPi)
            .addAction(Notification.Action.Builder(null, durdurYazi, durdurPi).build())
        EzanAlarm.acmaIntenti(this, ID)?.let { b.setContentIntent(it) }
        val n = b.build()
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
            } else {
                startForeground(ID, n)
            }
        } catch (e: Exception) {
            Log.w("EzanServisi", "ön plana alınamadı", e)
            EzanAlarm.bildir(this, baslik, metin, (System.currentTimeMillis() / 60_000).toInt())
            stopSelf()
            return START_NOT_STICKY
        }
        cal(dosya, kisa, seviye.coerceIn(0.05f, 1f), titresim, baslik, metin)
        return START_NOT_STICKY
    }

    private fun cal(dosya: String, kisa: Boolean, seviye: Float, titresim: Boolean, baslik: String, metin: String) {
        oynatici?.release()
        val nitelik = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
            .build()
        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            odak = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT).setAudioAttributes(nitelik).build()
            am.requestAudioFocus(odak!!)
        } else {
            @Suppress("DEPRECATION")
            am.requestAudioFocus(null, AudioManager.STREAM_ALARM, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
        }
        if (titresim) titret()
        try {
            val mp = MediaPlayer()
            mp.setAudioAttributes(nitelik)
            mp.setWakeMode(this, PowerManager.PARTIAL_WAKE_LOCK)
            mp.setDataSource(dosya)
            mp.setVolume(seviye, seviye)
            mp.setOnCompletionListener { bitir(baslik, metin) }
            mp.setOnErrorListener { _, _, _ ->
                bitir(baslik, metin)
                true
            }
            mp.setOnPreparedListener {
                caliyor = true
                it.start()
                if (kisa) ana.postDelayed({ kis(seviye, baslik, metin) }, KISA_MS)
            }
            oynatici = mp
            mp.prepareAsync()
            // Bozuk dosyaya karşı güvenlik: en fazla 8 dakika.
            ana.postDelayed({ bitir(baslik, metin) }, 8 * 60_000L)
        } catch (e: Exception) {
            Log.w("EzanServisi", "ses çalınamadı", e)
            bitir(baslik, metin)
        }
    }

    /** Kısa uyarıda sesi 2 sn'de kısarak bitirir. */
    private fun kis(seviye: Float, baslik: String, metin: String) {
        val adim = 10
        for (i in 1..adim) {
            ana.postDelayed({
                try {
                    val v = seviye * (adim - i) / adim
                    oynatici?.setVolume(v, v)
                } catch (_: Exception) {
                }
                if (i == adim) bitir(baslik, metin)
            }, i * 200L)
        }
    }

    private fun titret() {
        try {
            val v = getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                v.vibrate(VibrationEffect.createWaveform(longArrayOf(0, 400, 250, 400), -1))
            } else {
                @Suppress("DEPRECATION")
                v.vibrate(longArrayOf(0, 400, 250, 400), -1)
            }
        } catch (_: Exception) {
        }
    }

    private var bitti = false

    /** Çalmayı bitirir; vakit bilgisi bildirim çekmecesinde sessiz bir bildirim olarak kalır. */
    private fun bitir(baslik: String? = null, metin: String? = null) {
        if (bitti) return
        bitti = true
        caliyor = false
        ana.removeCallbacksAndMessages(null)
        try {
            oynatici?.stop()
        } catch (_: Exception) {
        }
        oynatici?.release()
        oynatici = null
        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            odak?.let { am.abandonAudioFocusRequest(it) }
        } else {
            @Suppress("DEPRECATION")
            am.abandonAudioFocus(null)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        if (!baslik.isNullOrEmpty()) sessizBildir(baslik, metin ?: "")
        stopSelf()
    }

    private fun sessizBildir(baslik: String, metin: String) {
        try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val b = EzanAlarm.olustur(this, EzanAlarm.EZAN_KANAL)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(baslik)
                .setContentText(metin)
                .setAutoCancel(true)
                .setOnlyAlertOnce(true)
            EzanAlarm.acmaIntenti(this, ID + 1)?.let { b.setContentIntent(it) }
            nm.notify(ID + 1, b.build())
        } catch (_: Exception) {
        }
    }

    override fun onDestroy() {
        bitir()
        super.onDestroy()
    }
}
