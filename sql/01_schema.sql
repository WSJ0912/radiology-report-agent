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
