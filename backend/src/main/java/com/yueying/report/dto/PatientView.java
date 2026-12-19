package com.yueying.report.dto;

import com.yueying.report.entity.Patient;
import lombok.Data;

import java.time.LocalDate;
import java.time.Period;

@Data
public class PatientView {
    private Long id;
    private String patientNo;
    private String name;
    private String gender;
    private LocalDate birthDate;
    private Integer age;
    private String phone;
    private String allergyHistory;

    public static PatientView from(Patient p) {
        PatientView v = new PatientView();
        v.setId(p.getId());
        v.setPatientNo(p.getPatientNo());
        v.setName(p.getName());
        v.setGender(p.getGender());
        v.setBirthDate(p.getBirthDate());
        v.setAge(p.getBirthDate() == null ? null : Period.between(p.getBirthDate(), LocalDate.now()).getYears());
        v.setPhone(p.getPhone());
        v.setAllergyHistory(p.getAllergyHistory());
        return v;
    }
}
