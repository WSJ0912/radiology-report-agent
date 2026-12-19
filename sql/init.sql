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

-- ============================================================
-- 阅影 · 医学影像报告智能生成系统
-- 01_schema.sql — 业务表结构（MySQL 8.0+）
-- 用法：先由管理员执行 00_database.sql 建库与账号，再执行本文件：
--   mysql -u medreport_app -p med_report < sql/01_schema.sql
-- 注意：本脚本会 DROP 并重建全部业务表，请勿在生产数据上执行。
-- ============================================================

USE med_report;

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

DROP TABLE IF EXISTS ai_setting;
DROP TABLE IF EXISTS audit_log;
DROP TABLE IF EXISTS ai_invocation;
DROP TABLE IF EXISTS comparison_record;
DROP TABLE IF EXISTS qc_record;
DROP TABLE IF EXISTS report_version;
DROP TABLE IF EXISTS report;
DROP TABLE IF EXISTS study;
DROP TABLE IF EXISTS report_template;
DROP TABLE IF EXISTS patient;
DROP TABLE IF EXISTS sys_user;

SET FOREIGN_KEY_CHECKS = 1;

-- 1. 系统用户
CREATE TABLE sys_user (
  id            BIGINT       NOT NULL AUTO_INCREMENT COMMENT '用户主键',
  username      VARCHAR(50)  NOT NULL COMMENT '登录账号',
  password_hash VARCHAR(100) NOT NULL COMMENT 'BCrypt 密码摘要',
  real_name     VARCHAR(50)  NOT NULL COMMENT '真实姓名',
  role          VARCHAR(20)  NOT NULL COMMENT 'ADMIN/REVIEWER/DOCTOR',
  title         VARCHAR(50)  DEFAULT NULL COMMENT '职称',
  department    VARCHAR(80)  DEFAULT NULL COMMENT '科室',
  phone         VARCHAR(20)  DEFAULT NULL COMMENT '联系电话',
  status        TINYINT      NOT NULL DEFAULT 1 COMMENT '1 启用 / 0 停用',
  last_login_at DATETIME     DEFAULT NULL COMMENT '最近登录时间',
  created_at    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uk_user_username (username),
  KEY idx_user_role (role),
  CONSTRAINT chk_user_role CHECK (role IN ('ADMIN','REVIEWER','DOCTOR'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='系统用户';

-- 2. 患者
CREATE TABLE patient (
  id              BIGINT       NOT NULL AUTO_INCREMENT COMMENT '患者主键',
  patient_no      VARCHAR(30)  NOT NULL COMMENT '患者编号（院内唯一）',
  name            VARCHAR(50)  NOT NULL COMMENT '姓名',
  gender          VARCHAR(10)  NOT NULL COMMENT '性别：男 / 女',
  birth_date      DATE         DEFAULT NULL COMMENT '出生日期',
  phone           VARCHAR(20)  DEFAULT NULL COMMENT '联系电话',
  allergy_history VARCHAR(255) DEFAULT NULL COMMENT '过敏史',
  created_at      DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at      DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uk_patient_no (patient_no),
  KEY idx_patient_name (name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='患者基本信息';

-- 3. 报告模板
CREATE TABLE report_template (
  id                       BIGINT       NOT NULL AUTO_INCREMENT,
  name                     VARCHAR(100) NOT NULL COMMENT '模板名称',
  modality                 VARCHAR(10)  NOT NULL COMMENT 'CT/MR/DR/US',
  body_part                VARCHAR(30)  NOT NULL COMMENT '检查部位',
  exam_item                VARCHAR(100) DEFAULT NULL COMMENT '适用检查项目',
  description              VARCHAR(500) DEFAULT NULL COMMENT '模板说明',
  findings_template        TEXT         NOT NULL COMMENT '影像所见模板',
  impression_template      TEXT         NOT NULL COMMENT '诊断意见模板',
  recommendation_template  TEXT         NOT NULL COMMENT '建议模板',
  is_active                TINYINT      NOT NULL DEFAULT 1 COMMENT '是否启用',
  use_count                INT          NOT NULL DEFAULT 0 COMMENT '使用次数',
  created_by               BIGINT       DEFAULT NULL,
  created_at               DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at               DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_template_modality (modality),
  KEY idx_template_body_part (body_part),
  CONSTRAINT fk_template_creator FOREIGN KEY (created_by) REFERENCES sys_user(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='结构化报告模板';

-- 4. 检查（影像检查申请/登记）
CREATE TABLE study (
  id                 BIGINT       NOT NULL AUTO_INCREMENT COMMENT '检查主键',
  accession_no       VARCHAR(30)  NOT NULL COMMENT '检查号（院内唯一）',
  patient_id         BIGINT       NOT NULL COMMENT '患者',
  modality           VARCHAR(10)  NOT NULL COMMENT '检查模态：CT/MR/DR/US',
  body_part          VARCHAR(30)  NOT NULL COMMENT '检查部位',
  exam_item          VARCHAR(100) NOT NULL COMMENT '检查项目',
  clinical_history   VARCHAR(1000) DEFAULT NULL COMMENT '临床病史',
  input_findings     TEXT         DEFAULT NULL COMMENT '申请单/技师所填检查所见',
  indication         VARCHAR(500) DEFAULT NULL COMMENT '检查目的 / 申请说明',
  exam_date          DATETIME     NOT NULL COMMENT '检查时间',
  room               VARCHAR(50)  DEFAULT NULL COMMENT '检查机房',
  device             VARCHAR(80)  DEFAULT NULL COMMENT '检查设备',
  urgent             TINYINT      NOT NULL DEFAULT 0 COMMENT '是否加急',
  status             VARCHAR(20)  NOT NULL DEFAULT 'WAITING' COMMENT 'WAITING/DRAFT/SUBMITTED/APPROVED/REJECTED',
  assigned_doctor_id BIGINT       DEFAULT NULL COMMENT '负责书写医师',
  created_at         DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at         DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uk_study_accession (accession_no),
  KEY idx_study_patient (patient_id),
  KEY idx_study_status (status),
  KEY idx_study_exam_date (exam_date),
  KEY idx_study_doctor (assigned_doctor_id),
  KEY idx_study_modality (modality),
  CONSTRAINT fk_study_patient FOREIGN KEY (patient_id) REFERENCES patient(id) ON DELETE RESTRICT,
  CONSTRAINT fk_study_doctor FOREIGN KEY (assigned_doctor_id) REFERENCES sys_user(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='医学影像检查';

-- 5. 报告
CREATE TABLE report (
  id              BIGINT       NOT NULL AUTO_INCREMENT COMMENT '报告主键',
  study_id        BIGINT       NOT NULL COMMENT '所属检查，一对一',
  doctor_id       BIGINT       DEFAULT NULL COMMENT '书写医师',
  reviewer_id     BIGINT       DEFAULT NULL COMMENT '审核医师',
  status          VARCHAR(20)  NOT NULL DEFAULT 'DRAFT' COMMENT 'DRAFT/SUBMITTED/APPROVED/REJECTED',
  findings        TEXT         DEFAULT NULL COMMENT '影像所见',
  impression      TEXT         DEFAULT NULL COMMENT '诊断意见',
  recommendation  TEXT         DEFAULT NULL COMMENT '建议',
  ai_generated    TINYINT      NOT NULL DEFAULT 0 COMMENT '是否曾使用 AI 辅助',
  ai_confidence   DOUBLE       DEFAULT NULL COMMENT 'AI 置信度 0-100',
  ai_evidence     TEXT         DEFAULT NULL COMMENT 'AI 依据 JSON 数组',
  ai_template_id  BIGINT       DEFAULT NULL COMMENT '参考模板',
  qc_score        INT          DEFAULT NULL COMMENT '最近一次质控分数',
  qc_level        VARCHAR(10)  DEFAULT NULL COMMENT 'PASS/WARN/FAIL',
  qc_summary      VARCHAR(500) DEFAULT NULL COMMENT '最近一次质控结论',
  review_comment  VARCHAR(1000) DEFAULT NULL COMMENT '审核意见',
  submitted_at    DATETIME     DEFAULT NULL COMMENT '提交审核时间',
  reviewed_at     DATETIME     DEFAULT NULL COMMENT '审核完成时间',
  current_version INT          NOT NULL DEFAULT 1 COMMENT '当前版本号',
  created_at      DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at      DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uk_report_study (study_id),
  KEY idx_report_status (status),
  KEY idx_report_doctor (doctor_id),
  KEY idx_report_reviewer (reviewer_id),
  KEY idx_report_submitted (submitted_at),
  CONSTRAINT fk_report_study FOREIGN KEY (study_id) REFERENCES study(id) ON DELETE CASCADE,
  CONSTRAINT fk_report_doctor FOREIGN KEY (doctor_id) REFERENCES sys_user(id) ON DELETE SET NULL,
  CONSTRAINT fk_report_reviewer FOREIGN KEY (reviewer_id) REFERENCES sys_user(id) ON DELETE SET NULL,
  CONSTRAINT fk_report_template FOREIGN KEY (ai_template_id) REFERENCES report_template(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='影像诊断报告';

-- 6. 报告版本（每次保存/恢复都留痕）
CREATE TABLE report_version (
  id            BIGINT       NOT NULL AUTO_INCREMENT,
  report_id     BIGINT       NOT NULL,
  version_no    INT          NOT NULL COMMENT '版本号，从 1 递增',
  findings      TEXT         DEFAULT NULL,
  impression    TEXT         DEFAULT NULL,
  recommendation TEXT        DEFAULT NULL,
  change_source VARCHAR(20)  NOT NULL DEFAULT 'MANUAL' COMMENT 'INITIAL/AI/MANUAL/RESTORE',
  change_note   VARCHAR(255) DEFAULT NULL,
  created_by    BIGINT       DEFAULT NULL,
  created_at    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uk_version_report_no (report_id, version_no),
  KEY idx_version_report (report_id, created_at),
  CONSTRAINT fk_version_report FOREIGN KEY (report_id) REFERENCES report(id) ON DELETE CASCADE,
  CONSTRAINT fk_version_creator FOREIGN KEY (created_by) REFERENCES sys_user(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='报告历史版本';

-- 7. 质控记录
CREATE TABLE qc_record (
  id          BIGINT       NOT NULL AUTO_INCREMENT,
  report_id   BIGINT       NOT NULL,
  score       INT          NOT NULL COMMENT '0-100',
  level       VARCHAR(10)  NOT NULL COMMENT 'PASS/WARN/FAIL',
  summary     VARCHAR(500) NOT NULL,
  issues_json TEXT         NOT NULL COMMENT '问题清单 JSON 数组',
  engine      VARCHAR(30)  NOT NULL DEFAULT 'RULE_V1',
  model       VARCHAR(50)  DEFAULT NULL,
  created_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_qc_report (report_id, created_at),
  KEY idx_qc_level (level),
  CONSTRAINT fk_qc_report FOREIGN KEY (report_id) REFERENCES report(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='报告规则质控记录';

-- 8. 前后对比记录
CREATE TABLE comparison_record (
  id              BIGINT        NOT NULL AUTO_INCREMENT,
  study_id        BIGINT        NOT NULL COMMENT '当前检查',
  report_id       BIGINT        DEFAULT NULL COMMENT '当前报告（如有）',
  prior_study_id  BIGINT        NOT NULL COMMENT '既往对照检查',
  prior_exam_date DATETIME      DEFAULT NULL,
  summary         VARCHAR(1000) NOT NULL,
  changes_json    TEXT          NOT NULL COMMENT '结构化变化 JSON',
  engine          VARCHAR(30)   DEFAULT NULL COMMENT 'DEEPSEEK / DEMO',
  created_by      BIGINT        DEFAULT NULL,
  created_at      DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_comparison_study (study_id, created_at),
  CONSTRAINT fk_comparison_study FOREIGN KEY (study_id) REFERENCES study(id) ON DELETE CASCADE,
  CONSTRAINT fk_comparison_report FOREIGN KEY (report_id) REFERENCES report(id) ON DELETE SET NULL,
  CONSTRAINT fk_comparison_prior FOREIGN KEY (prior_study_id) REFERENCES study(id) ON DELETE CASCADE,
  CONSTRAINT fk_comparison_creator FOREIGN KEY (created_by) REFERENCES sys_user(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='前后影像报告对比';

-- 9. AI 调用记录
CREATE TABLE ai_invocation (
  id              BIGINT       NOT NULL AUTO_INCREMENT,
  study_id        BIGINT       DEFAULT NULL,
  report_id       BIGINT       DEFAULT NULL,
  invocation_type VARCHAR(30)  NOT NULL COMMENT 'REPORT_GENERATE / COMPARISON',
  engine          VARCHAR(20)  NOT NULL COMMENT 'DEEPSEEK / DEMO',
  model           VARCHAR(80)  DEFAULT NULL,
  success         TINYINT      NOT NULL DEFAULT 1,
  latency_ms      INT          NOT NULL DEFAULT 0,
  prompt_tokens   INT          DEFAULT NULL,
  completion_tokens INT        DEFAULT NULL,
  error_message   VARCHAR(500) DEFAULT NULL,
  created_by      BIGINT       DEFAULT NULL,
  created_at      DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_ai_created (created_at),
  KEY idx_ai_study (study_id),
  KEY idx_ai_type (invocation_type),
  CONSTRAINT fk_ai_study FOREIGN KEY (study_id) REFERENCES study(id) ON DELETE SET NULL,
  CONSTRAINT fk_ai_report FOREIGN KEY (report_id) REFERENCES report(id) ON DELETE SET NULL,
  CONSTRAINT fk_ai_creator FOREIGN KEY (created_by) REFERENCES sys_user(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='大模型/演示引擎调用审计';

-- 10. 操作审计日志
CREATE TABLE audit_log (
  id          BIGINT       NOT NULL AUTO_INCREMENT,
  user_id     BIGINT       DEFAULT NULL,
  username    VARCHAR(50)  DEFAULT NULL,
  real_name   VARCHAR(50)  DEFAULT NULL,
  action      VARCHAR(40)  NOT NULL COMMENT '操作类型',
  target_type VARCHAR(40)  DEFAULT NULL,
  target_id   BIGINT       DEFAULT NULL,
  detail      VARCHAR(500) DEFAULT NULL,
  ip          VARCHAR(64)  DEFAULT NULL,
  created_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_audit_created (created_at),
  KEY idx_audit_action (action),
  KEY idx_audit_user (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='关键操作审计日志';

-- 11. AI 运行时设置（单例配置；API Key 只保存在本地数据库，不对外回显）
CREATE TABLE ai_setting (
  id               TINYINT      NOT NULL COMMENT '固定为 1（单例配置）',
  base_url         VARCHAR(255) NOT NULL DEFAULT 'https://api.deepseek.com' COMMENT 'OpenAI 兼容接口根地址',
  model            VARCHAR(80)  NOT NULL DEFAULT 'deepseek-flash' COMMENT '模型名称',
  reasoning_effort VARCHAR(10)  NOT NULL DEFAULT 'high' COMMENT 'off/low/high/max',
  api_key          VARCHAR(255) DEFAULT NULL COMMENT '模型 API Key（仅本地数据库保存，不对外返回）',
  updated_by       BIGINT       DEFAULT NULL COMMENT '最近修改人',
  updated_at       DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  CONSTRAINT chk_ai_effort CHECK (reasoning_effort IN ('off','low','high','max')),
  CONSTRAINT fk_ai_setting_updater FOREIGN KEY (updated_by) REFERENCES sys_user (id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='AI 模型运行时设置（单例）';

-- ============================================================
-- 阅影 · 医学影像报告智能生成系统
-- 02_seed.sql — 演示种子数据（MySQL 8.0+）
-- 说明：演示用虚构数据；日期均以 NOW()/CURDATE() 为基准动态计算，可重复执行。
-- 执行：mysql --default-character-set=utf8mb4 -u medreport_app -p med_report < sql/02_seed.sql
-- 执行前请先执行 sql/01_schema.sql 重建表结构。
-- ============================================================

USE med_report;
SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

-- 清空全部业务表，保证脚本可重复执行（按外键安全顺序）
TRUNCATE TABLE ai_setting;
TRUNCATE TABLE audit_log;
TRUNCATE TABLE ai_invocation;
TRUNCATE TABLE comparison_record;
TRUNCATE TABLE qc_record;
TRUNCATE TABLE report_version;
TRUNCATE TABLE report;
TRUNCATE TABLE study;
TRUNCATE TABLE report_template;
TRUNCATE TABLE patient;
TRUNCATE TABLE sys_user;

-- 重置自增起始值
ALTER TABLE sys_user AUTO_INCREMENT = 1;
ALTER TABLE patient AUTO_INCREMENT = 1;
ALTER TABLE report_template AUTO_INCREMENT = 1;
ALTER TABLE study AUTO_INCREMENT = 1;
ALTER TABLE report AUTO_INCREMENT = 1;
ALTER TABLE report_version AUTO_INCREMENT = 1;
ALTER TABLE qc_record AUTO_INCREMENT = 1;
ALTER TABLE comparison_record AUTO_INCREMENT = 1;
ALTER TABLE ai_invocation AUTO_INCREMENT = 1;
ALTER TABLE audit_log AUTO_INCREMENT = 1;

SET FOREIGN_KEY_CHECKS = 1;

-- ------------------------------------------------------------
-- 1. 系统用户（4 个；password_hash 为对应明文口令的 BCrypt 摘要）
-- ------------------------------------------------------------
INSERT INTO sys_user (id, username, password_hash, real_name, role, title, department, phone, status, last_login_at, created_at, updated_at) VALUES
  (1, 'admin', '$2b$12$Id0f8356ZsjkUCt0qEfUM.N/01oaPxKrctr/.IwdFgvVAdDgFPole', '王明远', 'ADMIN', '系统管理员', '信息科', '13800010001', 1, DATE_SUB(NOW(), INTERVAL 1 HOUR), DATE_SUB(NOW(), INTERVAL 14 DAY), DATE_SUB(NOW(), INTERVAL 14 DAY)),
  (2, 'shenml', '$2b$12$zbi8rbwdvK60JeaDHtidJu0POuRVp6ucaflhMiXqJrnK4i5U0wt.G', '沈明澜', 'REVIEWER', '主任医师', '放射科', '13800010002', 1, DATE_SUB(NOW(), INTERVAL 2 HOUR), DATE_SUB(NOW(), INTERVAL 13 DAY), DATE_SUB(NOW(), INTERVAL 13 DAY)),
  (3, 'linzy', '$2b$12$9jBDLJ.RIA57RwTymT2DveMmcTgr2RqzgGsx/aogqZ43sqKRuXSWW', '林知远', 'DOCTOR', '主治医师', '放射科', '13800010003', 1, DATE_SUB(NOW(), INTERVAL 3 HOUR), DATE_SUB(NOW(), INTERVAL 12 DAY), DATE_SUB(NOW(), INTERVAL 12 DAY)),
  (4, 'zhouya', '$2b$12$9jBDLJ.RIA57RwTymT2DveMmcTgr2RqzgGsx/aogqZ43sqKRuXSWW', '周予安', 'DOCTOR', '住院医师', '放射科', '13800010004', 1, DATE_SUB(NOW(), INTERVAL 4 HOUR), DATE_SUB(NOW(), INTERVAL 11 DAY), DATE_SUB(NOW(), INTERVAL 11 DAY));

-- AI 运行时默认设置：不写入任何真实 API Key；Key 可通过页面「模型与推理设置」导入，或由环境变量 AI_API_KEY 注入。
INSERT INTO ai_setting (id, base_url, model, reasoning_effort, api_key, updated_by, updated_at) VALUES
  (1, 'https://api.deepseek.com', 'deepseek-flash', 'high', NULL, 1, DATE_SUB(NOW(), INTERVAL 14 DAY));

-- ------------------------------------------------------------
-- 2. 患者（29 人，患者编号 P20260001–P20260029；出生日期为固定历史日期）
-- ------------------------------------------------------------
INSERT INTO patient (id, patient_no, name, gender, birth_date, phone, allergy_history, created_at, updated_at) VALUES
  (1, 'P20260001', '陈建国', '男', '1955-03-12', '13910000137', '青霉素过敏', DATE_SUB(NOW(), INTERVAL 120 DAY), DATE_SUB(NOW(), INTERVAL 120 DAY)),
  (2, 'P20260002', '李秀兰', '女', '1962-07-08', '13910000274', '花粉过敏', DATE_SUB(NOW(), INTERVAL 118 DAY), DATE_SUB(NOW(), INTERVAL 118 DAY)),
  (3, 'P20260003', '王志强', '男', '1972-11-20', '13910000411', NULL, DATE_SUB(NOW(), INTERVAL 115 DAY), DATE_SUB(NOW(), INTERVAL 115 DAY)),
  (4, 'P20260004', '张敏', '女', '1981-05-16', '13910000548', '磺胺类过敏', DATE_SUB(NOW(), INTERVAL 112 DAY), DATE_SUB(NOW(), INTERVAL 112 DAY)),
  (5, 'P20260005', '刘洋', '男', '1990-09-03', '13910000685', NULL, DATE_SUB(NOW(), INTERVAL 110 DAY), DATE_SUB(NOW(), INTERVAL 110 DAY)),
  (6, 'P20260006', '周文斌', '男', '1968-01-25', '13910000822', '青霉素过敏', DATE_SUB(NOW(), INTERVAL 108 DAY), DATE_SUB(NOW(), INTERVAL 108 DAY)),
  (7, 'P20260007', '吴静', '女', '1979-06-14', '13910000959', NULL, DATE_SUB(NOW(), INTERVAL 106 DAY), DATE_SUB(NOW(), INTERVAL 106 DAY)),
  (8, 'P20260008', '徐海峰', '男', '1975-12-02', '13910001096', '花粉过敏', DATE_SUB(NOW(), INTERVAL 104 DAY), DATE_SUB(NOW(), INTERVAL 104 DAY)),
  (9, 'P20260009', '孙玉梅', '女', '1966-04-19', '13910001233', '磺胺类过敏', DATE_SUB(NOW(), INTERVAL 102 DAY), DATE_SUB(NOW(), INTERVAL 102 DAY)),
  (10, 'P20260010', '马俊', '男', '1984-08-27', '13910001370', NULL, DATE_SUB(NOW(), INTERVAL 100 DAY), DATE_SUB(NOW(), INTERVAL 100 DAY)),
  (11, 'P20260011', '朱红', '女', '1970-10-05', '13910001507', '青霉素过敏', DATE_SUB(NOW(), INTERVAL 98 DAY), DATE_SUB(NOW(), INTERVAL 98 DAY)),
  (12, 'P20260012', '胡国华', '男', '1958-02-18', '13910001644', NULL, DATE_SUB(NOW(), INTERVAL 96 DAY), DATE_SUB(NOW(), INTERVAL 96 DAY)),
  (13, 'P20260013', '郭晓燕', '女', '1988-03-30', '13910001781', '花粉过敏', DATE_SUB(NOW(), INTERVAL 94 DAY), DATE_SUB(NOW(), INTERVAL 94 DAY)),
  (14, 'P20260014', '何志明', '男', '1963-09-11', '13910001918', NULL, DATE_SUB(NOW(), INTERVAL 92 DAY), DATE_SUB(NOW(), INTERVAL 92 DAY)),
  (15, 'P20260015', '高雪', '女', '1952-05-23', '13910002055', '青霉素过敏', DATE_SUB(NOW(), INTERVAL 90 DAY), DATE_SUB(NOW(), INTERVAL 90 DAY)),
  (16, 'P20260016', '林秀英', '女', '1948-11-08', '13910002192', '磺胺类过敏', DATE_SUB(NOW(), INTERVAL 88 DAY), DATE_SUB(NOW(), INTERVAL 88 DAY)),
  (17, 'P20260017', '罗斌', '男', '1969-07-17', '13910002329', NULL, DATE_SUB(NOW(), INTERVAL 86 DAY), DATE_SUB(NOW(), INTERVAL 86 DAY)),
  (18, 'P20260018', '梁小红', '女', '1977-01-29', '13910002466', NULL, DATE_SUB(NOW(), INTERVAL 84 DAY), DATE_SUB(NOW(), INTERVAL 84 DAY)),
  (19, 'P20260019', '宋建军', '男', '1956-12-14', '13910002603', '青霉素过敏', DATE_SUB(NOW(), INTERVAL 82 DAY), DATE_SUB(NOW(), INTERVAL 82 DAY)),
  (20, 'P20260020', '谢婷', '女', '1986-02-06', '13910002740', NULL, DATE_SUB(NOW(), INTERVAL 80 DAY), DATE_SUB(NOW(), INTERVAL 80 DAY)),
  (21, 'P20260021', '唐志远', '男', '1974-04-21', '13910002877', '花粉过敏', DATE_SUB(NOW(), INTERVAL 78 DAY), DATE_SUB(NOW(), INTERVAL 78 DAY)),
  (22, 'P20260022', '韩雪梅', '女', '1982-10-10', '13910003014', NULL, DATE_SUB(NOW(), INTERVAL 76 DAY), DATE_SUB(NOW(), INTERVAL 76 DAY)),
  (23, 'P20260023', '曹磊', '男', '1989-12-01', '13910003151', NULL, DATE_SUB(NOW(), INTERVAL 74 DAY), DATE_SUB(NOW(), INTERVAL 74 DAY)),
  (24, 'P20260024', '赵丽华', '女', '1959-08-15', '13910003288', '青霉素过敏', DATE_SUB(NOW(), INTERVAL 72 DAY), DATE_SUB(NOW(), INTERVAL 72 DAY)),
  (25, 'P20260025', '方丽娜', '女', '1981-09-27', '13910003425', NULL, DATE_SUB(NOW(), INTERVAL 70 DAY), DATE_SUB(NOW(), INTERVAL 70 DAY)),
  (26, 'P20260026', '郑海涛', '男', '1978-03-19', '13910003562', NULL, DATE_SUB(NOW(), INTERVAL 68 DAY), DATE_SUB(NOW(), INTERVAL 68 DAY)),
  (27, 'P20260027', '刘桂芳', '女', '1964-06-03', '13910003699', '磺胺类过敏', DATE_SUB(NOW(), INTERVAL 66 DAY), DATE_SUB(NOW(), INTERVAL 66 DAY)),
  (28, 'P20260028', '沈国平', '男', '1961-11-26', '13910003836', NULL, DATE_SUB(NOW(), INTERVAL 64 DAY), DATE_SUB(NOW(), INTERVAL 64 DAY)),
  (29, 'P20260029', '黄雅琪', '女', '1991-01-13', '13910003973', '花粉过敏', DATE_SUB(NOW(), INTERVAL 62 DAY), DATE_SUB(NOW(), INTERVAL 62 DAY));

-- ------------------------------------------------------------
-- 3. 报告模板（8 个，均由主任医师沈明澜创建；use_count 为累计套用次数）
-- ------------------------------------------------------------
INSERT INTO report_template (id, name, modality, body_part, exam_item, description, findings_template, impression_template, recommendation_template, is_active, use_count, created_by, created_at, updated_at) VALUES
  (1, '胸部CT平扫模板', 'CT', '胸部', '胸部CT平扫（肺窗+纵隔窗）', '适用于肺部结节、炎症、占位等胸部CT平扫报告的快速书写。', '双侧胸廓对称，气管居中。双肺纹理【增多/清晰】，【左/右】肺【上/下】叶见【磨玻璃/实性】结节，大小约【长×宽】mm，边界【清/欠清】，密度【均匀/欠均匀】，平均CT值约【-xxx】HU，未见明显实性成分及血管穿行。余双肺野未见明确实质性病变。纵隔居中，未见明显肿大淋巴结。心影大小形态正常，主动脉壁未见钙化。双侧胸腔未见积液，胸膜未见增厚。', '【左/右】肺【上/下】叶结节（约【长×宽】mm），建议定期复查胸部CT。', '建议【3/6/12】个月后复查薄层胸部CT，观察结节大小及密度变化；戒烟，避免二手烟及粉尘暴露。如结节增大或密度增高，请呼吸科/胸外科进一步诊治。', 1, 18, 2, DATE_SUB(NOW(), INTERVAL 13 DAY), DATE_SUB(NOW(), INTERVAL 13 DAY)),
  (2, '头颅CT平扫模板', 'CT', '头颅', '头颅CT平扫', '适用于急诊头外伤、脑血管病及头痛待查的头颅CT平扫。', '双侧大脑半球对称，脑沟、脑裂【未见增宽/稍增宽】，脑室系统未见明显扩张，中线结构居中。右侧基底节区见【小片状/点状】低密度灶，大小约【长×宽】mm，边界【清/欠清】，CT值约【xx】HU，周围未见明显水肿，未见出血征象。余脑实质未见异常密度影。双侧脑室旁白质密度未见明显减低。颅骨未见骨折征象。', '1. 右侧基底节区低密度灶（约【长×宽】mm），考虑【腔隙灶/脑梗死】；2. 其余头颅CT平扫未见明显异常。', '建议结合临床症状及神经系统查体，必要时复查头颅CT或行头颅MRI检查；控制血压、血糖、血脂等危险因素。', 1, 14, 2, DATE_SUB(NOW(), INTERVAL 12 DAY), DATE_SUB(NOW(), INTERVAL 12 DAY)),
  (3, '上腹部CT平扫模板', 'CT', '腹部', '上腹部CT平扫', '适用于肝脏、胆囊、胰腺、脾脏及双肾等上腹部器官的平扫报告。', '肝脏大小形态正常，肝【左/右】叶见【类圆形低密度影/结节】，大小约【长×宽】mm，边界清，密度【均匀/欠均匀】，CT值约【xx】HU，囊壁未见增厚，内部未见分隔及钙化。胆囊形态正常，壁不厚，腔内未见结石影。胰腺、脾脏及双肾未见明显异常。腹膜后未见肿大淋巴结，腹腔未见积液。', '【肝右叶囊肿/肝血管瘤等】（约【长×宽】mm）；余上腹部CT平扫未见明显异常。', '建议【6～12】个月复查腹部超声/CT，动态观察病灶大小变化；如有腹痛、腹胀等不适，请消化内科/肝胆外科随诊。', 1, 10, 2, DATE_SUB(NOW(), INTERVAL 11 DAY), DATE_SUB(NOW(), INTERVAL 11 DAY)),
  (4, '腰椎MRI平扫模板', 'MR', '腰椎', '腰椎MRI平扫（矢状位+轴位）', '适用于腰椎间盘突出、椎管狭窄及腰部疼痛患者的MRI报告。', '腰椎生理曲度【变直/正常】，腰椎椎体边缘见骨质增生。L【4/5】椎间盘向后【左/右】方突出，突出约【x】mm，硬膜囊【前缘】受压，【左侧侧隐窝变窄】；L【5/S1】椎间盘【轻度膨出】。腰椎椎体信号【未见异常/减低】，未见明确骨折征象。脊髓圆锥及马尾神经走行尚可。', '1. L【4/5】椎间盘【突出】，硬膜囊【受压】；2. 腰椎退行性变。', '建议避免久坐及弯腰负重，疼痛期卧床休息，可配合理疗；如出现下肢无力、麻木加重或大小便功能障碍，请脊柱外科及时就诊。', 1, 7, 2, DATE_SUB(NOW(), INTERVAL 10 DAY), DATE_SUB(NOW(), INTERVAL 10 DAY)),
  (5, '甲状腺彩超模板', 'US', '甲状腺', '甲状腺彩超（含颈部淋巴结）', '适用于甲状腺结节、甲状腺炎等超声检查的结构化报告。', '甲状腺双侧叶大小、形态【正常/尚可】，实质回声【均匀/欠均匀】。甲状腺【右/左】叶【中/上/下】极见【低/高/混合】回声结节，大小约【长×宽】mm，边界清晰，形态规则，纵横比＜1，内部回声均匀，未见明显钙化，CDFI示周边未见明显血流信号。余腺体未见明显结节。双侧颈部未见明显肿大淋巴结。', '甲状腺【右/左】叶结节（约【长×宽】mm），TI-RADS【3】类。', '建议【6～12】个月复查甲状腺彩超；如结节增大或出现声音嘶哑、吞咽不适，请内分泌科/甲状腺外科随诊。', 1, 12, 2, DATE_SUB(NOW(), INTERVAL 9 DAY), DATE_SUB(NOW(), INTERVAL 9 DAY)),
  (6, '右膝关节MRI平扫模板', 'MR', '膝关节', '右膝关节MRI平扫', '适用于膝关节积液、半月板及韧带损伤的MRI报告。', '右膝关节对位良好，关节腔及髌上囊见【少量/中量】长T2信号积液，厚约【x】mm。内侧半月板后角见【线样】高信号，未达关节面；外侧半月板形态未见明显异常。髌骨软骨【轻度毛糙】，软骨下骨质未见明显水肿。前后交叉韧带及内、外侧副韧带连续。股骨下端及胫骨上端骨髓信号未见异常。', '1. 右膝关节积液；2. 【内侧半月板后角I–II度损伤】；3. 【髌骨软骨轻度退变】。', '建议减少负重及剧烈运动，加强股四头肌功能锻炼；必要时骨科随诊，关节肿痛加重或交锁时行关节镜检查。', 1, 6, 2, DATE_SUB(NOW(), INTERVAL 8 DAY), DATE_SUB(NOW(), INTERVAL 8 DAY)),
  (7, '乳腺彩超模板', 'US', '乳腺', '双侧乳腺及腋窝彩超', '适用于乳腺结节筛查、BI-RADS分类及随访的超声报告。', '双侧乳腺轮廓对称，腺体层厚度正常，结构【清晰/稍紊乱】。右乳【外上】象限见低回声结节，大小约【长×宽】mm，边界【欠清】，形态【不规则】，内部回声不均匀，可见点状强回声，CDFI示内部少量血流信号。左乳未见明显结节。双侧腋窝未见明显肿大淋巴结。', '右乳结节（约【长×宽】mm），BI-RADS【4a】类，建议进一步检查。', '建议乳腺外科就诊，行超声引导下穿刺活检或3个月后复查乳腺彩超，密切观察结节变化。', 1, 4, 2, DATE_SUB(NOW(), INTERVAL 7 DAY), DATE_SUB(NOW(), INTERVAL 7 DAY)),
  (8, '颈部血管彩超模板', 'US', '颈部血管', '颈部血管彩超（颈动脉+椎动脉）', '适用于颈动脉斑块、狭窄及椎动脉血流评估。', '双侧颈总动脉、颈内动脉及颈外动脉走行正常，内中膜【毛糙/增厚】。右侧颈动脉分叉处见【混合回声】斑块，大小约【长×宽】mm，管腔未见明显狭窄，峰值流速约【xx】cm/s。左侧颈动脉未见明显斑块。双侧椎动脉血流方向正常，未见明显异常。', '右侧颈动脉分叉处斑块形成（约【长×宽】mm），管腔未见明显狭窄。', '建议低盐低脂饮食、戒烟限酒，控制血压、血糖及血脂；6～12个月复查颈部血管彩超，必要时神经内科随诊。', 1, 5, 2, DATE_SUB(NOW(), INTERVAL 6 DAY), DATE_SUB(NOW(), INTERVAL 6 DAY));

-- ------------------------------------------------------------
-- 4. 影像检查（40 条；id 1–6 为今天，其余在 1–22 天前，由 CURDATE() 动态计算）
-- ------------------------------------------------------------
INSERT INTO study (id, accession_no, patient_id, modality, body_part, exam_item, clinical_history, input_findings, indication, exam_date, room, device, urgent, status, assigned_doctor_id, created_at, updated_at) VALUES
  (1, 'A202600001', 1, 'CT', '胸部', '胸部CT平扫', '咳嗽、咳痰1月，伴活动后气促；高血压病史10年，吸烟史40年。', '右肺上叶见磨玻璃结节，大小约6mm，边界尚清。', '右肺上叶磨玻璃结节性质待查。', TIMESTAMP(CURDATE(), '07:45:00'), 'CT-1室', 'GE Revolution CT 256排', 0, 'WAITING', 3, DATE_SUB(TIMESTAMP(CURDATE(), '07:45:00'), INTERVAL 2 HOUR), DATE_SUB(TIMESTAMP(CURDATE(), '07:45:00'), INTERVAL 2 HOUR)),
  (2, 'A202600002', 2, 'MR', '头颅', '头颅MR平扫', '头晕伴右侧肢体麻木3天；高血压病史8年，规律服药。', '右侧基底节区见点状长T1长T2信号，FLAIR高信号，DWI未见扩散受限，直径约5mm。', '缺血性脑血管病，评估颅内病灶。', TIMESTAMP(CURDATE(), '08:05:00'), 'MR-2室', '西门子 Magnetom Skyra 3.0T', 0, 'SUBMITTED', 3, DATE_SUB(TIMESTAMP(CURDATE(), '08:05:00'), INTERVAL 2 HOUR), DATE_SUB(TIMESTAMP(CURDATE(), '08:05:00'), INTERVAL 2 HOUR)),
  (3, 'A202600003', 3, 'CT', '腹部', '上腹部CT平扫', '上腹部隐痛2周，体检发现肝囊肿；既往脂肪肝5年。', '肝右叶见类圆形低密度影，直径约18mm，边界清，密度均匀。', '肝囊肿复查对比。', TIMESTAMP(CURDATE(), '08:20:00'), 'CT-1室', '西门子 SOMATOM Drive', 0, 'DRAFT', 4, DATE_SUB(TIMESTAMP(CURDATE(), '08:20:00'), INTERVAL 2 HOUR), DATE_SUB(TIMESTAMP(CURDATE(), '08:20:00'), INTERVAL 2 HOUR)),
  (4, 'A202600004', 4, 'US', '甲状腺', '甲状腺彩超', '体检发现甲状腺结节1周，无声嘶、吞咽困难。', '甲状腺右叶见低回声结节，大小约8×5mm，边界清，形态规则，TI-RADS 3类。', '甲状腺结节评估。', TIMESTAMP(CURDATE(), '08:40:00'), '超声-2室', '迈瑞 Resona 7T', 0, 'APPROVED', 4, DATE_SUB(TIMESTAMP(CURDATE(), '08:40:00'), INTERVAL 2 HOUR), DATE_SUB(TIMESTAMP(CURDATE(), '08:40:00'), INTERVAL 2 HOUR)),
  (5, 'A202600005', 5, 'DR', '胸部', '胸部DR正位片', '咽痛、咳嗽3天，伴低热，无胸痛、咯血。', '双肺纹理增粗，右下肺见模糊斑片影。', '咳嗽、发热待查，排查肺炎。', TIMESTAMP(CURDATE(), '09:00:00'), 'DR-1室', '岛津 RADspeed Pro', 0, 'WAITING', 4, DATE_SUB(TIMESTAMP(CURDATE(), '09:00:00'), INTERVAL 2 HOUR), DATE_SUB(TIMESTAMP(CURDATE(), '09:00:00'), INTERVAL 2 HOUR)),
  (6, 'A202600006', 6, 'CT', '头颅', '头颅CT平扫', '突发右侧肢体无力伴言语不清2小时；高血压病史15年，未规律服药。', '右侧基底节区见低密度灶，大小约25×18mm，边界欠清，中线结构居中。', '急性脑血管病，绿色通道。', TIMESTAMP(CURDATE(), '09:20:00'), 'CT-2室', '西门子 SOMATOM Drive', 1, 'WAITING', 3, DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 2 HOUR), DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 2 HOUR)),
  (7, 'A202600007', 27, 'US', '甲状腺', '甲状腺彩超', '甲状腺左叶结节复查2年，无声音嘶哑、吞咽困难。', '左叶结节大小约5×3mm，较前缩小；右叶结节约6×4mm，较前相仿。', '甲状腺结节随访复查。', DATE_SUB(TIMESTAMP(CURDATE(), '08:30:00'), INTERVAL 1 DAY), '超声-3室', 'GE LOGIQ E9', 0, 'APPROVED', 4, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '08:30:00'), INTERVAL 1 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '08:30:00'), INTERVAL 1 DAY), INTERVAL 2 HOUR)),
  (8, 'A202600008', 8, 'CT', '胸部', '胸部CT平扫', '反复咳嗽2月，既往吸烟史20年，已戒烟3年。', '右肺下叶背段见磨玻璃结节，直径约5mm，边界清，密度较淡。', '右肺下叶磨玻璃结节性质待查。', DATE_SUB(TIMESTAMP(CURDATE(), '09:30:00'), INTERVAL 2 DAY), 'CT-1室', 'GE Revolution CT 256排', 0, 'DRAFT', 3, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:30:00'), INTERVAL 2 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:30:00'), INTERVAL 2 DAY), INTERVAL 2 HOUR)),
  (9, 'A202600009', 9, 'US', '乳腺', '乳腺彩超', '触及右乳肿物2周，无乳头溢液及皮肤橘皮样改变。', '右乳外上象限见低回声结节，大小约14×8mm，边界欠清，形态不规则，内见点状强回声。', '右乳肿物，BI-RADS 4a类，进一步评估。', DATE_SUB(TIMESTAMP(CURDATE(), '09:10:00'), INTERVAL 1 DAY), '超声-1室', '迈瑞 Resona 7T', 1, 'SUBMITTED', 3, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:10:00'), INTERVAL 1 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:10:00'), INTERVAL 1 DAY), INTERVAL 2 HOUR)),
  (10, 'A202600010', 10, 'CT', '头颅', '头颅CT平扫', '头痛3天，呈搏动性，无呕吐及肢体活动障碍。', '头颅CT平扫未见明显异常。', '头痛待查，排除颅内器质性病变。', DATE_SUB(TIMESTAMP(CURDATE(), '10:15:00'), INTERVAL 3 DAY), 'CT-2室', 'GE Revolution CT 256排', 0, 'REJECTED', 4, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '10:15:00'), INTERVAL 3 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '10:15:00'), INTERVAL 3 DAY), INTERVAL 2 HOUR)),
  (11, 'A202600011', 11, 'MR', '膝关节', '右膝关节MRI平扫', '右膝疼痛、活动受限3月，既往右膝关节积液，保守治疗后复查。', '右膝关节腔及髌上囊见少量长T2信号积液，较前减轻；内侧半月板后角见线样高信号。', '右膝疼痛，关节积液复查。', DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 4 DAY), 'MR-1室', 'GE SIGNA Pioneer 3.0T', 0, 'APPROVED', 3, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 4 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 4 DAY), INTERVAL 2 HOUR)),
  (12, 'A202600012', 12, 'CT', '腹部', '上腹部CT平扫', '腹胀、乏力1月，尿少，双下肢水肿；乙肝肝硬化病史10年。', '肝脏体积缩小、表面结节状，脾大，腹腔积液，食管胃底静脉曲张。', '肝硬化失代偿期评估。', DATE_SUB(TIMESTAMP(CURDATE(), '09:40:00'), INTERVAL 3 DAY), 'CT-2室', '西门子 SOMATOM Drive', 0, 'SUBMITTED', 3, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:40:00'), INTERVAL 3 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:40:00'), INTERVAL 3 DAY), INTERVAL 2 HOUR)),
  (13, 'A202600013', 13, 'US', '甲状腺', '甲状腺彩超', '颈部不适1月，体检；无怕热、多汗及心悸。', '甲状腺形态、大小正常，实质回声均匀，未见明显结节。', '甲状腺超声体检。', DATE_SUB(TIMESTAMP(CURDATE(), '08:15:00'), INTERVAL 8 DAY), '超声-3室', '迈瑞 Resona 7T', 0, 'APPROVED', 4, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '08:15:00'), INTERVAL 8 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '08:15:00'), INTERVAL 8 DAY), INTERVAL 2 HOUR)),
  (14, 'A202600014', 14, 'CT', '胸部', '胸部CT平扫', '长期吸烟，体检发现左肺上叶小结节1周，无咳嗽、咯血。', '左肺上叶见实性微结节，直径约4mm，边界清。', '左肺上叶微结节待查。', DATE_SUB(TIMESTAMP(CURDATE(), '14:10:00'), INTERVAL 5 DAY), 'CT-2室', '联影 uCT 780', 0, 'WAITING', 3, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '14:10:00'), INTERVAL 5 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '14:10:00'), INTERVAL 5 DAY), INTERVAL 2 HOUR)),
  (15, 'A202600015', 15, 'MR', '头颅', '头颅MR平扫', '记忆力下降1年，头晕1月；既往高血压、糖尿病史。', '左侧额叶见斑片状FLAIR高信号，DWI未见扩散受限；脑沟、脑裂增宽。', '认知功能下降，评估脑小血管病。', DATE_SUB(TIMESTAMP(CURDATE(), '09:45:00'), INTERVAL 8 DAY), 'MR-1室', 'GE SIGNA Pioneer 3.0T', 0, 'DRAFT', 4, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:45:00'), INTERVAL 8 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:45:00'), INTERVAL 8 DAY), INTERVAL 2 HOUR)),
  (16, 'A202600016', 16, 'CT', '胸部', '胸部CT平扫', '咳嗽、咳痰2周，既往慢性阻塞性肺疾病；活动后气促。', '双肺下叶支气管壁增厚；右下肺见条索状纤维灶；主动脉壁见钙化。', '慢性咳嗽，支气管炎复查。', DATE_SUB(TIMESTAMP(CURDATE(), '10:05:00'), INTERVAL 6 DAY), 'CT-1室', 'GE Revolution CT 256排', 0, 'APPROVED', 3, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '10:05:00'), INTERVAL 6 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '10:05:00'), INTERVAL 6 DAY), INTERVAL 2 HOUR)),
  (17, 'A202600017', 17, 'CT', '腰椎', '腰椎CT平扫', '腰痛伴左下肢放射痛3月，加重1周；久坐工作。', 'L4/5椎间盘向左后方突出，硬膜囊及左侧神经根受压。', '腰椎间盘突出，伴左侧坐骨神经痛。', DATE_SUB(TIMESTAMP(CURDATE(), '10:30:00'), INTERVAL 1 DAY), 'CT-1室', '联影 uCT 780', 1, 'SUBMITTED', 3, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '10:30:00'), INTERVAL 1 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '10:30:00'), INTERVAL 1 DAY), INTERVAL 2 HOUR)),
  (18, 'A202600018', 18, 'US', '颈部血管', '颈部血管彩超', '头晕、颈部僵硬1月；高脂血症3年，吸烟史。', '右侧颈动脉分叉处见混合回声斑块，大小约7.5×2.2mm，管腔未见明显狭窄。', '头晕待查，评估颈动脉硬化。', DATE_SUB(TIMESTAMP(CURDATE(), '08:50:00'), INTERVAL 10 DAY), '超声-2室', '飞利浦 EPIQ 7', 0, 'APPROVED', 4, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '08:50:00'), INTERVAL 10 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '08:50:00'), INTERVAL 10 DAY), INTERVAL 2 HOUR)),
  (19, 'A202600019', 19, 'DR', '膝关节', '右膝关节DR正侧位', '右膝疼痛1年，加重1月，上下楼梯时明显。', '右膝关节间隙变窄，胫骨髁间棘变尖，关节边缘骨质增生。', '右膝骨关节炎评估。', DATE_SUB(TIMESTAMP(CURDATE(), '10:20:00'), INTERVAL 7 DAY), 'DR-1室', '岛津 RADspeed Pro', 0, 'REJECTED', 3, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '10:20:00'), INTERVAL 7 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '10:20:00'), INTERVAL 7 DAY), INTERVAL 2 HOUR)),
  (20, 'A202600020', 20, 'MR', '盆腔', '盆腔MRI平扫', '体检发现子宫肌瘤3年，经量增多1年，无腹痛。', '子宫前壁肌层见结节，大小约28×24mm，边界清，T2WI低信号。', '子宫肌瘤定期复查，评估大小。', DATE_SUB(TIMESTAMP(CURDATE(), '09:35:00'), INTERVAL 5 DAY), 'MR-1室', 'GE SIGNA Pioneer 3.0T', 0, 'APPROVED', 4, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:35:00'), INTERVAL 5 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:35:00'), INTERVAL 5 DAY), INTERVAL 2 HOUR)),
  (21, 'A202600021', 21, 'CT', '胸部', '胸部CT平扫', '右肺上叶磨玻璃结节随访2年，吸烟史20年；本次复查较前增大。', '右肺上叶磨玻璃结节较前增大，大小约8×6mm，密度较前增高，见血管穿行。', '右肺上叶磨玻璃结节随访，较前增大。', DATE_SUB(TIMESTAMP(CURDATE(), '10:00:00'), INTERVAL 2 DAY), 'CT-1室', 'GE Revolution CT 256排', 1, 'DRAFT', 3, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '10:00:00'), INTERVAL 2 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '10:00:00'), INTERVAL 2 DAY), INTERVAL 2 HOUR)),
  (22, 'A202600022', 22, 'US', '乳腺', '乳腺彩超', '左乳胀痛1月，可触及结节，无乳头溢液。', '左乳外上象限见低回声结节，大小约9×5mm，边界清，BI-RADS 3类。', '左乳结节待查。', DATE_SUB(TIMESTAMP(CURDATE(), '08:45:00'), INTERVAL 2 DAY), '超声-1室', '迈瑞 Resona 7T', 0, 'WAITING', 4, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '08:45:00'), INTERVAL 2 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '08:45:00'), INTERVAL 2 DAY), INTERVAL 2 HOUR)),
  (23, 'A202600023', 23, 'CT', '头颅', '头颅CT平扫', '头部外伤后头痛1天，无恶心、呕吐及意识障碍。', '左侧额部头皮血肿，颅内未见明显出血。', '头部外伤，排除颅骨骨折及颅内出血。', DATE_SUB(TIMESTAMP(CURDATE(), '11:00:00'), INTERVAL 4 DAY), 'CT-1室', '联影 uCT 780', 0, 'WAITING', 4, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '11:00:00'), INTERVAL 4 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '11:00:00'), INTERVAL 4 DAY), INTERVAL 2 HOUR)),
  (24, 'A202600024', 17, 'MR', '腰椎', '腰椎MRI平扫', '腰痛伴左下肢放射痛3月，腰椎CT提示L4/5椎间盘突出；为明确硬膜囊及神经根受压情况。', 'L4/5椎间盘向后突出，硬膜囊受压，左侧侧隐窝变窄。', '腰椎间盘突出，MRI进一步评估。', DATE_SUB(TIMESTAMP(CURDATE(), '15:20:00'), INTERVAL 2 DAY), 'MR-1室', 'GE SIGNA Pioneer 3.0T', 0, 'SUBMITTED', 3, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '15:20:00'), INTERVAL 2 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '15:20:00'), INTERVAL 2 DAY), INTERVAL 2 HOUR)),
  (25, 'A202600025', 25, 'CT', '胸部', '胸部CT平扫', '体检胸片提示右下肺纹理增粗，无咳嗽、胸痛、发热。', '双肺未见明显实质性病变，纵隔未见肿大淋巴结。', '健康体检，胸部CT复查。', DATE_SUB(TIMESTAMP(CURDATE(), '14:25:00'), INTERVAL 6 DAY), 'CT-1室', 'GE Revolution CT 256排', 0, 'APPROVED', 3, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '14:25:00'), INTERVAL 6 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '14:25:00'), INTERVAL 6 DAY), INTERVAL 2 HOUR)),
  (26, 'A202600026', 7, 'CT', '腹部', '上腹部CT平扫', '右上腹隐痛2月，体检发现肝囊肿；无黄疸、发热。', '肝实质内见多发小囊状低密度影，最大约12mm，边界清。', '肝多发囊肿复查。', DATE_SUB(TIMESTAMP(CURDATE(), '09:05:00'), INTERVAL 7 DAY), 'CT-2室', '联影 uCT 780', 0, 'DRAFT', 4, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:05:00'), INTERVAL 7 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:05:00'), INTERVAL 7 DAY), INTERVAL 2 HOUR)),
  (27, 'A202600027', 24, 'MR', '头颅', '头颅MR平扫', '乏力、记忆力减退2月；肝硬化病史8年，长期服用中药。', '双侧苍白球见对称性T1WI高信号，T2WI信号略低。', '神经系统症状待查，肝功能异常伴肝硬化。', DATE_SUB(TIMESTAMP(CURDATE(), '10:50:00'), INTERVAL 9 DAY), 'MR-1室', 'GE SIGNA Pioneer 3.0T', 0, 'REJECTED', 4, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '10:50:00'), INTERVAL 9 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '10:50:00'), INTERVAL 9 DAY), INTERVAL 2 HOUR)),
  (28, 'A202600028', 27, 'US', '甲状腺', '甲状腺彩超', '甲状腺右叶结节随访1年，无声音嘶哑及吞咽不适。', '右叶见低回声结节，大小约6×4mm，边界清，形态规则。', '甲状腺结节随访复查。', DATE_SUB(TIMESTAMP(CURDATE(), '09:15:00'), INTERVAL 5 DAY), '超声-3室', '迈瑞 Resona 7T', 0, 'APPROVED', 3, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:15:00'), INTERVAL 5 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:15:00'), INTERVAL 5 DAY), INTERVAL 2 HOUR)),
  (29, 'A202600029', 29, 'US', '乳腺', '乳腺彩超', '体检行乳腺超声检查，无不适，无乳腺癌家族史。', '双侧乳腺腺体层结构清晰，未见明显占位性病变。', '乳腺健康体检。', DATE_SUB(TIMESTAMP(CURDATE(), '09:30:00'), INTERVAL 6 DAY), '超声-1室', 'GE LOGIQ E9', 0, 'APPROVED', 3, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:30:00'), INTERVAL 6 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:30:00'), INTERVAL 6 DAY), INTERVAL 2 HOUR)),
  (30, 'A202600030', 26, 'CT', '胸部', '胸部CT平扫', '健康体检，无咳嗽、胸痛、发热等不适。', '双肺未见明显病变，纵隔结构居中。', '健康体检。', DATE_SUB(TIMESTAMP(CURDATE(), '09:00:00'), INTERVAL 11 DAY), 'CT-2室', '西门子 SOMATOM Drive', 0, 'APPROVED', 3, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:00:00'), INTERVAL 11 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:00:00'), INTERVAL 11 DAY), INTERVAL 2 HOUR)),
  (31, 'A202600031', 2, 'MR', '头颅', '头颅MR平扫', '头晕、头昏1月，高血压病史8年；既往有腔隙性脑梗死。', '右侧基底节区见点状长T1长T2信号，直径约4mm，FLAIR高信号；双侧侧脑室旁少许FLAIR高信号。', '脑血管病危险因素评估。', DATE_SUB(TIMESTAMP(CURDATE(), '10:10:00'), INTERVAL 18 DAY), 'MR-1室', 'GE SIGNA Pioneer 3.0T', 0, 'APPROVED', 3, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '10:10:00'), INTERVAL 18 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '10:10:00'), INTERVAL 18 DAY), INTERVAL 2 HOUR)),
  (32, 'A202600032', 3, 'CT', '腹部', '上腹部CT平扫', '上腹部隐痛1月，体检发现肝囊肿；脂肪肝病史。', '肝右叶见类圆形低密度影，直径约16mm，边界清，密度均匀。', '肝囊肿初次评估。', DATE_SUB(TIMESTAMP(CURDATE(), '09:25:00'), INTERVAL 16 DAY), 'CT-2室', '联影 uCT 780', 0, 'APPROVED', 4, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:25:00'), INTERVAL 16 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:25:00'), INTERVAL 16 DAY), INTERVAL 2 HOUR)),
  (33, 'A202600033', 15, 'MR', '头颅', '头颅MR平扫', '记忆力下降伴头晕2月，高血压、糖尿病史。', '左侧额叶见斑片状FLAIR高信号，双侧脑室旁少许白质高信号。', '脑小血管病评估。', DATE_SUB(TIMESTAMP(CURDATE(), '09:50:00'), INTERVAL 20 DAY), 'MR-1室', 'GE SIGNA Pioneer 3.0T', 0, 'APPROVED', 4, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:50:00'), INTERVAL 20 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:50:00'), INTERVAL 20 DAY), INTERVAL 2 HOUR)),
  (34, 'A202600034', 21, 'CT', '胸部', '胸部CT平扫', '右肺上叶磨玻璃结节随访，吸烟史20年。', '右肺上叶见磨玻璃结节，大小约6×5mm，边界清，密度较淡。', '肺磨玻璃结节基线评估。', DATE_SUB(TIMESTAMP(CURDATE(), '09:15:00'), INTERVAL 12 DAY), 'CT-2室', 'GE Revolution CT 256排', 0, 'APPROVED', 3, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:15:00'), INTERVAL 12 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:15:00'), INTERVAL 12 DAY), INTERVAL 2 HOUR)),
  (35, 'A202600035', 16, 'CT', '胸部', '胸部CT平扫', '咳嗽、咳痰1周，既往慢性阻塞性肺疾病。', '双肺下叶支气管壁增厚；右肺下叶条索状高密度影；主动脉壁钙化。', '慢性咳嗽，支气管炎评估。', DATE_SUB(TIMESTAMP(CURDATE(), '10:05:00'), INTERVAL 15 DAY), 'CT-1室', '联影 uCT 780', 0, 'APPROVED', 3, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '10:05:00'), INTERVAL 15 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '10:05:00'), INTERVAL 15 DAY), INTERVAL 2 HOUR)),
  (36, 'A202600036', 11, 'MR', '膝关节', '右膝关节MRI平扫', '右膝疼痛、活动受限2月，无明确外伤史。', '右膝关节腔及髌上囊积液；内侧半月板后角线样高信号。', '右膝疼痛待查。', DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 19 DAY), 'MR-2室', '西门子 Magnetom Skyra 3.0T', 0, 'APPROVED', 3, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 19 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 19 DAY), INTERVAL 2 HOUR)),
  (37, 'A202600037', 17, 'CT', '腰椎', '腰椎CT平扫', '腰痛伴左下肢放射痛2月。', 'L4/5椎间盘向左后方突出，硬膜囊及左侧神经根受压。', '腰椎间盘突出初次评估。', DATE_SUB(TIMESTAMP(CURDATE(), '09:40:00'), INTERVAL 22 DAY), 'CT-1室', 'GE Revolution CT 256排', 0, 'APPROVED', 3, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:40:00'), INTERVAL 22 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:40:00'), INTERVAL 22 DAY), INTERVAL 2 HOUR)),
  (38, 'A202600038', 1, 'CT', '胸部', '胸部CT平扫', '体检发现右肺结节，来院复查；吸烟史40年。', '右肺上叶见磨玻璃结节，直径约5mm，边界清，密度较淡。', '右肺上叶磨玻璃结节复查。', DATE_SUB(TIMESTAMP(CURDATE(), '08:50:00'), INTERVAL 13 DAY), 'CT-2室', '联影 uCT 780', 0, 'APPROVED', 3, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '08:50:00'), INTERVAL 13 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '08:50:00'), INTERVAL 13 DAY), INTERVAL 2 HOUR)),
  (39, 'A202600039', 7, 'CT', '腹部', '上腹部CT平扫', '右上腹不适1月，体检发现肝囊肿。', '肝实质内多发小囊状低密度影，最大约10mm，边界清。', '肝多发囊肿初次评估。', DATE_SUB(TIMESTAMP(CURDATE(), '10:30:00'), INTERVAL 17 DAY), 'CT-1室', '西门子 SOMATOM Drive', 0, 'APPROVED', 4, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '10:30:00'), INTERVAL 17 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '10:30:00'), INTERVAL 17 DAY), INTERVAL 2 HOUR)),
  (40, 'A202600040', 6, 'CT', '头颅', '头颅CT平扫', '头晕、头痛1周，高血压病史15年。', '右侧基底节区小片状低密度灶，大小约8×6mm；脑白质疏松。', '头晕待查，高血压脑小血管病评估。', DATE_SUB(TIMESTAMP(CURDATE(), '09:50:00'), INTERVAL 13 DAY), 'CT-2室', 'GE Revolution CT 256排', 0, 'APPROVED', 3, DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:50:00'), INTERVAL 13 DAY), INTERVAL 2 HOUR), DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:50:00'), INTERVAL 13 DAY), INTERVAL 2 HOUR));

