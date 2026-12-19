-- ============================================================
-- 阅影 · 医学影像报告智能生成系统
-- 00_database.sql — 创建数据库与应用账号（MySQL 8.0+，需 root 执行）
-- 用法：mysql -u root -p < sql/00_database.sql
-- ============================================================

CREATE DATABASE IF NOT EXISTS med_report
  DEFAULT CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;

CREATE USER IF NOT EXISTS 'medreport_app'@'%' IDENTIFIED BY 'MedReport@2026';
GRANT ALL PRIVILEGES ON med_report.* TO 'medreport_app'@'%';
FLUSH PRIVILEGES;
