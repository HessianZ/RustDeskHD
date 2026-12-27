package com.carriez.flutter_hbb;

import android.content.res.Resources;
import android.os.Looper;
import android.view.InputDevice;
import android.view.MotionEvent;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;

import kotlin.Unit;

// Run via app_process on a tablet with MouseWheelSynthesizer and a wheel mouse.
// Feeds local MotionEvents only. No events are injected into the system.
public final class SyntheticWheelCompatTest {
    private final List<String> sent = new ArrayList<>();
    private final Resources resources = Resources.getSystem();
    private final SyntheticWheelCompat compat = SyntheticWheelCompat.Companion.create(
        resources,
        e -> { sent.add("touch" + e.getAction()); return Unit.INSTANCE; },
        e -> {
            if (e.getAction() != MotionEvent.ACTION_SCROLL ||
                !e.isFromSource(InputDevice.SOURCE_MOUSE) ||
                e.getToolType(0) != MotionEvent.TOOL_TYPE_MOUSE || e.getButtonState() != 0 ||
                e.getX() != 200 || e.getY() != 400) throw new AssertionError(e);
            sent.add("wheel" + e.getAxisValue(MotionEvent.AXIS_VSCROLL));
            return Unit.INSTANCE;
        });

    private void feed(int action, float dy) {
        MotionEvent event = MotionEvent.obtain(10, 10, action, 200, 400 + dy, 0);
        event.setSource(InputDevice.SOURCE_TOUCHSCREEN);
        if (!compat.consume(event)) sent.add("touch" + action);
        event.recycle();
    }

    private void verify(String... expected) {
        if (!sent.equals(Arrays.asList(expected))) throw new AssertionError(sent);
        System.out.println("PASS " + sent);
        sent.clear();
    }

    private void testScroll() {
        int id = resources.getIdentifier("config_mouse_wheel_moveStep", "integer", "android");
        int step = Math.round(resources.getInteger(id) * resources.getDisplayMetrics().density);
        for (int sign : new int[]{1, -1}) {
            int half = sign * (step / 2);
            feed(MotionEvent.ACTION_DOWN, 0);
            feed(MotionEvent.ACTION_MOVE, half);
            feed(MotionEvent.ACTION_MOVE, 2 * half);
            feed(MotionEvent.ACTION_MOVE, 2 * half - sign * step);
            feed(MotionEvent.ACTION_MOVE, 2 * half - sign * step);
            feed(MotionEvent.ACTION_UP, 2 * half - sign * step);
            verify("wheel" + (float) sign, "wheel" + (float) -sign);
        }
    }

    private void testOtherGestures() {
        feed(MotionEvent.ACTION_DOWN, 0);
        feed(MotionEvent.ACTION_UP, 0);
        verify("touch0", "touch1");
        feed(MotionEvent.ACTION_DOWN, 0);
        feed(MotionEvent.ACTION_MOVE, 3);
        feed(MotionEvent.ACTION_UP, 3);
        verify("touch0", "touch2", "touch1");
    }

    public static void main(String[] args) {
        if (Looper.getMainLooper() == null) Looper.prepareMainLooper();
        SyntheticWheelCompatTest test = new SyntheticWheelCompatTest();
        test.testScroll();
        test.testOtherGestures();
    }
}
