package com.ibtidaatech.waqtwatch

import android.media.AudioManager
import android.media.ToneGenerator
import android.speech.tts.TextToSpeech
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    private var speech: TextToSpeech? = null
    private var speechReady = false
    private var waiting: String? = null
    private var tone: ToneGenerator? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        UpdateChannel.register(this, flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.ibtidaatech.waqtwatch/native")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "zone" -> result.success(TimeZone.getDefault().id)
                    "speak" -> {
                        speak(call.arguments as? String ?: "")
                        result.success(null)
                    }
                    "beep" -> {
                        beep(call.arguments == true)
                        result.success(null)
                    }
                    "keepOn" -> {
                        if (call.arguments == true) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        }
                        result.success(null)
                    }
                    "updateWidget" -> {
                        ClockWidget.refresh(applicationContext)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun speak(text: String) {
        val engine = speech
        if (engine == null) {
            // The speech engine takes a moment to start; say this once it is up.
            waiting = text
            speech = TextToSpeech(applicationContext) { status ->
                speechReady = status == TextToSpeech.SUCCESS
                val first = waiting
                waiting = null
                if (speechReady && first != null) speak(first)
            }
        } else if (speechReady) {
            engine.speak(text, TextToSpeech.QUEUE_ADD, null, text)
        }
    }

    private fun beep(high: Boolean) {
        try {
            val t = tone ?: ToneGenerator(AudioManager.STREAM_MUSIC, 90).also { tone = it }
            if (high) {
                t.startTone(ToneGenerator.TONE_CDMA_ALERT_CALL_GUARD, 350)
            } else {
                t.startTone(ToneGenerator.TONE_PROP_BEEP, 120)
            }
        } catch (_: RuntimeException) {
            // Some phones allow no more tone players. Silence is fine.
        }
    }

    override fun onDestroy() {
        speech?.shutdown()
        speech = null
        tone?.release()
        tone = null
        super.onDestroy()
    }
}
