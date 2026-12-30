package com.hekzapot.umrerehberim

import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine

// Kur'an sesli okuma (audio_service) arka planda ve bildirimden kontrol
// edilebilsin diye Flutter motoru AudioServiceActivity üzerinden önbelleğe
// alınır. AudioServiceActivity, FlutterActivity'den türer; diğer eklentiler
// (flutter_foreground_task, flutter_background_service) etkilenmez.
class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Telsiz hotspot modu (internetsiz yayın).
        LocalHotspot.attach(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        // Vakit ayetleri (duvar kâğıdı).
        AyetDuvar.attach(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        // Ezan vakti hatırlatıcısı (bildirim / ezan sesi).
        EzanAlarm.attach(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
    }
}
