package com.carriez.flutter_hbb

import android.app.AlertDialog
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.hardware.input.InputManager
import android.os.Build
import android.provider.Settings
import android.view.InputDevice
import android.view.KeyEvent
import android.widget.Toast

/** Legacy keyboard authorization belongs to the tablet, not the remote peer. */
internal class ShortcutGuide(private val activity: MainActivity) : InputManager.InputDeviceListener {
    private val inputs = activity.getSystemService(Context.INPUT_SERVICE) as InputManager
    private val prefs = activity.getSharedPreferences(KEY_SHARED_PREFERENCES, Context.MODE_PRIVATE)
    private var watching = false
    private var shown = false
    private var dialog: AlertDialog? = null
    private var returningFromSettings = false

    fun setReady(ready: Boolean) {
        if (!ready || shown || ShortcutAccessibilityService.connected ||
            prefs.getBoolean(NEVER_ASK, false)) {
            stopWatching()
            return
        }
        if (!watching) {
            inputs.registerInputDeviceListener(this, null)
            watching = true
        }
        checkKeyboard()
    }

    private fun stopWatching() {
        if (watching) inputs.unregisterInputDeviceListener(this)
        watching = false
    }

    fun closeSession() {
        stopWatching()
        dialog?.dismiss()
        dialog = null
        shown = false
        returningFromSettings = false
    }

    override fun onInputDeviceAdded(deviceId: Int) = checkKeyboard()
    override fun onInputDeviceChanged(deviceId: Int) = checkKeyboard()
    override fun onInputDeviceRemoved(deviceId: Int) = Unit

    fun checkKeyboard() {
        if (!watching || !activity.hasWindowFocus() || activity.isFinishing ||
            activity.isDestroyed || ShortcutAccessibilityService.connected) return
        if (inputs.inputDeviceIds.none { id ->
                inputs.getInputDevice(id)?.let { isShortcutKeyboard(it) } == true
            }) return

        stopWatching()
        shown = true
        val dark = activity.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK ==
            Configuration.UI_MODE_NIGHT_YES
        val theme = if (dark) android.R.style.Theme_Material_Dialog_Alert
            else android.R.style.Theme_Material_Light_Dialog_Alert
        dialog = AlertDialog.Builder(activity, theme)
            .setTitle(R.string.shortcut_guide_title)
            .setMessage(activity.getString(R.string.shortcut_guide_message,
                activity.getString(R.string.shortcut_service_name)))
            .setPositiveButton(R.string.shortcut_guide_open) { _, _ -> openSettings() }
            .setNegativeButton(R.string.shortcut_guide_later, null)
            .setNeutralButton(R.string.shortcut_guide_never) { _, _ ->
                prefs.edit().putBoolean(NEVER_ASK, true).apply()
            }
            .setOnDismissListener { dialog = null }
            .show()
    }

    fun openSettings(): Boolean {
        shown = true
        stopWatching()
        return try {
            activity.startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
            returningFromSettings = true
            true
        } catch (_: android.content.ActivityNotFoundException) {
            Toast.makeText(activity, R.string.shortcut_settings_unavailable, Toast.LENGTH_LONG).show()
            false
        }
    }

    fun onResume() {
        if (!returningFromSettings) return
        returningFromSettings = false
        val message = if (ShortcutAccessibilityService.connected) R.string.shortcut_guide_enabled
            else R.string.shortcut_guide_disabled
        Toast.makeText(activity, message, Toast.LENGTH_LONG).show()
    }

    companion object {
        private const val NEVER_ASK = "hide-shortcut-guide"

        fun isShortcutKeyboard(device: InputDevice): Boolean {
            if (device.isVirtual || !device.supportsSource(InputDevice.SOURCE_KEYBOARD) ||
                device.keyboardType != InputDevice.KEYBOARD_TYPE_ALPHABETIC) return false
            if (Build.VERSION.SDK_INT >= 29 && !device.isExternal) return false
            // Some wheel mice advertise an entire keyboard for programmable buttons.
            if (device.supportsSource(InputDevice.SOURCE_MOUSE) &&
                device.getMotionRange(android.view.MotionEvent.AXIS_VSCROLL) != null &&
                !device.supportsSource(InputDevice.SOURCE_TOUCHPAD)) return false
            val keys = device.hasKeys(KeyEvent.KEYCODE_TAB, KeyEvent.KEYCODE_ALT_LEFT,
                KeyEvent.KEYCODE_ALT_RIGHT, KeyEvent.KEYCODE_META_LEFT, KeyEvent.KEYCODE_META_RIGHT)
            return keys[0] && (keys[1] || keys[2] || keys[3] || keys[4])
        }
    }
}
