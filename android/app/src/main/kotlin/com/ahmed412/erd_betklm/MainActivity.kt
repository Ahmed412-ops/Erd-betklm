package com.ahmed412.erd_betklm

import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/// قناة صوت اللعبة: تشغيل WAV مولّف في Dart (موسيقى لوب + مؤثرات)
/// وحفظ الإعدادات، من غير أي حزمة خارجية.
/// الموسيقى بمستوى واطي وبتتوطى من Dart أثناء مكالمة WebRTC،
/// ومش بنطلب audio focus عشان ما نقطعش صوت المكالمة.
class MainActivity : FlutterActivity() {
    private var musicPlayer: MediaPlayer? = null
    private val sfxPlayers = mutableSetOf<MediaPlayer>()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "erd_betklm/audio")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "playSfx" -> {
                            val name = call.argument<String>("name") ?: "sfx"
                            val bytes = call.argument<ByteArray>("bytes")
                            val volume = (call.argument<Double>("volume") ?: 0.9).toFloat()
                            if (bytes != null) playSfx(name, bytes, volume)
                            result.success(null)
                        }
                        "startMusic" -> {
                            val bytes = call.argument<ByteArray>("bytes")
                            val volume = (call.argument<Double>("volume") ?: 0.32).toFloat()
                            if (bytes != null) startMusic(bytes, volume)
                            result.success(null)
                        }
                        "setMusicVolume" -> {
                            val volume = (call.argument<Double>("volume") ?: 0.32).toFloat()
                            musicPlayer?.setVolume(volume, volume)
                            result.success(null)
                        }
                        "stopMusic" -> {
                            stopMusic()
                            result.success(null)
                        }
                        "getPrefs" -> result.success(readPrefs())
                        "setPref" -> {
                            val key = call.argument<String>("key")
                            if (key != null) writePref(key, call.argument<Any>("value"))
                            result.success(null)
                        }
                        "shareText" -> {
                            val text = call.argument<String>("text")
                            if (text != null) shareText(text)
                            result.success(text != null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    // الصوت أو الحفظ عمرهم ما يوقّعوا اللعب.
                    result.success(null)
                }
            }
    }

    private fun shareText(text: String) {
        val send = Intent(Intent.ACTION_SEND).apply {
            type = "text/plain"
            putExtra(Intent.EXTRA_TEXT, text)
        }
        startActivity(Intent.createChooser(send, null))
    }

    private fun cacheFile(name: String, bytes: ByteArray): File {
        val file = File(cacheDir, "erd_audio_$name.wav")
        if (!file.exists() || file.length() != bytes.size.toLong()) {
            file.writeBytes(bytes)
        }
        return file
    }

    private fun playerFor(file: File, music: Boolean): MediaPlayer {
        val player = MediaPlayer()
        player.setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_GAME)
                .setContentType(
                    if (music) AudioAttributes.CONTENT_TYPE_MUSIC
                    else AudioAttributes.CONTENT_TYPE_SONIFICATION
                )
                .build()
        )
        player.setDataSource(file.absolutePath)
        return player
    }

    private fun playSfx(name: String, bytes: ByteArray, volume: Float) {
        val player = playerFor(cacheFile(name, bytes), music = false)
        player.setVolume(volume, volume)
        sfxPlayers.add(player)
        player.setOnCompletionListener {
            sfxPlayers.remove(it)
            it.release()
        }
        player.setOnErrorListener { mp, _, _ ->
            sfxPlayers.remove(mp)
            mp.release()
            true
        }
        player.prepare()
        player.start()
    }

    private fun startMusic(bytes: ByteArray, volume: Float) {
        stopMusic()
        val player = playerFor(cacheFile("music_loop", bytes), music = true)
        player.isLooping = true
        player.setVolume(volume, volume)
        player.setOnErrorListener { mp, _, _ ->
            mp.release()
            if (musicPlayer === mp) musicPlayer = null
            true
        }
        player.prepare()
        player.start()
        musicPlayer = player
    }

    private fun stopMusic() {
        musicPlayer?.let {
            try {
                it.stop()
            } catch (_: Exception) {
            }
            it.release()
        }
        musicPlayer = null
    }

    private fun prefs() = getSharedPreferences("erd_settings", Context.MODE_PRIVATE)

    private fun readPrefs(): Map<String, Any?> {
        val p = prefs()
        return mapOf(
            "turnSeconds" to p.getInt("turnSeconds", 10),
            "music" to p.getBoolean("music", true),
            "sound" to p.getBoolean("sound", true),
            "vibration" to p.getBoolean("vibration", true),
        )
    }

    private fun writePref(key: String, value: Any?) {
        val editor = prefs().edit()
        when (value) {
            is Boolean -> editor.putBoolean(key, value)
            is Int -> editor.putInt(key, value)
            is Long -> editor.putInt(key, value.toInt())
            is Double -> editor.putInt(key, value.toInt())
        }
        editor.apply()
    }

    override fun onDestroy() {
        stopMusic()
        sfxPlayers.forEach { it.release() }
        sfxPlayers.clear()
        super.onDestroy()
    }
}
