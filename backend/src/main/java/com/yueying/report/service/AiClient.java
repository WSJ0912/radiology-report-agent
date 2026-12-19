package com.yueying.report.service;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.yueying.report.config.AppProperties;
import lombok.RequiredArgsConstructor;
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
 * API Key 只从环境变量 AI_API_KEY 注入，不落盘、不写日志。
 */
@Component
@RequiredArgsConstructor
public class AiClient {

    private final AppProperties props;
    private final ObjectMapper objectMapper;
    private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(10)).build();

    public boolean isConfigured() {
        String key = props.getAi().getApiKey();
        return key != null && !key.isBlank();
    }

    public String model() {
        String m = props.getAi().getModel();
        return m == null || m.isBlank() ? "deepseek-flash" : m.trim();
    }

    public String baseUrl() {
        String u = props.getAi().getBaseUrl();
        if (u == null || u.isBlank()) {
            return "https://api.deepseek.com";
        }
        u = u.trim();
        while (u.endsWith("/")) {
            u = u.substring(0, u.length() - 1);
        }
        return u;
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

    public AiResponse chat(String systemPrompt, String userPrompt) throws Exception {
        if (!isConfigured()) {
            throw new IllegalStateException("未配置 AI_API_KEY");
        }
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("model", model());
        body.put("temperature", 0.2);
        body.put("stream", false);
        body.put("response_format", Map.of("type", "json_object"));
        body.put("messages", List.of(
                Map.of("role", "system", "content", systemPrompt),
                Map.of("role", "user", "content", userPrompt)
        ));

        long start = System.nanoTime();
        HttpRequest request = HttpRequest.newBuilder(URI.create(baseUrl() + "/chat/completions"))
                .timeout(Duration.ofSeconds(Math.max(10, props.getAi().getTimeoutSeconds())))
                .header("Content-Type", "application/json")
                .header("Authorization", "Bearer " + props.getAi().getApiKey().trim())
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

    public record AiResponse(String content, long latencyMs, Integer promptTokens, Integer completionTokens) {
    }
}
