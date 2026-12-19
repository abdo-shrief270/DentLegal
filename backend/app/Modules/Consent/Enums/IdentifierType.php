<?php

declare(strict_types=1);

namespace App\Modules\Consent\Enums;

enum IdentifierType: string
{
    case NationalId = 'national_id';
    case MedicalFileNo = 'medical_file_no';
    case Mobile = 'mobile';
}
