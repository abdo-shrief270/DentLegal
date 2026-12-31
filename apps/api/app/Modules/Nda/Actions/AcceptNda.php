<?php

declare(strict_types=1);

namespace App\Modules\Nda\Actions;

use App\Modules\Audit\AuditLogger;
use App\Modules\Identity\Models\User;
use App\Modules\Nda\Models\NdaAcceptance;
use App\Modules\Nda\Models\NdaVersion;
use App\Support\Api\ApiException;
use Illuminate\Support\Facades\DB;

/**
 * POST /nda/accept. The dentist echoes the version id and hash they were shown, so they accept exactly that text; an
 * older version or a changed text answers 409 `nda_outdated`. Accepting the current version again is a no-op.
 */
final class AcceptNda
{
    public function __construct(private readonly AuditLogger $audit) {}

    /**
     * @param  array{ip: string|null, user_agent: string|null, app_version: string|null, platform: string|null}  $context
     * @return array{0: NdaAcceptance, 1: bool} the acceptance, and whether it was recorded now
     */
    public function __invoke(User $user, string $versionId, string $hash, array $context): array
    {
        return DB::transaction(function () use ($user, $versionId, $hash, $context): array {
            $current = NdaVersion::current();
            if ($current === null || $current->id !== $versionId || ! hash_equals((string) $current->content_sha256, strtolower($hash))) {
                throw new ApiException(409, 'nda_outdated', 'تغيّر نص الاتفاقية. اقرأ الإصدار الحالي ثم وافق عليه.', [
                    'current_version' => $current?->version,
                    'nda_version_id' => $current?->id,
                ]);
            }

            $existing = NdaAcceptance::query()->where('user_id', $user->id)->where('nda_version_id', $current->id)->first();
            if ($existing !== null) {
                return [$existing, false];
            }

            $acceptance = NdaAcceptance::query()->create([
                'user_id' => $user->id,
                'nda_version_id' => $current->id,
                'version' => $current->version,
                'content_sha256' => $current->content_sha256,
                'signer_name' => $user->name,
                'accepted_at' => now(),
                'ip' => $context['ip'],
                'user_agent' => $context['user_agent'] === null ? null : mb_substr($context['user_agent'], 0, 255),
                'app_version' => $context['app_version'] === null ? null : mb_substr($context['app_version'], 0, 40),
                'platform' => $context['platform'],
            ]);
            $this->audit->record('nda.accepted', $user, $current, ['version' => $current->version, 'acceptance_id' => $acceptance->id]);

            return [$acceptance->refresh(), true];
        });
    }
}
