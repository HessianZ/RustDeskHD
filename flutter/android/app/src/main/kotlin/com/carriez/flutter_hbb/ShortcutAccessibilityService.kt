package com.carriez.flutter_hbb

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.AccessibilityServiceInfo.FLAG_REQUEST_FILTER_KEY_EVENTS
import android.content.Intent
import android.view.InputDevice
import android.view.KeyEvent
import android.view.accessibility.AccessibilityEvent
import java.lang.ref.WeakReference

// Separate from InputService: controlling a desktop needs neither window
// contents nor permission to inject gestures into other Android apps.
class ShortcutAccessibilityService : AccessibilityService() {
    companion object {
        private var service: ShortcutAccessibilityService? = null
        val connected get() = service != null

        fun capture(activity: MainActivity, enabled: Boolean): Boolean {
            val current = service ?: return !enabled
            if (!enabled && current.target?.get() !== activity) return true
            current.target = if (enabled) WeakReference(activity) else null
            current.keys.clear()
            val info = current.serviceInfo ?: return false
            info.flags = if (enabled) info.flags or FLAG_REQUEST_FILTER_KEY_EVENTS
                else info.flags and FLAG_REQUEST_FILTER_KEY_EVENTS.inv()
            current.serviceInfo = info
            return true
        }
    }

    private var target: WeakReference<MainActivity>? = null
    private val keys = ShortcutKeys()

    override fun onServiceConnected() {
        service = this
        // A task cleanup can remove the system grant before the next app start.
        getSharedPreferences(KEY_SHARED_PREFERENCES, MODE_PRIVATE).edit()
            .putBoolean(ShortcutGuide.WAS_CONNECTED, true).apply()
    }

    override fun onUnbind(intent: Intent): Boolean {
        if (service === this) service = null
        target = null
        keys.clear()
        return super.onUnbind(intent)
    }

    override fun onKeyEvent(event: KeyEvent): Boolean {
        val activity = target?.get() ?: return false
        if (!activity.hasWindowFocus() || activity.isFinishing || activity.isDestroyed ||
            event.deviceId <= 0 || !event.isFromSource(InputDevice.SOURCE_KEYBOARD)) return false
        if (!keys.take(event.deviceId, event.keyCode, event.action, event.repeatCount,
                event.metaState)) return false
        // Deliver to this window only. The existing Flutter path handles
        // modifier swaps and releases held keys on loss of session focus.
        activity.dispatchKeyEvent(KeyEvent(event))
        return true
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) = Unit
    override fun onInterrupt() = Unit
}

internal class ShortcutKeys {
    // Tab can be released after Alt. Pair releases by physical keyboard
    // instead of testing the modifier flags again on key-up.
    private val held = mutableSetOf<Pair<Int, Int>>()

    fun clear() = held.clear()

    fun take(device: Int, key: Int, action: Int, repeat: Int, meta: Int): Boolean {
        if (key != KeyEvent.KEYCODE_TAB && key != KeyEvent.KEYCODE_ALT_LEFT &&
            key != KeyEvent.KEYCODE_ALT_RIGHT && key != KeyEvent.KEYCODE_META_LEFT &&
            key != KeyEvent.KEYCODE_META_RIGHT) return false
        val id = device to key
        if (action == KeyEvent.ACTION_UP) return held.remove(id)
        if (action != KeyEvent.ACTION_DOWN) return false
        if (repeat != 0) return id in held
        if (key == KeyEvent.KEYCODE_TAB) {
            if (meta and (KeyEvent.META_CTRL_MASK or KeyEvent.META_FUNCTION_ON) != 0) return false
            if (held.none { it.first == device && it.second != KeyEvent.KEYCODE_TAB }) return false
        }
        held.add(id)
        return true
    }
}
