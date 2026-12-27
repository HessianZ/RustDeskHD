package com.carriez.flutter_hbb

import android.content.res.Resources
import android.os.Handler
import android.os.Looper
import android.view.InputDevice
import android.view.MotionEvent
import kotlin.math.abs
import kotlin.math.roundToInt

/**
 * Some tablet frameworks replace vertical mouse wheels before the Activity
 * sees them. MouseWheelSynthesizer emits DOWN and two equal half-steps in
 * one batch, then one full step per notch and a stationary MOVE before UP.
 */
internal class SyntheticWheelCompat private constructor(
    private val resources: Resources,
    private val stepDp: Int,
    private val replayTouch: (MotionEvent) -> Unit,
    private val sendScroll: (MotionEvent) -> Unit,
) {
    private val handler = Handler(Looper.getMainLooper())
    private val timeout = Runnable { replayPending() }
    private var down: MotionEvent? = null
    private var half: MotionEvent? = null
    private var active = false
    private var mouseId = 0
    private var step = 0
    private var lastY = 0f

    fun reset() {
        handler.removeCallbacks(timeout)
        down?.recycle()
        half?.recycle()
        down = null
        half = null
        active = false
    }

    private fun replayPending() {
        down?.let(replayTouch)
        half?.let(replayTouch)
        reset()
    }

    fun consume(event: MotionEvent): Boolean {
        if (event.actionMasked == MotionEvent.ACTION_DOWN) {
            if (active) reset() else if (down != null) replayPending()
            if (!isSynthetic(event)) return false
            mouseId = InputDevice.getDeviceIds().firstOrNull { id ->
                val device = InputDevice.getDevice(id)
                device != null && !device.isVirtual && device.supportsSource(InputDevice.SOURCE_MOUSE) &&
                    device.getMotionRange(MotionEvent.AXIS_VSCROLL) != null
            } ?: return false
            step = (stepDp * resources.displayMetrics.density).roundToInt()
            if (step < 2) return false
            down = MotionEvent.obtain(event)
            // Never leave an unrelated accessibility press waiting for a MOVE.
            handler.postDelayed(timeout, PREFIX_TIMEOUT_MS)
            return true
        }

        val start = down ?: return false
        if (event.downTime != start.downTime || !isSynthetic(event)) {
            if (!active) replayPending()
            return false
        }
        if (active) {
            when (event.actionMasked) {
                MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> reset()
                MotionEvent.ACTION_MOVE -> {
                    val dy = event.y - lastY
                    if (matches(dy, step) && event.x == start.x) {
                        scroll(start, event, dy)
                    }
                }
            }
            // Flutter never saw this stream's DOWN. Keep its tail out of touch handling.
            return true
        }

        val first = half
        val dy = event.y - (first ?: start).y
        if (event.actionMasked != MotionEvent.ACTION_MOVE || event.x != start.x ||
            event.eventTime - start.eventTime !in 0L..PREFIX_TIMEOUT_MS || !matches(dy, step / 2) ||
            (first != null && (first.y - start.y) * dy <= 0)
        ) {
            replayPending()
            return false
        }
        if (first == null) {
            half = MotionEvent.obtain(event)
        } else {
            handler.removeCallbacks(timeout)
            first.recycle()
            half = null
            active = true
            scroll(start, event, dy)
        }
        return true
    }

    private fun isSynthetic(e: MotionEvent) =
        e.isFromSource(InputDevice.SOURCE_TOUCHSCREEN) && e.deviceId == 0 &&
            e.pointerCount == 1 && e.getToolType(0) == MotionEvent.TOOL_TYPE_UNKNOWN &&
            e.buttonState == 0 && e.metaState == 0 && e.size == 1f

    private fun matches(dy: Float, pixels: Int) = abs(abs(dy) - pixels) < 0.5f

    private fun scroll(start: MotionEvent, event: MotionEvent, dy: Float) {
        lastY = event.y
        val pointer = MotionEvent.PointerProperties().apply {
            id = 0
            toolType = MotionEvent.TOOL_TYPE_MOUSE
        }
        val coords = MotionEvent.PointerCoords().apply {
            x = start.x
            y = start.y
            setAxisValue(MotionEvent.AXIS_VSCROLL, if (dy > 0) 1f else -1f)
        }
        val wheel = MotionEvent.obtain(
            start.downTime, event.eventTime, MotionEvent.ACTION_SCROLL, 1,
            arrayOf(pointer), arrayOf(coords), 0, 0, 1f, 1f,
            mouseId, 0, InputDevice.SOURCE_MOUSE, 0,
        )
        try {
            sendScroll(wheel)
        } finally {
            wheel.recycle()
        }
    }

    companion object {
        private const val PREFIX_TIMEOUT_MS = 40L

        fun create(
            resources: Resources,
            replayTouch: (MotionEvent) -> Unit,
            sendScroll: (MotionEvent) -> Unit,
        ): SyntheticWheelCompat? {
            val id = resources.getIdentifier("config_mouse_wheel_moveStep", "integer", "android")
            if (id == 0) return null
            val stepDp = resources.getInteger(id)
            if (stepDp <= 0) return null
            return SyntheticWheelCompat(resources, stepDp, replayTouch, sendScroll)
        }
    }
}
