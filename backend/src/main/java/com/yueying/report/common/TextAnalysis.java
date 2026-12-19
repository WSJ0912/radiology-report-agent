package com.yueying.report.common;

import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * 医学文本的轻量规则分析，供规则质控与本地演示引擎共用。
 */
public final class TextAnalysis {

    private TextAnalysis() {
    }

    private static final String[] LESION_WORDS = {
            "结节", "磨玻璃", "囊肿", "肿块", "占位", "积液", "扩张", "狭窄", "突出", "膨出",
            "骨折", "梗死", "腔隙", "出血", "钙化", "斑块", "增粗", "肿大", "增大", "增宽",
            "低密度", "高信号", "异常信号", "异常密度", "纤维灶", "炎症", "肺气肿", "撕裂",
            "变性", "压缩", "水肿", "结石", "息肉", "增厚", "龛影", "充盈缺损", "肿大淋巴结"
    };

    private static final String[] NEGATIONS = {"未见", "未发现", "未显示", "无明显", "没有", "未见明显", "未提示"};

    private static final Pattern MEASURE_PATTERN = Pattern.compile("(\\d+(?:\\.\\d+)?)\\s*(?:mm|cm|毫米|厘米)", Pattern.CASE_INSENSITIVE);
    private static final Pattern PAIR_PATTERN = Pattern.compile("(\\d+(?:\\.\\d+)?)\\s*[×xX*]\\s*(\\d+(?:\\.\\d+)?)\\s*(mm|cm|毫米|厘米)?", Pattern.CASE_INSENSITIVE);

    /**
     * 判断文本中是否存在未否定的阳性征象词。
     */
    public static boolean hasPositiveFinding(String text) {
        if (text == null || text.isBlank()) {
            return false;
        }
        String[] clauses = text.split("[，,。；;\\n\\r]+");
        for (String clause : clauses) {
            String c = clause.trim();
            if (c.isEmpty()) {
                continue;
            }
            boolean negated = false;
            for (String n : NEGATIONS) {
                if (c.contains(n)) {
                    negated = true;
                    break;
                }
            }
            if (negated) {
                continue;
            }
            for (String w : LESION_WORDS) {
                if (c.contains(w)) {
                    return true;
                }
            }
        }
        return false;
    }

    public static boolean hasMeasurement(String text) {
        if (text == null || text.isBlank()) {
            return false;
        }
        return MEASURE_PATTERN.matcher(text).find() || PAIR_PATTERN.matcher(text).find();
    }

    /**
     * 取文本中第一个测量值并换算成毫米；无测量值时返回 null。
     */
    public static Double extractFirstMeasurementMm(String text) {
        if (text == null || text.isBlank()) {
            return null;
        }
        Matcher pair = PAIR_PATTERN.matcher(text);
        if (pair.find()) {
            double v = Double.parseDouble(pair.group(1));
            String unit = pair.group(3);
            return normalizeToMm(v, unit);
        }
        Matcher m = MEASURE_PATTERN.matcher(text);
        if (m.find()) {
            double v = Double.parseDouble(m.group(1));
            String unit = m.group(0).replaceAll("[0-9.\\s]", "");
            return normalizeToMm(v, unit);
        }
        return null;
    }

    private static double normalizeToMm(double v, String unit) {
        if (unit != null) {
            String u = unit.toLowerCase();
            if (u.equals("cm") || u.equals("厘米")) {
                return Math.round(v * 10 * 10.0) / 10.0;
            }
        }
        return v;
    }

    public static String preview(String text, int maxLen) {
        if (text == null) {
            return "";
        }
        String t = text.replaceAll("\\s+", " ").trim();
        if (t.length() <= maxLen) {
            return t;
        }
        return t.substring(0, maxLen) + "…";
    }
}
