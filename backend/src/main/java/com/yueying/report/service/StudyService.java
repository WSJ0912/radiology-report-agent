package com.yueying.report.service;

import com.yueying.report.common.AuthContext;
import com.yueying.report.common.BusinessException;
import com.yueying.report.common.Dictionaries;
import com.yueying.report.common.PageResult;
import com.yueying.report.common.Pagination;
import com.yueying.report.dto.PatientView;
import com.yueying.report.dto.PriorStudy;
import com.yueying.report.dto.ReportView;
import com.yueying.report.dto.Requests;
import com.yueying.report.dto.StudySummary;
import com.yueying.report.entity.Patient;
import com.yueying.report.entity.Study;
import com.yueying.report.entity.SysUser;
import com.yueying.report.mapper.PatientMapper;
import com.yueying.report.mapper.StudyMapper;
import com.yueying.report.mapper.SysUserMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.time.Year;
import java.time.format.DateTimeFormatter;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@Service
@RequiredArgsConstructor
public class StudyService {

    private final StudyMapper studyMapper;
    private final PatientMapper patientMapper;
    private final SysUserMapper userMapper;
    private final ReportService reportService;
    private final QcService qcService;
    private final ComparisonService comparisonService;
    private final AuditService auditService;

    public PageResult<StudySummary> list(String keyword, String status, String modality, String bodyPart,
                                          Boolean assignedToMe, Boolean urgent, Integer page, Integer size) {
        Pagination p = Pagination.of(page, size, 10);
        String kw = blankToNull(keyword);
        String st = blankToNull(status);
        String md = blankToNull(modality);
        String bp = blankToNull(bodyPart);
        Boolean mine = Boolean.TRUE.equals(assignedToMe) ? Boolean.TRUE : null;
        Boolean onlyUrgent = Boolean.TRUE.equals(urgent) ? Boolean.TRUE : null;
        Long currentUserId = AuthContext.userId();
        List<StudySummary> rows = studyMapper.search(kw, st, md, bp, mine, currentUserId, onlyUrgent, p.offset(), p.size());
        long total = studyMapper.countSearch(kw, st, md, bp, mine, currentUserId, onlyUrgent);
        return PageResult.of(rows, total, p.page(), p.size());
    }

    public Map<String, Object> detail(Long id) {
        StudySummary study = studyMapper.findSummaryById(id);
        if (study == null) {
            throw BusinessException.notFound("检查不存在");
        }
        Patient patient = patientMapper.findById(study.getPatientId());
        ReportView report = reportService.findByStudy(id);
        List<com.yueying.report.dto.QcRecordView> qcRecords = report == null ? List.of() : qcService.listByReport(report.getId());
        List<com.yueying.report.dto.Version> versions = report == null ? List.of() : reportService.versions(report.getId());
        List<PriorStudy> priors = studyMapper.findPriors(id, study.getPatientId(), study.getBodyPart(), study.getExamDate());
        List<com.yueying.report.dto.ComparisonView> comparisons = comparisonService.listByStudy(id);
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("study", study);
        data.put("patient", patient == null ? null : PatientView.from(patient));
        data.put("report", report);
        data.put("qcRecords", qcRecords);
        data.put("versions", versions);
        data.put("priors", priors);
        data.put("comparison", comparisons.isEmpty() ? null : comparisons.get(0));
        return data;
    }

