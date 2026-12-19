package com.mmediran.hoardlib.audio

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.util.Log
import androidx.annotation.OptIn
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.Format
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import androidx.media3.common.Metadata
import androidx.media3.common.Player
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.DefaultRenderersFactory
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.analytics.AnalyticsListener
import androidx.media3.exoplayer.audio.AudioSink
import androidx.media3.exoplayer.audio.DefaultAudioSink
import androidx.media3.session.MediaSession
import androidx.media3.session.MediaSessionService
import androidx.media3.session.SessionCommand
import androidx.media3.session.SessionResult
import com.google.common.util.concurrent.Futures
import com.google.common.util.concurrent.ListenableFuture
import com.mmediran.hoardlib.MainActivity
import com.mmediran.hoardlib.widget.PlayerWidgetUpdater

/**
 * Background Media3 service hosting [ExoPlayer], [MediaSession], and
 * audio output metadata reporting.
 */
@OptIn(UnstableApi::class)
class HoardLibMediaService : MediaSessionService() {

    private var player: ExoPlayer? = null
    private var mediaSession: MediaSession? = null
    private lateinit var outputMonitor: AudioOutputMonitor

    override fun onCreate() {
        super.onCreate()

        outputMonitor = AudioOutputMonitor(this) { statusBundle ->
            mediaSession?.setSessionExtras(statusBundle)
        }
        outputMonitor.start()

        val renderersFactory = object : DefaultRenderersFactory(this) {
            override fun buildAudioSink(
                context: Context,
                enableFloatOutput: Boolean,
                enableAudioTrackPlaybackParams: Boolean,
            ): AudioSink {
                return DefaultAudioSink.Builder(context)
                    .setEnableFloatOutput(true)
                    .setEnableAudioTrackPlaybackParams(enableAudioTrackPlaybackParams)
                    .build()
            }
        }.setExtensionRendererMode(DefaultRenderersFactory.EXTENSION_RENDERER_MODE_PREFER)

        val audioAttributes = AudioAttributes.Builder()
            .setUsage(C.USAGE_MEDIA)
            .setContentType(C.AUDIO_CONTENT_TYPE_MUSIC)
            .build()

        val exoPlayer = ExoPlayer.Builder(this, renderersFactory)
            .setAudioAttributes(audioAttributes, true)
            .setHandleAudioBecomingNoisy(true)
            .build()

        exoPlayer.addListener(object : Player.Listener {
            override fun onIsPlayingChanged(isPlaying: Boolean) {
                PlayerWidgetUpdater.updateFromPlayer(this@HoardLibMediaService, exoPlayer)
            }

            override fun onMediaItemTransition(mediaItem: MediaItem?, reason: Int) {
                PlayerWidgetUpdater.updateFromPlayer(this@HoardLibMediaService, exoPlayer)
            }

            override fun onMediaMetadataChanged(mediaMetadata: MediaMetadata) {
                PlayerWidgetUpdater.updateFromPlayer(this@HoardLibMediaService, exoPlayer)
            }

            override fun onPlaybackStateChanged(playbackState: Int) {
                PlayerWidgetUpdater.updateFromPlayer(this@HoardLibMediaService, exoPlayer)
            }

            override fun onShuffleModeEnabledChanged(shuffleModeEnabled: Boolean) {
                PlayerWidgetUpdater.updateFromPlayer(this@HoardLibMediaService, exoPlayer)
            }

            override fun onRepeatModeChanged(repeatMode: Int) {
                PlayerWidgetUpdater.updateFromPlayer(this@HoardLibMediaService, exoPlayer)
            }
        })

        exoPlayer.addAnalyticsListener(object : AnalyticsListener {
            override fun onMediaItemTransition(
                eventTime: AnalyticsListener.EventTime,
                mediaItem: MediaItem?,
                reason: Int,
            ) {
                outputMonitor.clearEmbeddedMetadata()
            }

            override fun onAudioInputFormatChanged(
                eventTime: AnalyticsListener.EventTime,
                format: Format,
                decoderReuseEvaluation: androidx.media3.exoplayer.DecoderReuseEvaluation?,
            ) {
                val bitrate = format.bitrate.takeIf { it != Format.NO_VALUE && it > 0 }
                    ?: format.averageBitrate.takeIf { it != Format.NO_VALUE && it > 0 }
                outputMonitor.updateAudioFormat(
                    sampleRateHz = format.sampleRate.takeIf { it != Format.NO_VALUE },
                    pcmEncoding = format.pcmEncoding.takeIf { it != Format.NO_VALUE },
                    bitrateBps = bitrate,
                )
                format.metadata?.let(::extractEmbeddedMetadata)
            }

            override fun onMetadata(
                eventTime: AnalyticsListener.EventTime,
                metadata: Metadata,
            ) {
                extractEmbeddedMetadata(metadata)
            }

            override fun onAudioTrackInitialized(
                eventTime: AnalyticsListener.EventTime,
                audioTrackConfig: AudioSink.AudioTrackConfig,
            ) {
                outputMonitor.updateAudioFormatFallback(
                    sampleRateHz = audioTrackConfig.sampleRate,
                    pcmEncoding = null,
                )
            }

            override fun onPlayerError(
                eventTime: AnalyticsListener.EventTime,
                error: androidx.media3.common.PlaybackException,
            ) {
                Log.e(TAG, "ExoPlayer error (${error.errorCodeName}): ${error.message}", error)
            }

            override fun onAudioSinkError(
                eventTime: AnalyticsListener.EventTime,
                audioSinkError: Exception,
            ) {
                Log.e(TAG, "AudioSink error: ${audioSinkError.message}", audioSinkError)
            }
        })

        val launchIntent = Intent(this, MainActivity::class.java)
        val sessionActivityPendingIntent = PendingIntent.getActivity(
            this,
            0,
            launchIntent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )

        val session = MediaSession.Builder(this, exoPlayer)
            .setSessionActivity(sessionActivityPendingIntent)
            .setCallback(SessionCallback())
            .build()

        session.setSessionExtras(outputMonitor.currentStatusBundle())

        player = exoPlayer
        mediaSession = session
    }

