package com.yueying.report;

import org.mybatis.spring.annotation.MapperScan;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import com.yueying.report.config.AppProperties;

import java.util.TimeZone;

@SpringBootApplication
@MapperScan("com.yueying.report.mapper")
@EnableConfigurationProperties(AppProperties.class)
public class YueyingReportApplication {

    public static void main(String[] args) {
        TimeZone.setDefault(TimeZone.getTimeZone("Asia/Shanghai"));
        SpringApplication.run(YueyingReportApplication.class, args);
    }
}