-- ------------------------------------------------------------
-- 5. 报告（34 条；WAITING 的 6 个检查不建报告，报告状态与检查同步）
--    created_at=检查时间+20min；SUBMITTED 的提交时间为相对当前时间回推；id4/id7 为今日审核的 2 份
-- ------------------------------------------------------------
INSERT INTO report (id, study_id, doctor_id, reviewer_id, status, findings, impression, recommendation, ai_generated, ai_confidence, ai_evidence, ai_template_id, qc_score, qc_level, qc_summary, review_comment, submitted_at, reviewed_at, current_version, created_at, updated_at) VALUES
  (2, 2, 3, NULL, 'SUBMITTED', '头颅MRI平扫示：双侧大脑半球对称，脑沟、脑裂稍增宽，脑室系统未见明显扩张，中线结构居中。右侧基底节区见点状长T1长T2信号，FLAIR呈高信号，DWI未见扩散受限，直径约5mm，边界清，周围未见明显水肿。双侧额叶皮层下见少许点状FLAIR高信号，直径均小于3mm。小脑及脑干未见异常信号。', '1. 右侧基底节区腔隙灶，直径约5mm，较18天前相仿；2. 双侧额叶皮层下少许缺血性脱髓鞘改变；3. 轻度脑萎缩。', '建议控制血压、血糖、血脂等脑血管病危险因素，低盐低脂饮食；6～12个月复查头颅MRI。如出现肢体无力、言语不清等新发症状，请及时神经内科就诊。', 1, 88, '["右侧基底节区点状长T1长T2信号，FLAIR高信号，DWI未见扩散受限，直径约5mm","双侧额叶皮层下少许点状FLAIR高信号","对比18天前头颅MR，右侧基底节区腔隙灶相仿"]', 2, 94, 'PASS', '报告要素齐全，影像所见描述完整，诊断意见分项清晰，建议具体，未发现明显质控缺陷。', NULL, DATE_SUB(NOW(), INTERVAL 75 MINUTE), NULL, 2, DATE_ADD(TIMESTAMP(CURDATE(), '08:05:00'), INTERVAL 20 MINUTE), DATE_SUB(NOW(), INTERVAL 75 MINUTE)),
  (3, 3, 4, NULL, 'DRAFT', '上腹部CT平扫示：肝脏大小、形态尚可，肝右叶见类圆形低密度影，大小约18×15mm，边界清，密度均匀，CT值约13HU，囊壁未见增厚，内部未见分隔及钙化。其余肝实质密度均匀。胆囊形态正常，壁不厚，腔内未见结石影。胰腺、脾脏及双肾未见明显异常。腹膜后未见肿大淋巴结，腹腔未见积液。', '1. 肝右叶单纯性肝囊肿（约18×15mm），较16天前（约16mm）略增大；2. 余上腹部CT平扫未见明显异常。', '建议6～12个月复查腹部超声，动态观察囊肿大小变化；避免剧烈运动及腹部外伤。如出现右上腹疼痛、发热等，请肝胆外科就诊。', 1, 86, '["肝右叶类圆形低密度影，大小约18×15mm，边界清，密度均匀，CT值约13HU","囊壁未见增厚，无分隔及钙化，符合单纯性肝囊肿表现","对比16天前腹部CT，囊肿约16mm→18mm"]', 3, 92, 'PASS', '影像所见描述具体，测量值及定位准确，诊断意见与建议合理，结构完整。', NULL, NULL, NULL, 1, DATE_ADD(TIMESTAMP(CURDATE(), '08:20:00'), INTERVAL 20 MINUTE), DATE_ADD(TIMESTAMP(CURDATE(), '08:20:00'), INTERVAL 20 MINUTE)),
  (4, 4, 4, 2, 'APPROVED', '甲状腺彩超示：甲状腺双侧叶大小、形态正常，实质回声均匀。甲状腺右叶中极见低回声结节，大小约8×5mm，边界清晰，形态规则，纵横比小于1，内部回声均匀，未见明显钙化，CDFI示周边未见明显血流信号。余腺体未见明显结节。双侧颈部未见明显肿大淋巴结。', '甲状腺右叶结节（约8×5mm），TI-RADS 3类。', '建议6～12个月复查甲状腺彩超；如结节增大或出现声音嘶哑、吞咽不适，请内分泌科/甲状腺外科随诊。', 0, NULL, NULL, NULL, 96, 'PASS', '甲状腺结节大小、边界、形态及TI-RADS分类描述完整，诊断意见明确，建议适当。', '报告要素齐全，甲状腺结节描述准确，TI-RADS分类恰当，同意通过。', DATE_SUB(NOW(), INTERVAL 60 MINUTE), DATE_SUB(NOW(), INTERVAL 45 MINUTE), 1, DATE_ADD(TIMESTAMP(CURDATE(), '08:40:00'), INTERVAL 20 MINUTE), DATE_SUB(NOW(), INTERVAL 45 MINUTE)),
  (7, 7, 4, 2, 'APPROVED', '甲状腺彩超示：甲状腺双侧叶大小、形态正常，实质回声均匀。甲状腺左叶下极见低回声结节，大小约5×3mm，边界清晰，形态规则，内部回声均匀，未见明显钙化。甲状腺右叶中极见低回声结节，大小约6×4mm，边界清晰，形态规则。CDFI示结节内部及周边未见明显异常血流信号。双侧颈部未见明显肿大淋巴结。', '1. 甲状腺左叶结节（约5×3mm），较前缩小；2. 甲状腺右叶结节（约6×4mm），较前相仿；TI-RADS 3类。', '建议继续6～12个月复查甲状腺彩超，动态观察两枚结节大小及形态变化。', 0, NULL, NULL, NULL, 95, 'PASS', '影像所见与诊断意见一致，测量值完整，随访建议明确。', '影像所见完整，已描述与既往对比，同意通过。', DATE_SUB(NOW(), INTERVAL 210 MINUTE), DATE_SUB(NOW(), INTERVAL 120 MINUTE), 1, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '08:30:00'), INTERVAL 1 DAY), INTERVAL 20 MINUTE), DATE_SUB(NOW(), INTERVAL 120 MINUTE)),
  (8, 8, 3, NULL, 'DRAFT', '胸部CT平扫示：双侧胸廓对称，气管居中。右肺下叶背段见磨玻璃结节，大小约5×4mm，边界清晰，密度较淡，平均CT值约-680HU，未见明显实性成分及血管穿行。余双肺野未见明确实质性病变。纵隔居中，未见明显肿大淋巴结。心影大小形态正常。双侧胸腔未见积液，胸膜未见增厚。', '右肺下叶背段磨玻璃结节（约5×4mm），考虑良性或低危病变可能，建议随访。', '建议6～12个月复查薄层胸部CT，观察结节大小及密度变化；戒烟并避免二手烟及粉尘暴露。如结节增大或密度增高，请呼吸科或胸外科进一步诊治。', 1, 85, '["右肺下叶背段磨玻璃结节，大小约5×4mm，边界清晰，平均CT值约-680HU","未见明显实性成分及血管穿行，余双肺野未见明确病变","纵隔未见明显肿大淋巴结，双侧胸腔未见积液"]', 1, 92, 'PASS', '肺结节大小、密度及随访建议描述完整，诊断依据充分。', NULL, NULL, NULL, 2, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:30:00'), INTERVAL 2 DAY), INTERVAL 20 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:30:00'), INTERVAL 2 DAY), INTERVAL 20 MINUTE), INTERVAL 35 MINUTE)),
  (9, 9, 3, NULL, 'SUBMITTED', '双侧乳腺轮廓对称，腺体层厚度正常，结构稍紊乱。右乳外上象限见低回声结节，大小约14×8mm，边界欠清，形态不规则，纵横比小于1，内部回声不均匀，可见点状强回声，CDFI示结节内部少量血流信号。左乳未见明显结节。双侧腋窝未见明显肿大淋巴结。', '右乳外上象限结节（约14×8mm），BI-RADS 4a类，建议进一步检查。', '建议乳腺外科就诊，行超声引导下穿刺活检明确病理；或3个月后复查乳腺彩超，密切观察结节大小及形态变化。', 1, 89, '["右乳外上象限低回声结节，大小约14×8mm，边界欠清，形态不规则","结节内部见点状强回声，CDFI示内部少量血流信号","BI-RADS 4a类，建议穿刺活检或3个月后复查"]', 7, 90, 'PASS', '结节部位、大小、边缘及BI-RADS分类描述完整，建议进一步检查合理。', NULL, DATE_SUB(NOW(), INTERVAL 66 MINUTE), NULL, 1, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:10:00'), INTERVAL 1 DAY), INTERVAL 20 MINUTE), DATE_SUB(NOW(), INTERVAL 66 MINUTE)),
  (10, 10, 4, 2, 'REJECTED', '头颅CT平扫：未见明显异常。', '头颅CT平扫未见明显异常。', '建议结合临床。', 0, NULL, NULL, NULL, 76, 'WARN', '影像所见过于简略，缺少病灶大小、边界及密度等关键征象，未给出诊断意见及建议。', '报告过于简略，缺少脑实质、脑室系统、中线结构及颅骨等必要描述，未说明检查目的；请补充完整影像所见后重新提交。', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:15:00'), INTERVAL 3 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:15:00'), INTERVAL 3 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE), 1, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:15:00'), INTERVAL 3 DAY), INTERVAL 20 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:15:00'), INTERVAL 3 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (11, 11, 3, 2, 'APPROVED', '右膝关节MRI平扫示：右膝关节对位良好，关节腔及髌上囊见少量长T2信号积液，厚约4mm，较前次（约8mm）减少。内侧半月板后角见线样高信号，未达关节面，范围约I～II度损伤；外侧半月板形态未见明显异常。髌骨软骨轻度毛糙，软骨下骨质未见明显水肿。前后交叉韧带及内、外侧副韧带连续。股骨下端及胫骨上端骨髓信号未见异常。', '1. 右膝关节少量积液，较前减少；2. 右膝内侧半月板后角I～II度损伤；3. 髌骨软骨轻度退变。', '建议减少负重及剧烈运动，加强股四头肌功能锻炼；疼痛明显时可口服非甾体抗炎药。如关节肿痛加重或出现交锁，请骨科随诊。', 1, 86, '["右膝关节腔及髌上囊积液，厚约4mm，较前次约8mm减少","右膝内侧半月板后角线样高信号，未达关节面，考虑I～II度损伤","髌骨软骨轻度毛糙，前后交叉韧带连续"]', 6, 93, 'PASS', '右膝积液、半月板及软骨情况描述完整，较前对比明确，建议合理。', '报告描述了关节积液较前减少的情况，诊断意见明确，同意通过。', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 4 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 4 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE), 2, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 4 DAY), INTERVAL 20 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 4 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (12, 12, 3, NULL, 'SUBMITTED', '上腹部CT平扫示：肝脏体积缩小，表面呈结节状，肝裂增宽，肝实质密度不均。脾脏增大，前后径约55mm。腹腔内见液体密度影，肝脾周及盆腔可见，最大前后径约30mm。门静脉主干增宽，约16mm；食管胃底静脉迂曲扩张。胆囊壁增厚，胰腺及双肾未见明显异常。腹膜后未见明显肿大淋巴结。', '1. 肝硬化失代偿期，门静脉高压，脾大；2. 腹腔积液；3. 食管胃底静脉曲张，胆囊壁增厚。', '建议消化内科/肝病科住院进一步评估，完善肝功能、凝血功能及胃镜检查；限盐利尿，避免诱因，警惕消化道出血及肝性脑病。', 0, NULL, NULL, NULL, 91, 'PASS', '肝硬化、脾大、腹水及门静脉增宽等征象描述完整，诊断意见明确。', NULL, DATE_SUB(NOW(), INTERVAL 60 MINUTE), NULL, 1, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:40:00'), INTERVAL 3 DAY), INTERVAL 20 MINUTE), DATE_SUB(NOW(), INTERVAL 60 MINUTE)),
  (13, 13, 4, 2, 'APPROVED', '甲状腺彩超示：甲状腺左、右双侧叶大小、形态正常，实质回声均匀，未见明确结节及占位性病变。CDFI示腺体内血流信号正常。双侧颈部及锁骨上区未见明显肿大淋巴结。', '甲状腺彩超未见明显异常。', '建议保持规律作息，定期健康体检；如发现颈部增粗或声音嘶哑，请内分泌科随诊。', 0, NULL, NULL, NULL, 97, 'PASS', '正常甲状腺超声描述完整，结论明确，建议合理，未发现明显缺陷。', '报告要素齐全，影像所见描述客观，诊断意见明确，同意审核通过。', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '08:15:00'), INTERVAL 8 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '08:15:00'), INTERVAL 8 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE), 1, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '08:15:00'), INTERVAL 8 DAY), INTERVAL 20 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '08:15:00'), INTERVAL 8 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (15, 15, 4, NULL, 'DRAFT', '头颅MRI平扫示：双侧大脑半球对称，脑沟、脑裂增宽，脑室系统略扩张，中线结构居中。左侧额叶见斑片状FLAIR高信号，大小约12×9mm，边界欠清，DWI未见明显扩散受限。双侧侧脑室旁及半卵圆中心见少许点状FLAIR高信号。小脑、脑干未见明显异常信号。', '1. 左侧额叶斑片状FLAIR高信号，考虑慢性缺血性脱髓鞘改变；2. 脑白质疏松；3. 轻度脑萎缩。', '建议控制血压、血糖、血脂，规律随访；必要时行头颅MRI增强检查。如出现新发神经功能缺损，请及时神经内科就诊。', 0, NULL, NULL, NULL, 88, 'PASS', '影像所见描述较完整，诊断意见明确，建议合理，未发现明显质控缺陷。', NULL, NULL, NULL, 1, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:45:00'), INTERVAL 8 DAY), INTERVAL 20 MINUTE), DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:45:00'), INTERVAL 8 DAY), INTERVAL 20 MINUTE)),
  (16, 16, 3, 2, 'APPROVED', '胸部CT平扫示：双侧胸廓对称，双肺下叶支气管壁增厚，双肺纹理增粗。右肺下叶见条索状高密度纤维灶，大小约18×5mm，边界清，较前缩小。余双肺未见明显实质性病变。纵隔居中，未见明显肿大淋巴结。主动脉壁见钙化，心影大小形态正常。双侧胸腔未见积液。', '1. 慢性支气管炎表现，较前好转；2. 右肺下叶纤维灶，较前缩小；3. 主动脉壁钙化。', '建议戒烟、预防呼吸道感染，必要时行肺功能检查；6～12个月复查胸部CT。', 1, 87, '["双肺下叶支气管壁增厚，双肺纹理增粗","右肺下叶条索状高密度纤维灶，大小约18×5mm，较前缩小","主动脉壁钙化，双侧胸腔未见积液"]', 1, 95, 'PASS', '胸部炎症、纤维灶及主动脉钙化描述完整，较前对比清晰，建议合理。', '影像所见与既往对比清晰，诊断意见合理，同意通过。', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:05:00'), INTERVAL 6 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:05:00'), INTERVAL 6 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE), 1, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:05:00'), INTERVAL 6 DAY), INTERVAL 20 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:05:00'), INTERVAL 6 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (17, 17, 3, NULL, 'SUBMITTED', '腰椎CT平扫示：腰椎生理曲度变直，椎体边缘见骨质增生。L4/5椎间盘向左后方突出，突出约5mm，硬膜囊前缘及左侧神经根受压，左侧侧隐窝变窄；L5/S1椎间盘未见明显突出。骨窗示骨质结构完整，未见明显骨折征象。黄韧带未见明显增厚。', '1. L4/5椎间盘向左后方突出，左侧神经根受压；2. 腰椎退行性变。', '建议卧床休息，避免久坐及弯腰负重；可配合理疗及对症止痛。如左下肢麻木无力加重或大小便功能障碍，请脊柱外科急诊就诊。', 0, NULL, NULL, NULL, 92, 'PASS', 'L4/5椎间盘突出及左侧神经根受压描述完整，诊断意见明确。', NULL, DATE_SUB(NOW(), INTERVAL 52 MINUTE), NULL, 1, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:30:00'), INTERVAL 1 DAY), INTERVAL 20 MINUTE), DATE_SUB(NOW(), INTERVAL 52 MINUTE)),
  (18, 18, 4, 2, 'APPROVED', '颈部血管彩超示：双侧颈总动脉、颈内动脉及颈外动脉走行正常，内中膜毛糙、增厚。右侧颈动脉分叉处见混合回声斑块，大小约7.5×2.2mm，管腔未见明显狭窄，峰值流速约78cm/s。左侧颈动脉未见明显斑块。双侧椎动脉血流方向正常，未见明显异常。', '右侧颈动脉分叉处斑块形成（约7.5×2.2mm），管腔未见明显狭窄。', '建议低盐低脂饮食，戒烟限酒，控制血压、血糖及血脂；6～12个月复查颈部血管彩超，必要时神经内科随诊。', 0, NULL, NULL, NULL, 94, 'PASS', '颈动脉斑块位置、大小及管腔狭窄程度描述完整，建议合理。', '报告要素齐全，影像所见描述客观，诊断意见明确，同意审核通过。', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '08:50:00'), INTERVAL 10 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '08:50:00'), INTERVAL 10 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE), 1, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '08:50:00'), INTERVAL 10 DAY), INTERVAL 20 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '08:50:00'), INTERVAL 10 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (19, 19, 3, 2, 'REJECTED', '右膝关节正侧位片示：右膝关节间隙变窄，关节边缘骨质增生，胫骨髁间棘变尖。未见明显骨折征象。', '右膝关节退行性变。', '建议骨科随诊。', 0, NULL, NULL, NULL, 74, 'WARN', '影像所见仅描述退行性改变，未测量关节间隙宽度，未描述周围软组织，诊断意见及建议不完整。', '影像所见过于简略，未描述髌骨、股骨及胫骨骨质情况，未测量关节间隙宽度，未描述周围软组织，诊断意见不完整；请补充后重新提交。', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:20:00'), INTERVAL 7 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:20:00'), INTERVAL 7 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE), 1, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:20:00'), INTERVAL 7 DAY), INTERVAL 20 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:20:00'), INTERVAL 7 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (20, 20, 4, 2, 'APPROVED', '盆腔MRI平扫示：子宫前倾前屈位，子宫体大小约78×58×72mm，子宫前壁肌层内见类圆形结节，大小约28×24mm，边界清，T2WI呈低信号，DWI未见扩散受限。子宫内膜线居中，厚约6mm。双侧卵巢形态大小正常，双侧附件区未见明显异常信号。盆腔内未见积液，双侧髂血管旁未见肿大淋巴结。', '子宫前壁肌壁间肌瘤（约28×24mm），建议随访。', '建议6～12个月复查妇科超声，观察肌瘤大小变化；若月经量增多、经期延长或出现下腹压迫症状，请妇科就诊。', 1, 85, '["子宫前壁肌层类圆形结节，大小约28×24mm，边界清，T2WI低信号","DWI未见扩散受限；子宫内膜厚约6mm","双侧附件区未见明显异常，盆腔未见积液"]', NULL, 93, 'PASS', '子宫肌瘤位置、大小及信号特征描述完整，诊断意见明确，建议合理。', '已复核AI辅助生成内容，子宫肌瘤描述完整，同意通过。', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:35:00'), INTERVAL 5 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:35:00'), INTERVAL 5 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE), 1, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:35:00'), INTERVAL 5 DAY), INTERVAL 20 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:35:00'), INTERVAL 5 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (21, 21, 3, NULL, 'DRAFT', '胸部CT平扫示：双侧胸廓对称，气管居中。右肺上叶尖段见磨玻璃结节，大小约8×6mm，边界尚清，密度较前增高，平均CT值约-620HU，可见血管穿行，未见明显实性成分。余双肺见少许细索条影。纵隔居中，未见明显肿大淋巴结。双侧胸腔未见积液。', '1. 右肺上叶尖段磨玻璃结节（约8×6mm），较12天前（约6×5mm）增大，密度增高，建议进一步检查；2. 双肺少许纤维条索影。', '建议短期（1～3个月）复查薄层胸部CT，或呼吸科/胸外科进一步评估，必要时行PET-CT或穿刺活检；建议戒烟。', 1, 89, '["右肺上叶尖段磨玻璃结节，大小约8×6mm，平均CT值约-620HU","密度较前增高，可见血管穿行，未见明显实性成分","对比12天前胸部CT，结节由约6×5mm增大至8×6mm"]', 1, 90, 'PASS', '肺结节大小、密度及较前变化描述完整，诊断意见明确，建议进一步诊治。', NULL, NULL, NULL, 2, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:00:00'), INTERVAL 2 DAY), INTERVAL 20 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:00:00'), INTERVAL 2 DAY), INTERVAL 20 MINUTE), INTERVAL 30 MINUTE)),
  (24, 24, 3, NULL, 'SUBMITTED', '腰椎MRI平扫示：腰椎生理曲度变直，腰椎椎体边缘见骨质增生。L4/5椎间盘向后突出，突出约6mm，硬膜囊明显受压，左侧侧隐窝变窄；L5/S1椎间盘轻度膨出。腰椎椎体信号未见明显异常，未见明确骨折征象。脊髓圆锥及马尾神经走行尚可，韧带未见明显肥厚。', '1. L4/5椎间盘突出，硬膜囊受压，左侧侧隐窝变窄；2. L5/S1椎间盘轻度膨出；3. 腰椎退行性变。', '建议卧床休息，避免久坐久站及弯腰负重，可配合理疗；如左下肢症状持续加重或出现大小便功能障碍，请脊柱外科就诊。', 1, 87, '["L4/5椎间盘向后突出约6mm，硬膜囊受压，左侧侧隐窝变窄","L5/S1椎间盘轻度膨出，腰椎骨质增生，生理曲度变直","对比22天前腰椎CT，L4/5椎间盘突出相仿"]', 4, 92, 'PASS', 'L4/5椎间盘突出、硬膜囊受压及侧隐窝变窄描述完整，诊断意见明确。', NULL, DATE_SUB(NOW(), INTERVAL 46 MINUTE), NULL, 2, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '15:20:00'), INTERVAL 2 DAY), INTERVAL 20 MINUTE), DATE_SUB(NOW(), INTERVAL 46 MINUTE)),
  (25, 25, 3, 2, 'APPROVED', '胸部CT平扫示：双侧胸廓对称，气管居中。双肺纹理清晰，未见明显实质性病变。纵隔居中，未见明显肿大淋巴结。心影大小形态正常。双侧胸腔未见积液，胸膜未见增厚。', '胸部CT平扫未见明显异常。', '建议保持健康生活方式，定期体检；如有咳嗽、胸痛等不适，请及时就诊。', 0, NULL, NULL, NULL, 97, 'PASS', '正常胸部CT描述完整，纵隔、胸膜及心影均描述清晰，结论明确。', '报告要素齐全，影像所见描述客观，诊断意见明确，同意审核通过。', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '14:25:00'), INTERVAL 6 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '14:25:00'), INTERVAL 6 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE), 1, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '14:25:00'), INTERVAL 6 DAY), INTERVAL 20 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '14:25:00'), INTERVAL 6 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (26, 26, 4, NULL, 'DRAFT', '上腹部CT平扫示：肝脏大小、形态正常，肝实质内见多发类圆形低密度影，最大者位于肝右叶，大小约12×10mm，边界清，密度均匀，CT值约10HU，囊壁薄，未见分隔及钙化。胆囊、胰腺、脾脏及双肾未见明显异常。腹膜后未见明显肿大淋巴结，腹腔未见积液。', '肝多发囊肿，最大约12×10mm，较17天前（约10mm）相仿。', '建议6～12个月复查腹部超声；若囊肿增大或出现右上腹疼痛，请肝胆外科随诊。', 1, 83, '["肝实质内多发类圆形低密度影，最大约12×10mm，边界清，CT值约10HU","囊壁薄，未见分隔及钙化，胆囊、胰腺、脾脏及双肾未见异常","对比17天前腹部CT，最大囊肿约10mm→12mm，相仿"]', 3, 89, 'PASS', '肝多发囊肿大小及边界描述完整，较前相仿，建议合理。', NULL, NULL, NULL, 1, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:05:00'), INTERVAL 7 DAY), INTERVAL 20 MINUTE), DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:05:00'), INTERVAL 7 DAY), INTERVAL 20 MINUTE)),
  (27, 27, 4, 2, 'REJECTED', '双侧苍白球见对称性T1WI高信号，T2WI信号略低。脑实质未见其他异常信号。', '双侧苍白球异常信号，建议结合临床。', '建议进一步检查。', 1, 68, '["双侧苍白球对称性T1WI高信号，T2WI信号略低","肝硬化病史8年，需鉴别锰沉积、钙化及代谢性疾病","建议结合肝功能、血清锰及血钙检查，必要时复查头颅MR"]', 2, 72, 'WARN', '影像所见仅描述双侧苍白球T1高信号，未结合肝硬化病史，未描述脑萎缩等结构，诊断意见笼统。', '影像所见仅描述双侧苍白球信号异常，未结合肝硬化病史分析病因，未描述脑室、脑沟、脑萎缩及有无出血等情况，诊断意见笼统，建议补充鉴别诊断并完善相关检查。', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:50:00'), INTERVAL 9 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:50:00'), INTERVAL 9 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE), 1, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:50:00'), INTERVAL 9 DAY), INTERVAL 20 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:50:00'), INTERVAL 9 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (28, 28, 3, 2, 'APPROVED', '甲状腺彩超示：甲状腺双侧叶大小、形态正常，实质回声均匀。甲状腺右叶中极见低回声结节，大小约6×4mm，边界清晰，形态规则，纵横比小于1，内部回声均匀，未见钙化，CDFI示周边未见明显血流信号。左叶未见明显结节。双侧颈部未见明显肿大淋巴结。', '甲状腺右叶结节（约6×4mm），TI-RADS 3类。', '建议6～12个月复查甲状腺彩超，观察结节大小及形态变化。', 0, NULL, NULL, NULL, 95, 'PASS', '甲状腺结节大小、边界及TI-RADS分类描述完整，建议合理。', '报告要素齐全，影像所见描述客观，诊断意见明确，同意审核通过。', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:15:00'), INTERVAL 5 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:15:00'), INTERVAL 5 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE), 1, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:15:00'), INTERVAL 5 DAY), INTERVAL 20 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:15:00'), INTERVAL 5 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (29, 29, 3, 2, 'APPROVED', '双侧乳腺彩超示：双侧乳腺轮廓对称，腺体层厚度正常，结构清晰，未见明显低回声或囊性结节。CDFI示腺体内未见明显异常血流信号。双侧腋窝未见明显肿大淋巴结。', '双侧乳腺彩超未见明显异常。', '建议定期乳腺自我检查，1年复查乳腺彩超；如有异常，请乳腺外科就诊。', 0, NULL, NULL, NULL, 96, 'PASS', '正常乳腺超声描述完整，结论明确，建议合理。', '报告要素齐全，影像所见描述客观，诊断意见明确，同意审核通过。', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:30:00'), INTERVAL 6 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:30:00'), INTERVAL 6 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE), 1, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:30:00'), INTERVAL 6 DAY), INTERVAL 20 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:30:00'), INTERVAL 6 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (30, 30, 3, 2, 'APPROVED', '胸部CT平扫示：双侧胸廓对称，气管居中。双肺纹理清晰，未见明显实质性病变。纵隔居中，未见明显肿大淋巴结。心影大小形态正常，主动脉壁未见钙化。双侧胸腔未见积液，胸膜未见增厚。', '胸部CT平扫未见明显异常。', '建议保持健康生活方式，戒烟限酒，定期体检。', 0, NULL, NULL, NULL, 96, 'PASS', '正常胸部CT描述完整，未见明显异常，建议合理。', '报告要素齐全，影像所见描述客观，诊断意见明确，同意审核通过。', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:00:00'), INTERVAL 11 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:00:00'), INTERVAL 11 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE), 1, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:00:00'), INTERVAL 11 DAY), INTERVAL 20 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:00:00'), INTERVAL 11 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (31, 31, 3, 2, 'APPROVED', '头颅MRI平扫示：双侧大脑半球对称，脑沟、脑裂稍增宽，脑室系统未见明显扩张，中线结构居中。右侧基底节区见点状长T1长T2信号，FLAIR高信号，DWI未见扩散受限，直径约4mm，边界清。双侧侧脑室旁见少许点状FLAIR高信号。小脑及脑干未见明显异常信号。', '1. 右侧基底节区腔隙灶，直径约4mm；2. 双侧侧脑室旁少许缺血性脱髓鞘改变；3. 轻度脑萎缩。', '建议控制血压、血糖、血脂等危险因素，低盐低脂饮食；6～12个月复查头颅MRI。', 0, NULL, NULL, NULL, 93, 'PASS', '头颅MR影像所见描述完整，诊断意见分项清晰，建议合理。', '头颅MRI描述完整，诊断意见明确，同意通过。', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:10:00'), INTERVAL 18 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:10:00'), INTERVAL 18 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE), 1, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:10:00'), INTERVAL 18 DAY), INTERVAL 20 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:10:00'), INTERVAL 18 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (32, 32, 4, 2, 'APPROVED', '上腹部CT平扫示：肝脏大小、形态尚可，肝右叶见类圆形低密度影，大小约16×14mm，边界清，密度均匀，CT值约12HU，囊壁薄，未见分隔及钙化。余肝实质密度均匀。胆囊、胰腺、脾脏及双肾未见明显异常。腹膜后未见肿大淋巴结，腹腔未见积液。', '肝右叶单纯性肝囊肿（约16×14mm）。', '建议6～12个月复查腹部超声，动态观察囊肿大小变化。', 0, NULL, NULL, NULL, 92, 'PASS', '肝囊肿位置、大小及密度描述完整，诊断意见明确。', '报告要素齐全，影像所见描述客观，诊断意见明确，同意审核通过。', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:25:00'), INTERVAL 16 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:25:00'), INTERVAL 16 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE), 1, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:25:00'), INTERVAL 16 DAY), INTERVAL 20 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:25:00'), INTERVAL 16 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (33, 33, 4, 2, 'APPROVED', '头颅MRI平扫示：双侧大脑半球对称，脑沟、脑裂稍增宽，脑室系统未见明显扩张，中线结构居中。左侧额叶见斑片状FLAIR高信号，大小约10×8mm，边界欠清，DWI未见扩散受限。双侧侧脑室旁见少许点状FLAIR高信号。小脑及脑干未见异常信号。', '1. 左侧额叶斑片状FLAIR高信号，考虑慢性缺血性脱髓鞘改变；2. 脑白质疏松；3. 轻度脑萎缩。', '建议控制血压、血糖、血脂，6～12个月复查头颅MRI。', 0, NULL, NULL, NULL, 91, 'PASS', '头颅MR影像所见完整，诊断意见明确，建议合理。', '报告要素齐全，影像所见描述客观，诊断意见明确，同意审核通过。', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:50:00'), INTERVAL 20 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:50:00'), INTERVAL 20 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE), 1, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:50:00'), INTERVAL 20 DAY), INTERVAL 20 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:50:00'), INTERVAL 20 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (34, 34, 3, 2, 'APPROVED', '胸部CT平扫示：双侧胸廓对称，气管居中。右肺上叶尖段见磨玻璃结节，大小约6×5mm，边界清，密度较淡，平均CT值约-700HU，未见明显实性成分及血管穿行。余双肺野清晰。纵隔居中，未见明显肿大淋巴结。双侧胸腔未见积液，胸膜未见增厚。', '右肺上叶尖段磨玻璃结节（约6×5mm），建议随访。', '建议6～12个月复查薄层胸部CT，观察结节大小及密度变化；戒烟并避免粉尘暴露。', 1, 86, '["右肺上叶尖段磨玻璃结节，大小约6×5mm，边界清，平均CT值约-700HU","未见明显实性成分及血管穿行，余双肺野清晰","纵隔未见明显肿大淋巴结，双侧胸腔未见积液"]', 1, 90, 'PASS', '磨玻璃结节大小、密度及随访建议描述完整，诊断依据充分。', '已复核AI辅助生成内容，结节描述及随访建议完整，同意通过。', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:15:00'), INTERVAL 12 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:15:00'), INTERVAL 12 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE), 1, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:15:00'), INTERVAL 12 DAY), INTERVAL 20 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:15:00'), INTERVAL 12 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (35, 35, 3, 2, 'APPROVED', '胸部CT平扫示：双侧胸廓对称，双肺下叶支气管壁增厚，双肺纹理增粗。右肺下叶见条索状高密度纤维灶，大小约18×5mm，边界清。余双肺未见明显实质性病变。纵隔居中，未见明显肿大淋巴结。主动脉壁见钙化，心影大小形态正常。双侧胸腔未见积液。', '1. 双肺下叶支气管炎表现；2. 右肺下叶纤维灶；3. 主动脉壁钙化。', '建议戒烟、预防呼吸道感染，必要时行肺功能检查；6～12个月复查胸部CT。', 0, NULL, NULL, NULL, 94, 'PASS', '支气管炎、纤维灶及主动脉钙化描述完整，诊断意见明确。', '报告要素齐全，影像所见描述客观，诊断意见明确，同意审核通过。', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:05:00'), INTERVAL 15 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:05:00'), INTERVAL 15 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE), 1, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:05:00'), INTERVAL 15 DAY), INTERVAL 20 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:05:00'), INTERVAL 15 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (36, 36, 3, 2, 'APPROVED', '右膝关节MRI平扫示：右膝关节对位良好，关节腔及髌上囊见长T2信号积液，厚约8mm。内侧半月板后角见线样高信号，未达关节面，考虑I～II度损伤；外侧半月板形态未见明显异常。髌骨软骨轻度毛糙，软骨下骨质未见明显水肿。前后交叉韧带及内、外侧副韧带连续。', '1. 右膝关节积液；2. 右膝内侧半月板后角I～II度损伤；3. 髌骨软骨轻度退变。', '建议减少负重及剧烈运动，加强股四头肌功能锻炼；必要时骨科随诊。', 0, NULL, NULL, NULL, 93, 'PASS', '右膝积液及半月板损伤描述完整，诊断意见明确。', '报告要素齐全，影像所见描述客观，诊断意见明确，同意审核通过。', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 19 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 19 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE), 1, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 19 DAY), INTERVAL 20 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 19 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (37, 37, 3, 2, 'APPROVED', '腰椎CT平扫示：腰椎生理曲度变直，腰椎椎体边缘见骨质增生。L4/5椎间盘向左后方突出，突出约5mm，硬膜囊前缘及左侧神经根受压，左侧侧隐窝变窄；L5/S1椎间盘未见明显突出。骨窗示骨质结构完整，未见明显骨折征象。', '1. L4/5椎间盘向左后方突出，左侧神经根受压；2. 腰椎退行性变。', '建议卧床休息，避免久坐及弯腰负重；可配合理疗及对症止痛。如左下肢症状加重，请脊柱外科就诊。', 0, NULL, NULL, NULL, 92, 'PASS', 'L4/5椎间盘突出及神经根受压描述完整，诊断意见明确。', '报告要素齐全，影像所见描述客观，诊断意见明确，同意审核通过。', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:40:00'), INTERVAL 22 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:40:00'), INTERVAL 22 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE), 1, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:40:00'), INTERVAL 22 DAY), INTERVAL 20 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:40:00'), INTERVAL 22 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (38, 38, 3, 2, 'APPROVED', '胸部CT平扫示：双侧胸廓对称，气管居中。右肺上叶见磨玻璃结节，大小约5×4mm，边界清，密度较淡，平均CT值约-710HU，未见明显实性成分，纵隔未见明显肿大淋巴结。余双肺野清晰。主动脉壁见点状钙化。双侧胸腔未见积液，胸膜未见增厚。', '1. 右肺上叶磨玻璃结节（约5×4mm），建议随访；2. 主动脉壁点状钙化。', '建议6～12个月复查薄层胸部CT，观察结节大小及密度变化；戒烟并避免二手烟暴露。', 1, 84, '["右肺上叶磨玻璃结节，大小约5×4mm，边界清，平均CT值约-710HU","未见明显实性成分，纵隔未见明显肿大淋巴结","主动脉壁点状钙化，双侧胸腔未见积液"]', 1, 89, 'PASS', '右肺磨玻璃结节描述完整，建议明确，随访周期合理。', '已复核AI辅助生成内容，描述完整，同意通过。', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '08:50:00'), INTERVAL 13 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '08:50:00'), INTERVAL 13 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE), 1, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '08:50:00'), INTERVAL 13 DAY), INTERVAL 20 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '08:50:00'), INTERVAL 13 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (39, 39, 4, 2, 'APPROVED', '上腹部CT平扫示：肝脏大小、形态正常，肝实质内见多发小囊状低密度影，最大者位于肝右叶，大小约10×8mm，边界清，密度均匀，CT值约9HU，囊壁未见增厚，未见分隔及钙化。胆囊、胰腺、脾脏及双肾未见明显异常。腹膜后未见肿大淋巴结，腹腔未见积液。', '肝多发小囊肿，最大约10×8mm。', '建议6～12个月复查腹部超声，动态观察囊肿大小变化。', 0, NULL, NULL, NULL, 91, 'PASS', '肝多发小囊肿描述完整，诊断意见明确，建议合理。', '报告要素齐全，影像所见描述客观，诊断意见明确，同意审核通过。', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:30:00'), INTERVAL 17 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:30:00'), INTERVAL 17 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE), 1, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:30:00'), INTERVAL 17 DAY), INTERVAL 20 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:30:00'), INTERVAL 17 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (40, 40, 3, 2, 'APPROVED', '头颅CT平扫示：双侧大脑半球对称，脑沟、脑裂稍增宽，脑室系统未见明显扩张，中线结构居中。右侧基底节区见小片状低密度灶，大小约8×6mm，边界欠清，CT值约20HU，周围未见明显水肿，未见出血征象。双侧脑室旁白质密度稍减低。颅骨未见骨折征象。', '1. 右侧基底节区腔隙灶（约8×6mm）；2. 脑白质疏松；3. 轻度脑萎缩。', '建议控制血压、血糖、血脂等危险因素，6～12个月复查头颅CT或MRI。', 0, NULL, NULL, NULL, 92, 'PASS', '右侧基底节区腔隙灶及脑白质疏松描述完整，诊断意见明确，建议合理。', '报告要素齐全，影像所见描述客观，诊断意见明确，同意审核通过。', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:50:00'), INTERVAL 13 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:50:00'), INTERVAL 13 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE), 1, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:50:00'), INTERVAL 13 DAY), INTERVAL 20 MINUTE), DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:50:00'), INTERVAL 13 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE));

