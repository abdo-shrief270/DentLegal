<?php

declare(strict_types=1);

namespace App\Modules\Consent\Enums;

enum SectionType: string
{
    case Description = 'description';
    case Objectives = 'objectives';
    case Benefits = 'benefits';
    case Risks = 'risks';
    case Alternatives = 'alternatives';
    case RefusalConsequences = 'refusal_consequences';
    case PostCare = 'post_care';
    case LocalAnaesthesia = 'local_anaesthesia';
    case Radiography = 'radiography';
    case PatientQuestions = 'patient_questions';
    case PatientAck = 'patient_ack';
    case DoctorAck = 'doctor_ack';
    case Guardian = 'guardian';
    case General = 'general';
}
