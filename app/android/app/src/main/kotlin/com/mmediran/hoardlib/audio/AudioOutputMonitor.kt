package com.mmediran.hoardlib.audio

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioDeviceCallback
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import androidx.media3.common.C

/**
 * Monitors the active audio output device and the active track's
 * decoded sample rate, bit depth, and bitrate for display in the player UI.
 */
class AudioOutputMonitor(
    context: Context,
    private val onStatusChanged: (Bundle) -> Unit,
) {
    private val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private val mainHandler = Handler(Looper.getMainLooper())
    private val mediaAudioAttributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_MEDIA)
        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
        .build()

    private var activeOutputType: String? = null
    private var activeDeviceName: String? = null
    private var sampleRateHz: Int? = null
    private var pcmEncoding: Int? = null
    private var bitrateBps: Int? = null
    private var embeddedTitle: String? = null
    private var embeddedArtist: String? = null

    private val deviceCallback = object : AudioDeviceCallback() {
        override fun onAudioDevicesAdded(addedDevices: Array<out AudioDeviceInfo>) {
            refreshOutputDevice()
        }

        override fun onAudioDevicesRemoved(removedDevices: Array<out AudioDeviceInfo>) {
            refreshOutputDevice()
        }
    }

    fun start() {
        audioManager.registerAudioDeviceCallback(deviceCallback, mainHandler)
        refreshOutputDevice()
    }

    fun stop() {
        audioManager.unregisterAudioDeviceCallback(deviceCallback)
    }

    fun updateAudioFormat(sampleRateHz: Int?, pcmEncoding: Int?, bitrateBps: Int? = null) {
        this.sampleRateHz = sampleRateHz?.takeIf { it > 0 }
        this.pcmEncoding = pcmEncoding?.takeIf { it != C.ENCODING_INVALID }
        this.bitrateBps = bitrateBps?.takeIf { it > 0 }
        notifyStatus()
    }

    fun updateAudioFormatFallback(sampleRateHz: Int?, pcmEncoding: Int?) {
        var changed = false
        if (this.sampleRateHz == null && sampleRateHz != null && sampleRateHz > 0) {
            this.sampleRateHz = sampleRateHz
            changed = true
        }
        if (this.pcmEncoding == null && pcmEncoding != null && pcmEncoding != C.ENCODING_INVALID) {
            this.pcmEncoding = pcmEncoding
            changed = true
        }
        if (changed) {
            notifyStatus()
        }
    }

    fun clearEmbeddedMetadata() {
        if (embeddedTitle == null && embeddedArtist == null) return
        embeddedTitle = null
        embeddedArtist = null
        notifyStatus()
    }

    fun updateEmbeddedMetadata(title: String?, artist: String?) {
        val nextTitle = title?.trim()?.takeIf { it.isNotEmpty() } ?: embeddedTitle
        val nextArtist = artist?.trim()?.takeIf { it.isNotEmpty() } ?: embeddedArtist
        if (nextTitle == embeddedTitle && nextArtist == embeddedArtist) return
        embeddedTitle = nextTitle
        embeddedArtist = nextArtist
        notifyStatus()
    }

    fun currentStatusBundle(): Bundle {
        return Bundle().apply {
            putBoolean(KEY_USB_CONNECTED, activeOutputType == OUTPUT_TYPE_USB)
            activeOutputType?.let { putString(KEY_OUTPUT_TYPE, it) }
            activeDeviceName?.let { putString(KEY_DEVICE_NAME, it) }
            sampleRateHz?.let { putInt(KEY_SAMPLE_RATE_HZ, it) }
            pcmEncodingToBitDepth(pcmEncoding)?.let { putInt(KEY_BIT_DEPTH, it) }
            bitrateBps?.let { putInt(KEY_BITRATE_BPS, it) }
            embeddedTitle?.let { putString(KEY_EMBEDDED_TITLE, it) }
            embeddedArtist?.let { putString(KEY_EMBEDDED_ARTIST, it) }
        }
    }

    private fun refreshOutputDevice() {
        val activeDevice = findActiveOutputDevice()
        val (type, name) = resolveOutputMetadata(activeDevice)
        activeOutputType = type
        activeDeviceName = name
        notifyStatus()
    }

    private fun findActiveOutputDevice(): AudioDeviceInfo? {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val routed = audioManager.getAudioDevicesForAttributes(mediaAudioAttributes)
            val sink = routed.firstOrNull { it.isSink }
            if (sink != null) return sink
        }

        val sinks = audioManager.getDevices(AudioManager.GET_DEVICES_OUTPUTS).filter { it.isSink }
        return sinks.minByOrNull { devicePriority(it.type) }
    }

    private fun devicePriority(type: Int): Int {
        if (isUsbType(type)) return 0
        if (isBluetoothType(type)) return 1
        if (isWiredType(type)) return 2
        if (isHdmiType(type)) return 3
        if (type == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER) return 4
        if (type == AudioDeviceInfo.TYPE_BUILTIN_EARPIECE) return 5
        return 6
    }

    private fun resolveOutputMetadata(device: AudioDeviceInfo?): Pair<String?, String?> {
        if (device == null) return null to null
        val productName = device.productName?.toString()?.trim()?.takeIf { it.isNotEmpty() }

        return when {
            isUsbType(device.type) -> OUTPUT_TYPE_USB to (productName ?: "USB DAC")
            isBluetoothType(device.type) -> OUTPUT_TYPE_BLUETOOTH to (productName ?: "Bluetooth Audio")
            isWiredType(device.type) -> {
                val label = if (productName != null && !productName.equals(Build.MODEL, ignoreCase = true)) {
                    productName
                } else {
                    "Wired Headphones"
                }
                OUTPUT_TYPE_WIRED to label
            }
            isHdmiType(device.type) -> OUTPUT_TYPE_HDMI to (productName ?: "HDMI Audio")
            device.type == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER -> OUTPUT_TYPE_SPEAKER to "Phone Speaker"
            device.type == AudioDeviceInfo.TYPE_BUILTIN_EARPIECE -> OUTPUT_TYPE_SPEAKER to "Earpiece"
            else -> OUTPUT_TYPE_OTHER to (productName ?: "Audio Output")
        }
    }

    private fun isUsbType(type: Int): Boolean {
        return type == AudioDeviceInfo.TYPE_USB_DEVICE ||
            type == AudioDeviceInfo.TYPE_USB_HEADSET ||
            type == AudioDeviceInfo.TYPE_USB_ACCESSORY
    }

    private fun isBluetoothType(type: Int): Boolean {
        if (type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP || type == AudioDeviceInfo.TYPE_HEARING_AID) {
            return true
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            return type == AudioDeviceInfo.TYPE_BLE_HEADSET ||
                type == AudioDeviceInfo.TYPE_BLE_SPEAKER ||
                type == AudioDeviceInfo.TYPE_BLE_BROADCAST
        }
        return false
    }

    private fun isWiredType(type: Int): Boolean {
        return type == AudioDeviceInfo.TYPE_WIRED_HEADSET ||
            type == AudioDeviceInfo.TYPE_WIRED_HEADPHONES ||
            type == AudioDeviceInfo.TYPE_LINE_ANALOG ||
            type == AudioDeviceInfo.TYPE_LINE_DIGITAL
    }

    private fun isHdmiType(type: Int): Boolean {
        if (type == AudioDeviceInfo.TYPE_HDMI ||
            type == AudioDeviceInfo.TYPE_HDMI_ARC ||
            type == AudioDeviceInfo.TYPE_AUX_LINE
        ) {
            return true
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            return type == AudioDeviceInfo.TYPE_HDMI_EARC
        }
        return false
    }

    private fun notifyStatus() {
        onStatusChanged(currentStatusBundle())
    }

    private fun pcmEncodingToBitDepth(media3Encoding: Int?): Int? {
        return when (media3Encoding) {
            C.ENCODING_PCM_8BIT -> 8
            C.ENCODING_PCM_16BIT -> 16
            C.ENCODING_PCM_24BIT -> 24
            C.ENCODING_PCM_32BIT, C.ENCODING_PCM_FLOAT -> 32
            else -> null
        }
    }

    companion object {
        const val KEY_USB_CONNECTED = "isUsbConnected"
        const val KEY_OUTPUT_TYPE = "outputType"
        const val KEY_DEVICE_NAME = "deviceName"
        const val KEY_SAMPLE_RATE_HZ = "sampleRateHz"
        const val KEY_BIT_DEPTH = "bitDepth"
        const val KEY_BITRATE_BPS = "bitrateBps"
        const val KEY_EMBEDDED_TITLE = "embeddedTitle"
        const val KEY_EMBEDDED_ARTIST = "embeddedArtist"

        const val OUTPUT_TYPE_USB = "usb"
        const val OUTPUT_TYPE_BLUETOOTH = "bluetooth"
        const val OUTPUT_TYPE_WIRED = "wired"
        const val OUTPUT_TYPE_HDMI = "hdmi"
        const val OUTPUT_TYPE_SPEAKER = "speaker"
        const val OUTPUT_TYPE_OTHER = "other"
    }
}
