package com.yueying.report.service;

import com.yueying.report.common.AuthContext;
import com.yueying.report.common.BusinessException;
import com.yueying.report.dto.Requests;
import com.yueying.report.entity.AiSetting;
import com.yueying.report.mapper.AiSettingMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.net.URI;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * AI 运行时设置：读取（密钥脱敏）、保存并立即生效、测试连接。
 * 密钥只在服务端内部使用：接口只返回掩码，不写日志、不放进任何响应。
 */
@Service
@RequiredArgsConstructor
public class AiConfigService {

    private final AiClient aiClient;
    private final AiSettingMapper aiSettingMapper;
    private final AuditService auditService;

    public Map<String, Object> config() {
        AiSetting s = aiSettingMapper.find();
        AiClient.Runtime rt = aiClient.runtime();
        boolean savedKey = s != null && s.getApiKey() != null && !s.getApiKey().isBlank();
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("configured", rt.configured());
        m.put("provider", aiClient.provider());
        m.put("baseUrl", rt.baseUrl());
        m.put("model", rt.model());
        m.put("reasoningEffort", rt.reasoningEffort());
        m.put("thinkingEnabled", rt.thinkingEnabled());
        m.put("apiKeyMasked", rt.configured() ? AiClient.maskKey(rt.apiKey()) : null);
        m.put("keySource", rt.keySource());
        m.put("keyPresent", rt.configured());
        m.put("savedKey", savedKey);
        m.put("availableModels", modelOptions());
        m.put("effortOptions", effortOptions());
        m.put("updatedAt", s == null ? null : s.getUpdatedAt());
        m.put("updatedByName", s == null ? null : s.getUpdatedByName());
        return m;
    }

    public Map<String, Object> update(Requests.AiConfigRequest req) {
        if (req == null) {
            throw BusinessException.badRequest("请求体不能为空");
        }
        AiClient.Runtime cur = aiClient.runtime();
        AiSetting existing = aiSettingMapper.find();
        String baseUrl = cur.baseUrl();
        String model = cur.model();
        String effort = cur.reasoningEffort();
        String savedKey = existing == null ? null : existing.getApiKey();
        boolean keyChanged = false;
        boolean keyCleared = false;

        if (req.getBaseUrl() != null && !req.getBaseUrl().isBlank()) {
            baseUrl = validateBaseUrl(req.getBaseUrl());
        }
        if (req.getModel() != null) {
            model = validateModel(req.getModel());
        }
        if (req.getReasoningEffort() != null) {
            effort = validateEffort(req.getReasoningEffort());
        }
        if (Boolean.TRUE.equals(req.getClearApiKey())) {
            if (savedKey != null && !savedKey.isBlank()) {
                keyCleared = true;
            }
            savedKey = null;
        } else if (req.getApiKey() != null && !req.getApiKey().isBlank()) {
            savedKey = validateApiKey(req.getApiKey());
            keyChanged = true;
        }

        AiSetting next = new AiSetting();
        next.setId(1);
        next.setBaseUrl(baseUrl);
        next.setModel(model);
        next.setReasoningEffort(effort);
        next.setApiKey(savedKey);
        next.setUpdatedBy(AuthContext.userId());
        aiSettingMapper.upsert(next);

        String keyState = keyChanged ? "已更新" : (keyCleared ? "已清除" : "未修改");
        auditService.logCurrent("AI_CONFIG_UPDATE", "ai_setting", 1L,
                "更新 AI 模型设置：model=" + model + "，思考强度=" + effort + "，接口地址=" + baseUrl + "，API Key=" + keyState);
        return config();
    }

