<?php

declare(strict_types=1);

namespace App\Modules\Consent\Enums;

enum ConsentFileKind: string
{
    case FinalPdf = 'final_pdf';
    case Signature = 'signature';
    case Fingerprint = 'fingerprint';
    case JsonExport = 'json_export';
    case Logo = 'logo';
    case LogoSnapshot = 'logo_snapshot';
    case ExamSheet = 'exam_sheet';
}
