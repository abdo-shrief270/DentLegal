<?php

declare(strict_types=1);

namespace App\Modules\Nda\Actions;

use App\Modules\Audit\AuditLogger;
use App\Modules\Identity\Models\User;
use App\Modules\Nda\Models\NdaVersion;
use App\Support\Api\ApiException;
use Illuminate\Support\Facades\DB;

/**
 * «نشر الاتفاقية»: the draft becomes the current version, frozen with its hash. Every dentist then has to accept it
 * before using the app again (the `nda` middleware), including those who accepted an earlier version.
 */
final class PublishNda
{
    public function __construct(private readonly AuditLogger $audit) {}

    public function __invoke(User $admin, NdaVersion $version): NdaVersion
    {
        return DB::transaction(function () use ($admin, $version): NdaVersion {
            /** @var NdaVersion $version */
            $version = NdaVersion::query()->whereKey($version->getKey())->lockForUpdate()->firstOrFail();
            if (! $version->isDraft()) {
                throw ApiException::invalidState('هذا الإصدار منشور من قبل.', ['version' => $version->version]);
            }
            $previous = NdaVersion::current();
            $version->forceFill([
                'content_sha256' => $version->computeHash(),
                'published_at' => now(),
                'published_by' => $admin->id,
            ])->save();
            $this->audit->record('nda.published', $admin, $version, [
                'version' => $version->version,
                'content_sha256' => $version->content_sha256,
                'previous_version' => $previous?->version,
            ]);

            return $version;
        });
    }
}
