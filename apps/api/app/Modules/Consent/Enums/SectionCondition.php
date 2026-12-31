<?php

declare(strict_types=1);

namespace App\Modules\Consent\Enums;

/** When a section is included by the composer. */
enum SectionCondition: string
{
    case Always = 'always';
    case LocalAnaesthesia = 'local_anaesthesia';
    case Radiography = 'radiography';
    case Minor = 'minor';
}
