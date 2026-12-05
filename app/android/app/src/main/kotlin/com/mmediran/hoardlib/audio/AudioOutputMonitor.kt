package com.mmediran.hoardlib.audio

import android.content.Context
import android.media.AudioDeviceCallback
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import androidx.media3.common.C

/**
 * Monitors connected USB audio output devices and the active track's
 * decoded sample rate and bit depth for display in the player UI.
 */
class AudioOutputMonitor(
    context: Context,
    private val onStatusChanged: (Bundle) -> Unit,
) {
    private val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private val mainHandler = Handler(Looper.getMainLooper())

    private var usbDevice: AudioDeviceInfo? = null
    private var sampleRateHz: Int? = null
    private var pcmEncoding: Int? = null

    private val deviceCallback = object : AudioDeviceCallback() {
        override fun onAudioDevicesAdded(addedDevices: Array<out AudioDeviceInfo>) {
            refreshUsbDevice()
        }

        override fun onAudioDevicesRemoved(removedDevices: Array<out AudioDeviceInfo>) {
            refreshUsbDevice()
        }
    }

    fun start() {
        audioManager.registerAudioDeviceCallback(deviceCallback, mainHandler)
        refreshUsbDevice()
    }

    fun stop() {
        audioManager.unregisterAudioDeviceCallback(deviceCallback)
    }

    fun updateAudioFormat(sampleRateHz: Int?, pcmEncoding: Int?) {
        this.sampleRateHz = sampleRateHz?.takeIf { it > 0 }
        this.pcmEncoding = pcmEncoding?.takeIf { it != C.ENCODING_INVALID }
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

    fun currentStatusBundle(): Bundle {
        return Bundle().apply {
            putBoolean(KEY_USB_CONNECTED, usbDevice != null)
            putString(KEY_DEVICE_NAME, usbDevice?.productName?.toString())
            sampleRateHz?.let { putInt(KEY_SAMPLE_RATE_HZ, it) }
            pcmEncodingToBitDepth(pcmEncoding)?.let { putInt(KEY_BIT_DEPTH, it) }
        }
    }

    private fun refreshUsbDevice() {
        val sinks = audioManager.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
        usbDevice = sinks.firstOrNull { device ->
            device.isSink && (
                device.type == AudioDeviceInfo.TYPE_USB_DEVICE ||
                    device.type == AudioDeviceInfo.TYPE_USB_HEADSET ||
                    device.type == AudioDeviceInfo.TYPE_USB_ACCESSORY
                )
        }
        notifyStatus()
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
        const val KEY_DEVICE_NAME = "deviceName"
        const val KEY_SAMPLE_RATE_HZ = "sampleRateHz"
        const val KEY_BIT_DEPTH = "bitDepth"
    }
}
