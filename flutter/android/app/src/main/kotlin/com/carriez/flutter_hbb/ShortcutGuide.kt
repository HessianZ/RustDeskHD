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

        showGuide(automatic = true)
    }

    fun showGuide(automatic: Boolean = false): Boolean {
        if (activity.isFinishing || activity.isDestroyed || dialog != null) return false
        stopWatching()
        shown = true
        val connected = ShortcutAccessibilityService.connected
        val title = when {
            connected -> R.string.shortcut_guide_active
            prefs.getBoolean(WAS_CONNECTED, false) -> R.string.shortcut_guide_restore
            else -> R.string.shortcut_guide_title
        }
        val message = buildString {
            append(activity.getString(
                if (connected) R.string.shortcut_guide_usage else R.string.shortcut_guide_message,
                activity.getString(R.string.shortcut_service_name)))
            if (Build.MANUFACTURER.equals("Huawei", ignoreCase = true) ||
                Build.BRAND.equals("Huawei", ignoreCase = true)) {
                append("\n\n")
                append(activity.getString(R.string.shortcut_guide_huawei))
            }
            append("\n\n")
            append(activity.getString(R.string.shortcut_guide_scope))
        }
        val dark = activity.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK ==
            Configuration.UI_MODE_NIGHT_YES
        val theme = if (dark) android.R.style.Theme_Material_Dialog_Alert
            else android.R.style.Theme_Material_Light_Dialog_Alert
        val builder = AlertDialog.Builder(activity, theme)
            .setTitle(title)
            .setMessage(message)
            .setPositiveButton(if (connected) R.string.shortcut_guide_manage
                else R.string.shortcut_guide_open) { _, _ -> openSettings() }
            .setNegativeButton(if (automatic) R.string.shortcut_guide_later
                else android.R.string.cancel, null)
            .setOnDismissListener { dialog = null }
        if (automatic) {
            builder.setNeutralButton(R.string.shortcut_guide_never) { _, _ ->
                prefs.edit().putBoolean(NEVER_ASK, true).apply()
            }
        }
        dialog = builder.show()
        return true
    }

    private fun openSettings() {
        try {
            activity.startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
            returningFromSettings = true
        } catch (_: android.content.ActivityNotFoundException) {
            Toast.makeText(activity, R.string.shortcut_settings_unavailable, Toast.LENGTH_LONG).show()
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
        const val WAS_CONNECTED = "shortcut-service-was-connected"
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
