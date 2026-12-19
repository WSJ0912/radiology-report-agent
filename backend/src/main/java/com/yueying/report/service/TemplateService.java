package com.yueying.report.service;

import com.yueying.report.common.AuthContext;
import com.yueying.report.common.BusinessException;
import com.yueying.report.common.Dictionaries;
import com.yueying.report.dto.Requests;
import com.yueying.report.dto.TemplateView;
import com.yueying.report.entity.ReportTemplate;
import com.yueying.report.mapper.TemplateMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

@Service
@RequiredArgsConstructor
public class TemplateService {

    private final TemplateMapper templateMapper;
    private final AuditService auditService;

    public List<TemplateView> list(String keyword, String modality) {
        String kw = keyword == null || keyword.isBlank() ? null : keyword.trim();
        String md = modality == null || modality.isBlank() ? null : modality.trim().toUpperCase();
        return templateMapper.list(kw, md);
    }

    public TemplateView get(Long id) {
        TemplateView v = templateMapper.findView(id);
        if (v == null) {
            throw BusinessException.notFound("模板不存在");
        }
        return v;
    }

    @Transactional
    public TemplateView create(Requests.TemplateRequest req) {
        if (req == null) {
            throw BusinessException.badRequest("请求内容不能为空");
        }
        ReportTemplate t = new ReportTemplate();
        t.setName(required(req.getName(), "模板名称", 100));
        t.setModality(modality(req.getModality()));
        t.setBodyPart(bodyPart(req.getBodyPart()));
        t.setExamItem(optional(req.getExamItem(), "检查项目", 100));
        t.setDescription(optional(req.getDescription(), "模板说明", 500));
        t.setFindingsTemplate(required(req.getFindingsTemplate(), "影像所见模板", 60000));
        t.setImpressionTemplate(required(req.getImpressionTemplate(), "诊断意见模板", 60000));
        t.setRecommendationTemplate(req.getRecommendationTemplate() == null ? "" : req.getRecommendationTemplate().trim());
        checkLen(t.getRecommendationTemplate(), 60000, "建议模板");
        t.setIsActive(req.getIsActive() == null ? Boolean.TRUE : req.getIsActive());
        t.setUseCount(0);
        t.setCreatedBy(AuthContext.userId());
        templateMapper.insert(t);
        auditService.logCurrent("TEMPLATE_CREATE", "TEMPLATE", t.getId(), "新建报告模板：" + t.getName());
        return templateMapper.findView(t.getId());
    }

    @Transactional
    public TemplateView update(Long id, Requests.TemplateRequest req) {
        ReportTemplate t = requireTemplate(id);
        if (req == null) {
            throw BusinessException.badRequest("请求内容不能为空");
        }
        if (req.getName() != null) {
            t.setName(required(req.getName(), "模板名称", 100));
        }
        if (req.getModality() != null) {
            t.setModality(modality(req.getModality()));
        }
        if (req.getBodyPart() != null) {
            t.setBodyPart(bodyPart(req.getBodyPart()));
        }
        if (req.getExamItem() != null) {
            t.setExamItem(optional(req.getExamItem(), "检查项目", 100));
        }
        if (req.getDescription() != null) {
            t.setDescription(optional(req.getDescription(), "模板说明", 500));
        }
        if (req.getFindingsTemplate() != null) {
            t.setFindingsTemplate(required(req.getFindingsTemplate(), "影像所见模板", 60000));
        }
        if (req.getImpressionTemplate() != null) {
            t.setImpressionTemplate(required(req.getImpressionTemplate(), "诊断意见模板", 60000));
        }
        if (req.getRecommendationTemplate() != null) {
            t.setRecommendationTemplate(req.getRecommendationTemplate().trim());
            checkLen(t.getRecommendationTemplate(), 60000, "建议模板");
        }
        if (req.getIsActive() != null) {
            t.setIsActive(req.getIsActive());
        }
        templateMapper.update(t);
        auditService.logCurrent("TEMPLATE_UPDATE", "TEMPLATE", id, "更新报告模板：" + t.getName());
        return templateMapper.findView(id);
    }

    @Transactional
    public void delete(Long id) {
        ReportTemplate t = requireTemplate(id);
        templateMapper.delete(id);
        auditService.logCurrent("TEMPLATE_DELETE", "TEMPLATE", id, "删除报告模板：" + t.getName());
    }

    @Transactional
    public TemplateView use(Long id) {
        requireTemplate(id);
        templateMapper.incrementUse(id);
        return templateMapper.findView(id);
    }

    private ReportTemplate requireTemplate(Long id) {
        ReportTemplate t = templateMapper.findById(id);
        if (t == null) {
            throw BusinessException.notFound("模板不存在");
        }
        return t;
    }

    private String modality(String v) {
        if (v == null || !Dictionaries.MODALITIES.contains(v.trim().toUpperCase())) {
            throw BusinessException.badRequest("检查模态无效，应为 CT、MR、DR 或 US");
        }
        return v.trim().toUpperCase();
    }

    private String bodyPart(String v) {
        if (v == null || !Dictionaries.BODY_PARTS.contains(v.trim())) {
            throw BusinessException.badRequest("检查部位无效");
        }
        return v.trim();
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
        if (v == null || v.trim().isEmpty()) {
            return null;
        }
        String s = v.trim();
        checkLen(s, max, label);
        return s;
    }

    private void checkLen(String s, int max, String label) {
        if (s != null && s.length() > max) {
            throw BusinessException.badRequest(label + "不能超过 " + max + " 个字符");
        }
    }
}
