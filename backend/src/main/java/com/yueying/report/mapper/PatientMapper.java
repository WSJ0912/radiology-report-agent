package com.yueying.report.mapper;

import com.yueying.report.entity.Patient;
import org.apache.ibatis.annotations.Param;

public interface PatientMapper {
    Patient findById(@Param("id") Long id);

    Patient findByPatientNo(@Param("patientNo") String patientNo);

    int insert(Patient patient);
}
