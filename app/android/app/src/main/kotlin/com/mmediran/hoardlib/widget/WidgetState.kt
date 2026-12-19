package com.mmediran.hoardlib.widget

import android.content.Context
import androidx.media3.common.Player

enum class WidgetSize {
    BAR_4X1,
    CARD_4X2,
    SQUARE_2X2,
}

data class WidgetState(
    val title: String = "",
    val artist: String = "",
    val album: String = "",
    val artUri: String? = null,
    val isPlaying: Boolean = false,
    val hasMedia: Boolean = false,
    val shuffleEnabled: Boolean = false,
    val repeatMode: Int = Player.REPEAT_MODE_OFF,
)

object WidgetStateStore {
    private const val PREFS_NAME = "hoardlib_widget_state"
    private const val KEY_TITLE = "title"
    private const val KEY_ARTIST = "artist"
    private const val KEY_ALBUM = "album"
    private const val KEY_ART_URI = "art_uri"
    private const val KEY_IS_PLAYING = "is_playing"
    private const val KEY_HAS_MEDIA = "has_media"
    private const val KEY_SHUFFLE = "shuffle"
    private const val KEY_REPEAT_MODE = "repeat_mode"

    fun load(context: Context): WidgetState {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return WidgetState(
            title = prefs.getString(KEY_TITLE, "").orEmpty(),
            artist = prefs.getString(KEY_ARTIST, "").orEmpty(),
            album = prefs.getString(KEY_ALBUM, "").orEmpty(),
            artUri = prefs.getString(KEY_ART_URI, null)?.takeIf { it.isNotBlank() },
            isPlaying = prefs.getBoolean(KEY_IS_PLAYING, false),
            hasMedia = prefs.getBoolean(KEY_HAS_MEDIA, false),
            shuffleEnabled = prefs.getBoolean(KEY_SHUFFLE, false),
            repeatMode = prefs.getInt(KEY_REPEAT_MODE, Player.REPEAT_MODE_OFF),
        )
    }

    fun save(context: Context, state: WidgetState) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_TITLE, state.title)
            .putString(KEY_ARTIST, state.artist)
            .putString(KEY_ALBUM, state.album)
            .putString(KEY_ART_URI, state.artUri)
            .putBoolean(KEY_IS_PLAYING, state.isPlaying)
            .putBoolean(KEY_HAS_MEDIA, state.hasMedia)
            .putBoolean(KEY_SHUFFLE, state.shuffleEnabled)
            .putInt(KEY_REPEAT_MODE, state.repeatMode)
            .apply()
    }

    fun markPaused(context: Context): WidgetState {
        val updated = load(context).copy(isPlaying = false)
        save(context, updated)
        return updated
    }
}