    @Transactional
    public StudySummary create(Requests.StudyRequest req) {
        if (req == null) {
            throw BusinessException.badRequest("请求内容不能为空");
        }
        String modality = normalizeModality(req.getModality());
        String bodyPart = normalizeBodyPart(req.getBodyPart());
        String examItem = required(req.getExamItem(), "检查项目", 100);
        if (req.getExamDate() == null) {
            throw BusinessException.badRequest("检查时间不能为空");
        }
        String clinicalHistory = optional(req.getClinicalHistory(), "临床病史", 1000);
        String inputFindings = optional(req.getInputFindings(), "申请所见", 60000);
        String indication = optional(req.getIndication(), "检查目的", 500);
        String room = optional(req.getRoom(), "检查机房", 50);
        String device = optional(req.getDevice(), "检查设备", 80);

        SysUser current = AuthContext.require();
        Patient patient;
        if (req.getPatientId() != null) {
            patient = patientMapper.findById(req.getPatientId());
            if (patient == null) {
                throw BusinessException.notFound("患者不存在");
            }
        } else {
            String patientName = required(req.getPatientName(), "患者姓名", 50);
            String gender = req.getGender() == null ? "" : req.getGender().trim();
            if (!"男".equals(gender) && !"女".equals(gender)) {
                throw BusinessException.badRequest("性别必须为男或女");
            }
            String phone = optional(req.getPhone(), "联系电话", 20);
            String allergy = optional(req.getAllergyHistory(), "过敏史", 255);
            String patientNo = blankToNull(req.getPatientNo());
            if (patientNo == null) {
                patientNo = nextPatientNo();
            } else {
                patientNo = patientNo.trim();
                checkLen(patientNo, 30, "患者编号");
                if (patientMapper.findByPatientNo(patientNo) != null) {
                    throw BusinessException.conflict("患者编号已存在");
                }
            }
            patient = new Patient();
            patient.setPatientNo(patientNo);
            patient.setName(patientName);
            patient.setGender(gender);
            patient.setBirthDate(req.getBirthDate());
            patient.setPhone(phone);
            patient.setAllergyHistory(allergy);
            patientMapper.insert(patient);
        }

        String accessionNo = blankToNull(req.getAccessionNo());
        if (accessionNo == null) {
            accessionNo = nextAccessionNo();
        } else {
            accessionNo = accessionNo.trim();
            checkLen(accessionNo, 30, "检查号");
            if (studyMapper.findByAccessionNo(accessionNo) != null) {
                throw BusinessException.conflict("检查号已存在");
            }
        }
        Long doctorId = req.getAssignedDoctorId() == null ? current.getId() : req.getAssignedDoctorId();
        SysUser doctor = userMapper.findById(doctorId);
        if (doctor == null || !Integer.valueOf(1).equals(doctor.getStatus())) {
            throw BusinessException.badRequest("负责医师不存在或已停用");
        }

        Study study = new Study();
        study.setAccessionNo(accessionNo);
        study.setPatientId(patient.getId());
        study.setModality(modality);
        study.setBodyPart(bodyPart);
        study.setExamItem(examItem);
        study.setClinicalHistory(clinicalHistory);
        study.setInputFindings(inputFindings);
        study.setIndication(indication);
        study.setExamDate(req.getExamDate());
        study.setRoom(room);
        study.setDevice(device);
        study.setUrgent(Boolean.TRUE.equals(req.getUrgent()));
        study.setStatus("WAITING");
        study.setAssignedDoctorId(doctorId);
        studyMapper.insert(study);
        auditService.logCurrent("STUDY_CREATE", "STUDY", study.getId(),
                "新建检查 " + accessionNo + "：" + patient.getName() + " · " + modality + " " + bodyPart + " · " + examItem);
        return studyMapper.findSummaryById(study.getId());
    }

    @Transactional
    public StudySummary update(Long id, Requests.StudyRequest req) {
        Study study = requireStudy(id);
        if (req == null) {
            throw BusinessException.badRequest("请求内容不能为空");
        }
        if (req.getModality() != null) {
            study.setModality(normalizeModality(req.getModality()));
        }
        if (req.getBodyPart() != null) {
            study.setBodyPart(normalizeBodyPart(req.getBodyPart()));
        }
        if (req.getExamItem() != null) {
            study.setExamItem(required(req.getExamItem(), "检查项目", 100));
        }
        if (req.getClinicalHistory() != null) {
            study.setClinicalHistory(optional(req.getClinicalHistory(), "临床病史", 1000));
        }
        if (req.getInputFindings() != null) {
            study.setInputFindings(optional(req.getInputFindings(), "申请所见", 60000));
        }
        if (req.getIndication() != null) {
            study.setIndication(optional(req.getIndication(), "检查目的", 500));
        }
        if (req.getExamDate() != null) {
            study.setExamDate(req.getExamDate());
        }
        if (req.getRoom() != null) {
            study.setRoom(optional(req.getRoom(), "检查机房", 50));
        }
        if (req.getDevice() != null) {
            study.setDevice(optional(req.getDevice(), "检查设备", 80));
        }
        if (req.getUrgent() != null) {
            study.setUrgent(req.getUrgent());
        }
        if (req.getAssignedDoctorId() != null) {
            SysUser doctor = userMapper.findById(req.getAssignedDoctorId());
            if (doctor == null || !Integer.valueOf(1).equals(doctor.getStatus())) {
                throw BusinessException.badRequest("负责医师不存在或已停用");
            }
            study.setAssignedDoctorId(req.getAssignedDoctorId());
        }
        studyMapper.update(study);
        auditService.logCurrent("STUDY_UPDATE", "STUDY", id, "更新检查信息 " + study.getAccessionNo());
        return studyMapper.findSummaryById(id);
    }

