package com.mmediran.hoardlib.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.view.View
import android.widget.RemoteViews
import androidx.core.content.ContextCompat
import androidx.media3.common.Player
import com.mmediran.hoardlib.MainActivity
import com.mmediran.hoardlib.R

object PlayerWidgetUpdater {

    private const val REQUEST_CODE_OPEN_APP = 100
    private const val REQUEST_CODE_PLAY_PAUSE = 101
    private const val REQUEST_CODE_PREV = 102
    private const val REQUEST_CODE_NEXT = 103
    private const val REQUEST_CODE_SHUFFLE = 104
    private const val REQUEST_CODE_REPEAT = 105

    fun updateFromPlayer(context: Context, player: Player) {
        val metadata = player.currentMediaItem?.mediaMetadata
        val state = WidgetState(
            title = metadata?.title?.toString().orEmpty(),
            artist = (metadata?.artist ?: metadata?.albumArtist)?.toString().orEmpty(),
            album = metadata?.albumTitle?.toString().orEmpty(),
            artUri = metadata?.artworkUri?.toString()?.takeIf { it.isNotBlank() },
            isPlaying = player.isPlaying,
            hasMedia = player.mediaItemCount > 0,
            shuffleEnabled = player.shuffleModeEnabled,
            repeatMode = player.repeatMode,
        )
        WidgetStateStore.save(context, state)
        updateAllWidgets(context, state)
    }

    fun markPaused(context: Context) {
        val pausedState = WidgetStateStore.markPaused(context)
        updateAllWidgets(context, pausedState)
    }

    fun updateAllWidgets(context: Context, state: WidgetState) {
        val manager = AppWidgetManager.getInstance(context)
        val targets = listOf(
            PlayerWidget4x1Provider::class.java to WidgetSize.BAR_4X1,
            PlayerWidget4x2Provider::class.java to WidgetSize.CARD_4X2,
            PlayerWidget2x2Provider::class.java to WidgetSize.SQUARE_2X2,
        )
        for ((providerClass, size) in targets) {
            val ids = manager.getAppWidgetIds(ComponentName(context, providerClass))
            if (ids.isNotEmpty()) {
                updateWidgetsForSize(context, size, ids, state)
            }
        }
    }

    fun updateWidgetsForSize(
        context: Context,
        size: WidgetSize,
        appWidgetIds: IntArray,
        state: WidgetState,
    ) {
        val manager = AppWidgetManager.getInstance(context)
        val cachedArt = WidgetArtworkLoader.getCached(state.artUri)
        val views = buildRemoteViews(context, size, state, cachedArt)
        for (appWidgetId in appWidgetIds) {
            manager.updateAppWidget(appWidgetId, views)
        }

        val artUri = state.artUri
        if (!artUri.isNullOrBlank() && cachedArt == null) {
            val appContext = context.applicationContext
            WidgetArtworkLoader.loadAsync(appContext, artUri) { loadedBitmap ->
                if (loadedBitmap == null) return@loadAsync
                val currentState = WidgetStateStore.load(appContext)
                if (currentState.artUri == artUri) {
                    updateAllWidgets(appContext, currentState)
                }
            }
        }
    }