-- ------------------------------------------------------------
-- 6. 报告版本（每份报告至少 v1；current_version=2 的 5 份报告补 v2，v2 与报告当前文本一致）
-- ------------------------------------------------------------
INSERT INTO report_version (report_id, version_no, findings, impression, recommendation, change_source, change_note, created_by, created_at) VALUES
  (2, 1, '头颅MRI平扫：双侧大脑半球对称，右侧基底节区见点状异常信号，考虑腔隙灶。脑室系统未见明显异常。', '右侧基底节区腔隙灶。', '建议复查。', 'AI', 'AI生成初稿并保存', 3, DATE_ADD(TIMESTAMP(CURDATE(), '08:05:00'), INTERVAL 20 MINUTE)),
  (2, 2, '头颅MRI平扫示：双侧大脑半球对称，脑沟、脑裂稍增宽，脑室系统未见明显扩张，中线结构居中。右侧基底节区见点状长T1长T2信号，FLAIR呈高信号，DWI未见扩散受限，直径约5mm，边界清，周围未见明显水肿。双侧额叶皮层下见少许点状FLAIR高信号，直径均小于3mm。小脑及脑干未见异常信号。', '1. 右侧基底节区腔隙灶，直径约5mm，较18天前相仿；2. 双侧额叶皮层下少许缺血性脱髓鞘改变；3. 轻度脑萎缩。', '建议控制血压、血糖、血脂等脑血管病危险因素，低盐低脂饮食；6～12个月复查头颅MRI。如出现肢体无力、言语不清等新发症状，请及时神经内科就诊。', 'MANUAL', '补充DWI及FLAIR信号描述，结合既往对比并完善随访建议后保存', 3, DATE_ADD(DATE_ADD(TIMESTAMP(CURDATE(), '08:05:00'), INTERVAL 20 MINUTE), INTERVAL 30 MINUTE)),
  (3, 1, '上腹部CT平扫示：肝脏大小、形态尚可，肝右叶见类圆形低密度影，大小约18×15mm，边界清，密度均匀，CT值约13HU，囊壁未见增厚，内部未见分隔及钙化。其余肝实质密度均匀。胆囊形态正常，壁不厚，腔内未见结石影。胰腺、脾脏及双肾未见明显异常。腹膜后未见肿大淋巴结，腹腔未见积液。', '1. 肝右叶单纯性肝囊肿（约18×15mm），较16天前（约16mm）略增大；2. 余上腹部CT平扫未见明显异常。', '建议6～12个月复查腹部超声，动态观察囊肿大小变化；避免剧烈运动及腹部外伤。如出现右上腹疼痛、发热等，请肝胆外科就诊。', 'AI', 'AI生成初稿并保存', 4, DATE_ADD(TIMESTAMP(CURDATE(), '08:20:00'), INTERVAL 20 MINUTE)),
  (4, 1, '甲状腺彩超示：甲状腺双侧叶大小、形态正常，实质回声均匀。甲状腺右叶中极见低回声结节，大小约8×5mm，边界清晰，形态规则，纵横比小于1，内部回声均匀，未见明显钙化，CDFI示周边未见明显血流信号。余腺体未见明显结节。双侧颈部未见明显肿大淋巴结。', '甲状腺右叶结节（约8×5mm），TI-RADS 3类。', '建议6～12个月复查甲状腺彩超；如结节增大或出现声音嘶哑、吞咽不适，请内分泌科/甲状腺外科随诊。', 'INITIAL', '初次保存报告', 4, DATE_ADD(TIMESTAMP(CURDATE(), '08:40:00'), INTERVAL 20 MINUTE)),
  (7, 1, '甲状腺彩超示：甲状腺双侧叶大小、形态正常，实质回声均匀。甲状腺左叶下极见低回声结节，大小约5×3mm，边界清晰，形态规则，内部回声均匀，未见明显钙化。甲状腺右叶中极见低回声结节，大小约6×4mm，边界清晰，形态规则。CDFI示结节内部及周边未见明显异常血流信号。双侧颈部未见明显肿大淋巴结。', '1. 甲状腺左叶结节（约5×3mm），较前缩小；2. 甲状腺右叶结节（约6×4mm），较前相仿；TI-RADS 3类。', '建议继续6～12个月复查甲状腺彩超，动态观察两枚结节大小及形态变化。', 'INITIAL', '初次保存报告', 4, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '08:30:00'), INTERVAL 1 DAY), INTERVAL 20 MINUTE)),
  (8, 1, '胸部CT平扫：右肺下叶见磨玻璃结节，考虑良性病变可能。双肺未见明显实质性病变。', '右肺下叶磨玻璃结节。', '建议随访复查。', 'AI', 'AI生成初稿并保存', 3, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:30:00'), INTERVAL 2 DAY), INTERVAL 20 MINUTE)),
  (8, 2, '胸部CT平扫示：双侧胸廓对称，气管居中。右肺下叶背段见磨玻璃结节，大小约5×4mm，边界清晰，密度较淡，平均CT值约-680HU，未见明显实性成分及血管穿行。余双肺野未见明确实质性病变。纵隔居中，未见明显肿大淋巴结。心影大小形态正常。双侧胸腔未见积液，胸膜未见增厚。', '右肺下叶背段磨玻璃结节（约5×4mm），考虑良性或低危病变可能，建议随访。', '建议6～12个月复查薄层胸部CT，观察结节大小及密度变化；戒烟并避免二手烟及粉尘暴露。如结节增大或密度增高，请呼吸科或胸外科进一步诊治。', 'MANUAL', '补充结节测量值、密度特征及随访建议后保存', 3, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:30:00'), INTERVAL 2 DAY), INTERVAL 20 MINUTE), INTERVAL 35 MINUTE)),
  (9, 1, '双侧乳腺轮廓对称，腺体层厚度正常，结构稍紊乱。右乳外上象限见低回声结节，大小约14×8mm，边界欠清，形态不规则，纵横比小于1，内部回声不均匀，可见点状强回声，CDFI示结节内部少量血流信号。左乳未见明显结节。双侧腋窝未见明显肿大淋巴结。', '右乳外上象限结节（约14×8mm），BI-RADS 4a类，建议进一步检查。', '建议乳腺外科就诊，行超声引导下穿刺活检明确病理；或3个月后复查乳腺彩超，密切观察结节大小及形态变化。', 'AI', 'AI生成初稿并保存', 3, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:10:00'), INTERVAL 1 DAY), INTERVAL 20 MINUTE)),
  (10, 1, '头颅CT平扫：未见明显异常。', '头颅CT平扫未见明显异常。', '建议结合临床。', 'INITIAL', '初次保存报告', 4, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:15:00'), INTERVAL 3 DAY), INTERVAL 20 MINUTE)),
  (11, 1, '右膝关节MRI平扫：右膝关节腔及髌上囊见积液，较前减少。内侧半月板后角见线样高信号。', '1. 右膝关节积液；2. 右膝内侧半月板后角损伤。', '建议骨科随诊。', 'AI', 'AI生成初稿并保存', 3, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 4 DAY), INTERVAL 20 MINUTE)),
  (11, 2, '右膝关节MRI平扫示：右膝关节对位良好，关节腔及髌上囊见少量长T2信号积液，厚约4mm，较前次（约8mm）减少。内侧半月板后角见线样高信号，未达关节面，范围约I～II度损伤；外侧半月板形态未见明显异常。髌骨软骨轻度毛糙，软骨下骨质未见明显水肿。前后交叉韧带及内、外侧副韧带连续。股骨下端及胫骨上端骨髓信号未见异常。', '1. 右膝关节少量积液，较前减少；2. 右膝内侧半月板后角I～II度损伤；3. 髌骨软骨轻度退变。', '建议减少负重及剧烈运动，加强股四头肌功能锻炼；疼痛明显时可口服非甾体抗炎药。如关节肿痛加重或出现交锁，请骨科随诊。', 'MANUAL', '补充积液量测量、半月板描述及既往对比后保存', 3, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 4 DAY), INTERVAL 20 MINUTE), INTERVAL 30 MINUTE)),
  (12, 1, '上腹部CT平扫示：肝脏体积缩小，表面呈结节状，肝裂增宽，肝实质密度不均。脾脏增大，前后径约55mm。腹腔内见液体密度影，肝脾周及盆腔可见，最大前后径约30mm。门静脉主干增宽，约16mm；食管胃底静脉迂曲扩张。胆囊壁增厚，胰腺及双肾未见明显异常。腹膜后未见明显肿大淋巴结。', '1. 肝硬化失代偿期，门静脉高压，脾大；2. 腹腔积液；3. 食管胃底静脉曲张，胆囊壁增厚。', '建议消化内科/肝病科住院进一步评估，完善肝功能、凝血功能及胃镜检查；限盐利尿，避免诱因，警惕消化道出血及肝性脑病。', 'INITIAL', '初次保存报告', 3, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:40:00'), INTERVAL 3 DAY), INTERVAL 20 MINUTE)),
  (13, 1, '甲状腺彩超示：甲状腺左、右双侧叶大小、形态正常，实质回声均匀，未见明确结节及占位性病变。CDFI示腺体内血流信号正常。双侧颈部及锁骨上区未见明显肿大淋巴结。', '甲状腺彩超未见明显异常。', '建议保持规律作息，定期健康体检；如发现颈部增粗或声音嘶哑，请内分泌科随诊。', 'INITIAL', '初次保存报告', 4, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '08:15:00'), INTERVAL 8 DAY), INTERVAL 20 MINUTE)),
  (15, 1, '头颅MRI平扫示：双侧大脑半球对称，脑沟、脑裂增宽，脑室系统略扩张，中线结构居中。左侧额叶见斑片状FLAIR高信号，大小约12×9mm，边界欠清，DWI未见明显扩散受限。双侧侧脑室旁及半卵圆中心见少许点状FLAIR高信号。小脑、脑干未见明显异常信号。', '1. 左侧额叶斑片状FLAIR高信号，考虑慢性缺血性脱髓鞘改变；2. 脑白质疏松；3. 轻度脑萎缩。', '建议控制血压、血糖、血脂，规律随访；必要时行头颅MRI增强检查。如出现新发神经功能缺损，请及时神经内科就诊。', 'INITIAL', '初次保存报告', 4, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:45:00'), INTERVAL 8 DAY), INTERVAL 20 MINUTE)),
  (16, 1, '胸部CT平扫示：双侧胸廓对称，双肺下叶支气管壁增厚，双肺纹理增粗。右肺下叶见条索状高密度纤维灶，大小约18×5mm，边界清，较前缩小。余双肺未见明显实质性病变。纵隔居中，未见明显肿大淋巴结。主动脉壁见钙化，心影大小形态正常。双侧胸腔未见积液。', '1. 慢性支气管炎表现，较前好转；2. 右肺下叶纤维灶，较前缩小；3. 主动脉壁钙化。', '建议戒烟、预防呼吸道感染，必要时行肺功能检查；6～12个月复查胸部CT。', 'AI', 'AI生成初稿并保存', 3, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:05:00'), INTERVAL 6 DAY), INTERVAL 20 MINUTE)),
  (17, 1, '腰椎CT平扫示：腰椎生理曲度变直，椎体边缘见骨质增生。L4/5椎间盘向左后方突出，突出约5mm，硬膜囊前缘及左侧神经根受压，左侧侧隐窝变窄；L5/S1椎间盘未见明显突出。骨窗示骨质结构完整，未见明显骨折征象。黄韧带未见明显增厚。', '1. L4/5椎间盘向左后方突出，左侧神经根受压；2. 腰椎退行性变。', '建议卧床休息，避免久坐及弯腰负重；可配合理疗及对症止痛。如左下肢麻木无力加重或大小便功能障碍，请脊柱外科急诊就诊。', 'INITIAL', '初次保存报告', 3, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:30:00'), INTERVAL 1 DAY), INTERVAL 20 MINUTE)),
  (18, 1, '颈部血管彩超示：双侧颈总动脉、颈内动脉及颈外动脉走行正常，内中膜毛糙、增厚。右侧颈动脉分叉处见混合回声斑块，大小约7.5×2.2mm，管腔未见明显狭窄，峰值流速约78cm/s。左侧颈动脉未见明显斑块。双侧椎动脉血流方向正常，未见明显异常。', '右侧颈动脉分叉处斑块形成（约7.5×2.2mm），管腔未见明显狭窄。', '建议低盐低脂饮食，戒烟限酒，控制血压、血糖及血脂；6～12个月复查颈部血管彩超，必要时神经内科随诊。', 'INITIAL', '初次保存报告', 4, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '08:50:00'), INTERVAL 10 DAY), INTERVAL 20 MINUTE)),
  (19, 1, '右膝关节正侧位片示：右膝关节间隙变窄，关节边缘骨质增生，胫骨髁间棘变尖。未见明显骨折征象。', '右膝关节退行性变。', '建议骨科随诊。', 'INITIAL', '初次保存报告', 3, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:20:00'), INTERVAL 7 DAY), INTERVAL 20 MINUTE)),
  (20, 1, '盆腔MRI平扫示：子宫前倾前屈位，子宫体大小约78×58×72mm，子宫前壁肌层内见类圆形结节，大小约28×24mm，边界清，T2WI呈低信号，DWI未见扩散受限。子宫内膜线居中，厚约6mm。双侧卵巢形态大小正常，双侧附件区未见明显异常信号。盆腔内未见积液，双侧髂血管旁未见肿大淋巴结。', '子宫前壁肌壁间肌瘤（约28×24mm），建议随访。', '建议6～12个月复查妇科超声，观察肌瘤大小变化；若月经量增多、经期延长或出现下腹压迫症状，请妇科就诊。', 'AI', 'AI生成初稿并保存', 4, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:35:00'), INTERVAL 5 DAY), INTERVAL 20 MINUTE)),
  (21, 1, '胸部CT平扫：右肺上叶见磨玻璃结节，较前增大，密度增高。双肺见少许条索影。', '右肺上叶磨玻璃结节，较前增大。', '建议进一步检查。', 'AI', 'AI生成初稿并保存', 3, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:00:00'), INTERVAL 2 DAY), INTERVAL 20 MINUTE)),
  (21, 2, '胸部CT平扫示：双侧胸廓对称，气管居中。右肺上叶尖段见磨玻璃结节，大小约8×6mm，边界尚清，密度较前增高，平均CT值约-620HU，可见血管穿行，未见明显实性成分。余双肺见少许细索条影。纵隔居中，未见明显肿大淋巴结。双侧胸腔未见积液。', '1. 右肺上叶尖段磨玻璃结节（约8×6mm），较12天前（约6×5mm）增大，密度增高，建议进一步检查；2. 双肺少许纤维条索影。', '建议短期（1～3个月）复查薄层胸部CT，或呼吸科/胸外科进一步评估，必要时行PET-CT或穿刺活检；建议戒烟。', 'MANUAL', '补充结节测量值、CT值及与既往对比后保存', 3, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:00:00'), INTERVAL 2 DAY), INTERVAL 20 MINUTE), INTERVAL 30 MINUTE)),
  (24, 1, '腰椎MRI平扫：L4/5椎间盘向后突出，腰椎生理曲度变直，椎体边缘骨质增生。', '1. L4/5椎间盘突出；2. 腰椎退行性变。', '建议卧床休息，骨科随诊。', 'AI', 'AI生成初稿并保存', 3, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '15:20:00'), INTERVAL 2 DAY), INTERVAL 20 MINUTE)),
  (24, 2, '腰椎MRI平扫示：腰椎生理曲度变直，腰椎椎体边缘见骨质增生。L4/5椎间盘向后突出，突出约6mm，硬膜囊明显受压，左侧侧隐窝变窄；L5/S1椎间盘轻度膨出。腰椎椎体信号未见明显异常，未见明确骨折征象。脊髓圆锥及马尾神经走行尚可，韧带未见明显肥厚。', '1. L4/5椎间盘突出，硬膜囊受压，左侧侧隐窝变窄；2. L5/S1椎间盘轻度膨出；3. 腰椎退行性变。', '建议卧床休息，避免久坐久站及弯腰负重，可配合理疗；如左下肢症状持续加重或出现大小便功能障碍，请脊柱外科就诊。', 'MANUAL', '补充硬膜囊受压、侧隐窝及L5/S1椎间盘描述后保存', 3, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '15:20:00'), INTERVAL 2 DAY), INTERVAL 20 MINUTE), INTERVAL 30 MINUTE)),
  (25, 1, '胸部CT平扫示：双侧胸廓对称，气管居中。双肺纹理清晰，未见明显实质性病变。纵隔居中，未见明显肿大淋巴结。心影大小形态正常。双侧胸腔未见积液，胸膜未见增厚。', '胸部CT平扫未见明显异常。', '建议保持健康生活方式，定期体检；如有咳嗽、胸痛等不适，请及时就诊。', 'INITIAL', '初次保存报告', 3, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '14:25:00'), INTERVAL 6 DAY), INTERVAL 20 MINUTE)),
  (26, 1, '上腹部CT平扫示：肝脏大小、形态正常，肝实质内见多发类圆形低密度影，最大者位于肝右叶，大小约12×10mm，边界清，密度均匀，CT值约10HU，囊壁薄，未见分隔及钙化。胆囊、胰腺、脾脏及双肾未见明显异常。腹膜后未见明显肿大淋巴结，腹腔未见积液。', '肝多发囊肿，最大约12×10mm，较17天前（约10mm）相仿。', '建议6～12个月复查腹部超声；若囊肿增大或出现右上腹疼痛，请肝胆外科随诊。', 'AI', 'AI生成初稿并保存', 4, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:05:00'), INTERVAL 7 DAY), INTERVAL 20 MINUTE)),
  (27, 1, '双侧苍白球见对称性T1WI高信号，T2WI信号略低。脑实质未见其他异常信号。', '双侧苍白球异常信号，建议结合临床。', '建议进一步检查。', 'AI', 'AI生成初稿并保存', 4, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:50:00'), INTERVAL 9 DAY), INTERVAL 20 MINUTE)),
  (28, 1, '甲状腺彩超示：甲状腺双侧叶大小、形态正常，实质回声均匀。甲状腺右叶中极见低回声结节，大小约6×4mm，边界清晰，形态规则，纵横比小于1，内部回声均匀，未见钙化，CDFI示周边未见明显血流信号。左叶未见明显结节。双侧颈部未见明显肿大淋巴结。', '甲状腺右叶结节（约6×4mm），TI-RADS 3类。', '建议6～12个月复查甲状腺彩超，观察结节大小及形态变化。', 'INITIAL', '初次保存报告', 3, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:15:00'), INTERVAL 5 DAY), INTERVAL 20 MINUTE)),
  (29, 1, '双侧乳腺彩超示：双侧乳腺轮廓对称，腺体层厚度正常，结构清晰，未见明显低回声或囊性结节。CDFI示腺体内未见明显异常血流信号。双侧腋窝未见明显肿大淋巴结。', '双侧乳腺彩超未见明显异常。', '建议定期乳腺自我检查，1年复查乳腺彩超；如有异常，请乳腺外科就诊。', 'INITIAL', '初次保存报告', 3, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:30:00'), INTERVAL 6 DAY), INTERVAL 20 MINUTE)),
  (30, 1, '胸部CT平扫示：双侧胸廓对称，气管居中。双肺纹理清晰，未见明显实质性病变。纵隔居中，未见明显肿大淋巴结。心影大小形态正常，主动脉壁未见钙化。双侧胸腔未见积液，胸膜未见增厚。', '胸部CT平扫未见明显异常。', '建议保持健康生活方式，戒烟限酒，定期体检。', 'INITIAL', '初次保存报告', 3, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:00:00'), INTERVAL 11 DAY), INTERVAL 20 MINUTE)),
  (31, 1, '头颅MRI平扫示：双侧大脑半球对称，脑沟、脑裂稍增宽，脑室系统未见明显扩张，中线结构居中。右侧基底节区见点状长T1长T2信号，FLAIR高信号，DWI未见扩散受限，直径约4mm，边界清。双侧侧脑室旁见少许点状FLAIR高信号。小脑及脑干未见明显异常信号。', '1. 右侧基底节区腔隙灶，直径约4mm；2. 双侧侧脑室旁少许缺血性脱髓鞘改变；3. 轻度脑萎缩。', '建议控制血压、血糖、血脂等危险因素，低盐低脂饮食；6～12个月复查头颅MRI。', 'INITIAL', '初次保存报告', 3, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:10:00'), INTERVAL 18 DAY), INTERVAL 20 MINUTE)),
  (32, 1, '上腹部CT平扫示：肝脏大小、形态尚可，肝右叶见类圆形低密度影，大小约16×14mm，边界清，密度均匀，CT值约12HU，囊壁薄，未见分隔及钙化。余肝实质密度均匀。胆囊、胰腺、脾脏及双肾未见明显异常。腹膜后未见肿大淋巴结，腹腔未见积液。', '肝右叶单纯性肝囊肿（约16×14mm）。', '建议6～12个月复查腹部超声，动态观察囊肿大小变化。', 'INITIAL', '初次保存报告', 4, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:25:00'), INTERVAL 16 DAY), INTERVAL 20 MINUTE)),
  (33, 1, '头颅MRI平扫示：双侧大脑半球对称，脑沟、脑裂稍增宽，脑室系统未见明显扩张，中线结构居中。左侧额叶见斑片状FLAIR高信号，大小约10×8mm，边界欠清，DWI未见扩散受限。双侧侧脑室旁见少许点状FLAIR高信号。小脑及脑干未见异常信号。', '1. 左侧额叶斑片状FLAIR高信号，考虑慢性缺血性脱髓鞘改变；2. 脑白质疏松；3. 轻度脑萎缩。', '建议控制血压、血糖、血脂，6～12个月复查头颅MRI。', 'INITIAL', '初次保存报告', 4, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:50:00'), INTERVAL 20 DAY), INTERVAL 20 MINUTE)),
  (34, 1, '胸部CT平扫示：双侧胸廓对称，气管居中。右肺上叶尖段见磨玻璃结节，大小约6×5mm，边界清，密度较淡，平均CT值约-700HU，未见明显实性成分及血管穿行。余双肺野清晰。纵隔居中，未见明显肿大淋巴结。双侧胸腔未见积液，胸膜未见增厚。', '右肺上叶尖段磨玻璃结节（约6×5mm），建议随访。', '建议6～12个月复查薄层胸部CT，观察结节大小及密度变化；戒烟并避免粉尘暴露。', 'AI', 'AI生成初稿并保存', 3, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:15:00'), INTERVAL 12 DAY), INTERVAL 20 MINUTE)),
  (35, 1, '胸部CT平扫示：双侧胸廓对称，双肺下叶支气管壁增厚，双肺纹理增粗。右肺下叶见条索状高密度纤维灶，大小约18×5mm，边界清。余双肺未见明显实质性病变。纵隔居中，未见明显肿大淋巴结。主动脉壁见钙化，心影大小形态正常。双侧胸腔未见积液。', '1. 双肺下叶支气管炎表现；2. 右肺下叶纤维灶；3. 主动脉壁钙化。', '建议戒烟、预防呼吸道感染，必要时行肺功能检查；6～12个月复查胸部CT。', 'INITIAL', '初次保存报告', 3, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:05:00'), INTERVAL 15 DAY), INTERVAL 20 MINUTE)),
  (36, 1, '右膝关节MRI平扫示：右膝关节对位良好，关节腔及髌上囊见长T2信号积液，厚约8mm。内侧半月板后角见线样高信号，未达关节面，考虑I～II度损伤；外侧半月板形态未见明显异常。髌骨软骨轻度毛糙，软骨下骨质未见明显水肿。前后交叉韧带及内、外侧副韧带连续。', '1. 右膝关节积液；2. 右膝内侧半月板后角I～II度损伤；3. 髌骨软骨轻度退变。', '建议减少负重及剧烈运动，加强股四头肌功能锻炼；必要时骨科随诊。', 'INITIAL', '初次保存报告', 3, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 19 DAY), INTERVAL 20 MINUTE)),
  (37, 1, '腰椎CT平扫示：腰椎生理曲度变直，腰椎椎体边缘见骨质增生。L4/5椎间盘向左后方突出，突出约5mm，硬膜囊前缘及左侧神经根受压，左侧侧隐窝变窄；L5/S1椎间盘未见明显突出。骨窗示骨质结构完整，未见明显骨折征象。', '1. L4/5椎间盘向左后方突出，左侧神经根受压；2. 腰椎退行性变。', '建议卧床休息，避免久坐及弯腰负重；可配合理疗及对症止痛。如左下肢症状加重，请脊柱外科就诊。', 'INITIAL', '初次保存报告', 3, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:40:00'), INTERVAL 22 DAY), INTERVAL 20 MINUTE)),
  (38, 1, '胸部CT平扫示：双侧胸廓对称，气管居中。右肺上叶见磨玻璃结节，大小约5×4mm，边界清，密度较淡，平均CT值约-710HU，未见明显实性成分，纵隔未见明显肿大淋巴结。余双肺野清晰。主动脉壁见点状钙化。双侧胸腔未见积液，胸膜未见增厚。', '1. 右肺上叶磨玻璃结节（约5×4mm），建议随访；2. 主动脉壁点状钙化。', '建议6～12个月复查薄层胸部CT，观察结节大小及密度变化；戒烟并避免二手烟暴露。', 'AI', 'AI生成初稿并保存', 3, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '08:50:00'), INTERVAL 13 DAY), INTERVAL 20 MINUTE)),
  (39, 1, '上腹部CT平扫示：肝脏大小、形态正常，肝实质内见多发小囊状低密度影，最大者位于肝右叶，大小约10×8mm，边界清，密度均匀，CT值约9HU，囊壁未见增厚，未见分隔及钙化。胆囊、胰腺、脾脏及双肾未见明显异常。腹膜后未见肿大淋巴结，腹腔未见积液。', '肝多发小囊肿，最大约10×8mm。', '建议6～12个月复查腹部超声，动态观察囊肿大小变化。', 'INITIAL', '初次保存报告', 4, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:30:00'), INTERVAL 17 DAY), INTERVAL 20 MINUTE)),
  (40, 1, '头颅CT平扫示：双侧大脑半球对称，脑沟、脑裂稍增宽，脑室系统未见明显扩张，中线结构居中。右侧基底节区见小片状低密度灶，大小约8×6mm，边界欠清，CT值约20HU，周围未见明显水肿，未见出血征象。双侧脑室旁白质密度稍减低。颅骨未见骨折征象。', '1. 右侧基底节区腔隙灶（约8×6mm）；2. 脑白质疏松；3. 轻度脑萎缩。', '建议控制血压、血糖、血脂等危险因素，6～12个月复查头颅CT或MRI。', 'INITIAL', '初次保存报告', 3, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:50:00'), INTERVAL 13 DAY), INTERVAL 20 MINUTE));

-- ------------------------------------------------------------
-- 7. 质控记录（34 条最新记录 id 同 report；另给 5 份修改稿保留 101–105 旧版 WARN 质控记录）
--    分数：PASS≥85；WARN 70–84（3 份被退回报告 72/74/76，属内容质量问题被退回，并非 QC FAIL）
-- ------------------------------------------------------------
INSERT INTO qc_record (id, report_id, score, level, summary, issues_json, engine, model, created_at) VALUES
  (2, 2, 94, 'PASS', '报告要素齐全，影像所见描述完整，诊断意见分项清晰，建议具体，未发现明显质控缺陷。', '[]', 'RULE_V1', NULL, DATE_SUB(NOW(), INTERVAL 75 MINUTE)),
  (3, 3, 92, 'PASS', '影像所见描述具体，测量值及定位准确，诊断意见与建议合理，结构完整。', '[]', 'RULE_V1', NULL, DATE_ADD(TIMESTAMP(CURDATE(), '08:20:00'), INTERVAL 20 MINUTE)),
  (4, 4, 96, 'PASS', '甲状腺结节大小、边界、形态及TI-RADS分类描述完整，诊断意见明确，建议适当。', '[]', 'RULE_V1', NULL, DATE_SUB(NOW(), INTERVAL 60 MINUTE)),
  (7, 7, 95, 'PASS', '影像所见与诊断意见一致，测量值完整，随访建议明确。', '[]', 'RULE_V1', NULL, DATE_SUB(NOW(), INTERVAL 210 MINUTE)),
  (8, 8, 92, 'PASS', '肺结节大小、密度及随访建议描述完整，诊断依据充分。', '[]', 'RULE_V1', NULL, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:30:00'), INTERVAL 2 DAY), INTERVAL 20 MINUTE), INTERVAL 35 MINUTE)),
  (9, 9, 90, 'PASS', '结节部位、大小、边缘及BI-RADS分类描述完整，建议进一步检查合理。', '[]', 'RULE_V1', NULL, DATE_SUB(NOW(), INTERVAL 66 MINUTE)),
  (10, 10, 76, 'WARN', '影像所见过于简略，缺少病灶大小、边界及密度等关键征象，未给出诊断意见及建议。', '[{"code":"QC-CONTENT-01","severity":"HIGH","message":"影像所见过于简略，缺少脑实质、脑室系统、中线结构及颅骨等必要描述"},{"code":"QC-IMPRESSION-02","severity":"MEDIUM","message":"未给出明确诊断意见，未说明检查目的"},{"code":"QC-REC-03","severity":"LOW","message":"建议内容过于简单，缺乏针对性"}]', 'RULE_V1', NULL, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:15:00'), INTERVAL 3 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE)),
  (11, 11, 93, 'PASS', '右膝积液、半月板及软骨情况描述完整，较前对比明确，建议合理。', '[]', 'RULE_V1', NULL, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 4 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE)),
  (12, 12, 91, 'PASS', '肝硬化、脾大、腹水及门静脉增宽等征象描述完整，诊断意见明确。', '[]', 'RULE_V1', NULL, DATE_SUB(NOW(), INTERVAL 60 MINUTE)),
  (13, 13, 97, 'PASS', '正常甲状腺超声描述完整，结论明确，建议合理，未发现明显缺陷。', '[]', 'RULE_V1', NULL, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '08:15:00'), INTERVAL 8 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE)),
  (15, 15, 88, 'PASS', '影像所见描述较完整，诊断意见明确，建议合理，未发现明显质控缺陷。', '[]', 'RULE_V1', NULL, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:45:00'), INTERVAL 8 DAY), INTERVAL 20 MINUTE)),
  (16, 16, 95, 'PASS', '胸部炎症、纤维灶及主动脉钙化描述完整，较前对比清晰，建议合理。', '[]', 'RULE_V1', NULL, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:05:00'), INTERVAL 6 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE)),
  (17, 17, 92, 'PASS', 'L4/5椎间盘突出及左侧神经根受压描述完整，诊断意见明确。', '[]', 'RULE_V1', NULL, DATE_SUB(NOW(), INTERVAL 52 MINUTE)),
  (18, 18, 94, 'PASS', '颈动脉斑块位置、大小及管腔狭窄程度描述完整，建议合理。', '[]', 'RULE_V1', NULL, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '08:50:00'), INTERVAL 10 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE)),
  (19, 19, 74, 'WARN', '影像所见仅描述退行性改变，未测量关节间隙宽度，未描述周围软组织，诊断意见及建议不完整。', '[{"code":"QC-CONTENT-01","severity":"HIGH","message":"影像所见过于简略，未描述髌骨、股骨及胫骨骨质情况"},{"code":"QC-MEASURE-02","severity":"MEDIUM","message":"未测量关节间隙宽度，未描述周围软组织"},{"code":"QC-IMPRESSION-03","severity":"MEDIUM","message":"诊断意见不完整，未分项列出半月板、韧带及软骨情况"}]', 'RULE_V1', NULL, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:20:00'), INTERVAL 7 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE)),
  (20, 20, 93, 'PASS', '子宫肌瘤位置、大小及信号特征描述完整，诊断意见明确，建议合理。', '[]', 'RULE_V1', NULL, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:35:00'), INTERVAL 5 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE)),
  (21, 21, 90, 'PASS', '肺结节大小、密度及较前变化描述完整，诊断意见明确，建议进一步诊治。', '[]', 'RULE_V1', NULL, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:00:00'), INTERVAL 2 DAY), INTERVAL 20 MINUTE), INTERVAL 30 MINUTE)),
  (24, 24, 92, 'PASS', 'L4/5椎间盘突出、硬膜囊受压及侧隐窝变窄描述完整，诊断意见明确。', '[]', 'RULE_V1', NULL, DATE_SUB(NOW(), INTERVAL 46 MINUTE)),
  (25, 25, 97, 'PASS', '正常胸部CT描述完整，纵隔、胸膜及心影均描述清晰，结论明确。', '[]', 'RULE_V1', NULL, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '14:25:00'), INTERVAL 6 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE)),
  (26, 26, 89, 'PASS', '肝多发囊肿大小及边界描述完整，较前相仿，建议合理。', '[]', 'RULE_V1', NULL, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:05:00'), INTERVAL 7 DAY), INTERVAL 20 MINUTE)),
  (27, 27, 72, 'WARN', '影像所见仅描述双侧苍白球T1高信号，未结合肝硬化病史，未描述脑萎缩等结构，诊断意见笼统。', '[{"code":"QC-CONTENT-01","severity":"MEDIUM","message":"影像所见仅描述双侧苍白球信号异常，未描述脑室、脑沟、脑萎缩及有无出血"},{"code":"QC-DIAG-02","severity":"HIGH","message":"未结合肝硬化病史分析病因，诊断意见笼统"},{"code":"QC-REC-03","severity":"MEDIUM","message":"建议进一步检查，未明确具体鉴别方向"}]', 'RULE_V1', NULL, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:50:00'), INTERVAL 9 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE)),
  (28, 28, 95, 'PASS', '甲状腺结节大小、边界及TI-RADS分类描述完整，建议合理。', '[]', 'RULE_V1', NULL, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:15:00'), INTERVAL 5 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE)),
  (29, 29, 96, 'PASS', '正常乳腺超声描述完整，结论明确，建议合理。', '[]', 'RULE_V1', NULL, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:30:00'), INTERVAL 6 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE)),
  (30, 30, 96, 'PASS', '正常胸部CT描述完整，未见明显异常，建议合理。', '[]', 'RULE_V1', NULL, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:00:00'), INTERVAL 11 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE)),
  (31, 31, 93, 'PASS', '头颅MR影像所见描述完整，诊断意见分项清晰，建议合理。', '[]', 'RULE_V1', NULL, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:10:00'), INTERVAL 18 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE)),
  (32, 32, 92, 'PASS', '肝囊肿位置、大小及密度描述完整，诊断意见明确。', '[]', 'RULE_V1', NULL, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:25:00'), INTERVAL 16 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE)),
  (33, 33, 91, 'PASS', '头颅MR影像所见完整，诊断意见明确，建议合理。', '[]', 'RULE_V1', NULL, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:50:00'), INTERVAL 20 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE)),
  (34, 34, 90, 'PASS', '磨玻璃结节大小、密度及随访建议描述完整，诊断依据充分。', '[]', 'RULE_V1', NULL, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:15:00'), INTERVAL 12 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE)),
  (35, 35, 94, 'PASS', '支气管炎、纤维灶及主动脉钙化描述完整，诊断意见明确。', '[]', 'RULE_V1', NULL, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:05:00'), INTERVAL 15 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE)),
  (36, 36, 93, 'PASS', '右膝积液及半月板损伤描述完整，诊断意见明确。', '[]', 'RULE_V1', NULL, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 19 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE)),
  (37, 37, 92, 'PASS', 'L4/5椎间盘突出及神经根受压描述完整，诊断意见明确。', '[]', 'RULE_V1', NULL, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:40:00'), INTERVAL 22 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE)),
  (38, 38, 89, 'PASS', '右肺磨玻璃结节描述完整，建议明确，随访周期合理。', '[]', 'RULE_V1', NULL, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '08:50:00'), INTERVAL 13 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE)),
  (39, 39, 91, 'PASS', '肝多发小囊肿描述完整，诊断意见明确，建议合理。', '[]', 'RULE_V1', NULL, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:30:00'), INTERVAL 17 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE)),
  (40, 40, 92, 'PASS', '右侧基底节区腔隙灶及脑白质疏松描述完整，诊断意见明确，建议合理。', '[]', 'RULE_V1', NULL, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:50:00'), INTERVAL 13 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE)),
  (101, 2, 82, 'WARN', 'AI初稿未描述DWI及FLAIR信号特征，未提及与既往影像对比，诊断意见缺少分项及随访建议。', '[{"code":"QC-CONTENT-01","severity":"MEDIUM","message":"影像所见未描述DWI信号及FLAIR信号表现"},{"code":"QC-IMPRESSION-02","severity":"MEDIUM","message":"诊断意见未分项，未提及与既往影像比较"},{"code":"QC-REC-03","severity":"LOW","message":"建议过于简单，缺少随访周期"}]', 'RULE_V1', NULL, DATE_ADD(DATE_ADD(TIMESTAMP(CURDATE(), '08:05:00'), INTERVAL 20 MINUTE), INTERVAL 25 MINUTE)),
  (102, 8, 83, 'WARN', 'AI初稿未记录结节大小测量值及CT值，诊断依据不充分，建议过于简略。', '[{"code":"QC-MEASURE-01","severity":"MEDIUM","message":"肺结节未记录大小测量值"},{"code":"QC-CONTENT-02","severity":"LOW","message":"未描述结节密度及边界特征"},{"code":"QC-REC-03","severity":"LOW","message":"随访建议未明确时间"}]', 'RULE_V1', NULL, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:30:00'), INTERVAL 2 DAY), INTERVAL 20 MINUTE), INTERVAL 25 MINUTE)),
  (103, 11, 84, 'WARN', 'AI初稿未描述积液量及半月板损伤程度，未体现与既往对比，建议不完整。', '[{"code":"QC-MEASURE-01","severity":"MEDIUM","message":"关节积液未记录厚度测量值"},{"code":"QC-CONTENT-02","severity":"MEDIUM","message":"未描述半月板损伤程度及软骨情况"},{"code":"QC-REC-03","severity":"LOW","message":"未体现与既往影像的对比及随访建议"}]', 'RULE_V1', NULL, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 4 DAY), INTERVAL 20 MINUTE), INTERVAL 25 MINUTE)),
  (104, 21, 81, 'WARN', 'AI初稿未记录结节大小及密度，未提及与既往对比，诊断意见过于简略。', '[{"code":"QC-MEASURE-01","severity":"HIGH","message":"肺结节未记录大小测量值及CT值"},{"code":"QC-CONTENT-02","severity":"MEDIUM","message":"未描述结节较前增大的变化及血管穿行"},{"code":"QC-REC-03","severity":"MEDIUM","message":"建议未明确随访时间及进一步检查"}]', 'RULE_V1', NULL, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:00:00'), INTERVAL 2 DAY), INTERVAL 20 MINUTE), INTERVAL 25 MINUTE)),
  (105, 24, 82, 'WARN', 'AI初稿未描述硬膜囊受压及左侧侧隐窝变窄，未描述L5/S1椎间盘情况。', '[{"code":"QC-CONTENT-01","severity":"MEDIUM","message":"未描述硬膜囊受压及左侧侧隐窝变窄"},{"code":"QC-CONTENT-02","severity":"LOW","message":"未描述L5/S1椎间盘及椎管情况"},{"code":"QC-REC-03","severity":"LOW","message":"建议不完整，未提示需紧急就诊的神经症状"}]', 'RULE_V1', NULL, DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '15:20:00'), INTERVAL 2 DAY), INTERVAL 20 MINUTE), INTERVAL 25 MINUTE));

-- ------------------------------------------------------------
-- 8. 前后对比记录（6 条；changes_json 每项为 {item,prior,current,trend,note}）
-- ------------------------------------------------------------
INSERT INTO comparison_record (id, study_id, report_id, prior_study_id, prior_exam_date, summary, changes_json, engine, created_by, created_at) VALUES
  (1, 2, 2, 31, DATE_SUB(TIMESTAMP(CURDATE(), '10:10:00'), INTERVAL 18 DAY), '与18天前头颅MR（A202600031）对比：右侧基底节区腔隙灶直径约4mm→5mm，部位及信号特征相仿，DWI未见扩散受限，考虑稳定；双侧脑室旁少许缺血性脱髓鞘改变及轻度脑萎缩，较前无明显变化。', '[{"item":"右侧基底节区腔隙灶","prior":"直径约4mm，FLAIR高信号","current":"直径约5mm，FLAIR高信号，DWI未见扩散受限","trend":"STABLE","note":"病灶大小及信号特征基本相仿"},{"item":"双侧侧脑室旁白质","prior":"少许点状FLAIR高信号","current":"双侧额叶皮层下少许点状FLAIR高信号","trend":"STABLE","note":"慢性缺血性脱髓鞘改变，范围相仿"},{"item":"脑沟、脑裂","prior":"稍增宽","current":"稍增宽，轻度脑萎缩","trend":"STABLE","note":"脑萎缩稳定"}]', 'DEEPSEEK', 3, DATE_ADD(TIMESTAMP(CURDATE(), '08:05:00'), INTERVAL 26 MINUTE)),
  (2, 3, 3, 32, DATE_SUB(TIMESTAMP(CURDATE(), '09:25:00'), INTERVAL 16 DAY), '与16天前上腹部CT（A202600032）对比：肝右叶囊肿由约16×14mm增至18×15mm，边界清、密度均匀，CT值约12HU→13HU，形态相仿，考虑单纯性肝囊肿稳定；余上腹部器官未见新增异常。', '[{"item":"肝右叶囊肿","prior":"约16×14mm，边界清，CT值约12HU","current":"约18×15mm，边界清，CT值约13HU","trend":"STABLE","note":"较前略增大2mm，形态及密度相仿，考虑单纯性肝囊肿"},{"item":"其余肝实质","prior":"密度均匀","current":"密度均匀","trend":"STABLE","note":"未见新发病灶"},{"item":"胆囊、胰腺、脾脏及双肾","prior":"未见明显异常","current":"未见明显异常","trend":"STABLE","note":"未见新增异常"}]', 'DEEPSEEK', 4, DATE_ADD(TIMESTAMP(CURDATE(), '08:20:00'), INTERVAL 27 MINUTE)),
  (3, 11, 11, 36, DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 19 DAY), '与19天前右膝MRI（A202600036）对比：右膝关节积液明显减少（厚约8mm→4mm）；内侧半月板后角I～II度损伤相仿；髌骨软骨轻度退变，较前无明显变化。', '[{"item":"右膝关节腔及髌上囊积液","prior":"厚约8mm","current":"厚约4mm，较前减少","trend":"IMPROVE","note":"积液量明显减少"},{"item":"右膝内侧半月板后角","prior":"线样高信号，I～II度损伤","current":"线样高信号，未达关节面，I～II度损伤","trend":"STABLE","note":"信号及损伤程度相仿"},{"item":"髌骨软骨","prior":"轻度毛糙","current":"轻度毛糙，软骨下骨质未见水肿","trend":"STABLE","note":"软骨退变较前相仿"}]', 'DEEPSEEK', 3, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 4 DAY), INTERVAL 26 MINUTE)),
  (4, 16, 16, 35, DATE_SUB(TIMESTAMP(CURDATE(), '10:05:00'), INTERVAL 15 DAY), '与15天前胸部CT（A202600035）对比：双肺下叶支气管炎表现较前好转；右肺下叶纤维灶较前略缩小；主动脉壁钙化相仿。', '[{"item":"双肺下叶支气管壁及肺纹理","prior":"支气管壁增厚，肺纹理增粗","current":"支气管壁增厚，双肺纹理增粗，较前好转","trend":"IMPROVE","note":"炎性改变较前减轻"},{"item":"右肺下叶纤维灶","prior":"条索状高密度影，约18×5mm","current":"条索状高密度纤维灶，约18×5mm，较前缩小","trend":"IMPROVE","note":"病灶范围略有缩小，密度较前增高"},{"item":"主动脉壁钙化","prior":"见钙化","current":"见钙化","trend":"STABLE","note":"钙化范围相仿"}]', 'DEMO', 3, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:05:00'), INTERVAL 6 DAY), INTERVAL 32 MINUTE)),
  (5, 21, 21, 34, DATE_SUB(TIMESTAMP(CURDATE(), '09:15:00'), INTERVAL 12 DAY), '与12天前胸部CT（A202600034）对比：右肺上叶尖段磨玻璃结节由约6×5mm增大至8×6mm，CT值由约-700HU升至-620HU，密度增高并新见血管穿行，考虑病灶进展，建议短期复查并进一步评估。', '[{"item":"右肺上叶尖段磨玻璃结节","prior":"约6×5mm，平均CT值约-700HU，边界清","current":"约8×6mm，平均CT值约-620HU，边界尚清","trend":"PROGRESS","note":"结节最大径增大2mm，密度增高，需警惕进展"},{"item":"结节内血管穿行","prior":"未见明显血管穿行","current":"可见血管穿行","trend":"NEW","note":"新出现血管穿行征象"},{"item":"纵隔及胸膜","prior":"纵隔未见肿大淋巴结，双侧胸腔未见积液","current":"纵隔未见肿大淋巴结，双侧胸腔未见积液","trend":"STABLE","note":"未见新增异常"}]', 'DEEPSEEK', 3, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:00:00'), INTERVAL 2 DAY), INTERVAL 26 MINUTE)),
  (6, 24, 24, 37, DATE_SUB(TIMESTAMP(CURDATE(), '09:40:00'), INTERVAL 22 DAY), '与22天前腰椎CT（A202600037）对比：L4/5椎间盘突出伴硬膜囊受压较前相仿，左侧侧隐窝变窄；新见L5/S1椎间盘轻度膨出；腰椎退行性变同前。', '[{"item":"L4/5椎间盘突出及硬膜囊受压","prior":"椎间盘向左后方突出约5mm，硬膜囊受压","current":"椎间盘向后突出约6mm，硬膜囊明显受压，左侧侧隐窝变窄","trend":"STABLE","note":"突出程度及硬膜囊受压情况相仿"},{"item":"L5/S1椎间盘","prior":"未见明显突出","current":"轻度膨出","trend":"NEW","note":"新出现L5/S1椎间盘轻度膨出"},{"item":"腰椎退行性变","prior":"生理曲度变直，骨质增生","current":"生理曲度变直，椎体边缘骨质增生","trend":"STABLE","note":"退行性改变较前相仿"}]', 'DEEPSEEK', 3, DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '15:20:00'), INTERVAL 2 DAY), INTERVAL 27 MINUTE));

-- ------------------------------------------------------------
-- 9. AI 调用记录（37 条，全部在近 14 天内；REPORT_GENERATE 30 条、COMPARISON 7 条）
--    DEEPSEEK 34 条、DEMO 3 条（回退）；success=0 的 3 条为模型超时/繁忙回退 DEMO 的调用
-- ------------------------------------------------------------
INSERT INTO ai_invocation (id, study_id, report_id, invocation_type, engine, model, success, latency_ms, prompt_tokens, completion_tokens, error_message, created_by) VALUES
  (1, 2, 2, 'REPORT_GENERATE', 'DEEPSEEK', 'deepseek-chat', 1, 897, 378, 186, NULL, 3),
  (2, 3, 3, 'REPORT_GENERATE', 'DEEPSEEK', 'deepseek-chat', 1, 1054, 425, 215, NULL, 4),
  (3, 8, 8, 'REPORT_GENERATE', 'DEEPSEEK', 'deepseek-chat', 1, 1211, 472, 244, NULL, 3),
  (4, 9, 9, 'REPORT_GENERATE', 'DEEPSEEK', 'deepseek-chat', 1, 1368, 519, 273, NULL, 3),
  (5, 11, 11, 'REPORT_GENERATE', 'DEEPSEEK', 'deepseek-chat', 1, 1525, 566, 302, NULL, 3),
  (6, 16, 16, 'REPORT_GENERATE', 'DEEPSEEK', 'deepseek-chat', 1, 1682, 613, 331, NULL, 3),
  (7, 20, 20, 'REPORT_GENERATE', 'DEEPSEEK', 'deepseek-chat', 1, 1839, 660, 360, NULL, 4),
  (8, 21, 21, 'REPORT_GENERATE', 'DEEPSEEK', 'deepseek-chat', 1, 1996, 707, 389, NULL, 3),
  (9, 24, 24, 'REPORT_GENERATE', 'DEEPSEEK', 'deepseek-chat', 1, 2153, 754, 418, NULL, 3),
  (10, 27, 27, 'REPORT_GENERATE', 'DEEPSEEK', 'deepseek-chat', 1, 2310, 801, 447, NULL, 4),
  (11, 34, 34, 'REPORT_GENERATE', 'DEEPSEEK', 'deepseek-chat', 1, 2467, 848, 156, NULL, 3),
  (12, 38, 38, 'REPORT_GENERATE', 'DEEPSEEK', 'deepseek-chat', 1, 2624, 345, 185, NULL, 3),
  (13, 26, 26, 'REPORT_GENERATE', 'DEEPSEEK', 'deepseek-chat', 0, 2781, 392, 214, '模型调用超时，已回退演示引擎', 4),
  (14, 26, 26, 'REPORT_GENERATE', 'DEMO', 'demo-rule-v1', 1, 2938, 439, 243, NULL, 4),
  (15, 15, 15, 'REPORT_GENERATE', 'DEEPSEEK', 'deepseek-chat', 0, 3095, 486, 272, '模型服务繁忙，已回退演示引擎', 4),
  (16, 15, 15, 'REPORT_GENERATE', 'DEMO', 'demo-rule-v1', 1, 3252, 533, 301, NULL, 4),
  (17, 17, 17, 'REPORT_GENERATE', 'DEEPSEEK', 'deepseek-chat', 1, 659, 580, 330, NULL, 3),
  (18, 25, 25, 'REPORT_GENERATE', 'DEEPSEEK', 'deepseek-chat', 1, 816, 627, 359, NULL, 3),
  (19, 29, 29, 'REPORT_GENERATE', 'DEEPSEEK', 'deepseek-chat', 1, 973, 674, 388, NULL, 3),
  (20, 13, 13, 'REPORT_GENERATE', 'DEEPSEEK', 'deepseek-chat', 1, 1130, 721, 417, NULL, 4),
  (21, 30, 30, 'REPORT_GENERATE', 'DEEPSEEK', 'deepseek-chat', 1, 1287, 768, 446, NULL, 3),
  (22, 12, 12, 'REPORT_GENERATE', 'DEEPSEEK', 'deepseek-chat', 1, 1444, 815, 155, NULL, 3),
  (23, 18, 18, 'REPORT_GENERATE', 'DEEPSEEK', 'deepseek-chat', 1, 1601, 862, 184, NULL, 4),
  (24, 28, 28, 'REPORT_GENERATE', 'DEEPSEEK', 'deepseek-chat', 1, 1758, 359, 213, NULL, 3),
  (25, 40, 40, 'REPORT_GENERATE', 'DEEPSEEK', 'deepseek-chat', 1, 1915, 406, 242, NULL, 3),
  (26, 4, 4, 'REPORT_GENERATE', 'DEEPSEEK', 'deepseek-chat', 1, 2072, 453, 271, NULL, 4),
  (27, 7, 7, 'REPORT_GENERATE', 'DEEPSEEK', 'deepseek-chat', 1, 2229, 500, 300, NULL, 4),
  (28, 9, 9, 'REPORT_GENERATE', 'DEEPSEEK', 'deepseek-chat', 1, 2386, 547, 329, NULL, 3),
  (29, 24, 24, 'REPORT_GENERATE', 'DEEPSEEK', 'deepseek-chat', 1, 2543, 594, 358, NULL, 3),
  (30, 21, 21, 'REPORT_GENERATE', 'DEEPSEEK', 'deepseek-chat', 1, 2700, 641, 387, NULL, 3),
  (31, 2, 2, 'COMPARISON', 'DEEPSEEK', 'deepseek-chat', 1, 2857, 688, 416, NULL, 3),
  (32, 3, 3, 'COMPARISON', 'DEEPSEEK', 'deepseek-chat', 1, 3014, 735, 445, NULL, 4),
  (33, 11, 11, 'COMPARISON', 'DEEPSEEK', 'deepseek-chat', 1, 3171, 782, 154, NULL, 3),
  (34, 16, 16, 'COMPARISON', 'DEEPSEEK', 'deepseek-chat', 0, 3328, 829, 183, '模型调用超时，已回退演示引擎', 3),
  (35, 16, 16, 'COMPARISON', 'DEMO', 'demo-rule-v1', 1, 735, 326, 212, NULL, 3),
  (36, 21, 21, 'COMPARISON', 'DEEPSEEK', 'deepseek-chat', 1, 892, 373, 241, NULL, 3),
  (37, 24, 24, 'COMPARISON', 'DEEPSEEK', 'deepseek-chat', 1, 1049, 420, 270, NULL, 3);

-- AI 调用时间以对应检查的 exam_date 为锚点（均在近 14 天内）
UPDATE ai_invocation i JOIN study s ON s.id = i.study_id
SET i.created_at = DATE_ADD(s.exam_date, INTERVAL CASE i.id
  WHEN 1 THEN 12
  WHEN 2 THEN 12
  WHEN 3 THEN 12
  WHEN 4 THEN 12
  WHEN 5 THEN 12
  WHEN 6 THEN 12
  WHEN 7 THEN 12
  WHEN 8 THEN 12
  WHEN 9 THEN 12
  WHEN 10 THEN 12
  WHEN 11 THEN 12
  WHEN 12 THEN 12
  WHEN 13 THEN 10
  WHEN 14 THEN 15
  WHEN 15 THEN 10
  WHEN 16 THEN 15
  WHEN 17 THEN 14
  WHEN 18 THEN 14
  WHEN 19 THEN 14
  WHEN 20 THEN 14
  WHEN 21 THEN 14
  WHEN 22 THEN 14
  WHEN 23 THEN 14
  WHEN 24 THEN 14
  WHEN 25 THEN 14
  WHEN 26 THEN 14
  WHEN 27 THEN 14
  WHEN 28 THEN 16
  WHEN 29 THEN 40
  WHEN 30 THEN 28
  WHEN 31 THEN 26
  WHEN 32 THEN 27
  WHEN 33 THEN 26
  WHEN 34 THEN 30
  WHEN 35 THEN 32
  WHEN 36 THEN 26
  WHEN 37 THEN 27
  ELSE 0 END MINUTE);

-- ------------------------------------------------------------
-- 10. 操作审计日志（114 条，全部在近 14 天内；按时间升序写入，查询时可按 created_at DESC 倒序）
--    含 33 条 STUDY_CREATE（近 14 天创建的检查，时间与 study.created_at 一致）、8 条 LOGIN、
--    8 条 STUDY_ASSIGN、9 条 REPORT_SAVE、8 条 REPORT_SUBMIT、9 条 REPORT_APPROVE、3 条 REPORT_REJECT、
--    7 条 QC_RUN、8 条 AI_GENERATE、6 条 COMPARISON_RUN、8 条 TEMPLATE_CREATE、1 条 TEMPLATE_UPDATE、
--    3 条 USER_CREATE、2 条 USER_UPDATE、1 条 PASSWORD_CHANGE。
-- ------------------------------------------------------------
INSERT INTO audit_log (id, user_id, username, real_name, action, target_type, target_id, detail, ip, created_at) VALUES
  (1, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 38, '创建检查登记 A202600038（陈建国，胸部CT平扫）', '10.12.0.21', DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '08:50:00'), INTERVAL 13 DAY), INTERVAL 2 HOUR)),
  (2, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 40, '创建检查登记 A202600040（周文斌，头颅CT平扫）', '10.12.0.21', DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:50:00'), INTERVAL 13 DAY), INTERVAL 2 HOUR)),
  (3, 2, 'shenml', '沈明澜', 'TEMPLATE_CREATE', 'report_template', 1, '创建报告模板《胸部CT平扫模板》（CT·胸部）', '10.12.0.22', DATE_SUB(NOW(), INTERVAL 13 DAY)),
  (4, 1, 'admin', '王明远', 'USER_CREATE', 'user', 2, '创建用户 shenml（沈明澜，REVIEWER，放射科）', '10.12.0.21', DATE_SUB(NOW(), INTERVAL 13 DAY)),
  (5, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 34, '创建检查登记 A202600034（唐志远，胸部CT平扫）', '10.12.0.21', DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:15:00'), INTERVAL 12 DAY), INTERVAL 2 HOUR)),
  (6, 2, 'shenml', '沈明澜', 'TEMPLATE_CREATE', 'report_template', 2, '创建报告模板《头颅CT平扫模板》（CT·头颅）', '10.12.0.22', DATE_SUB(NOW(), INTERVAL 12 DAY)),
  (7, 1, 'admin', '王明远', 'USER_CREATE', 'user', 3, '创建用户 linzy（林知远，DOCTOR，放射科）', '10.12.0.21', DATE_SUB(NOW(), INTERVAL 12 DAY)),
  (8, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 30, '创建检查登记 A202600030（郑海涛，胸部CT平扫）', '10.12.0.21', DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:00:00'), INTERVAL 11 DAY), INTERVAL 2 HOUR)),
  (9, 1, 'admin', '王明远', 'STUDY_ASSIGN', 'study', 30, '将检查 A202600030（胸部CT平扫）指派给林知远医师书写', '10.12.0.21', DATE_ADD(DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:00:00'), INTERVAL 11 DAY), INTERVAL 2 HOUR), INTERVAL 8 MINUTE)),
  (10, 2, 'shenml', '沈明澜', 'TEMPLATE_CREATE', 'report_template', 3, '创建报告模板《上腹部CT平扫模板》（CT·腹部）', '10.12.0.22', DATE_SUB(NOW(), INTERVAL 11 DAY)),
  (11, 1, 'admin', '王明远', 'USER_CREATE', 'user', 4, '创建用户 zhouya（周予安，DOCTOR，放射科）', '10.12.0.21', DATE_SUB(NOW(), INTERVAL 11 DAY)),
  (12, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 18, '创建检查登记 A202600018（梁小红，颈部血管彩超）', '10.12.0.21', DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '08:50:00'), INTERVAL 10 DAY), INTERVAL 2 HOUR)),
  (13, 2, 'shenml', '沈明澜', 'TEMPLATE_CREATE', 'report_template', 4, '创建报告模板《腰椎MRI平扫模板》（MR·腰椎）', '10.12.0.22', DATE_SUB(NOW(), INTERVAL 10 DAY)),
  (14, 2, 'shenml', '沈明澜', 'REPORT_APPROVE', 'report', 18, '审核通过报告（检查 A202600018）：报告要素齐全，影像所见描述客观，诊断意见明确，同意审核通过。', '10.12.0.22', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '08:50:00'), INTERVAL 10 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (15, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 27, '创建检查登记 A202600027（赵丽华，头颅MR平扫）', '10.12.0.21', DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '10:50:00'), INTERVAL 9 DAY), INTERVAL 2 HOUR)),
  (16, 2, 'shenml', '沈明澜', 'TEMPLATE_CREATE', 'report_template', 5, '创建报告模板《甲状腺彩超模板》（US·甲状腺）', '10.12.0.22', DATE_SUB(NOW(), INTERVAL 9 DAY)),
  (17, NULL, 'system', '规则质控引擎', 'QC_RUN', 'report', 27, '规则质控完成：得分 72，等级 WARN', '127.0.0.1', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:50:00'), INTERVAL 9 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE)),
  (18, 2, 'shenml', '沈明澜', 'REPORT_REJECT', 'report', 27, '审核退回（检查 A202600027）：影像所见仅描述双侧苍白球信号异常，未结合肝硬化病史分析病因，未描述脑室、脑沟、脑萎缩及有无出血等情况，诊断意见笼统，建议补充鉴别诊断并完善相关检查。', '10.12.0.22', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:50:00'), INTERVAL 9 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (19, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 13, '创建检查登记 A202600013（郭晓燕，甲状腺彩超）', '10.12.0.21', DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '08:15:00'), INTERVAL 8 DAY), INTERVAL 2 HOUR)),
  (20, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 15, '创建检查登记 A202600015（高雪，头颅MR平扫）', '10.12.0.21', DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:45:00'), INTERVAL 8 DAY), INTERVAL 2 HOUR)),
  (21, 4, 'zhouya', '周予安', 'REPORT_SAVE', 'report', 15, '保存头颅MR报告初稿', '10.12.0.24', DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:45:00'), INTERVAL 8 DAY), INTERVAL 20 MINUTE)),
  (22, 2, 'shenml', '沈明澜', 'TEMPLATE_CREATE', 'report_template', 6, '创建报告模板《右膝关节MRI平扫模板》（MR·膝关节）', '10.12.0.22', DATE_SUB(NOW(), INTERVAL 8 DAY)),
  (23, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 26, '创建检查登记 A202600026（吴静，上腹部CT平扫）', '10.12.0.21', DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:05:00'), INTERVAL 7 DAY), INTERVAL 2 HOUR)),
  (24, 1, 'admin', '王明远', 'STUDY_ASSIGN', 'study', 26, '将检查 A202600026（上腹部CT平扫）指派给周予安医师书写', '10.12.0.21', DATE_ADD(DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:05:00'), INTERVAL 7 DAY), INTERVAL 2 HOUR), INTERVAL 8 MINUTE)),
  (25, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 19, '创建检查登记 A202600019（宋建军，右膝关节DR正侧位）', '10.12.0.21', DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '10:20:00'), INTERVAL 7 DAY), INTERVAL 2 HOUR)),
  (26, 4, 'zhouya', '周予安', 'REPORT_SAVE', 'report', 26, '保存上腹部CT报告初稿', '10.12.0.24', DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:05:00'), INTERVAL 7 DAY), INTERVAL 20 MINUTE)),
  (27, 2, 'shenml', '沈明澜', 'TEMPLATE_CREATE', 'report_template', 7, '创建报告模板《乳腺彩超模板》（US·乳腺）', '10.12.0.22', DATE_SUB(NOW(), INTERVAL 7 DAY)),
  (28, NULL, 'system', '规则质控引擎', 'QC_RUN', 'report', 19, '规则质控完成：得分 74，等级 WARN', '127.0.0.1', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:20:00'), INTERVAL 7 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE)),
  (29, 2, 'shenml', '沈明澜', 'REPORT_REJECT', 'report', 19, '审核退回（检查 A202600019）：影像所见过于简略，未描述髌骨、股骨及胫骨骨质情况，未测量关节间隙宽度，未描述周围软组织，诊断意见不完整；请补充后重新提交。', '10.12.0.22', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:20:00'), INTERVAL 7 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (30, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 29, '创建检查登记 A202600029（黄雅琪，乳腺彩超）', '10.12.0.21', DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:30:00'), INTERVAL 6 DAY), INTERVAL 2 HOUR)),
  (31, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 16, '创建检查登记 A202600016（林秀英，胸部CT平扫）', '10.12.0.21', DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '10:05:00'), INTERVAL 6 DAY), INTERVAL 2 HOUR)),
  (32, 3, 'linzy', '林知远', 'AI_GENERATE', 'report', 16, '调用 DEEPSEEK（deepseek-chat）生成报告初稿，耗时 1682ms，调用成功', '10.12.0.23', DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:05:00'), INTERVAL 6 DAY), INTERVAL 12 MINUTE)),
  (33, 3, 'linzy', '林知远', 'COMPARISON_RUN', 'study', 16, '完成与既往检查 A202600035 的前后影像对比（DEMO，3 项变化）', '10.12.0.23', DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:05:00'), INTERVAL 6 DAY), INTERVAL 32 MINUTE)),
  (34, 2, 'shenml', '沈明澜', 'TEMPLATE_CREATE', 'report_template', 8, '创建报告模板《颈部血管彩超模板》（US·颈部血管）', '10.12.0.22', DATE_SUB(NOW(), INTERVAL 6 DAY)),
  (35, 1, 'admin', '王明远', 'USER_UPDATE', 'user', 3, '更新用户 linzy（林知远）的账号信息', '10.12.0.21', DATE_SUB(NOW(), INTERVAL 6 DAY)),
  (36, NULL, 'system', '规则质控引擎', 'QC_RUN', 'report', 16, '规则质控完成：得分 95，等级 PASS', '127.0.0.1', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:05:00'), INTERVAL 6 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE)),
  (37, 2, 'shenml', '沈明澜', 'REPORT_APPROVE', 'report', 29, '审核通过报告（检查 A202600029）：报告要素齐全，影像所见描述客观，诊断意见明确，同意审核通过。', '10.12.0.22', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:30:00'), INTERVAL 6 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (38, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 25, '创建检查登记 A202600025（方丽娜，胸部CT平扫）', '10.12.0.21', DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '14:25:00'), INTERVAL 6 DAY), INTERVAL 2 HOUR)),
  (39, 2, 'shenml', '沈明澜', 'REPORT_APPROVE', 'report', 16, '审核通过报告（检查 A202600016）：影像所见与既往对比清晰，诊断意见合理，同意通过。', '10.12.0.22', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:05:00'), INTERVAL 6 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (40, 2, 'shenml', '沈明澜', 'REPORT_APPROVE', 'report', 25, '审核通过报告（检查 A202600025）：报告要素齐全，影像所见描述客观，诊断意见明确，同意审核通过。', '10.12.0.22', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '14:25:00'), INTERVAL 6 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (41, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 28, '创建检查登记 A202600028（刘桂芳，甲状腺彩超）', '10.12.0.21', DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:15:00'), INTERVAL 5 DAY), INTERVAL 2 HOUR)),
  (42, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 20, '创建检查登记 A202600020（谢婷，盆腔MRI平扫）', '10.12.0.21', DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:35:00'), INTERVAL 5 DAY), INTERVAL 2 HOUR)),
  (43, 4, 'zhouya', '周予安', 'AI_GENERATE', 'report', 20, '调用 DEEPSEEK（deepseek-chat）生成报告初稿，耗时 1839ms，调用成功', '10.12.0.24', DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:35:00'), INTERVAL 5 DAY), INTERVAL 12 MINUTE)),
  (44, 1, 'admin', '王明远', 'LOGIN', 'user', 1, '登录成功，身份验证通过（角色 ADMIN）', '10.12.0.21', DATE_SUB(NOW(), INTERVAL 7200 MINUTE)),
  (45, 3, 'linzy', '林知远', 'PASSWORD_CHANGE', 'user', 3, '修改本人登录密码', '10.12.0.23', DATE_SUB(NOW(), INTERVAL 5 DAY)),
  (46, 2, 'shenml', '沈明澜', 'REPORT_APPROVE', 'report', 28, '审核通过报告（检查 A202600028）：报告要素齐全，影像所见描述客观，诊断意见明确，同意审核通过。', '10.12.0.22', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:15:00'), INTERVAL 5 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (47, 2, 'shenml', '沈明澜', 'REPORT_APPROVE', 'report', 20, '审核通过报告（检查 A202600020）：已复核AI辅助生成内容，子宫肌瘤描述完整，同意通过。', '10.12.0.22', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:35:00'), INTERVAL 5 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (48, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 14, '创建检查登记 A202600014（何志明，胸部CT平扫）', '10.12.0.21', DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '14:10:00'), INTERVAL 5 DAY), INTERVAL 2 HOUR)),
  (49, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 11, '创建检查登记 A202600011（朱红，右膝关节MRI平扫）', '10.12.0.21', DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 4 DAY), INTERVAL 2 HOUR)),
  (50, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 23, '创建检查登记 A202600023（曹磊，头颅CT平扫）', '10.12.0.21', DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '11:00:00'), INTERVAL 4 DAY), INTERVAL 2 HOUR)),
  (51, 3, 'linzy', '林知远', 'AI_GENERATE', 'report', 11, '调用 DEEPSEEK（deepseek-chat）生成报告初稿，耗时 1525ms，调用成功', '10.12.0.23', DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 4 DAY), INTERVAL 12 MINUTE)),
  (52, 3, 'linzy', '林知远', 'COMPARISON_RUN', 'study', 11, '完成与既往检查 A202600036 的前后影像对比（DEEPSEEK，3 项变化）', '10.12.0.23', DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 4 DAY), INTERVAL 26 MINUTE)),
  (53, 3, 'linzy', '林知远', 'REPORT_SAVE', 'report', 11, '修改AI初稿：补充积液量、半月板描述及既往对比后保存', '10.12.0.23', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 4 DAY), INTERVAL 20 MINUTE), INTERVAL 30 MINUTE)),
  (54, 4, 'zhouya', '周予安', 'LOGIN', 'user', 4, '登录成功，身份验证通过（角色 DOCTOR）', '10.12.0.24', DATE_SUB(NOW(), INTERVAL 5760 MINUTE)),
  (55, 3, 'linzy', '林知远', 'REPORT_SUBMIT', 'report', 11, '提交报告（检查 A202600011）至审核', '10.12.0.23', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 4 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE)),
  (56, 1, 'admin', '王明远', 'USER_UPDATE', 'user', 4, '更新用户 zhouya（周予安）的账号信息', '10.12.0.21', DATE_SUB(NOW(), INTERVAL 4 DAY)),
  (57, 2, 'shenml', '沈明澜', 'REPORT_APPROVE', 'report', 11, '审核通过报告（检查 A202600011）：报告描述了关节积液较前减少的情况，诊断意见明确，同意通过。', '10.12.0.22', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 4 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (58, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 12, '创建检查登记 A202600012（胡国华，上腹部CT平扫）', '10.12.0.21', DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:40:00'), INTERVAL 3 DAY), INTERVAL 2 HOUR)),
  (59, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 10, '创建检查登记 A202600010（马俊，头颅CT平扫）', '10.12.0.21', DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '10:15:00'), INTERVAL 3 DAY), INTERVAL 2 HOUR)),
  (60, 4, 'zhouya', '周予安', 'REPORT_SAVE', 'report', 10, '保存头颅CT报告初稿', '10.12.0.24', DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:15:00'), INTERVAL 3 DAY), INTERVAL 20 MINUTE)),
  (61, 3, 'linzy', '林知远', 'LOGIN', 'user', 3, '登录成功，身份验证通过（角色 DOCTOR）', '10.12.0.23', DATE_SUB(NOW(), INTERVAL 4320 MINUTE)),
  (62, NULL, 'system', '规则质控引擎', 'QC_RUN', 'report', 10, '规则质控完成：得分 76，等级 WARN', '127.0.0.1', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:15:00'), INTERVAL 3 DAY), INTERVAL 20 MINUTE), INTERVAL 70 MINUTE)),
  (63, 2, 'shenml', '沈明澜', 'REPORT_REJECT', 'report', 10, '审核退回（检查 A202600010）：报告过于简略，缺少脑实质、脑室系统、中线结构及颅骨等必要描述，未说明检查目的；请补充完整影像所见后重新提交。', '10.12.0.22', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:15:00'), INTERVAL 3 DAY), INTERVAL 20 MINUTE), INTERVAL 130 MINUTE)),
  (64, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 22, '创建检查登记 A202600022（韩雪梅，乳腺彩超）', '10.12.0.21', DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '08:45:00'), INTERVAL 2 DAY), INTERVAL 2 HOUR)),
  (65, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 8, '创建检查登记 A202600008（徐海峰，胸部CT平扫）', '10.12.0.21', DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:30:00'), INTERVAL 2 DAY), INTERVAL 2 HOUR)),
  (66, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 21, '创建检查登记 A202600021（唐志远，胸部CT平扫）', '10.12.0.21', DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '10:00:00'), INTERVAL 2 DAY), INTERVAL 2 HOUR)),
  (67, 1, 'admin', '王明远', 'STUDY_ASSIGN', 'study', 21, '将检查 A202600021（胸部CT平扫）指派给林知远医师书写', '10.12.0.21', DATE_ADD(DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '10:00:00'), INTERVAL 2 DAY), INTERVAL 2 HOUR), INTERVAL 8 MINUTE)),
  (68, 3, 'linzy', '林知远', 'AI_GENERATE', 'report', 8, '调用 DEEPSEEK（deepseek-chat）生成报告初稿，耗时 1211ms，调用成功', '10.12.0.23', DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:30:00'), INTERVAL 2 DAY), INTERVAL 12 MINUTE)),
  (69, 3, 'linzy', '林知远', 'AI_GENERATE', 'report', 21, '调用 DEEPSEEK（deepseek-chat）生成报告初稿，耗时 1996ms，调用成功', '10.12.0.23', DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:00:00'), INTERVAL 2 DAY), INTERVAL 12 MINUTE)),
  (70, 3, 'linzy', '林知远', 'COMPARISON_RUN', 'study', 21, '完成与既往检查 A202600034 的前后影像对比（DEEPSEEK，3 项变化）', '10.12.0.23', DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:00:00'), INTERVAL 2 DAY), INTERVAL 26 MINUTE)),
  (71, 2, 'shenml', '沈明澜', 'LOGIN', 'user', 2, '登录成功，身份验证通过（角色 REVIEWER）', '10.12.0.22', DATE_SUB(NOW(), INTERVAL 2880 MINUTE)),
  (72, 2, 'shenml', '沈明澜', 'TEMPLATE_UPDATE', 'report_template', 1, '更新报告模板《胸部CT平扫模板》的随访建议措辞', '10.12.0.22', DATE_SUB(NOW(), INTERVAL 2 DAY)),
  (73, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 24, '创建检查登记 A202600024（罗斌，腰椎MRI平扫）', '10.12.0.21', DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '15:20:00'), INTERVAL 2 DAY), INTERVAL 2 HOUR)),
  (74, 3, 'linzy', '林知远', 'COMPARISON_RUN', 'study', 24, '完成与既往检查 A202600037 的前后影像对比（DEEPSEEK，3 项变化）', '10.12.0.23', DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '15:20:00'), INTERVAL 2 DAY), INTERVAL 27 MINUTE)),
  (75, 3, 'linzy', '林知远', 'REPORT_SAVE', 'report', 24, '修改AI初稿：补充硬膜囊受压、侧隐窝及L5/S1椎间盘描述后保存', '10.12.0.23', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '15:20:00'), INTERVAL 2 DAY), INTERVAL 20 MINUTE), INTERVAL 30 MINUTE)),
  (76, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 7, '创建检查登记 A202600007（刘桂芳，甲状腺彩超）', '10.12.0.21', DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '08:30:00'), INTERVAL 1 DAY), INTERVAL 2 HOUR)),
  (77, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 9, '创建检查登记 A202600009（孙玉梅，乳腺彩超）', '10.12.0.21', DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:10:00'), INTERVAL 1 DAY), INTERVAL 2 HOUR)),
  (78, 1, 'admin', '王明远', 'STUDY_ASSIGN', 'study', 9, '将检查 A202600009（乳腺彩超）指派给林知远医师书写', '10.12.0.21', DATE_ADD(DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '09:10:00'), INTERVAL 1 DAY), INTERVAL 2 HOUR), INTERVAL 8 MINUTE)),
  (79, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 17, '创建检查登记 A202600017（罗斌，腰椎CT平扫）', '10.12.0.21', DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '10:30:00'), INTERVAL 1 DAY), INTERVAL 2 HOUR)),
  (80, 1, 'admin', '王明远', 'STUDY_ASSIGN', 'study', 17, '将检查 A202600017（腰椎CT平扫）指派给林知远医师书写', '10.12.0.21', DATE_ADD(DATE_SUB(DATE_SUB(TIMESTAMP(CURDATE(), '10:30:00'), INTERVAL 1 DAY), INTERVAL 2 HOUR), INTERVAL 8 MINUTE)),
  (81, 3, 'linzy', '林知远', 'AI_GENERATE', 'report', 9, '调用 DEEPSEEK（deepseek-chat）生成报告初稿，耗时 1368ms，调用成功', '10.12.0.23', DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:10:00'), INTERVAL 1 DAY), INTERVAL 12 MINUTE)),
  (82, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 1, '创建检查登记 A202600001（陈建国，胸部CT平扫）', '10.12.0.21', DATE_SUB(TIMESTAMP(CURDATE(), '07:45:00'), INTERVAL 2 HOUR)),
  (83, 1, 'admin', '王明远', 'STUDY_ASSIGN', 'study', 1, '将检查 A202600001（胸部CT平扫）指派给林知远医师书写', '10.12.0.21', DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '07:45:00'), INTERVAL 2 HOUR), INTERVAL 8 MINUTE)),
  (84, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 2, '创建检查登记 A202600002（李秀兰，头颅MR平扫）', '10.12.0.21', DATE_SUB(TIMESTAMP(CURDATE(), '08:05:00'), INTERVAL 2 HOUR)),
  (85, 1, 'admin', '王明远', 'STUDY_ASSIGN', 'study', 2, '将检查 A202600002（头颅MR平扫）指派给林知远医师书写', '10.12.0.21', DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '08:05:00'), INTERVAL 2 HOUR), INTERVAL 8 MINUTE)),
  (86, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 3, '创建检查登记 A202600003（王志强，上腹部CT平扫）', '10.12.0.21', DATE_SUB(TIMESTAMP(CURDATE(), '08:20:00'), INTERVAL 2 HOUR)),
  (87, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 4, '创建检查登记 A202600004（张敏，甲状腺彩超）', '10.12.0.21', DATE_SUB(TIMESTAMP(CURDATE(), '08:40:00'), INTERVAL 2 HOUR)),
  (88, 4, 'zhouya', '周予安', 'LOGIN', 'user', 4, '登录成功，身份验证通过（角色 DOCTOR）', '10.12.0.24', DATE_SUB(NOW(), INTERVAL 240 MINUTE)),
  (89, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 5, '创建检查登记 A202600005（刘洋，胸部DR正位片）', '10.12.0.21', DATE_SUB(TIMESTAMP(CURDATE(), '09:00:00'), INTERVAL 2 HOUR)),
  (90, 4, 'zhouya', '周予安', 'REPORT_SUBMIT', 'report', 7, '提交报告（检查 A202600007）至审核', '10.12.0.24', DATE_SUB(NOW(), INTERVAL 210 MINUTE)),
  (91, NULL, 'system', '规则质控引擎', 'QC_RUN', 'report', 7, '规则质控完成：得分 95，等级 PASS', '127.0.0.1', DATE_SUB(NOW(), INTERVAL 210 MINUTE)),
  (92, 1, 'admin', '王明远', 'STUDY_CREATE', 'study', 6, '创建检查登记 A202600006（周文斌，头颅CT平扫）', '10.12.0.21', DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 2 HOUR)),
  (93, 1, 'admin', '王明远', 'STUDY_ASSIGN', 'study', 6, '将检查 A202600006（头颅CT平扫）指派给林知远医师书写', '10.12.0.21', DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:20:00'), INTERVAL 2 HOUR), INTERVAL 8 MINUTE)),
  (94, 3, 'linzy', '林知远', 'LOGIN', 'user', 3, '登录成功，身份验证通过（角色 DOCTOR）', '10.12.0.23', DATE_SUB(NOW(), INTERVAL 180 MINUTE)),
  (95, 3, 'linzy', '林知远', 'AI_GENERATE', 'report', 2, '调用 DEEPSEEK（deepseek-chat）生成报告初稿，耗时 897ms，调用成功', '10.12.0.23', DATE_ADD(TIMESTAMP(CURDATE(), '08:05:00'), INTERVAL 12 MINUTE)),
  (96, 3, 'linzy', '林知远', 'COMPARISON_RUN', 'study', 2, '完成与既往检查 A202600031 的前后影像对比（DEEPSEEK，3 项变化）', '10.12.0.23', DATE_ADD(TIMESTAMP(CURDATE(), '08:05:00'), INTERVAL 26 MINUTE)),
  (97, 4, 'zhouya', '周予安', 'AI_GENERATE', 'report', 3, '调用 DEEPSEEK（deepseek-chat）生成报告初稿，耗时 1054ms，调用成功', '10.12.0.24', DATE_ADD(TIMESTAMP(CURDATE(), '08:20:00'), INTERVAL 12 MINUTE)),
  (98, 4, 'zhouya', '周予安', 'REPORT_SAVE', 'report', 3, '保存上腹部CT报告初稿', '10.12.0.24', DATE_ADD(TIMESTAMP(CURDATE(), '08:20:00'), INTERVAL 20 MINUTE)),
  (99, 4, 'zhouya', '周予安', 'COMPARISON_RUN', 'study', 3, '完成与既往检查 A202600032 的前后影像对比（DEEPSEEK，3 项变化）', '10.12.0.24', DATE_ADD(TIMESTAMP(CURDATE(), '08:20:00'), INTERVAL 27 MINUTE)),
  (100, 2, 'shenml', '沈明澜', 'LOGIN', 'user', 2, '登录成功，身份验证通过（角色 REVIEWER）', '10.12.0.22', DATE_SUB(NOW(), INTERVAL 120 MINUTE)),
  (101, 2, 'shenml', '沈明澜', 'REPORT_APPROVE', 'report', 7, '审核通过报告（检查 A202600007）：影像所见完整，已描述与既往对比，同意通过。', '10.12.0.22', DATE_SUB(NOW(), INTERVAL 120 MINUTE)),
  (102, 3, 'linzy', '林知远', 'REPORT_SAVE', 'report', 2, '修改AI初稿：补充DWI及FLAIR信号描述，增加既往对比后保存', '10.12.0.23', DATE_ADD(DATE_ADD(TIMESTAMP(CURDATE(), '08:05:00'), INTERVAL 20 MINUTE), INTERVAL 30 MINUTE)),
  (103, 3, 'linzy', '林知远', 'REPORT_SUBMIT', 'report', 2, '提交报告（检查 A202600002）至审核', '10.12.0.23', DATE_SUB(NOW(), INTERVAL 75 MINUTE)),
  (104, NULL, 'system', '规则质控引擎', 'QC_RUN', 'report', 2, '规则质控完成：得分 94，等级 PASS', '127.0.0.1', DATE_SUB(NOW(), INTERVAL 75 MINUTE)),
  (105, 3, 'linzy', '林知远', 'REPORT_SUBMIT', 'report', 9, '提交报告（检查 A202600009）至审核', '10.12.0.23', DATE_SUB(NOW(), INTERVAL 66 MINUTE)),
  (106, 1, 'admin', '王明远', 'LOGIN', 'user', 1, '登录成功，身份验证通过（角色 ADMIN）', '10.12.0.21', DATE_SUB(NOW(), INTERVAL 60 MINUTE)),
  (107, 3, 'linzy', '林知远', 'REPORT_SUBMIT', 'report', 12, '提交报告（检查 A202600012）至审核', '10.12.0.23', DATE_SUB(NOW(), INTERVAL 60 MINUTE)),
  (108, 4, 'zhouya', '周予安', 'REPORT_SUBMIT', 'report', 4, '提交报告（检查 A202600004）至审核', '10.12.0.24', DATE_SUB(NOW(), INTERVAL 60 MINUTE)),
  (109, 3, 'linzy', '林知远', 'REPORT_SAVE', 'report', 8, '修改AI初稿：补充结节测量值、密度特征及随访建议后保存', '10.12.0.23', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '09:30:00'), INTERVAL 2 DAY), INTERVAL 20 MINUTE), INTERVAL 35 MINUTE)),
  (110, 3, 'linzy', '林知远', 'REPORT_SUBMIT', 'report', 17, '提交报告（检查 A202600017）至审核', '10.12.0.23', DATE_SUB(NOW(), INTERVAL 52 MINUTE)),
  (111, 3, 'linzy', '林知远', 'REPORT_SAVE', 'report', 21, '修改AI初稿：补充结节测量值、CT值及与既往对比后保存', '10.12.0.23', DATE_ADD(DATE_ADD(DATE_SUB(TIMESTAMP(CURDATE(), '10:00:00'), INTERVAL 2 DAY), INTERVAL 20 MINUTE), INTERVAL 30 MINUTE)),
  (112, 3, 'linzy', '林知远', 'REPORT_SUBMIT', 'report', 24, '提交报告（检查 A202600024）至审核', '10.12.0.23', DATE_SUB(NOW(), INTERVAL 46 MINUTE)),
  (113, NULL, 'system', '规则质控引擎', 'QC_RUN', 'report', 24, '规则质控完成：得分 92，等级 PASS', '127.0.0.1', DATE_SUB(NOW(), INTERVAL 46 MINUTE)),
  (114, 2, 'shenml', '沈明澜', 'REPORT_APPROVE', 'report', 4, '审核通过报告（检查 A202600004）：报告要素齐全，甲状腺结节描述准确，TI-RADS分类恰当，同意通过。', '10.12.0.22', DATE_SUB(NOW(), INTERVAL 45 MINUTE));

-- 同步检查记录的最后更新时间：有报告时取报告最近一次状态变更时间。
UPDATE study s JOIN report r ON r.study_id = s.id SET s.updated_at = r.updated_at WHERE r.updated_at > s.updated_at;

-- 全部种子数据写入完成。可重复执行本脚本恢复初始演示数据。
SET FOREIGN_KEY_CHECKS = 1;
