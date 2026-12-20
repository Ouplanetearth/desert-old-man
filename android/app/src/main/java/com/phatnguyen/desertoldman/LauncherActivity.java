package com.phatnguyen.desertoldman;

import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.content.Intent;
import android.graphics.Color;
import android.graphics.Typeface;
import android.os.Bundle;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

import androidx.appcompat.app.AppCompatActivity;

import java.io.BufferedReader;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStreamReader;
import java.io.PrintWriter;
import java.io.StringWriter;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;

public class LauncherActivity extends AppCompatActivity {
    public static final String CRASH_FILE = "dom_crash.txt";

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        installCrashHandler(this);
        super.onCreate(savedInstanceState);

        String existingCrash = readExistingCrash(this);
        if (existingCrash != null && !existingCrash.trim().isEmpty()) {
            showCrashScreen(existingCrash);
            return;
        }

        try {
            System.loadLibrary("c++_shared");
            System.loadLibrary("desert_old_man");
        } catch (Throwable t) {
            String msg = formatThrowable("NATIVE LOAD ERROR (UnsatisfiedLinkError / dlopen)", t);
            writeCrash(this, msg);
            showCrashScreen(msg);
            return;
        }

        Intent intent = new Intent(this, MainActivity.class);
        intent.addFlags(Intent.FLAG_ACTIVITY_NO_ANIMATION);
        startActivity(intent);
        finish();
    }

    public static void installCrashHandler(final Context ctx) {
        final Context appCtx = ctx.getApplicationContext();
        final Thread.UncaughtExceptionHandler prev = Thread.getDefaultUncaughtExceptionHandler();
        Thread.setDefaultUncaughtExceptionHandler((thread, throwable) -> {
            try {
                String msg = formatThrowable(
                    "JAVA UNCAUGHT EXCEPTION on thread [" + thread.getName() + "]",
                    throwable
                );
                writeCrash(appCtx, msg);
            } catch (Throwable ignored) {
            }
            if (prev != null) {
                prev.uncaughtException(thread, throwable);
            }
        });
    }

    public static String formatThrowable(String header, Throwable t) {
        StringWriter sw = new StringWriter();
        PrintWriter pw = new PrintWriter(sw);
        pw.println("=== Desert Old Man v0.5.3-beta-rust ===");
        pw.println(header);
        pw.println("toString: " + t.toString());
        if (t.getCause() != null) {
            pw.println("cause: " + t.getCause().toString());
        }
        pw.println("--- stack trace ---");
        t.printStackTrace(pw);
        pw.flush();
        return sw.toString();
    }

    private static List<File> crashCandidates(Context ctx) {
        List<File> files = new ArrayList<>();
        File internal = ctx.getFilesDir();
        if (internal != null) {
            files.add(new File(internal, CRASH_FILE));
        }
        File ext = ctx.getExternalFilesDir(null);
        if (ext != null) {
            files.add(new File(ext, CRASH_FILE));
        }
        files.add(new File("/sdcard/Download/" + CRASH_FILE));
        return files;
    }

    public static void writeCrash(Context ctx, String content) {
        byte[] bytes = content.getBytes(StandardCharsets.UTF_8);
        for (File f : crashCandidates(ctx)) {
            try {
                File parent = f.getParentFile();
                if (parent != null && !parent.exists()) {
                    parent.mkdirs();
                }
                try (FileOutputStream fos = new FileOutputStream(f, false)) {
                    fos.write(bytes);
                    fos.flush();
                }
            } catch (Throwable ignored) {
            }
        }
    }

    private static String readExistingCrash(Context ctx) {
        for (File f : crashCandidates(ctx)) {
            try {
                if (f.exists() && f.isFile() && f.length() > 0 && f.canRead()) {
                    StringBuilder sb = new StringBuilder();
                    try (BufferedReader br = new BufferedReader(
                        new InputStreamReader(new FileInputStream(f), StandardCharsets.UTF_8)
                    )) {
                        String line;
                        while ((line = br.readLine()) != null) {
                            sb.append(line).append('\n');
                        }
                    }
                    if (sb.length() > 0) {
                        return "[File: " + f.getAbsolutePath() + "]\n\n" + sb.toString();
                    }
                }
            } catch (Throwable ignored) {
            }
        }
        return null;
    }

    private static void deleteAllCrashes(Context ctx) {
        for (File f : crashCandidates(ctx)) {
            try {
                if (f.exists()) {
                    f.delete();
                }
            } catch (Throwable ignored) {
            }
        }
    }

    private void showCrashScreen(final String errorText) {
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Color.BLACK);
        root.setPadding(32, 32, 32, 32);

        TextView title = new TextView(this);
        title.setText("Desert Old Man — BÁO LỖI KHỞI ĐỘNG (v0.5.3-beta-rust)");
        title.setTextColor(Color.parseColor("#FFCC66"));
        title.setTextSize(16);
        title.setTypeface(Typeface.DEFAULT_BOLD);
        title.setPadding(0, 0, 0, 16);
        root.addView(title);

        LinearLayout btnRow = new LinearLayout(this);
        btnRow.setOrientation(LinearLayout.HORIZONTAL);
        btnRow.setGravity(Gravity.START);
        btnRow.setPadding(0, 0, 0, 16);

        Button copyBtn = new Button(this);
        copyBtn.setText("COPY LỖI");
        copyBtn.setOnClickListener(v -> {
            ClipboardManager cm = (ClipboardManager) getSystemService(Context.CLIPBOARD_SERVICE);
            if (cm != null) {
                cm.setPrimaryClip(ClipData.newPlainText("DOM Crash Log", errorText));
                Toast.makeText(this, "Đã copy toàn bộ log lỗi!", Toast.LENGTH_SHORT).show();
            }
        });
        btnRow.addView(copyBtn);

        LinearLayout.LayoutParams retryParams = new LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.WRAP_CONTENT,
            ViewGroup.LayoutParams.WRAP_CONTENT
        );
        retryParams.leftMargin = 24;
        Button retryBtn = new Button(this);
        retryBtn.setText("XÓA & MỞ LẠI");
        retryBtn.setOnClickListener(v -> {
            deleteAllCrashes(this);
            Intent i = new Intent(this, LauncherActivity.class);
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK);
            startActivity(i);
            finish();
        });
        btnRow.addView(retryBtn, retryParams);

        root.addView(btnRow);

        ScrollView scroll = new ScrollView(this);
        LinearLayout.LayoutParams scrollParams = new LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            0,
            1.0f
        );
        TextView logView = new TextView(this);
        logView.setText(errorText);
        logView.setTextColor(Color.WHITE);
        logView.setTextSize(12);
        logView.setTypeface(Typeface.MONOSPACE);
        logView.setTextIsSelectable(true);
        scroll.addView(logView);
        root.addView(scroll, scrollParams);

        setContentView(root);
    }
}
