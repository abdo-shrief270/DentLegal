<?php

declare(strict_types=1);

namespace App\Modules\Consent\Ocr;

use App\Modules\Consent\Docgen\OcrFields;
use Illuminate\Contracts\Encryption\DecryptException;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Crypt;
use JsonException;

/**
 * The only place the values read from a sheet are kept (docs/dental-consent-api.md §7): in the cache, encrypted with
 * the application key, under a key bound to the job, for 15 minutes. The job id is also sealed inside the payload, so
 * an entry copied to another job's key is not accepted.
 */
final class OcrResultCache
{
    public function put(string $jobId, OcrFields $fields): void
    {
        $payload = Crypt::encryptString(json_encode(['job' => $jobId, ...$fields->toArray()], JSON_THROW_ON_ERROR | JSON_UNESCAPED_UNICODE));
        Cache::put(self::key($jobId), $payload, now()->addMinutes((int) config('dentlegal.consent.ocr_result_ttl_minutes', 15)));
    }

    /** The reading, or null once it has expired, been purged, or can't be opened. */
    public function get(string $jobId): ?OcrFields
    {
        $payload = Cache::get(self::key($jobId));
        if (! is_string($payload)) {
            return null;
        }
        try {
            $data = json_decode(Crypt::decryptString($payload), true, 8, JSON_THROW_ON_ERROR);
        } catch (DecryptException|JsonException) {
            return null;
        }

        return is_array($data) && ($data['job'] ?? null) === $jobId ? OcrFields::fromArray($data) : null;
    }

    public function forget(string $jobId): void
    {
        Cache::forget(self::key($jobId));
    }

    private static function key(string $jobId): string
    {
        return 'dc:ocr:result:'.$jobId;
    }
}
