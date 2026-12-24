package org.crownofashes.mobile;

import android.app.Activity;
import android.app.Presentation;
import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.Rect;
import android.hardware.display.DisplayManager;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;
import android.view.Display;
import android.view.MotionEvent;
import android.view.View;
import android.view.WindowManager;
import java.nio.ByteBuffer;
import java.util.Arrays;
import java.util.concurrent.atomic.AtomicBoolean;

/** One instance per Godot display controller. Window and bitmap belong to the UI thread. */
public final class SecondScreen implements DisplayManager.DisplayListener {
    private static final int WIDTH = 1280, HEIGHT = 720;
    private final Activity activity;
    private final Handler ui = new Handler(Looper.getMainLooper());
    private final DisplayManager manager;
    private final AtomicBoolean pending = new AtomicBoolean();
    private Presentation window;
    private Panel panel;
    private int serial;
    private boolean listening;

    // Atomic snapshot: window serial (0 = absent), then groups of token, action, id, x, y.
    private final int[] events = new int[1 + 5 * 128];
    private int count = 1;

    private SecondScreen(Activity owner) {
        activity = owner;
        manager = (DisplayManager) owner.getSystemService(Context.DISPLAY_SERVICE);
    }

    public static SecondScreen open(Activity owner) {
        SecondScreen bridge = new SecondScreen(owner);
        bridge.active(true);
        return bridge;
    }

    public void active(boolean enabled) {
        if (!enabled) reset(0);
        ui.post(() -> {
            if (enabled == listening || manager == null) return;
            try {
                if (enabled) {
                    manager.registerDisplayListener(this, ui);
                    listening = true;
                    refresh();
                } else {
                    listening = false;
                    close();
                    manager.unregisterDisplayListener(this);
                }
            } catch (RuntimeException error) {
                Log.w("COA", "Display listener unavailable", error);
            }
        });
    }

    @Override public void onDisplayAdded(int id) { refresh(); }
    @Override public void onDisplayRemoved(int id) { refresh(); }
    @Override public void onDisplayChanged(int id) { refresh(); }

    private void refresh() {
        if (!listening) return;
        try {
            int host = activity.getWindowManager().getDefaultDisplay().getDisplayId();
            for (Display display : manager.getDisplays(DisplayManager.DISPLAY_CATEGORY_PRESENTATION)) {
                if (!display.isValid() || display.getDisplayId() == host ||
                        display.getState() == Display.STATE_OFF) continue;
                if (window != null && window.getDisplay().getDisplayId() == display.getDisplayId()) return;
                close();
                Presentation next = new Presentation(activity, display);
                next.getWindow().addFlags(WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE);
                Panel view = new Panel(next.getContext());
                next.setContentView(view);
                next.setOnDismissListener(dialog -> {
                    if (window == next) {
                        window = null;
                        panel = null;
                        reset(0);
                        // Android may cancel Presentation on a density or size change.
                        ui.post(this::refresh);
                    }
                });
                next.show();
                window = next;
                panel = view;
                reset(++serial);
                return;
            }
            close();
        } catch (RuntimeException error) {
            Log.w("COA", "Presentation unavailable", error);
            close();
        }
    }

    private void close() {
        reset(0);
        Presentation previous = window;
        window = null;
        panel = null;
        if (previous != null) {
            try { previous.dismiss(); }
            catch (RuntimeException error) { Log.w("COA", "Display removed", error); }
        }
    }

    private synchronized void reset(int session) {
        events[0] = session;
        count = 1;
    }

    private synchronized void enqueue(int token, int action, int id, int x, int y) {
        if (events[0] == 0) return;
        if (count == events.length || action == 3) {
            count = 1;
            action = 3; // Interrupt instead of synthesizing a release.
        }
        events[count++] = token;
        events[count++] = action;
        events[count++] = id;
        events[count++] = x;
        events[count++] = y;
    }

    public synchronized int[] drain() {
        int[] result = Arrays.copyOf(events, count);
        count = 1;
        return result;
    }

    public void submit(int session, int token, byte[] rgba) {
        if (rgba.length != WIDTH * HEIGHT * 4 || !pending.compareAndSet(false, true)) return;
        ui.post(() -> {
            try {
                if (panel == null || serial != session) return;
                panel.image.copyPixelsFromBuffer(ByteBuffer.wrap(rgba));
                panel.nextToken = token;
                panel.invalidate();
            } catch (RuntimeException error) {
                Log.w("COA", "Frame rejected", error);
                close();
            } finally {
                pending.set(false);
            }
        });
    }

    private final class Panel extends View {
        final Bitmap image = Bitmap.createBitmap(WIDTH, HEIGHT, Bitmap.Config.ARGB_8888);
        final Rect dest = new Rect();
        int nextToken, drawnToken;

        Panel(Context context) { super(context); }

        @Override protected void onSizeChanged(int w, int h, int oldW, int oldH) {
            if (panel == this && drawnToken != 0) enqueue(drawnToken, 3, 0, 0, 0);
            float scale = Math.min(w / (float) WIDTH, h / (float) HEIGHT);
            int dx = Math.round((w - WIDTH * scale) / 2);
            int dy = Math.round((h - HEIGHT * scale) / 2);
            dest.set(dx, dy, w - dx, h - dy);
        }

        @Override protected void onDraw(Canvas canvas) {
            canvas.drawColor(0xff000000);
            canvas.drawBitmap(image, null, dest, null);
            drawnToken = nextToken;
        }

        @Override public boolean onTouchEvent(MotionEvent e) {
            if (panel != this || drawnToken == 0 || dest.isEmpty()) return true;
            int action = e.getActionMasked();
            if (action == MotionEvent.ACTION_CANCEL) {
                enqueue(drawnToken, 3, 0, 0, 0);
                return true;
            }
            boolean move = action == MotionEvent.ACTION_MOVE;
            boolean down = action == MotionEvent.ACTION_DOWN || action == MotionEvent.ACTION_POINTER_DOWN;
            if (!move && !down && action != MotionEvent.ACTION_UP && action != MotionEvent.ACTION_POINTER_UP)
                return true;
            for (int i = 0; i < e.getPointerCount(); i++) {
                if (!move && i != e.getActionIndex()) continue;
                int x = (int) Math.floor((e.getX(i) - dest.left) * WIDTH / dest.width());
                int y = (int) Math.floor((e.getY(i) - dest.top) * HEIGHT / dest.height());
                enqueue(drawnToken, move ? 2 : down ? 0 : 1, e.getPointerId(i), x, y);
            }
            return true;
        }
    }
}
