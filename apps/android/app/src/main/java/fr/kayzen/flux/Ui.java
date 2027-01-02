package fr.kayzen.flux;

import android.content.Context;
import android.content.res.ColorStateList;
import android.content.res.Configuration;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.Drawable;
import android.graphics.drawable.GradientDrawable;
import android.graphics.drawable.RippleDrawable;
import android.util.TypedValue;
import android.view.Gravity;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;

/** Charte KAYZEN : terracotta pour l'action, marine pour les titres, Outfit et Plus Jakarta Sans. */
final class Ui {
    private static final float PILL = 100;
    static final int ORANGE = Color.parseColor("#B7481F");
    static final int NAVY = Color.parseColor("#1F3B61");
    private static final int LIGHT = Color.parseColor("#F3F6FA");
    private static Typeface titleFont;
    private static Typeface buttonFont;
    private static Typeface boldFont;
    private static Typeface textFont;

    final Context ctx;
    final boolean dark;
    final int bg;
    final int card;
    final int text;
    final int muted;
    final int error;
    final int border;
    /** Contour des champs et des boutons : il doit se voir (3:1). */
    final int line;

    Ui(Context ctx) {
        this.ctx = ctx;
        int mode = ctx.getResources().getConfiguration().uiMode & Configuration.UI_MODE_NIGHT_MASK;
        dark = mode == Configuration.UI_MODE_NIGHT_YES;
        bg = dark ? Color.parseColor("#0B1220") : Color.parseColor("#F2F5F7");
        card = dark ? Color.parseColor("#121B2D") : Color.WHITE;
        text = dark ? LIGHT : NAVY;
        muted = dark ? Color.parseColor("#A9B4C2") : Color.parseColor("#586474");
        border = dark ? Color.parseColor("#2B3B58") : Color.parseColor("#E0E5EB");
        error = Color.parseColor(dark ? "#FF8A7D" : "#B81E1E");
        line = Color.parseColor("#7D8CA1");
        if (textFont == null) {
            titleFont = Typeface.createFromAsset(ctx.getAssets(), "fonts/outfit_extrabold.ttf");
            buttonFont = Typeface.createFromAsset(ctx.getAssets(), "fonts/outfit_semibold.ttf");
            boldFont = Typeface.createFromAsset(ctx.getAssets(), "fonts/plusjakartasans_bold.ttf");
            textFont = Typeface.createFromAsset(ctx.getAssets(), "fonts/plusjakartasans_regular.ttf");
        }
    }

    int dp(float v) {
        return Math.round(TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, v, ctx.getResources().getDisplayMetrics()));
    }

    GradientDrawable rounded(int color, int strokeColor, float radiusDp) {
        GradientDrawable d = new GradientDrawable();
        d.setColor(color);
        d.setCornerRadius(dp(radiusDp));
        if (strokeColor != 0) d.setStroke(dp(1), strokeColor);
        return d;
    }

    LinearLayout card() {
        LinearLayout l = new LinearLayout(ctx);
        l.setOrientation(LinearLayout.VERTICAL);
        l.setBackground(rounded(card, border, 16));
        l.setPadding(dp(16), dp(16), dp(16), dp(16));
        l.setElevation(dp(1));
        return l;
    }

    LinearLayout.LayoutParams block(int topDp) {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(topDp);
        return lp;
    }

    TextView label(String s, float sp, boolean bold, int color) {
        TextView t = new TextView(ctx);
        t.setText(s);
        t.setTextSize(TypedValue.COMPLEX_UNIT_SP, sp);
        t.setTextColor(color);
        t.setTypeface(bold ? boldFont : textFont);
        return t;
    }

    TextView title(String s, float sp) {
        TextView t = label(s, sp, true, text);
        t.setTypeface(titleFont);
        return t;
    }

    Typeface textFont() {
        return textFont;
    }

    /** Fond en pilule qui réagit au toucher. */
    private Drawable pressable(int fill, int stroke) {
        ColorStateList wave = ColorStateList.valueOf(fill == 0 ? 0x337D8CA1 : 0x40FFFFFF);
        return new RippleDrawable(wave, rounded(fill, stroke, PILL), rounded(Color.WHITE, 0, PILL));
    }

    /** Une seule action en terracotta à la fois : celle de l'étape en cours. */
    void emphasize(Button b, boolean main) {
        b.setTextColor(main ? Color.WHITE : text);
        b.setBackground(main ? pressable(ORANGE, 0) : pressable(0, line));
        b.setPadding(dp(18), dp(8), dp(18), dp(8));
    }

    private Button button(String s, float sp, int height, boolean main) {
        Button b = new Button(ctx);
        b.setText(s);
        b.setAllCaps(false);
        b.setTextSize(TypedValue.COMPLEX_UNIT_SP, sp);
        b.setTypeface(buttonFont);
        b.setStateListAnimator(null);
        b.setMinHeight(dp(height));
        b.setMinimumHeight(dp(height));
        b.setGravity(Gravity.CENTER);
        emphasize(b, main);
        return b;
    }

    Button primary(String s) {
        return button(s, 16, 52, true);
    }

    Button secondary(String s) {
        return button(s, 16, 52, false);
    }
}
