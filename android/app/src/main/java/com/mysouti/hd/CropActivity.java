package com.mysouti.hd;

import android.app.Activity;
import android.content.Intent;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.RectF;
import android.os.Bundle;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.TextView;

/**
 * 拍完/选完图之后的裁剪页，安卓版。
 * 拖四个白点改大小，拖中间移动，点“全图”恢复，完成回传裁剪后的 JPEG。
 */
public class CropActivity extends Activity {

    public static final String EXTRA_PATH = "path";

    private CropView cropView;
    private float density;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        density = getResources().getDisplayMetrics().density;

        String path = getIntent() == null ? null : getIntent().getStringExtra(EXTRA_PATH);
        Bitmap bmp = null;
        if (path != null) {
            BitmapFactory.Options o = new BitmapFactory.Options();
            o.inJustDecodeBounds = true;
            BitmapFactory.decodeFile(path, o);
            int sample = 1;
            int maxSide = Math.max(o.outWidth, o.outHeight);
            while (maxSide / sample > 2400) sample *= 2;
            BitmapFactory.Options o2 = new BitmapFactory.Options();
            o2.inSampleSize = sample;
            bmp = BitmapFactory.decodeFile(path, o2);
        }
        if (bmp == null) { finish(); return; }

        FrameLayout root = new FrameLayout(this);
        root.setBackgroundColor(Color.BLACK);