    override fun onGetSession(controllerInfo: MediaSession.ControllerInfo): MediaSession? {
        return mediaSession
    }

    override fun onDestroy() {
        PlayerWidgetUpdater.markPaused(this)
        outputMonitor.stop()
        mediaSession?.run {
            player.release()
            release()
        }
        mediaSession = null
        player = null
        super.onDestroy()
    }

    private fun extractEmbeddedMetadata(metadata: Metadata) {
        val parsed = MediaMetadata.Builder().populateFromMetadata(metadata).build()
        val title = parsed.title?.toString()?.trim()?.takeIf { it.isNotEmpty() }
        val artist = (parsed.artist ?: parsed.albumArtist)?.toString()?.trim()?.takeIf { it.isNotEmpty() }
        if (title != null || artist != null) {
            outputMonitor.updateEmbeddedMetadata(title = title, artist = artist)
        }
    }

    private inner class SessionCallback : MediaSession.Callback {
        override fun onConnect(
            session: MediaSession,
            controller: MediaSession.ControllerInfo,
        ): MediaSession.ConnectionResult {
            val sessionCommands = MediaSession.ConnectionResult.DEFAULT_SESSION_COMMANDS.buildUpon()
                .add(SessionCommand(CMD_GET_AUDIO_OUTPUT_STATUS, Bundle.EMPTY))
                .build()
            return MediaSession.ConnectionResult.AcceptedResultBuilder(session)
                .setAvailableSessionCommands(sessionCommands)
                .build()
        }

        override fun onCustomCommand(
            session: MediaSession,
            controller: MediaSession.ControllerInfo,
            customCommand: SessionCommand,
            args: Bundle,
        ): ListenableFuture<SessionResult> {
            return when (customCommand.customAction) {
                CMD_GET_AUDIO_OUTPUT_STATUS -> {
                    val status = outputMonitor.currentStatusBundle()
                    session.setSessionExtras(status)
                    Futures.immediateFuture(SessionResult(SessionResult.RESULT_SUCCESS, status))
                }
                else -> super.onCustomCommand(session, controller, customCommand, args)
            }
        }
    }

    companion object {
        private const val TAG = "HoardLibMediaService"
        const val CMD_GET_AUDIO_OUTPUT_STATUS = "com.mmediran.hoardlib.GET_AUDIO_OUTPUT_STATUS"
    }
}
