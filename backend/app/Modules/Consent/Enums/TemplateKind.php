<?php

declare(strict_types=1);

namespace App\Modules\Consent\Enums;

/** Modules (local anaesthesia, radiography) only appear inside other consents and are never selectable. */
enum TemplateKind: string
{
    case Procedure = 'procedure';
    case General = 'general';
    case Ga = 'ga';
    case Module = 'module';
}
