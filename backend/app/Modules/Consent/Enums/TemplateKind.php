<?php

declare(strict_types=1);

namespace App\Modules\Consent\Enums;

/**
 * Modules (local anaesthesia, radiography) only appear inside other consents and are never selectable. Withdrawal
 * and addendum templates (docs/dental-consent-api.md §12.3) are the body of a record that hangs off a signed consent;
 * the server picks them, so they are never selectable either.
 */
enum TemplateKind: string
{
    case Procedure = 'procedure';
    case General = 'general';
    case Ga = 'ga';
    case Module = 'module';
    case Withdrawal = 'withdrawal';
    case Addendum = 'addendum';

    /** Never offered in the library: the server picks the template itself. */
    public function neverSelectable(): bool
    {
        return in_array($this, [self::Module, self::Withdrawal, self::Addendum], true);
    }
}