    @Transactional
    public StudySummary assign(Long id, Requests.AssignRequest req) {
        Study study = requireStudy(id);
        Long doctorId = req == null ? null : req.getDoctorId();
        if (doctorId == null) {
            throw BusinessException.badRequest("请选择负责医师");
        }
        SysUser doctor = userMapper.findById(doctorId);
        if (doctor == null || !Integer.valueOf(1).equals(doctor.getStatus())) {
            throw BusinessException.badRequest("负责医师不存在或已停用");
        }
        study.setAssignedDoctorId(doctorId);
        studyMapper.update(study);
        auditService.logCurrent("STUDY_ASSIGN", "STUDY", id,
                "将检查 " + study.getAccessionNo() + " 分配给 " + doctor.getRealName());
        return studyMapper.findSummaryById(id);
    }

    public List<PriorStudy> priors(Long id) {
        Study study = requireStudy(id);
        return studyMapper.findPriors(id, study.getPatientId(), study.getBodyPart(), study.getExamDate());
    }

    private Study requireStudy(Long id) {
        Study study = studyMapper.findById(id);
        if (study == null) {
            throw BusinessException.notFound("检查不存在");
        }
        return study;
    }

    private String normalizeModality(String modality) {
        if (modality == null || !Dictionaries.MODALITIES.contains(modality.trim().toUpperCase())) {
            throw BusinessException.badRequest("检查模态无效，应为 CT、MR、DR 或 US");
        }
        return modality.trim().toUpperCase();
    }

    private String normalizeBodyPart(String bodyPart) {
        if (bodyPart == null || !Dictionaries.BODY_PARTS.contains(bodyPart.trim())) {
            throw BusinessException.badRequest("检查部位无效");
        }
        return bodyPart.trim();
    }

    private String required(String v, String label, int max) {
        if (v == null || v.trim().isEmpty()) {
            throw BusinessException.badRequest(label + "不能为空");
        }
        String s = v.trim();
        checkLen(s, max, label);
        return s;
    }

    private String optional(String v, String label, int max) {
        if (v == null) {
            return null;
        }
        String s = v.trim();
        if (s.isEmpty()) {
            return null;
        }
        checkLen(s, max, label);
        return s;
    }

    private void checkLen(String s, int max, String label) {
        if (s != null && s.length() > max) {
            throw BusinessException.badRequest(label + "不能超过 " + max + " 个字符");
        }
    }

    private String blankToNull(String s) {
        return s == null || s.isBlank() ? null : s.trim();
    }

    private String nextPatientNo() {
        String prefix = "P" + Year.now().getValue();
        for (int i = 1; i < 10000; i++) {
            String no = prefix + String.format("%04d", i);
            if (patientMapper.findByPatientNo(no) == null) {
                return no;
            }
        }
        return "P" + System.currentTimeMillis();
    }

    private String nextAccessionNo() {
        String prefix = "A" + LocalDate.now().format(DateTimeFormatter.BASIC_ISO_DATE);
        for (int i = 1; i < 10000; i++) {
            String no = prefix + String.format("%04d", i);
            if (studyMapper.findByAccessionNo(no) == null) {
                return no;
            }
        }
        return "A" + System.currentTimeMillis();
    }
}
