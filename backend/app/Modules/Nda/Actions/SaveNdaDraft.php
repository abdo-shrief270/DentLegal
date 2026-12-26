<?php

declare(strict_types=1);

namespace App\Modules\Nda\Actions;

use App\Modules\Audit\AuditLogger;
use App\Modules\Identity\Models\User;
use App\Modules\Nda\Models\NdaVersion;
use App\Support\Api\ApiException;
use Illuminate\Support\Facades\DB;

/** Creates the one draft (next version number) or edits it. A published version is never edited. */
final class SaveNdaDraft
{
    public function __construct(private readonly AuditLogger $audit) {}

    /** @param array{title: string, body_ar: string, body_en?: string|null} $data */
    public function create(User $admin, array $data): NdaVersion
    {
        return DB::transaction(function () use ($admin, $data): NdaVersion {
            DB::statement('LOCK TABLE nda_versions IN SHARE ROW EXCLUSIVE MODE');
            if (NdaVersion::query()->whereNull('published_at')->exists()) {
                throw new ApiException(409, 'nda_draft_exists', 'توجد مسودة لم تُنشر بعد. عدّلها أو انشرها أولًا.');
            }
            $version = NdaVersion::query()->create([
                'version' => ((int) NdaVersion::query()->max('version')) + 1,
                'title' => $data['title'],
                'body_ar' => $data['body_ar'],
                'body_en' => self::blankToNull($data['body_en'] ?? null),
                'created_by' => $admin->id,
            ]);
            $this->audit->record('nda.draft_created', $admin, $version, ['version' => $version->version]);

            return $version;
        });
    }

    /** @param array{title?: string, body_ar?: string, body_en?: string|null} $data */
    public function update(User $admin, NdaVersion $version, array $data): NdaVersion
    {
        if (! $version->isDraft()) {
            throw ApiException::invalidState('لا يمكن تعديل إصدار منشور. أنشئ مسودة جديدة.', ['version' => $version->version]);
        }
        if (array_key_exists('body_en', $data)) {
            $data['body_en'] = self::blankToNull($data['body_en']);
        }
        $version->fill($data)->save();
        $this->audit->record('nda.draft_updated', $admin, $version, ['version' => $version->version]);

        return $version;
    }

    public function delete(User $admin, NdaVersion $version): void
    {
        if (! $version->isDraft()) {
            throw ApiException::invalidState('لا يمكن حذف إصدار منشور.', ['version' => $version->version]);
        }
        $version->delete();
        $this->audit->record('nda.draft_deleted', $admin, $version, ['version' => $version->version]);
    }

    private static function blankToNull(?string $value): ?string
    {
        return $value === null || trim($value) === '' ? null : $value;
    }
}
