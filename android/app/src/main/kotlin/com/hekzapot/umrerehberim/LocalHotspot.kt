package com.hekzapot.umrerehberim

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.net.wifi.WifiNetworkSpecifier
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.net.Inet4Address

/**
 * Telsiz "Hotspot modu": Android'in yalnız yerel (internet paylaşmayan) hotspot'u.
 * Ağ adı ve şifreyi sistem üretir; Flutter tarafı QR olarak gösterir.
 *
 * Kanal: `umrerehberim/hotspot`
 *  - start  → {ssid, password}  (hata: kod + mesaj)
 *  - stop   → null
 *  - status → {active, ssid?, password?}
 *  - wifiGateway → "192.168.x.1" ya da null (misafir: bağlı Wi-Fi'ın ağ geçidi = rehber)
 *  - sdkInt → Android API düzeyi (izin seçimi için)
 *  - wifiState → {connected, validated, gateway} (misafir: internetsiz Wi-Fi'da mı)
 *  - connectWifi{ssid,password} → true/false. Android 10+: sistem "bağlanılsın mı?" sorar,
 *    onaylanınca uygulama bu ağa bağlanır (mobil veri ve diğer uygulamalar etkilenmez).
 *  - disconnectWifi → uygulamanın açtığı Wi-Fi isteğini bırakır.
 *  - wifiLowLatency{on} → yayın sürerken Wi-Fi güç tasarrufunu kapatır (paketler yığın yığın
 *    gelmesin; ses kesik/tıkırtılı olmasın). Android 10+ düşük gecikme, altı yüksek performans kilidi.
 *  - bindWifi{bind} → misafir: uygulama trafiğini internetsiz Wi-Fi'a bağlar (mobil veri
 *    açıkken Android yerel adresleri de mobil veriye yollayabiliyor). false ile çözülür.
 *
 * İzin: Android 13+ NEARBY_WIFI_DEVICES, altı ACCESS_FINE_LOCATION + konum açık.
 * İzinleri Flutter tarafı (permission_handler) önceden ister.
 */
/// Tek örnek: Flutter motoru önbelleğe alındığı için (AudioServiceActivity) etkinlik
/// yeniden kurulsa da hotspot rezervasyonu kaybolmasın; kanal yeniden bağlanır.
object LocalHotspot : MethodChannel.MethodCallHandler {

    private lateinit var context: Context
    private var channel: MethodChannel? = null
    private val main = Handler(Looper.getMainLooper())
    private var reservation: WifiManager.LocalOnlyHotspotReservation? = null
    private var ssid: String? = null
    private var password: String? = null

