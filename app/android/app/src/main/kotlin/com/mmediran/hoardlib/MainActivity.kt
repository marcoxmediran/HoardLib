package com.mmediran.hoardlib

import android.content.ComponentName
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import androidx.core.content.ContextCompat
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import androidx.media3.common.Player
import androidx.media3.session.MediaController
import androidx.media3.session.SessionCommand
import androidx.media3.session.SessionToken
import com.google.common.util.concurrent.ListenableFuture
import com.mmediran.hoardlib.audio.AudioOutputMonitor
import com.mmediran.hoardlib.audio.HoardLibMediaService
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private var controllerFuture: ListenableFuture<MediaController>? = null
    private var mediaController: MediaController? = null
    private var eventSink: EventChannel.EventSink? = null
    private var pendingOpenPlayer = false
    private var pendingAutoPlay = false
    private var pendingFileResult: MethodChannel.Result? = null
    private var pendingSaveContent: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        extractLaunchAction(intent, emitImmediately = false)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        extractLaunchAction(intent, emitImmediately = true)
    }

    private fun extractLaunchAction(intent: Intent?, emitImmediately: Boolean) {
        if (intent == null) return
        val openPlayer = intent.getBooleanExtra(EXTRA_OPEN_PLAYER, false)
        val autoPlay = intent.getBooleanExtra(EXTRA_AUTO_PLAY, false)
        if (!openPlayer && !autoPlay) return

        intent.removeExtra(EXTRA_OPEN_PLAYER)
        intent.removeExtra(EXTRA_AUTO_PLAY)

        val sink = eventSink
        if (emitImmediately && sink != null) {
            sink.success(
                mapOf(
                    "type" to "launchAction",
                    "openPlayer" to openPlayer,
                    "autoPlay" to autoPlay,
                ),
            )
        } else {
            pendingOpenPlayer = pendingOpenPlayer || openPlayer
            pendingAutoPlay = pendingAutoPlay || autoPlay
        }
    }

    private val positionHandler = Handler(Looper.getMainLooper())
    private val positionRunnable = object : Runnable {
        override fun run() {
            emitPlayerState()
            if (mediaController?.isPlaying == true) {
                positionHandler.postDelayed(this, POSITION_UPDATE_MS)
            }
        }
    }

    private val playerListener = object : Player.Listener {
        override fun onIsPlayingChanged(isPlaying: Boolean) {
            emitPlayerState()
            if (isPlaying) {
                positionHandler.removeCallbacks(positionRunnable)
                positionHandler.post(positionRunnable)
            } else {
                positionHandler.removeCallbacks(positionRunnable)
            }
        }

        override fun onPlaybackStateChanged(playbackState: Int) {
            emitPlayerState()
        }

        override fun onMediaItemTransition(mediaItem: MediaItem?, reason: Int) {
            emitPlayerState()
        }

        override fun onShuffleModeEnabledChanged(shuffleModeEnabled: Boolean) {
            emitPlayerState()
        }

        override fun onRepeatModeChanged(repeatMode: Int) {
            emitPlayerState()
        }
    }

    private val controllerListener = object : MediaController.Listener {
        override fun onExtrasChanged(controller: MediaController, extras: Bundle) {
            emitAudioOutputStatus(extras)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                handleMethodCall(call, result)
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, FILE_IO_CHANNEL)
            .setMethodCallHandler { call, result ->
                handleFileIoMethodCall(call, result)
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                    emitPlayerState()
                    mediaController?.sendCustomCommand(
                        SessionCommand(HoardLibMediaService.CMD_GET_AUDIO_OUTPUT_STATUS, Bundle.EMPTY),
                        Bundle.EMPTY,
                    )
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                }
            })

        connectMediaController()
    }

    override fun onDestroy() {
        positionHandler.removeCallbacks(positionRunnable)
        mediaController?.removeListener(playerListener)
        controllerFuture?.let { MediaController.releaseFuture(it) }
        mediaController = null
        controllerFuture = null
        super.onDestroy()
    }

    private fun connectMediaController() {
        val sessionToken = SessionToken(this, ComponentName(this, HoardLibMediaService::class.java))
        val future = MediaController.Builder(this, sessionToken)
            .setListener(controllerListener)
            .buildAsync()
        controllerFuture = future
        future.addListener(
            {
                try {
                    val controller = future.get()
                    mediaController = controller
                    controller.addListener(playerListener)
                    emitPlayerState()
                    controller.sendCustomCommand(
                        SessionCommand(HoardLibMediaService.CMD_GET_AUDIO_OUTPUT_STATUS, Bundle.EMPTY),
                        Bundle.EMPTY,
                    )
                } catch (_: Exception) {
                    // Ignore connection failure if activity is tearing down.
                }
            },
            ContextCompat.getMainExecutor(this),
        )
    }

    private fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "consumePendingLaunchAction") {
            val payload = mapOf(
                "openPlayer" to pendingOpenPlayer,
                "autoPlay" to pendingAutoPlay,
            )
            pendingOpenPlayer = false
            pendingAutoPlay = false
            result.success(payload)
            return
        }

        val controller = mediaController
        if (controller != null) {
            dispatchMethodCall(controller, call, result)
            return
        }

        val future = controllerFuture
        if (future == null) {
            result.error("NO_CONTROLLER", "MediaController is not connected yet", null)
            return
        }

        future.addListener(
            {
                val connected = mediaController
                if (connected != null) {
                    dispatchMethodCall(connected, call, result)
                } else {
                    result.error("NO_CONTROLLER", "MediaController failed to connect", null)
                }
            },
            ContextCompat.getMainExecutor(this),
        )
    }

    private fun dispatchMethodCall(
        controller: MediaController,
        call: MethodCall,
        result: MethodChannel.Result,
    ) {
        when (call.method) {
            "getPlaybackState" -> {
                result.success(buildPlayerStateMap(controller))
            }
            "setPlaylist" -> {
                val items = call.argument<List<Map<String, Any?>>>("items").orEmpty()
                val initialIndex = call.argument<Int>("initialIndex") ?: 0
                val initialPositionMs = (call.argument<Number>("initialPositionMs") ?: 0).toLong()
                val autoPlay = call.argument<Boolean>("autoPlay") ?: true

                val mediaItems = items.map { item ->
                    val uri = item["uri"] as String
                    val id = item["id"] as? String ?: uri
                    val title = item["title"] as? String ?: ""
                    val artist = item["artist"] as? String ?: ""
                    val album = item["album"] as? String ?: ""
                    val artUri = (item["artUri"] as? String)?.let { Uri.parse(it) }

                    val metadata = MediaMetadata.Builder()
                        .setTitle(title)
                        .setArtist(artist)
                        .setAlbumTitle(album)
                        .apply {
                            if (artUri != null) setArtworkUri(artUri)
                        }
                        .build()

                    MediaItem.Builder()
                        .setMediaId(id)
                        .setUri(Uri.parse(uri))
                        .setMediaMetadata(metadata)
                        .build()
                }

                controller.setMediaItems(mediaItems, initialIndex, initialPositionMs)
                controller.prepare()
                if (autoPlay) {
                    controller.play()
                } else {
                    controller.pause()
                }
                emitPlayerState()
                result.success(null)
            }
            "play" -> {
                controller.play()
                result.success(null)
            }
            "pause" -> {
                controller.pause()
                result.success(null)
            }
            "stop" -> {
                controller.stop()
                result.success(null)
            }
            "seek" -> {
                val positionMs = (call.argument<Number>("positionMs") ?: 0).toLong()
                val index = call.argument<Int>("index")
                if (index != null) {
                    controller.seekTo(index, positionMs)
                } else {
                    controller.seekTo(positionMs)
                }
                emitPlayerState()
                result.success(null)
            }
            "seekToNext" -> {
                controller.seekToNextMediaItem()
                result.success(null)
            }
            "seekToPrevious" -> {
                controller.seekToPreviousMediaItem()
                result.success(null)
            }
            "setLoopMode" -> {
                val mode = call.argument<String>("mode") ?: "off"
                controller.repeatMode = when (mode) {
                    "one" -> Player.REPEAT_MODE_ONE
                    "all" -> Player.REPEAT_MODE_ALL
                    else -> Player.REPEAT_MODE_OFF
                }
                result.success(null)
            }
            "setShuffleModeEnabled" -> {
                val enabled = call.argument<Boolean>("enabled") ?: false
                controller.shuffleModeEnabled = enabled
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun emitPlayerState() {
        val controller = mediaController ?: return
        val sink = eventSink ?: return
        sink.success(buildPlayerStateMap(controller))
    }

    private fun buildPlayerStateMap(controller: MediaController): Map<String, Any?> {
        val processingState = when (controller.playbackState) {
            Player.STATE_IDLE -> "idle"
            Player.STATE_BUFFERING -> "buffering"
            Player.STATE_READY -> "ready"
            Player.STATE_ENDED -> "completed"
            else -> "idle"
        }

        val loopMode = when (controller.repeatMode) {
            Player.REPEAT_MODE_ONE -> "one"
            Player.REPEAT_MODE_ALL -> "all"
            else -> "off"
        }

        val durationMs = controller.duration.takeIf { it > 0 && it != androidx.media3.common.C.TIME_UNSET }

        return mapOf(
            "type" to "state",
            "hasMediaItems" to (controller.mediaItemCount > 0),
            "playing" to controller.isPlaying,
            "processingState" to processingState,
            "positionMs" to controller.currentPosition.coerceAtLeast(0L),
            "bufferedPositionMs" to controller.bufferedPosition.coerceAtLeast(0L),
            "durationMs" to durationMs,
            "currentIndex" to controller.currentMediaItemIndex.takeIf { it >= 0 },
            "shuffleModeEnabled" to controller.shuffleModeEnabled,
            "loopMode" to loopMode,
        )
    }

    private fun emitAudioOutputStatus(extras: Bundle) {
        val sink = eventSink ?: return
        sink.success(
            mapOf(
                "type" to "audioOutputStatus",
                "isUsbConnected" to extras.getBoolean(AudioOutputMonitor.KEY_USB_CONNECTED, false),
                "outputType" to extras.getString(AudioOutputMonitor.KEY_OUTPUT_TYPE),
                "deviceName" to extras.getString(AudioOutputMonitor.KEY_DEVICE_NAME),
                "sampleRateHz" to if (extras.containsKey(AudioOutputMonitor.KEY_SAMPLE_RATE_HZ)) {
                    extras.getInt(AudioOutputMonitor.KEY_SAMPLE_RATE_HZ)
                } else {
                    null
                },
                "bitDepth" to if (extras.containsKey(AudioOutputMonitor.KEY_BIT_DEPTH)) {
                    extras.getInt(AudioOutputMonitor.KEY_BIT_DEPTH)
                } else {
                    null
                },
                "bitrateBps" to if (extras.containsKey(AudioOutputMonitor.KEY_BITRATE_BPS)) {
                    extras.getInt(AudioOutputMonitor.KEY_BITRATE_BPS)
                } else {
                    null
                },
                "embeddedTitle" to extras.getString(AudioOutputMonitor.KEY_EMBEDDED_TITLE),
                "embeddedArtist" to extras.getString(AudioOutputMonitor.KEY_EMBEDDED_ARTIST),
            ),
        )
    }

    private fun handleFileIoMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "saveTextFile" -> {
                if (pendingFileResult != null) {
                    result.error("BUSY", "Another file operation is in progress", null)
                    return
                }
                val fileName = call.argument<String>("fileName") ?: "export.jsonl"
                val content = call.argument<String>("content") ?: ""
                val mimeType = call.argument<String>("mimeType") ?: "application/octet-stream"
                pendingFileResult = result
                pendingSaveContent = content
                val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = mimeType
                    putExtra(Intent.EXTRA_TITLE, fileName)
                }
                startActivityForResult(intent, REQUEST_CODE_SAVE_FILE)
            }
            "pickTextFile" -> {
                if (pendingFileResult != null) {
                    result.error("BUSY", "Another file operation is in progress", null)
                    return
                }
                pendingFileResult = result
                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "*/*"
                }
                startActivityForResult(intent, REQUEST_CODE_PICK_FILE)
            }
            else -> result.notImplemented()
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        when (requestCode) {
            REQUEST_CODE_SAVE_FILE -> {
                val pendingResult = pendingFileResult
                val contentToSave = pendingSaveContent
                pendingFileResult = null
                pendingSaveContent = null
                if (pendingResult == null) return

                val uri = data?.data
                if (resultCode != RESULT_OK || uri == null) {
                    pendingResult.success(false)
                    return
                }

                val bytes = (contentToSave ?: "").toByteArray(Charsets.UTF_8)
                val mainHandler = Handler(Looper.getMainLooper())
                Thread {
                    try {
                        val outputStream = contentResolver.openOutputStream(uri, "wt")
                            ?: contentResolver.openOutputStream(uri)
                            ?: throw IllegalStateException("Unable to open output stream for selected file")
                        outputStream.use { stream ->
                            stream.write(bytes)
                            stream.flush()
                        }
                        mainHandler.post { pendingResult.success(true) }
                    } catch (e: Exception) {
                        mainHandler.post { pendingResult.error("IO_ERROR", e.message, null) }
                    }
                }.start()
            }
            REQUEST_CODE_PICK_FILE -> {
                val pendingResult = pendingFileResult
                pendingFileResult = null
                if (pendingResult == null) return

                val uri = data?.data
                if (resultCode != RESULT_OK || uri == null) {
                    pendingResult.success(null)
                    return
                }

                val mainHandler = Handler(Looper.getMainLooper())
                Thread {
                    try {
                        val inputStream = contentResolver.openInputStream(uri)
                            ?: throw IllegalStateException("Unable to open input stream for selected file")
                        val text = inputStream.bufferedReader(Charsets.UTF_8).use { it.readText() }
                        mainHandler.post { pendingResult.success(text) }
                    } catch (e: Exception) {
                        mainHandler.post { pendingResult.error("IO_ERROR", e.message, null) }
                    }
                }.start()
            }
            else -> super.onActivityResult(requestCode, resultCode, data)
        }
    }

    companion object {
        private const val METHOD_CHANNEL = "com.mmediran.hoardlib/audio"
        private const val EVENT_CHANNEL = "com.mmediran.hoardlib/audio_events"
        private const val FILE_IO_CHANNEL = "com.mmediran.hoardlib/file_io"
        private const val REQUEST_CODE_SAVE_FILE = 4101
        private const val REQUEST_CODE_PICK_FILE = 4102
        private const val POSITION_UPDATE_MS = 250L
        const val EXTRA_OPEN_PLAYER = "com.mmediran.hoardlib.EXTRA_OPEN_PLAYER"
        const val EXTRA_AUTO_PLAY = "com.mmediran.hoardlib.EXTRA_AUTO_PLAY"
    }
}
