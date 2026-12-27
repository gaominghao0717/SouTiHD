package com.mysouti.hd;

import android.content.Context;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;

/**
 * 题库与本地检索。
 * 示例题库放在 assets/bank.json，用户导入的题放在 files/user_bank.json。
 */
public class Bank {

    public static class Item {
        public String q, a, e, sub;
        public String n; // 归一化题干
        Item(String q, String a, String e, String sub) {
            this.q = q;
            this.a = a == null ? "" : a;
            this.e = e == null ? "" : e;
            this.sub = sub == null || sub.length() == 0 ? "其他" : sub;
        }
    }

    public static class Hit {
        public int idx;
        public double score;
        Hit(int i, double s) { idx = i; score = s; }
    }

    public final ArrayList<Item> items = new ArrayList<Item>();
    public final ArrayList<Item> imported = new ArrayList<Item>();
    private int demoCount = 0;

    private final HashMap<String, ArrayList<Integer>> inv = new HashMap<String, ArrayList<Integer>>();
    private final HashMap<String, Double> idf = new HashMap<String, Double>();

    public int demoSize() { return demoCount; }

    public void load(Context ctx) {
        items.clear();
        imported.clear();
        demoCount = 0;

        // 示例题库
        try {
            InputStream is = ctx.getAssets().open("bank.json");
            String txt = readAll(is);
            JSONArray arr = new JSONArray(txt);
            for (int i = 0; i < arr.length(); i++) {
                JSONObject o = arr.optJSONObject(i);
                if (o == null) continue;
                Item it = new Item(o.optString("q"), o.optString("a"), o.optString("e"), o.optString("sub"));
                if (it.q.length() == 0) continue;
                items.add(it);
                demoCount++;
            }
        } catch (Exception ignored) { }

        // 用户导入
        File f = new File(ctx.getFilesDir(), "user_bank.json");
        if (f.exists()) {
            try {
                String txt = readAll(new FileInputStream(f));
                JSONArray arr = new JSONArray(txt);
                for (int i = 0; i < arr.length(); i++) {
                    JSONObject o = arr.optJSONObject(i);
                    if (o == null) continue;
                    Item it = new Item(o.optString("q"), o.optString("a"), o.optString("e"), o.optString("sub"));
                    if (it.q.length() == 0) continue;
                    imported.add(it);
                    items.add(it);
                }
            } catch (Exception ignored) { }
        }
        rebuildIndex();
    }

    public void saveImported(Context ctx) {
        try {
            JSONArray arr = new JSONArray();
            for (Item it : imported) {
                JSONObject o = new JSONObject();
                o.put("q", it.q);
                o.put("a", it.a);
                o.put("e", it.e);
                o.put("sub", it.sub);
                arr.put(o);
            }
            FileOutputStream fos = new FileOutputStream(new File(ctx.getFilesDir(), "user_bank.json"));
            fos.write(arr.toString().getBytes("UTF-8"));
            fos.close();
        } catch (Exception ignored) { }
    }

    public void rebuildIndex() {
        inv.clear();
        idf.clear();
        for (int i = 0; i < items.size(); i++) {
            Item it = items.get(i);
            it.n = norm(it.q);
            List<String> ts = toks(it.q + " " + it.sub);
            for (String t : ts) {
                ArrayList<Integer> p = inv.get(t);
                if (p == null) { p = new ArrayList<Integer>(); inv.put(t, p); }
                p.add(i);
            }
        }
        int n = items.size();
        for (String t : inv.keySet()) {
            int df = inv.get(t).size();
            idf.put(t, Math.log(1.0 + (double) n / (double) df) + 1.0);
        }
    }

