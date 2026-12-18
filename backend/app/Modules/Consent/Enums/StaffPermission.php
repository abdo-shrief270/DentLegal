<?php

declare(strict_types=1);

namespace App\Modules\Consent\Enums;

/** What a doctor can let a clinic employee do with the doctor's patients and consents. Finalising is never granted. */
enum StaffPermission: string
{
    case PatientsManage = 'patients.manage';
    case ConsentsPrepare = 'consents.prepare';
    case ConsentsSignSession = 'consents.sign_session';
    case ConsentsView = 'consents.view';
    case ConsentsDownload = 'consents.download';
}
