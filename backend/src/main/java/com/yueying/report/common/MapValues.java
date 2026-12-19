package com.yueying.report.common;

import java.util.Map;

/**
 * MyBatis 返回的 Map 取值容错：兼容不同的数字类型与列名大小写。
 */
public final class MapValues {

    private MapValues() {
    }

    private static Object pick(Map<String, Object> map, String key) {
        if (map == null || key == null) {
            return null;
        }
        if (map.containsKey(key)) {
            return map.get(key);
        }
        for (Map.Entry<String, Object> e : map.entrySet()) {
            if (e.getKey() != null && e.getKey().equalsIgnoreCase(key)) {
                return e.getValue();
            }
        }
        return null;
    }

    public static long longVal(Map<String, Object> map, String key) {
        Object v = pick(map, key);
        if (v == null) {
            return 0L;
        }
        if (v instanceof Number n) {
            return n.longValue();
        }
        try {
            return Long.parseLong(String.valueOf(v));
        } catch (Exception e) {
            return 0L;
        }
    }

    public static double doubleVal(Map<String, Object> map, String key) {
        Object v = pick(map, key);
        if (v == null) {
            return 0D;
        }
        if (v instanceof Number n) {
            return n.doubleValue();
        }
        try {
            return Double.parseDouble(String.valueOf(v));
        } catch (Exception e) {
            return 0D;
        }
    }

    public static String str(Map<String, Object> map, String key) {
        Object v = pick(map, key);
        return v == null ? null : String.valueOf(v);
    }
}