    private fun buildRemoteViews(
        context: Context,
        size: WidgetSize,
        state: WidgetState,
        artwork: Bitmap?,
    ): RemoteViews {
        val layoutRes = when (size) {
            WidgetSize.BAR_4X1 -> R.layout.widget_player_4x1
            WidgetSize.CARD_4X2 -> R.layout.widget_player_4x2
            WidgetSize.SQUARE_2X2 -> R.layout.widget_player_2x2
        }
        val views = RemoteViews(context.packageName, layoutRes)

        val displayTitle = if (state.hasMedia && state.title.isNotBlank()) {
            state.title
        } else {
            context.getString(R.string.widget_empty_title)
        }
        val displayArtist = if (state.hasMedia && state.artist.isNotBlank()) {
            state.artist
        } else if (state.hasMedia && state.album.isNotBlank()) {
            state.album
        } else {
            context.getString(R.string.widget_empty_subtitle)
        }

        views.setTextViewText(R.id.widget_title, displayTitle)
        views.setTextViewText(R.id.widget_artist, displayArtist)

        if (size == WidgetSize.CARD_4X2) {
            val albumText = if (state.hasMedia && state.album.isNotBlank()) state.album else ""
            if (albumText.isNotEmpty()) {
                views.setTextViewText(R.id.widget_album, albumText)
                views.setViewVisibility(R.id.widget_album, View.VISIBLE)
            } else {
                views.setViewVisibility(R.id.widget_album, View.GONE)
            }
        }

        val playPauseIcon = if (state.isPlaying) {
            R.drawable.ic_widget_pause
        } else {
            R.drawable.ic_widget_play
        }
        val playPauseCd = context.getString(
            if (state.isPlaying) R.string.widget_cd_pause else R.string.widget_cd_play,
        )
        views.setImageViewResource(R.id.widget_btn_play_pause, playPauseIcon)
        views.setContentDescription(R.id.widget_btn_play_pause, playPauseCd)

        if (size == WidgetSize.CARD_4X2) {
            val activeColor = ContextCompat.getColor(context, R.color.widget_icon)
            val inactiveColor = ContextCompat.getColor(context, R.color.widget_icon_inactive)

            views.setInt(
                R.id.widget_btn_shuffle,
                "setColorFilter",
                if (state.shuffleEnabled) activeColor else inactiveColor,
            )

            val (repeatIcon, repeatColor) = when (state.repeatMode) {
                Player.REPEAT_MODE_ONE -> R.drawable.ic_widget_repeat_one to activeColor
                Player.REPEAT_MODE_ALL -> R.drawable.ic_widget_repeat to activeColor
                else -> R.drawable.ic_widget_repeat to inactiveColor
            }
            views.setImageViewResource(R.id.widget_btn_repeat, repeatIcon)
            views.setInt(R.id.widget_btn_repeat, "setColorFilter", repeatColor)
        }

        if (artwork != null) {
            val (cornerRadiusDp, targetViewDp) = when (size) {
                WidgetSize.BAR_4X1 -> 12f to 54f
                WidgetSize.CARD_4X2 -> 12f to 82f
                WidgetSize.SQUARE_2X2 -> 20f to 180f
            }
            val bitmapSquarePx = minOf(artwork.width, artwork.height).toFloat()
            val cornerRadiusPx = (cornerRadiusDp / targetViewDp) * bitmapSquarePx
            val rounded = WidgetArtworkLoader.createRoundedBitmap(
                source = artwork,
                cornerRadiusPx = cornerRadiusPx,
                centerCropSquare = true,
            )
            views.setImageViewBitmap(R.id.widget_artwork, rounded)
            views.setViewVisibility(R.id.widget_artwork, View.VISIBLE)
            views.setViewVisibility(R.id.widget_art_placeholder_icon, View.GONE)
        } else {
            views.setViewVisibility(R.id.widget_artwork, View.GONE)
            views.setViewVisibility(R.id.widget_art_placeholder_icon, View.VISIBLE)
        }

        // Open app & expand player when tapping widget body.
        val openAppIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_SINGLE_TOP or
                Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(MainActivity.EXTRA_OPEN_PLAYER, true)
        }
        val openAppPendingIntent = PendingIntent.getActivity(
            context,
            REQUEST_CODE_OPEN_APP,
            openAppIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        views.setOnClickPendingIntent(R.id.widget_root, openAppPendingIntent)

        // Transport controls.
        views.setOnClickPendingIntent(
            R.id.widget_btn_play_pause,
            buildActionPendingIntent(
                context,
                PlayerWidgetActionReceiver.ACTION_PLAY_PAUSE,
                REQUEST_CODE_PLAY_PAUSE,
            ),
        )
        views.setOnClickPendingIntent(
            R.id.widget_btn_prev,
            buildActionPendingIntent(
                context,
                PlayerWidgetActionReceiver.ACTION_PREVIOUS,
                REQUEST_CODE_PREV,
            ),
        )
        views.setOnClickPendingIntent(
            R.id.widget_btn_next,
            buildActionPendingIntent(
                context,
                PlayerWidgetActionReceiver.ACTION_NEXT,
                REQUEST_CODE_NEXT,
            ),
        )

        if (size == WidgetSize.CARD_4X2) {
            views.setOnClickPendingIntent(
                R.id.widget_btn_shuffle,
                buildActionPendingIntent(
                    context,
                    PlayerWidgetActionReceiver.ACTION_TOGGLE_SHUFFLE,
                    REQUEST_CODE_SHUFFLE,
                ),
            )
            views.setOnClickPendingIntent(
                R.id.widget_btn_repeat,
                buildActionPendingIntent(
                    context,
                    PlayerWidgetActionReceiver.ACTION_CYCLE_REPEAT,
                    REQUEST_CODE_REPEAT,
                ),
            )
        }

        return views
    }

    private fun buildActionPendingIntent(
        context: Context,
        action: String,
        requestCode: Int,
    ): PendingIntent {
        val intent = Intent(context, PlayerWidgetActionReceiver::class.java).apply {
            this.action = action
        }
        return PendingIntent.getBroadcast(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
