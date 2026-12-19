<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Controllers;

use App\Modules\Consent\Enums\ConsentFileKind;
use App\Modules\Consent\Models\ConsentFile;
use App\Modules\Consent\Ocr\ExamSheetImages;
use Illuminate\Http\Response;

/**
 * The decrypted examination sheet behind a 5-minute signed link (docs/dental-consent-api.md §9.4), issued and audited
 * by `GET /dc/patients/{patient}/exam-sheets`. The signature and expiry are the only check, as for logos. Only a sheet
 * confirmed for a patient is served.
 */
final class ExamSheetFileController
{
    public function __invoke(string $file, ExamSheetImages $images): Response
    {
        $sheet = ConsentFile::query()->whereKey($file)->where('kind', ConsentFileKind::ExamSheet->value)
            ->whereNotNull('patient_id')->firstOrFail();

        return response($images->read($sheet), 200, [
            'Content-Type' => 'image/jpeg',
            'Content-Disposition' => 'inline; filename="exam-sheet.jpg"',
            'Cache-Control' => 'private, no-store',
            'X-Content-Type-Options' => 'nosniff',
            'Content-Security-Policy' => "default-src 'none'; sandbox",
            'Referrer-Policy' => 'no-referrer',
        ]);
    }
}
