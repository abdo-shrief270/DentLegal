<?php

declare(strict_types=1);

namespace App\Modules\Consent\Enums;

enum ProposalStatus: string
{
    case Pending = 'pending';
    case Accepted = 'accepted';
    case Rejected = 'rejected';
}