    public List<Hit> search(String query) {
        ArrayList<Hit> empty = new ArrayList<Hit>();
        List<String> qt = toks(query);
        if (qt.isEmpty()) return empty;
        String qn = norm(query);
        if (qn.length() == 0) return empty;

        HashMap<Integer, Double> sc = new HashMap<Integer, Double>();
        double denom = 0;
        for (String t : qt) {
            Double iv = idf.get(t);
            double w = iv == null ? 0.55 : iv.doubleValue();
            denom += w;
            ArrayList<Integer> p = inv.get(t);
            if (p == null) continue;
            for (int k = 0; k < p.size(); k++) {
                int idx = p.get(k);
                Double cur = sc.get(idx);
                sc.put(idx, (cur == null ? 0.0 : cur.doubleValue()) + w);
            }
        }
        if (denom <= 0) return empty;

        ArrayList<Hit> all = new ArrayList<Hit>();
        for (Integer idx : sc.keySet()) {
            double s = sc.get(idx) / denom;
            Item it = items.get(idx);
            if (it.n != null && qn.length() > 0) {
                if (it.n.contains(qn) || qn.contains(it.n)) s += 0.3;
            }
            if (s > 1.0) s = 1.0;
            all.add(new Hit(idx, s));
        }
        java.util.Collections.sort(all, new java.util.Comparator<Hit>() {
            public int compare(Hit a, Hit b) { return Double.compare(b.score, a.score); }
        });

        ArrayList<Hit> out = new ArrayList<Hit>();
        double best = all.isEmpty() ? 0 : all.get(0).score;
        double cutoff = Math.max(0.2, best * 0.5);
        for (int i = 0; i < all.size() && out.size() < 6; i++) {
            if (all.get(i).score >= cutoff) out.add(all.get(i));
        }
        return out;
    }

    // ===== 文本处理 =====

    public static String norm(String s) {
        if (s == null) return "";
        String t = s.toLowerCase(Locale.ROOT);
        StringBuilder sb = new StringBuilder(t.length());
        for (int i = 0; i < t.length(); i++) {
            char c = t.charAt(i);
            char r = c;
            if (c == '\u3000' || Character.isWhitespace(c)) continue;
            if (c == '＋') r = '+';
            else if (c == '－' || c == '—' || c == '–') r = '-';
            else if (c == '×' || c == '＊' || c == '✕') r = '*';
            else if (c == '÷' || c == '／') r = '/';
            else if (c == '＝') r = '=';
            else if (c == '％') r = '%';
            else if ("，。、；：？！“”‘’（）《》〈〉【】「」…·,;:?!'\"()[]<>".indexOf(c) >= 0) continue;
            sb.append(r);
        }
        return sb.toString();
    }

    public static List<String> toks(String s) {
        String n = norm(s);
        LinkedHashSet<String> out = new LinkedHashSet<String>();
        StringBuilder cjk = new StringBuilder();
        StringBuilder asc = new StringBuilder();
        for (int i = 0; i < n.length(); i++) {
            char c = n.charAt(i);
            if (c >= '\u4e00' && c <= '\u9fa5') {
                if (asc.length() > 0) { out.add(asc.toString()); asc.setLength(0); }
                cjk.append(c);
            } else if ((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '.') {
                if (cjk.length() > 0) { addCjk(out, cjk.toString()); cjk.setLength(0); }
                asc.append(c);
            } else {
                if (cjk.length() > 0) { addCjk(out, cjk.toString()); cjk.setLength(0); }
                if (asc.length() > 0) { out.add(asc.toString()); asc.setLength(0); }
            }
        }
        if (cjk.length() > 0) addCjk(out, cjk.toString());
        if (asc.length() > 0) out.add(asc.toString());
        return new ArrayList<String>(out);
    }

    private static void addCjk(LinkedHashSet<String> out, String run) {
        if (run.length() == 1) { out.add(run); return; }
        for (int i = 0; i < run.length() - 1; i++) out.add(run.substring(i, i + 2));
    }

    /** 题干去数字指纹，用于变式题判断 */
    public static String stripDigits(String s) {
        return norm(s).replaceAll("\\d+(\\.\\d+)?", "#");
    }

    public static String digitsOf(String s) {
        String[] m = norm(s).split("[^0-9.]+");
        ArrayList<String> list = new ArrayList<String>();
        for (String x : m) if (x.length() > 0) list.add(x);
        java.util.Collections.sort(list);
        StringBuilder sb = new StringBuilder();
        for (String x : list) { if (sb.length() > 0) sb.append(","); sb.append(x); }
        return sb.toString();
    }

    static String readAll(InputStream is) throws Exception {
        ByteArrayOutputStream bos = new ByteArrayOutputStream();
        byte[] buf = new byte[8192];
        int r;
        while ((r = is.read(buf)) > 0) bos.write(buf, 0, r);
        is.close();
        return new String(bos.toByteArray(), "UTF-8");
    }
}
