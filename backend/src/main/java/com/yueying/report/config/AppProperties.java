package com.yueying.report.config;

import lombok.Data;
import org.springframework.boot.context.properties.ConfigurationProperties;

@Data
@ConfigurationProperties(prefix = "app")
public class AppProperties {

    private String name = "阅影";
    private String subtitle = "医学影像报告智能生成系统";
    private String version = "1.0.0";
    private String githubUrl = "https://github.com/WSJ0912/radiology-report-agent";
    private Jwt jwt = new Jwt();
    private Ai ai = new Ai();

    @Data
    public static class Jwt {
        private String secret;
        private long expireHours = 12;
    }

    @Data
    public static class Ai {
        private String apiKey = "";
        private String baseUrl = "https://api.deepseek.com";
        private String model = "deepseek-flash";
        private int timeoutSeconds = 45;
    }
}
