package com.yueying.report.service;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.yueying.report.config.AppProperties;
import com.yueying.report.entity.AiSetting;
import com.yueying.report.mapper.AiSettingMapper;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * 大模型调用客户端。兼容 OpenAI Chat Completions 协议（默认 DeepSeek）。
 * 模型、思考强度与 API Key 支持两种来源：页面「模型与推理设置」写入数据库的 ai_setting，
 * 或者由环境变量 AI_API_KEY / AI_BASE_URL / AI_MODEL 注入（数据库值优先）。
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class AiClient {

    public static final List<String> EFFORT_VALUES = List.of("off", "low", "high", "max");

    private final AppProperties props;
    private final ObjectMapper objectMapper;
    private final AiSettingMapper aiSettingMapper;
    private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(10)).build();

    public Runtime runtime() {
        AiSetting s = null;
        try {
            s = aiSettingMapper.find();
        } catch (Exception e) {
            log.warn("读取 ai_setting 失败，回退到环境变量配置：{}", e.getMessage());
        }
        String baseUrl = normalizeBaseUrl(firstNonBlank(s == null ? null : s.getBaseUrl(),
                props.getAi().getBaseUrl(), "https://api.deepseek.com"));
        String model = firstNonBlank(s == null ? null : s.getModel(), props.getAi().getModel(), "deepseek-flash").trim();
        String effort = normalizeEffort(s == null ? null : s.getReasoningEffort());
        String dbKey = s == null ? null : s.getApiKey();
        String envKey = props.getAi().getApiKey();
        String apiKey;
        String source;
        if (dbKey != null && !dbKey.isBlank()) {
            apiKey = dbKey.trim();
            source = "DB";
        } else if (envKey != null && !envKey.isBlank()) {
            apiKey = envKey.trim();
            source = "ENV";
        } else {
            apiKey = "";
            source = "NONE";
        }
        return new Runtime(baseUrl, model, effort, apiKey, source);
    }

    public boolean isConfigured() {
        return runtime().configured();
    }

    public String model() {
        return runtime().model();
    }

    public String baseUrl() {
        return runtime().baseUrl();
    }

    public String reasoningEffort() {
        return runtime().reasoningEffort();
    }

    public String provider() {
        String b = baseUrl().toLowerCase();
        if (b.contains("deepseek")) {
            return "DeepSeek";
        }
        if (b.contains("openai")) {
            return "OpenAI";
        }
        return "OpenAI 兼容接口";
    }

    public String apiKeyMasked() {
        Runtime r = runtime();
        return maskKey(r.apiKey());
    }

    public static String maskKey(String key) {
        if (key == null || key.isBlank()) {
            return null;
        }
        String k = key.trim();
        if (k.length() <= 8) {
            return "••••••••";
        }
        return k.substring(0, 3) + "••••••••" + k.substring(k.length() - 4);
    }

    public static boolean isValidEffort(String value) {
        return value != null && EFFORT_VALUES.contains(value.trim().toLowerCase());
    }

    public static String normalizeEffort(String value) {
        if (value == null || value.isBlank()) {
            return "high";
        }
        String v = value.trim().toLowerCase();
        return switch (v) {
            case "off", "low", "high", "max" -> v;
            case "minimal" -> "low";
            case "medium", "xhigh" -> "high";
            case "ultra" -> "max";
            default -> "high";
        };
    }

    public static String normalizeBaseUrl(String raw) {
        String url = raw == null ? "" : raw.trim();
        while (url.endsWith("/")) {
            url = url.substring(0, url.length() - 1);
        }
        return url;
    }

    public AiResponse chat(String systemPrompt, String userPrompt) throws Exception {
        Runtime rt = runtime();
        if (!rt.configured()) {
            throw new IllegalStateException("未配置 AI_API_KEY");
        }
        return chat(rt, systemPrompt, userPrompt);
    }

    /** 使用指定运行时配置发起一次 Chat Completions 调用（设置面板的「测试连接」也复用它）。 */
    public AiResponse chat(Runtime rt, String systemPrompt, String userPrompt) throws Exception {
        if (rt == null || !rt.configured()) {
            throw new IllegalStateException("未配置 AI_API_KEY");
        }
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("model", rt.model());
        body.put("stream", false);
        body.put("response_format", Map.of("type", "json_object"));
        body.put("thinking", Map.of("type", rt.thinkingEnabled() ? "enabled" : "disabled"));
        if (rt.thinkingEnabled()) {
            body.put("reasoning_effort", rt.reasoningEffort());
        } else {
            body.put("temperature", 0.2);
        }
        body.put("messages", List.of(
                Map.of("role", "system", "content", systemPrompt),
                Map.of("role", "user", "content", userPrompt)
        ));

        long start = System.nanoTime();
        HttpRequest request = HttpRequest.newBuilder(URI.create(rt.baseUrl() + "/chat/completions"))
                .timeout(Duration.ofSeconds(Math.max(10, props.getAi().getTimeoutSeconds())))
                .header("Content-Type", "application/json")
                .header("Authorization", "Bearer " + rt.apiKey())
                .POST(HttpRequest.BodyPublishers.ofString(objectMapper.writeValueAsString(body), StandardCharsets.UTF_8))
                .build();
        HttpResponse<String> response;
        try {
            response = http.send(request, HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new IllegalStateException("模型请求被中断");
        }
        long latencyMs = Math.max(0, (System.nanoTime() - start) / 1_000_000);

        if (response.statusCode() < 200 || response.statusCode() >= 300) {
            String detail = "";
            try {
                JsonNode err = objectMapper.readTree(response.body());
                detail = err.path("error").path("message").asText("");
            } catch (Exception ignored) {
            }
            if (detail == null || detail.isBlank()) {
                detail = response.body() == null ? "" : response.body();
            }
            if (detail.length() > 200) {
                detail = detail.substring(0, 200);
            }
            throw new IllegalStateException("模型接口返回 HTTP " + response.statusCode() + (detail.isBlank() ? "" : "：" + detail));
        }

        JsonNode root = objectMapper.readTree(response.body());
        JsonNode choice = root.path("choices").path(0);
        String content = choice.path("message").path("content").asText("");
        if (content == null || content.isBlank()) {
            throw new IllegalStateException("模型返回内容为空");
        }
        JsonNode usage = root.path("usage");
        Integer promptTokens = usage.path("prompt_tokens").isNumber() ? usage.path("prompt_tokens").asInt() : null;
        Integer completionTokens = usage.path("completion_tokens").isNumber() ? usage.path("completion_tokens").asInt() : null;
        return new AiResponse(content, latencyMs, promptTokens, completionTokens);
    }

    private static String firstNonBlank(String... values) {
        if (values == null) {
            return "";
        }
        for (String v : values) {
            if (v != null && !v.isBlank()) {
                return v.trim();
            }
        }
        return "";
    }

    public record Runtime(String baseUrl, String model, String reasoningEffort, String apiKey, String keySource) {
        public boolean configured() {
            return apiKey != null && !apiKey.isBlank();
        }

        public boolean thinkingEnabled() {
            return !"off".equals(reasoningEffort);
        }
    }

    public record AiResponse(String content, long latencyMs, Integer promptTokens, Integer completionTokens) {
    }
}