    fun attach(appContext: Context, messenger: BinaryMessenger) {
        context = appContext.applicationContext
        channel?.setMethodCallHandler(null)
        channel = MethodChannel(messenger, "umrerehberim/hotspot").also { it.setMethodCallHandler(this) }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "start" -> start(result)
            "stop" -> {
                stop()
                result.success(null)
            }
            "status" -> result.success(
                mapOf("active" to (reservation != null), "ssid" to ssid, "password" to password)
            )
            "wifiGateway" -> result.success(wifiGateway())
            "sdkInt" -> result.success(Build.VERSION.SDK_INT)
            "bindWifi" -> result.success(bindWifi(call.argument<Boolean>("bind") ?: false))
            "wifiState" -> result.success(wifiState())
            "multicastLock" -> {
                setMulticast(call.argument<Boolean>("on") ?: false)
                result.success(null)
            }
            "wifiLowLatency" -> {
                setLowLatency(call.argument<Boolean>("on") ?: false)
                result.success(null)
            }
            "connectWifi" -> connectWifi(call.argument<String>("ssid") ?: "", call.argument<String>("password") ?: "", result)
            "disconnectWifi" -> {
                disconnectWifi()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun start(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            result.error("unsupported", "Android 8.0 veya üstü gerekir", null)
            return
        }
        if (reservation != null) {
            result.success(mapOf("ssid" to ssid, "password" to password))
            return
        }
        val wifi = context.applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
        var replied = false
        fun reply(block: () -> Unit) {
            if (replied) return
            replied = true
            block()
        }
        try {
            wifi.startLocalOnlyHotspot(object : WifiManager.LocalOnlyHotspotCallback() {
                override fun onStarted(res: WifiManager.LocalOnlyHotspotReservation) {
                    reservation = res
                    readCredentials(res)
                    reply { result.success(mapOf("ssid" to ssid, "password" to password)) }
                }

                override fun onStopped() {
                    reservation = null
                    ssid = null
                    password = null
                    main.post { channel?.invokeMethod("stopped", null) }
                }

                override fun onFailed(reason: Int) {
                    val code = when (reason) {
                        ERROR_TETHERING_DISALLOWED -> "disallowed"
                        ERROR_INCOMPATIBLE_MODE -> "incompatible"
                        ERROR_NO_CHANNEL -> "no_channel"
                        else -> "generic"
                    }
                    reply { result.error(code, "Hotspot açılamadı ($reason)", null) }
                }
            }, main)
        } catch (e: SecurityException) {
            reply { result.error("permission", e.message, null) }
        } catch (e: IllegalStateException) {
            // Uygulama zaten bir istek bekliyorsa.
            reply { result.error("busy", e.message, null) }
        }
    }

    @Suppress("DEPRECATION")
    private fun readCredentials(res: WifiManager.LocalOnlyHotspotReservation) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val c = res.softApConfiguration
            ssid = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                c.wifiSsid?.toString()?.trim('"')
            } else {
                c.ssid
            }
            password = c.passphrase
        } else {
            val c = res.wifiConfiguration
            ssid = c?.SSID?.trim('"')
            password = c?.preSharedKey?.trim('"')
        }
    }

    fun stop() {
        try {
            reservation?.close()
        } catch (_: Exception) {
        }
        reservation = null
        ssid = null
        password = null
    }

    private var wifiCallback: ConnectivityManager.NetworkCallback? = null
    private var wifiLock: WifiManager.WifiLock? = null
    private var mcLock: WifiManager.MulticastLock? = null

    private fun setMulticast(on: Boolean) {
        try {
            if (!on) {
                if (mcLock?.isHeld == true) mcLock?.release()
                mcLock = null
                return
            }
            if (mcLock?.isHeld == true) return
            val wifi = context.applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
            mcLock = wifi.createMulticastLock("umrerehberim:telsiz-isaret").apply {
                setReferenceCounted(false)
                acquire()
            }
        } catch (_: Exception) {
            mcLock = null
        }
    }

    @Suppress("DEPRECATION")
    private fun setLowLatency(on: Boolean) {
        if (!on) {
            try {
                if (wifiLock?.isHeld == true) wifiLock?.release()
            } catch (_: Exception) {
            }
            wifiLock = null
            return
        }
        if (wifiLock?.isHeld == true) return
        val wifi = context.applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) WifiManager.WIFI_MODE_FULL_LOW_LATENCY
        else WifiManager.WIFI_MODE_FULL_HIGH_PERF
        try {
            wifiLock = wifi.createWifiLock(mode, "umrerehberim:telsiz").apply {
                setReferenceCounted(false)
                acquire()
            }
        } catch (_: Exception) {
            wifiLock = null
        }
    }

    private fun connectWifi(ssid: String, password: String, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q || ssid.isEmpty()) {
            result.success(false)
            return
        }
        disconnectWifi()
        val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        val spec = WifiNetworkSpecifier.Builder().setSsid(ssid).apply {
            if (password.isNotEmpty()) setWpa2Passphrase(password)
        }.build()
        val req = NetworkRequest.Builder()
            .addTransportType(NetworkCapabilities.TRANSPORT_WIFI)
            .removeCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
            .setNetworkSpecifier(spec)
            .build()
        var replied = false
        val cb = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) {
                cm.bindProcessToNetwork(network)
                main.post {
                    if (!replied) {
                        replied = true
                        result.success(true)
                    }
                }
            }

            override fun onUnavailable() {
                main.post {
                    if (!replied) {
                        replied = true
                        result.success(false)
                    }
                }
            }

            override fun onLost(network: Network) {
                main.post { channel?.invokeMethod("wifiLost", null) }
            }
        }
        wifiCallback = cb
        try {
            // Kullanıcı onay penceresine 60 sn içinde yanıt vermezse onUnavailable.
            cm.requestNetwork(req, cb, 60000)
        } catch (e: Exception) {
            wifiCallback = null
            result.error("wifi", e.message, null)
        }
    }

    private fun disconnectWifi() {
        val cb = wifiCallback ?: return
        wifiCallback = null
        val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        try {
            cm.bindProcessToNetwork(null)
            cm.unregisterNetworkCallback(cb)
        } catch (_: Exception) {
        }
    }

    private fun wifiState(): Map<String, Any?> {
        val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            for (n in cm.allNetworks) {
                val caps = cm.getNetworkCapabilities(n) ?: continue
                if (!caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)) continue
                return mapOf(
                    "connected" to true,
                    "validated" to caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED),
                    "gateway" to wifiGateway(),
                )
            }
        }
        return mapOf("connected" to false, "validated" to false, "gateway" to null)
    }

    private fun bindWifi(bind: Boolean): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return false
        val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        if (!bind) {
            cm.bindProcessToNetwork(null)
            return true
        }
        for (n in cm.allNetworks) {
            val caps = cm.getNetworkCapabilities(n) ?: continue
            if (caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)) return cm.bindProcessToNetwork(n)
        }
        return false
    }

    /** Bağlı Wi-Fi ağının ağ geçidi (hotspot'ta rehber telefonu). */
    private fun wifiGateway(): String? {
        val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            for (n in cm.allNetworks) {
                val caps = cm.getNetworkCapabilities(n) ?: continue
                if (!caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)) continue
                val lp = cm.getLinkProperties(n) ?: continue
                for (r in lp.routes) {
                    val gw = r.gateway
                    if (r.isDefaultRoute && gw is Inet4Address && !gw.isAnyLocalAddress) return gw.hostAddress
                }
            }
        }
        @Suppress("DEPRECATION")
        val dhcp = (context.applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager).dhcpInfo
        val g = dhcp?.gateway ?: 0
        if (g == 0) return null
        return "${g and 0xff}.${g shr 8 and 0xff}.${g shr 16 and 0xff}.${g shr 24 and 0xff}"
    }
}