    /** 用表单里的草稿值（未保存也可）测试连接；测试不写数据库、不计入 ai_invocation。 */
    public Map<String, Object> test(Requests.AiConfigRequest req) {
        AiClient.Runtime cur = aiClient.runtime();
        String baseUrl = cur.baseUrl();
        String model = cur.model();
        String effort = cur.reasoningEffort();
        String apiKey = cur.apiKey();
        if (req != null) {
            if (req.getBaseUrl() != null && !req.getBaseUrl().isBlank()) {
                baseUrl = validateBaseUrl(req.getBaseUrl());
            }
            if (req.getModel() != null && !req.getModel().isBlank()) {
                model = validateModel(req.getModel());
            }
            if (req.getReasoningEffort() != null && !req.getReasoningEffort().isBlank()) {
                effort = validateEffort(req.getReasoningEffort());
            }
            if (Boolean.TRUE.equals(req.getClearApiKey())) {
                apiKey = "";
            } else if (req.getApiKey() != null && !req.getApiKey().isBlank()) {
                apiKey = validateApiKey(req.getApiKey());
            }
        }

        Map<String, Object> out = new LinkedHashMap<>();
        out.put("success", false);
        out.put("model", model);
        out.put("reasoningEffort", effort);
        out.put("latencyMs", 0);
        if (apiKey == null || apiKey.isBlank()) {
            out.put("message", "未配置 API Key，请先填写或通过环境变量 AI_API_KEY 提供");
            return out;
        }

        long start = System.nanoTime();
        try {
            AiClient.Runtime trial = new AiClient.Runtime(baseUrl, model, effort, apiKey, "TEST");
            AiClient.AiResponse resp = aiClient.chat(trial,
                    "你是接口连接测试助手。请只输出一个 JSON 对象：{\"status\":\"OK\"}。",
                    "连接测试，请返回状态即可。");
            out.put("success", true);
            out.put("latencyMs", resp.latencyMs());
            out.put("message", "连接成功，模型 " + model + " 已响应（" + resp.latencyMs() + " ms）");
            String reply = resp.content() == null ? "" : resp.content().replaceAll("\\s+", " ").trim();
            if (reply.length() > 120) {
                reply = reply.substring(0, 120);
            }
            out.put("reply", reply);
        } catch (Exception e) {
            out.put("latencyMs", Math.max(0, (System.nanoTime() - start) / 1_000_000));
            out.put("message", "连接失败：" + humanError(e));
        }
        return out;
    }

    private String validateModel(String raw) {
        String v = raw == null ? "" : raw.trim();
        if (v.isEmpty()) {
            throw BusinessException.badRequest("模型名称不能为空");
        }
        if (v.length() > 80) {
            throw BusinessException.badRequest("模型名称不能超过 80 个字符");
        }
        if (!v.matches("[A-Za-z0-9._:/-]+")) {
            throw BusinessException.badRequest("模型名称只能包含字母、数字及 . _ : / -");
        }
        return v;
    }

    private String validateEffort(String raw) {
        String v = raw == null ? "" : raw.trim().toLowerCase();
        if (!AiClient.isValidEffort(v)) {
            throw BusinessException.badRequest("思考强度只能是 off、low、high 或 max");
        }
        return v;
    }

    private String validateApiKey(String raw) {
        String v = raw == null ? "" : raw.trim();
        if (v.isEmpty()) {
            throw BusinessException.badRequest("API Key 不能为空");
        }
        if (v.length() < 8 || v.length() > 255) {
            throw BusinessException.badRequest("API Key 长度应在 8–255 个字符之间");
        }
        if (v.chars().anyMatch(Character::isWhitespace)) {
            throw BusinessException.badRequest("API Key 不能包含空白字符");
        }
        return v;
    }

    private String validateBaseUrl(String raw) {
        String v = AiClient.normalizeBaseUrl(raw);
        if (v.endsWith("/chat/completions")) {
            v = v.substring(0, v.length() - "/chat/completions".length());
        }
        if (v.isEmpty()) {
            throw BusinessException.badRequest("接口地址不能为空");
        }
        if (v.length() > 255) {
            throw BusinessException.badRequest("接口地址不能超过 255 个字符");
        }
        if (!v.startsWith("http://") && !v.startsWith("https://")) {
            throw BusinessException.badRequest("接口地址必须以 http:// 或 https:// 开头");
        }
        try {
            URI uri = URI.create(v);
            if (uri.getHost() == null || uri.getHost().isBlank()) {
                throw BusinessException.badRequest("接口地址格式不正确");
            }
        } catch (IllegalArgumentException e) {
            throw BusinessException.badRequest("接口地址格式不正确");
        }
        return v;
    }

    private List<Map<String, Object>> modelOptions() {
        List<Map<String, Object>> list = new ArrayList<>();
        list.add(option("deepseek-flash", "deepseek-flash", "默认 · 日常报告书写，响应较快"));
        list.add(option("deepseek-v4-pro", "deepseek-v4-pro", "更强推理 · 适合复杂病例"));
        return list;
    }

    private List<Map<String, Object>> effortOptions() {
        List<Map<String, Object>> list = new ArrayList<>();
        list.add(option("off", "关闭思考", "不启用思考模式，响应最快"));
        list.add(option("low", "低", "轻量思考，适合常规报告"));
        list.add(option("high", "高", "默认推荐，质量与速度均衡"));
        list.add(option("max", "最大", "更充分的推理，适合复杂病例，耗时更长"));
        return list;
    }

    private Map<String, Object> option(String value, String label, String hint) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("value", value);
        m.put("label", label);
        m.put("hint", hint);
        return m;
    }

    private String humanError(Exception e) {
        String msg = e.getMessage();
        if (msg == null || msg.isBlank()) {
            msg = e.getClass().getSimpleName();
        }
        if (msg.length() > 300) {
            msg = msg.substring(0, 300);
        }
        return msg;
    }
}
