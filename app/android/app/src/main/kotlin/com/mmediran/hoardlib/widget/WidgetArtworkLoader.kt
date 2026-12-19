package com.mmediran.hoardlib.widget

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Path
import android.graphics.Rect
import android.graphics.RectF
import android.net.Uri
import android.os.Handler
import android.os.Looper
import java.io.ByteArrayOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

object WidgetArtworkLoader {
    private const val MAX_CACHE_ENTRIES = 4
    private const val MAX_BITMAP_SIZE_PX = 320
    private const val HTTP_TIMEOUT_MS = 5000

    private val executor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private val cacheLock = Any()
    private val cache = object : LinkedHashMap<String, Bitmap>(MAX_CACHE_ENTRIES, 0.75f, true) {
        override fun removeEldestEntry(eldest: MutableMap.MutableEntry<String, Bitmap>?): Boolean {
            return size > MAX_CACHE_ENTRIES
        }
    }

    fun getCached(artUri: String?): Bitmap? {
        if (artUri.isNullOrBlank()) return null
        synchronized(cacheLock) {
            return cache[artUri]?.takeUnless { it.isRecycled }
        }
    }

    fun loadAsync(
        context: Context,
        artUri: String,
        onLoaded: (Bitmap?) -> Unit,
    ) {
        val cached = getCached(artUri)
        if (cached != null) {
            mainHandler.post { onLoaded(cached) }
            return
        }

        val appContext = context.applicationContext
        executor.execute {
            val bitmap = try {
                decodeUri(appContext, artUri)
            } catch (_: Exception) {
                null
            }
            if (bitmap != null) {
                synchronized(cacheLock) {
                    cache[artUri] = bitmap
                }
            }
            mainHandler.post { onLoaded(bitmap) }
        }
    }

    fun createRoundedBitmap(
        source: Bitmap,
        cornerRadiusPx: Float,
        centerCropSquare: Boolean = true,
    ): Bitmap {
        val size = if (centerCropSquare) minOf(source.width, source.height) else maxOf(source.width, source.height)
        val outWidth = if (centerCropSquare) size else source.width
        val outHeight = if (centerCropSquare) size else source.height
        val output = Bitmap.createBitmap(outWidth, outHeight, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(output)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)

        val destRect = RectF(0f, 0f, outWidth.toFloat(), outHeight.toFloat())
        val path = Path().apply {
            addRoundRect(destRect, cornerRadiusPx, cornerRadiusPx, Path.Direction.CW)
        }
        canvas.clipPath(path)

        val srcRect = if (centerCropSquare) {
            val left = (source.width - size) / 2
            val top = (source.height - size) / 2
            Rect(left, top, left + size, top + size)
        } else {
            Rect(0, 0, source.width, source.height)
        }
        canvas.drawBitmap(source, srcRect, destRect, paint)
        return output
    }

    private fun decodeUri(context: Context, artUri: String): Bitmap? {
        val uri = Uri.parse(artUri)
        return when (uri.scheme?.lowercase()) {
            "file" -> uri.path?.let { decodeFile(it) }
            "http", "https" -> decodeHttp(artUri)
            "content" -> decodeContent(context, uri)
            else -> null
        }
    }

    private fun decodeFile(path: String): Bitmap? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(path, bounds)
        val options = BitmapFactory.Options().apply {
            inSampleSize = calculateInSampleSize(bounds.outWidth, bounds.outHeight, MAX_BITMAP_SIZE_PX)
        }
        return BitmapFactory.decodeFile(path, options)
    }

    private fun decodeHttp(urlString: String): Bitmap? {
        val connection = (URL(urlString).openConnection() as HttpURLConnection).apply {
            connectTimeout = HTTP_TIMEOUT_MS
            readTimeout = HTTP_TIMEOUT_MS
            doInput = true
        }
        return try {
            if (connection.responseCode !in 200..299) return null
            val bytes = connection.inputStream.use { input ->
                val buffer = ByteArrayOutputStream()
                val chunk = ByteArray(8192)
                var read: Int
                while (input.read(chunk).also { read = it } != -1) {
                    buffer.write(chunk, 0, read)
                }
                buffer.toByteArray()
            }
            decodeBytes(bytes)
        } finally {
            connection.disconnect()
        }
    }

    private fun decodeContent(context: Context, uri: Uri): Bitmap? {
        val bytes = context.contentResolver.openInputStream(uri)?.use { input ->
            val buffer = ByteArrayOutputStream()
            val chunk = ByteArray(8192)
            var read: Int
            while (input.read(chunk).also { read = it } != -1) {
                buffer.write(chunk, 0, read)
            }
            buffer.toByteArray()
        } ?: return null
        return decodeBytes(bytes)
    }

    private fun decodeBytes(bytes: ByteArray): Bitmap? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
        val options = BitmapFactory.Options().apply {
            inSampleSize = calculateInSampleSize(bounds.outWidth, bounds.outHeight, MAX_BITMAP_SIZE_PX)
        }
        return BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options)
    }

    private fun calculateInSampleSize(width: Int, height: Int, maxSize: Int): Int {
        if (width <= 0 || height <= 0) return 1
        var inSampleSize = 1
        while ((width / inSampleSize) > maxSize || (height / inSampleSize) > maxSize) {
            inSampleSize *= 2
        }
        return inSampleSize
    }
}
