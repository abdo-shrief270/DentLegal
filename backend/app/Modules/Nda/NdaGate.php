<?php

declare(strict_types=1);

namespace App\Modules\Nda;

use App\Modules\Identity\Models\User;
use App\Modules\Nda\Models\NdaAcceptance;
use App\Modules\Nda\Models\NdaVersion;
use App\Support\Api\ApiException;

/** Whether a dentist still has to accept the current NDA. With no published NDA nobody does. */
final class NdaGate
{
    /** The current version when the user has not accepted it yet, else null. */
    public function pendingFor(User $user): ?NdaVersion
    {
        $current = NdaVersion::current();
        if ($current === null) {
            return null;
        }
        $accepted = NdaAcceptance::query()->where('user_id', $user->id)->where('nda_version_id', $current->id)->exists();

        return $accepted ? null : $current;
    }

    public static function required(NdaVersion $current): ApiException
    {
        return new ApiException(403, 'nda_required', 'يلزم الموافقة على اتفاقية عدم الإفصاح للمتابعة.', ['version' => $current->version, 'nda_version_id' => $current->id]);
    }
}