        cropView = new CropView(this, bmp);
        cropView.topInset = dp(92);
        cropView.bottomInset = dp(104);
        root.addView(cropView, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));

        LinearLayout top = new LinearLayout(this);
        top.setOrientation(LinearLayout.HORIZONTAL);
        top.setGravity(Gravity.CENTER_VERTICAL);
        top.setPadding(dp(14), dp(44), dp(14), dp(6));
        FrameLayout.LayoutParams topLp = new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        topLp.gravity = Gravity.TOP;

        TextView cancel = new TextView(this);
        cancel.setText("取消");
        cancel.setTextColor(Color.WHITE);
        cancel.setTextSize(16);
        cancel.setGravity(Gravity.CENTER);
        cancel.setOnClickListener(new View.OnClickListener() {
            public void onClick(View v) { finish(); }
        });
        top.addView(cancel, new LinearLayout.LayoutParams(dp(70), dp(44)));

        TextView tip = new TextView(this);
        tip.setText("拖动白点裁掉多余部分");
        tip.setTextColor(0xFFBDBDBD);
        tip.setTextSize(13);
        tip.setGravity(Gravity.CENTER);
        top.addView(tip, new LinearLayout.LayoutParams(0, dp(44), 1f));

        TextView full = new TextView(this);
        full.setText("全图");
        full.setTextColor(Color.WHITE);
        full.setTextSize(15);
        full.setGravity(Gravity.CENTER);
        full.setOnClickListener(new View.OnClickListener() {
            public void onClick(View v) { cropView.resetToFull(); }
        });
        top.addView(full, new LinearLayout.LayoutParams(dp(70), dp(44)));
        root.addView(top, topLp);

        TextView ok = new TextView(this);
        ok.setText("完成");
        ok.setTextColor(Color.WHITE);
        ok.setTextSize(17);
        ok.setGravity(Gravity.CENTER);
        ok.setBackgroundColor(0xFF2563EB);
        ok.setOnClickListener(new View.OnClickListener() {
            public void onClick(View v) { finishWithCrop(); }
        });
        FrameLayout.LayoutParams okLp = new FrameLayout.LayoutParams(dp(160), dp(48));
        okLp.gravity = Gravity.BOTTOM | Gravity.CENTER_HORIZONTAL;
        okLp.bottomMargin = dp(30);
        root.addView(ok, okLp);

        setContentView(root);
    }

    private void finishWithCrop() {
        Bitmap out = cropView.getCrop();
        if (out == null) { finish(); return; }
        try {
            java.io.File f = new java.io.File(getCacheDir(), "crop_out_" + System.currentTimeMillis() + ".jpg");
            java.io.FileOutputStream fos = new java.io.FileOutputStream(f);
            out.compress(Bitmap.CompressFormat.JPEG, 92, fos);
            fos.flush();
            fos.close();
            Intent i = new Intent();
            i.putExtra(EXTRA_PATH, f.getAbsolutePath());
            setResult(RESULT_OK, i);
        } catch (Exception ignored) { }
        finish();
    }

    private int dp(float v) { return Math.round(v * density); }

    /** 自绘裁剪视图 */
    private static class CropView extends View {

        private static final int NONE = 0, MOVE = 1, TL = 2, TR = 3, BL = 4, BR = 5;

        private final Bitmap bmp;
        private final Paint bmpPaint = new Paint(Paint.FILTER_BITMAP_FLAG);
        private final Paint dimPaint = new Paint();
        private final Paint borderPaint = new Paint();
        private final Paint handlePaint = new Paint();
        private final RectF imgRect = new RectF();
        private final RectF cropRect = new RectF();

        private int mode = NONE;
        private float lastX, lastY;
        private final float density;
        private boolean inited = false;

        int topInset = 0;
        int bottomInset = 0;

        CropView(android.content.Context c, Bitmap b) {
            super(c);
            bmp = b;
            density = c.getResources().getDisplayMetrics().density;
            dimPaint.setColor(0x8C000000);
            borderPaint.setStyle(Paint.Style.STROKE);
            borderPaint.setStrokeWidth(2f * density);
            borderPaint.setColor(0xFF6FA8FF);
            handlePaint.setColor(Color.WHITE);
            handlePaint.setAntiAlias(true);
            setFocusable(true);
        }

        @Override
        protected void onSizeChanged(int w, int h, int ow, int oh) {
            super.onSizeChanged(w, h, ow, oh);
            float areaL = 18 * density;
            float areaT = topInset;
            float areaW = w - areaL * 2;
            float areaH = h - topInset - bottomInset;
            if (areaW <= 0 || areaH <= 0) return;

            float k = Math.min(areaW / bmp.getWidth(), areaH / bmp.getHeight());
            float fw = bmp.getWidth() * k, fh = bmp.getHeight() * k;
            imgRect.set(areaL + (areaW - fw) / 2, areaT + (areaH - fh) / 2, areaL + (areaW - fw) / 2 + fw, areaT + (areaH - fh) / 2 + fh);

            if (!inited) {
                inited = true;
                float ix = imgRect.width() * 0.05f, iy = imgRect.height() * 0.05f;
                cropRect.set(imgRect.left + ix, imgRect.top + iy, imgRect.right - ix, imgRect.bottom - iy);
            } else {
                clampRect();
            }
            invalidate();
        }

        void resetToFull() {
            cropRect.set(imgRect);
            invalidate();
        }

        private void clampRect() {
            float min = 60 * density;
            if (cropRect.width() < min || cropRect.height() < min) {
                cropRect.set(imgRect.left + imgRect.width() * 0.05f, imgRect.top + imgRect.height() * 0.05f,
                        imgRect.right - imgRect.width() * 0.05f, imgRect.bottom - imgRect.height() * 0.05f);
            }
            float dx = 0, dy = 0;
            if (cropRect.left < imgRect.left) dx = imgRect.left - cropRect.left;
            if (cropRect.right > imgRect.right) dx = imgRect.right - cropRect.right;
            if (cropRect.top < imgRect.top) dy = imgRect.top - cropRect.top;
            if (cropRect.bottom > imgRect.bottom) dy = imgRect.bottom - cropRect.bottom;
            cropRect.offset(dx, dy);
        }

        @Override
        protected void onDraw(Canvas canvas) {
            canvas.drawColor(Color.BLACK);
            canvas.drawBitmap(bmp, null, imgRect, bmpPaint);
            canvas.drawRect(0, 0, getWidth(), getHeight(), dimPaint);
            canvas.save();
            canvas.clipRect(cropRect);
            canvas.drawBitmap(bmp, null, imgRect, bmpPaint);
            canvas.restore();
            canvas.drawRect(cropRect, borderPaint);

            float hs = 12 * density;
            float[] cx = {cropRect.left, cropRect.right, cropRect.left, cropRect.right};
            float[] cy = {cropRect.top, cropRect.top, cropRect.bottom, cropRect.bottom};
            for (int i = 0; i < 4; i++) {
                canvas.drawCircle(cx[i], cy[i], hs, handlePaint);
            }
        }

        @Override
        public boolean onTouchEvent(MotionEvent e) {
            float x = e.getX(), y = e.getY();
            switch (e.getActionMasked()) {
                case MotionEvent.ACTION_DOWN:
                    mode = pickMode(x, y);
                    lastX = x;
                    lastY = y;
                    return mode != NONE;
                case MotionEvent.ACTION_MOVE:
                    if (mode == NONE) return false;
                    float dx = x - lastX, dy = y - lastY;
                    lastX = x;
                    lastY = y;
                    apply(dx, dy);
                    invalidate();
                    return true;
                case MotionEvent.ACTION_UP:
                case MotionEvent.ACTION_CANCEL:
                    mode = NONE;
                    return true;
            }
            return super.onTouchEvent(e);
        }

        private int pickMode(float x, float y) {
            float t = 40 * density;
            if (near(x, y, cropRect.left, cropRect.top, t)) return TL;
            if (near(x, y, cropRect.right, cropRect.top, t)) return TR;
            if (near(x, y, cropRect.left, cropRect.bottom, t)) return BL;
            if (near(x, y, cropRect.right, cropRect.bottom, t)) return BR;
            if (cropRect.contains(x, y)) return MOVE;
            return NONE;
        }

        private boolean near(float x, float y, float px, float py, float t) {
            float ddx = x - px, ddy = y - py;
            return ddx * ddx + ddy * ddy <= t * t;
        }

        private void apply(float dx, float dy) {
            float min = 80 * density;
            if (mode == MOVE) {
                cropRect.offset(dx, dy);
                clampRect();
                return;
            }
            float l = cropRect.left, t = cropRect.top, r = cropRect.right, b = cropRect.bottom;
            if (mode == TL || mode == BL) l = Math.max(imgRect.left, Math.min(r - min, l + dx));
            if (mode == TR || mode == BR) r = Math.min(imgRect.right, Math.max(l + min, r + dx));
            if (mode == TL || mode == TR) t = Math.max(imgRect.top, Math.min(b - min, t + dy));
            if (mode == BL || mode == BR) b = Math.min(imgRect.bottom, Math.max(t + min, b + dy));
            cropRect.set(l, t, r, b);
        }

        Bitmap getCrop() {
            if (bmp == null || imgRect.width() <= 0) return bmp;
            float k = imgRect.width() / bmp.getWidth();
            int x = Math.round((cropRect.left - imgRect.left) / k);
            int y = Math.round((cropRect.top - imgRect.top) / k);
            int w = Math.round(cropRect.width() / k);
            int h = Math.round(cropRect.height() / k);
            x = Math.max(0, Math.min(bmp.getWidth() - 1, x));
            y = Math.max(0, Math.min(bmp.getHeight() - 1, y));
            w = Math.max(1, Math.min(bmp.getWidth() - x, w));
            h = Math.max(1, Math.min(bmp.getHeight() - y, h));
            try {
                return Bitmap.createBitmap(bmp, x, y, w, h);
            } catch (Exception e) {
                return bmp;
            }
        }
    }
}
