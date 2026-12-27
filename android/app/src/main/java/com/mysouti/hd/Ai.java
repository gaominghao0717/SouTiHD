package com.mysouti.hd;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.BufferedReader;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;

/**
 * 极简大模型调用，兼容 OpenAI 的 /chat/completions 协议。
 * 不依赖任何第三方库，用 HttpURLConnection 直接发。
 */
public class Ai {

    public interface Cb {
        void onOk(String text);
        void onFail(String message);
    }

    public static String endpoint(String base) {
        if (base == null) return "";
        String b = base.trim();
        while (b.endsWith("/")) b = b.substring(0, b.length() - 1);
        if (b.length() == 0) return "";
        if (b.endsWith("/chat/completions")) return b;
        return b + "/chat/completions";
    }

    /** 后台线程执行，回调仍是后台线程，调用方自己切主线程 */
    public static void call(final String base, final String key, final String model,
                            final JSONArray messages, final double temperature,
                            final int maxTokens, final Cb cb) {
        final String url = endpoint(base);
        if (url.length() == 0) { cb.onFail("还没填接口地址，去设置里填"); return; }

        new Thread(new Runnable() {
            public void run() {
                HttpURLConnection conn = null;
                try {
                    JSONObject body = new JSONObject();
                    body.put("model", model);
                    body.put("messages", messages);
                    body.put("temperature", temperature);
                    body.put("max_tokens", maxTokens);
                    byte[] data = body.toString().getBytes("UTF-8");

                    conn = (HttpURLConnection) new URL(url).openConnection();
                    conn.setRequestMethod("POST");
                    conn.setConnectTimeout(20000);
                    conn.setReadTimeout(90000);
                    conn.setDoOutput(true);
                    conn.setRequestProperty("Content-Type", "application/json; charset=utf-8");
                    if (key != null && key.trim().length() > 0) {
                        conn.setRequestProperty("Authorization", "Bearer " + key.trim());
                    }
                    conn.setRequestProperty("Accept", "application/json");

                    OutputStream os = conn.getOutputStream();
                    os.write(data);
                    os.flush();
                    os.close();

                    int code = conn.getResponseCode();
                    InputStream is = code >= 200 && code < 300 ? conn.getInputStream() : conn.getErrorStream();
                    String resp = readAll(is);

                    if (code < 200 || code >= 300) {
                        String msg = resp;
                        try {
                            JSONObject err = new JSONObject(resp);
                            JSONObject e = err.optJSONObject("error");
                            if (e != null) msg = e.optString("message", resp);
                        } catch (Exception ignored) { }
                        if (msg != null && msg.length() > 160) msg = msg.substring(0, 160) + "…";
                        cb.onFail("接口返回 " + code + "：" + msg);
                        return;
                    }

                    JSONObject j = new JSONObject(resp);
                    JSONArray choices = j.optJSONArray("choices");
                    if (choices == null || choices.length() == 0) { cb.onFail("接口没有返回内容"); return; }
                    JSONObject c0 = choices.optJSONObject(0);
                    JSONObject msgObj = c0 == null ? null : c0.optJSONObject("message");
                    String text = msgObj == null ? "" : msgObj.optString("content", "");
                    // 有些模型（glm-4.7-flash 思考模式）正文放在 reasoning_content 里
                    if ((text == null || text.trim().length() == 0) && msgObj != null) {
                        String rt = msgObj.optString("reasoning_content", "");
                        if (rt != null && rt.trim().length() > 0) text = rt;
                    }
                    if (text == null || text.trim().length() == 0) {
                        String fr = c0 == null ? "" : c0.optString("finish_reason", "");
                        cb.onFail(fr != null && fr.length() > 0 ? "模型返回空内容（finish_reason=" + fr + "）" : "模型返回了空内容");
                        return;
                    }
                    cb.onOk(text.trim());
                } catch (Exception e) {
                    String m = e.getMessage() == null ? e.getClass().getSimpleName() : e.getMessage();
                    cb.onFail(m);
                } finally {
                    if (conn != null) conn.disconnect();
                }
            }
        }).start();
    }

    static String readAll(InputStream is) throws Exception {
        if (is == null) return "";
        BufferedReader br = new BufferedReader(new InputStreamReader(is, "UTF-8"));
        StringBuilder sb = new StringBuilder();
        String line;
        while ((line = br.readLine()) != null) sb.append(line).append('\n');
        br.close();
        return sb.toString();
    }
}
