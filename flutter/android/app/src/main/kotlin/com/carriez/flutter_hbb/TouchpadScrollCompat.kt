package com.carriez.flutter_hbb

import android.os.Build
import android.view.InputDevice
import android.view.MotionEvent

/**
 * Flutter 3.24.5's AndroidTouchProcessor only enters PointerPanZoom for
 * SOURCE_MOUSE ACTION_DOWN events with buttonState == 0 when toolType is
 * TOOL_TYPE_MOUSE. Android 14+ TouchpadInputMapper reports uncaptured
 * two-finger swipe gestures as SOURCE_MOUSE with TOOL_TYPE_FINGER and
 * buttonState == 0, which Flutter otherwise turns into single-finger touch.
 */
internal class TouchpadScrollCompat {
    private var activePointerId: Int? = null

    fun rewriteIfNeeded(ev: MotionEvent): MotionEvent? {
        val actionMasked = ev.actionMasked
        val deviceSources = ev.device?.sources
        val classification = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            ev.classification
        } else {
            MotionEvent.CLASSIFICATION_NONE
        }

        if (actionMasked == MotionEvent.ACTION_DOWN) {
            activePointerId = null
            if (ev.pointerCount == 1 &&
                shouldStartTouchpadPan(
                    actionMasked = actionMasked,
                    source = ev.source,
                    deviceSources = deviceSources,
                    pointerCount = ev.pointerCount,
                    buttonState = ev.buttonState,
                    toolType = ev.getToolType(0),
                    classification = classification,
                    sdkInt = Build.VERSION.SDK_INT,
                )
            ) {
                activePointerId = ev.getPointerId(0)
                return obtainWithMouseToolType(ev)
            }
            return null
        }

        val trackedId = activePointerId ?: return null
        val trackedIndex = ev.findPointerIndex(trackedId)
        val endsSequence = actionMasked == MotionEvent.ACTION_UP ||
            actionMasked == MotionEvent.ACTION_CANCEL
        if (endsSequence) {
            activePointerId = null
        }
        if (trackedIndex < 0) {
            activePointerId = null
            return null
        }
        return obtainWithMouseToolType(ev)
    }

    private fun obtainWithMouseToolType(ev: MotionEvent): MotionEvent {
        val count = ev.pointerCount
        val properties = Array(count) { index ->
            MotionEvent.PointerProperties().also {
                ev.getPointerProperties(index, it)
                if (it.toolType == MotionEvent.TOOL_TYPE_FINGER) {
                    it.toolType = MotionEvent.TOOL_TYPE_MOUSE
                }
            }
        }
        val coords = Array(count) { index ->
            MotionEvent.PointerCoords().also {
                ev.getPointerCoords(index, it)
            }
        }
        return MotionEvent.obtain(
            ev.downTime,
            ev.eventTime,
            ev.action,
            count,
            properties,
            coords,
            ev.metaState,
            ev.buttonState,
            ev.xPrecision,
            ev.yPrecision,
            ev.deviceId,
            ev.edgeFlags,
            ev.source,
            ev.flags,
        )
    }

    companion object {
        internal fun shouldStartTouchpadPan(
            actionMasked: Int,
            source: Int,
            deviceSources: Int?,
            pointerCount: Int,
            buttonState: Int,
            toolType: Int,
            classification: Int,
            sdkInt: Int,
        ): Boolean {
            if (actionMasked != MotionEvent.ACTION_DOWN) return false
            if (source != InputDevice.SOURCE_MOUSE) return false
            if (pointerCount != 1) return false
            if (buttonState != 0) return false
            if (toolType != MotionEvent.TOOL_TYPE_FINGER) return false
            if (deviceSources != null &&
                (deviceSources and InputDevice.SOURCE_TOUCHPAD) != InputDevice.SOURCE_TOUCHPAD
            ) {
                return false
            }
            if (sdkInt >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                if (classification != MotionEvent.CLASSIFICATION_TWO_FINGER_SWIPE &&
                    classification != MotionEvent.CLASSIFICATION_NONE
                ) {
                    return false
                }
            }
            return true
        }
    }
}
