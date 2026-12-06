package uk.speechcoach.speech_coach

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioDeviceCallback
import android.media.AudioDeviceInfo
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * What a Chat conversation needs to know about the phone's audio, and nothing more:
 * audio focus, whether a call is on, and whether headphones or Bluetooth are in use.
 * It reports; the decisions are made in Dart (lib/engine/chat/device/).
 *
 * No permission is needed for any of it: audio focus, the audio mode and the list of
 * output devices are open to every app. READ_PHONE_STATE and BLUETOOTH_CONNECT are
 * deliberately not asked for.
 *
 * Channels: "speech_coach/audio_session" (acquireFocus, releaseFocus, inCall, route)
 * and "speech_coach/audio_session/events" (strings: focusLost, focusGained,
 * callStarted, callEnded, route:builtIn|wired|bluetooth).
 */
class AudioSessionBridge(context: Context, private val messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    private val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private val handler = Handler(Looper.getMainLooper())
    private var sink: EventChannel.EventSink? = null
    private var request: AudioFocusRequest? = null
    private var lastRoute: String = currentRoute()
    private var lastInCall: Boolean = isInCall()
    private val mainExecutor = context.mainExecutor

    // Each register is undone only if it was done: unregistering what is not
    // registered throws (IllegalArgumentException), and the activity can be
    // destroyed without Chat ever having listened.
    private var watching = false
    private var disposed = false

    init {
        MethodChannel(messenger, "speech_coach/audio_session").setMethodCallHandler(this)
        EventChannel(messenger, "speech_coach/audio_session/events").setStreamHandler(this)
    }

    private val focusListener = AudioManager.OnAudioFocusChangeListener { change ->
        when (change) {
            AudioManager.AUDIOFOCUS_LOSS,
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT -> send("focusLost")
            AudioManager.AUDIOFOCUS_GAIN -> send("focusGained")
            // Ducking: a navigation prompt or a notification. Not an interruption.
            // (flutter_tts does not ask for focus unless speak(focus: true).)
            else -> {}
        }
        checkCall()
    }

    private val deviceCallback = object : AudioDeviceCallback() {
        override fun onAudioDevicesAdded(addedDevices: Array<out AudioDeviceInfo>) = checkRoute()
        override fun onAudioDevicesRemoved(removedDevices: Array<out AudioDeviceInfo>) = checkRoute()
    }

    private val modeListener: AudioManager.OnModeChangedListener? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            AudioManager.OnModeChangedListener { checkCall() }
        } else {
            null
        }

    override fun onMethodCall(call: io.flutter.plugin.common.MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "acquireFocus" -> result.success(acquire())
            "releaseFocus" -> {
                release()
                result.success(null)
            }
            "inCall" -> result.success(isInCall())
            "route" -> result.success(currentRoute())
            else -> result.notImplemented()
        }
    }

    // Events are watched only while Dart listens (a conversation is open).
    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        if (disposed) return
        if (watching) stopWatching()
        sink = events
        lastRoute = currentRoute()
        lastInCall = isInCall()
        audio.registerAudioDeviceCallback(deviceCallback, handler)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            modeListener?.let { audio.addOnModeChangedListener(mainExecutor, it) }
        }
        watching = true
    }

    override fun onCancel(arguments: Any?) {
        sink = null
        stopWatching()
    }

    private fun stopWatching() {
        if (!watching) return
        watching = false
        try {
            audio.unregisterAudioDeviceCallback(deviceCallback)
        } catch (e: IllegalArgumentException) {
            // Already gone.
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            try {
                modeListener?.let { audio.removeOnModeChangedListener(it) }
            } catch (e: IllegalArgumentException) {
                // Already gone.
            }
        }
    }

    /** Frees everything; called when the activity goes. Safe to call twice. */
    fun dispose() {
        if (disposed) return
        disposed = true
        try {
            stopWatching()
            sink = null
            release()
        } catch (e: RuntimeException) {
            // Closing down must never stop the activity from closing.
        }
        messenger.let {
            MethodChannel(it, "speech_coach/audio_session").setMethodCallHandler(null)
            EventChannel(it, "speech_coach/audio_session/events").setStreamHandler(null)
        }
    }

    private fun send(event: String) {
        handler.post { sink?.success(event) }
    }

    /** Speaking and recording hold the audio: other apps' sound pauses meanwhile. */
    private fun acquire(): Boolean {
        if (isInCall()) return false
        val existing = request ?: AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ASSISTANT)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build()
            )
            .setAcceptsDelayedFocusGain(false)
            .setWillPauseWhenDucked(false)
            .setOnAudioFocusChangeListener(focusListener, handler)
            .build()
        request = existing
        return audio.requestAudioFocus(existing) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
    }

    private fun release() {
        // Abandoning a request that is not held is harmless; never let it throw.
        try {
            request?.let { audio.abandonAudioFocusRequest(it) }
        } catch (e: RuntimeException) {
        }
    }

    /** A phone call, a video call or ringing. Needs no permission. */
    private fun isInCall(): Boolean {
        val mode = audio.mode
        return mode == AudioManager.MODE_IN_CALL ||
            mode == AudioManager.MODE_IN_COMMUNICATION ||
            mode == AudioManager.MODE_RINGTONE ||
            mode == AudioManager.MODE_CALL_SCREENING ||
            (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                (mode == AudioManager.MODE_CALL_REDIRECT ||
                    mode == AudioManager.MODE_COMMUNICATION_REDIRECT))
    }

    private fun checkCall() {
        val now = isInCall()
        if (now == lastInCall) return
        lastInCall = now
        send(if (now) "callStarted" else "callEnded")
    }

    /** Wired beats Bluetooth beats the phone itself. */
    private fun currentRoute(): String {
        var wired = false
        var bluetooth = false
        for (device in audio.getDevices(AudioManager.GET_DEVICES_OUTPUTS)) {
            when (device.type) {
                AudioDeviceInfo.TYPE_WIRED_HEADSET,
                AudioDeviceInfo.TYPE_WIRED_HEADPHONES,
                AudioDeviceInfo.TYPE_USB_HEADSET,
                AudioDeviceInfo.TYPE_USB_DEVICE,
                AudioDeviceInfo.TYPE_USB_ACCESSORY -> wired = true
                AudioDeviceInfo.TYPE_BLUETOOTH_A2DP,
                AudioDeviceInfo.TYPE_BLUETOOTH_SCO,
                AudioDeviceInfo.TYPE_HEARING_AID -> bluetooth = true
                else -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                    (device.type == AudioDeviceInfo.TYPE_BLE_HEADSET ||
                        device.type == AudioDeviceInfo.TYPE_BLE_SPEAKER)
                ) {
                    bluetooth = true
                }
            }
        }
        return if (wired) "wired" else if (bluetooth) "bluetooth" else "builtIn"
    }

    /**
     * Only a change of kind is news: a Bluetooth headset adding its call channel
     * (SCO) next to its music channel (A2DP) when the microphone opens is still
     * "bluetooth".
     */
    private fun checkRoute() {
        val now = currentRoute()
        if (now != lastRoute) {
            lastRoute = now
            send("route:$now")
        }
        checkCall()
    }
}
