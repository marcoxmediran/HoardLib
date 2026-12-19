package com.mmediran.hoardlib.widget

import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import androidx.core.content.ContextCompat
import androidx.media3.common.Player
import androidx.media3.session.MediaController
import androidx.media3.session.SessionToken
import com.mmediran.hoardlib.MainActivity
import com.mmediran.hoardlib.audio.HoardLibMediaService

class PlayerWidgetActionReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        if (action !in SUPPORTED_ACTIONS) return

        val pendingResult = goAsync()
        val appContext = context.applicationContext
        val sessionToken = SessionToken(
            appContext,
            ComponentName(appContext, HoardLibMediaService::class.java),
        )
        val future = MediaController.Builder(appContext, sessionToken).buildAsync()
        future.addListener(
            {
                try {
                    val controller = future.get()
                    if (controller.mediaItemCount == 0) {
                        if (action == ACTION_PLAY_PAUSE) {
                            launchAppAndPlay(appContext)
                        }
                        return@addListener
                    }

                    when (action) {
                        ACTION_PLAY_PAUSE -> {
                            if (controller.isPlaying) {
                                controller.pause()
                            } else {
                                controller.play()
                            }
                        }
                        ACTION_NEXT -> controller.seekToNextMediaItem()
                        ACTION_PREVIOUS -> controller.seekToPreviousMediaItem()
                        ACTION_TOGGLE_SHUFFLE -> {
                            controller.shuffleModeEnabled = !controller.shuffleModeEnabled
                        }
                        ACTION_CYCLE_REPEAT -> {
                            controller.repeatMode = when (controller.repeatMode) {
                                Player.REPEAT_MODE_OFF -> Player.REPEAT_MODE_ALL
                                Player.REPEAT_MODE_ALL -> Player.REPEAT_MODE_ONE
                                else -> Player.REPEAT_MODE_OFF
                            }
                        }
                    }
                } catch (_: Exception) {
                    if (action == ACTION_PLAY_PAUSE) {
                        launchAppAndPlay(appContext)
                    }
                } finally {
                    MediaController.releaseFuture(future)
                    pendingResult.finish()
                }
            },
            ContextCompat.getMainExecutor(appContext),
        )
    }

    private fun launchAppAndPlay(context: Context) {
        val launchIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_SINGLE_TOP or
                Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(MainActivity.EXTRA_OPEN_PLAYER, true)
            putExtra(MainActivity.EXTRA_AUTO_PLAY, true)
        }
        context.startActivity(launchIntent)
    }

    companion object {
        const val ACTION_PLAY_PAUSE = "com.mmediran.hoardlib.widget.ACTION_PLAY_PAUSE"
        const val ACTION_NEXT = "com.mmediran.hoardlib.widget.ACTION_NEXT"
        const val ACTION_PREVIOUS = "com.mmediran.hoardlib.widget.ACTION_PREVIOUS"
        const val ACTION_TOGGLE_SHUFFLE = "com.mmediran.hoardlib.widget.ACTION_TOGGLE_SHUFFLE"
        const val ACTION_CYCLE_REPEAT = "com.mmediran.hoardlib.widget.ACTION_CYCLE_REPEAT"

        private val SUPPORTED_ACTIONS = setOf(
            ACTION_PLAY_PAUSE,
            ACTION_NEXT,
            ACTION_PREVIOUS,
            ACTION_TOGGLE_SHUFFLE,
            ACTION_CYCLE_REPEAT,
        )
    }
}
