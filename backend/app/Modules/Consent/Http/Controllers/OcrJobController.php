<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Controllers;

use App\Modules\Consent\Docgen\OcrFields;
use App\Modules\Consent\Enums\OcrJobStatus;
use App\Modules\Consent\Http\Resources\OcrJobResource;
use App\Modules\Consent\Models\OcrJob;
use App\Modules\Consent\Ocr\ConfirmOcrJob;
use App\Modules\Consent\Ocr\ExamSheetProcessor;
use App\Modules\Consent\Ocr\OcrImageInvalid;
use App\Modules\Consent\Ocr\OcrJobs;
use App\Modules\Consent\Ocr\OcrResultCache;
use App\Modules\Consent\Ocr\StartOcrJob;
use App\Modules\Consent\Support\ConsentScope;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Http\UploadedFile;
use Illuminate\Validation\Rule;

/**
 * Examination-sheet OCR (docs/dental-consent-api.md §7, plan stories C2.2 and C2.3). The acting doctor's jobs in the
 * selected clinic; employees need `patients.manage`. The grant is checked before the body is looked at.
 */
final class OcrJobController
{
    public function __construct(private readonly OcrResultCache $results) {}

    public function store(Request $request, StartOcrJob $start): JsonResponse
    {
        $jobs = OcrJobs::for(ConsentScope::from($request));
        $request->validate(['image' => ['required']], ['image.required' => 'أرفق صورة ورقة الفحص.']);
        $image = $request->file('image');
        if (! $image instanceof UploadedFile) {
            throw OcrImageInvalid::because(OcrImageInvalid::UNREADABLE);
        }
        if (! $image->isValid()) {
            throw OcrImageInvalid::because(in_array($image->getError(), [UPLOAD_ERR_INI_SIZE, UPLOAD_ERR_FORM_SIZE], true)
                ? OcrImageInvalid::TOO_LARGE : OcrImageInvalid::UNREADABLE);
        }
        if ((int) $image->getSize() > ExamSheetProcessor::MAX_BYTES) {
            throw OcrImageInvalid::because(OcrImageInvalid::TOO_LARGE);
        }

        $job = $start($jobs, (string) $image->getContent());

        return $this->present($job)->response()->setStatusCode(202);
    }

    public function show(Request $request, string $job): OcrJobResource
    {
        return $this->present(OcrJobs::for(ConsentScope::from($request))->findOrFail($job));
    }

    public function confirm(Request $request, string $job, ConfirmOcrJob $confirm): Response
    {
        $jobs = OcrJobs::for(ConsentScope::from($request));
        $data = $request->validate([
            'patient_id' => ['required', 'uuid'],
            'corrected_fields' => ['sometimes', 'array', 'max:'.count(OcrFields::NAMES)],
            'corrected_fields.*' => ['string', 'distinct', Rule::in(OcrFields::NAMES)],
        ], [
            'patient_id.required' => 'اختر المريض.',
            'patient_id.uuid' => 'معرّف المريض غير صالح.',
            'corrected_fields.*' => 'اسم حقل غير معروف.',
            'corrected_fields.array' => 'أرسل الحقول المصحّحة في صورة قائمة.',
        ]);
        /** @var list<string> $corrected */
        $corrected = array_values(array_intersect(OcrFields::NAMES, $data['corrected_fields'] ?? []));

        $confirm($jobs, $job, strtolower($data['patient_id']), $corrected);

        return response()->noContent();
    }

    /**
     * A completed job whose values have left the cache reads as `expired`, and is saved so, so the poll, the confirm
     * and the clean-up all see the same state.
     */
    private function present(OcrJob $job): OcrJobResource
    {
        $fields = null;
        if ($job->status === OcrJobStatus::Completed) {
            $fields = $this->results->get($job->id);
            if ($fields === null) {
                OcrJob::query()->whereKey($job->id)->where('status', OcrJobStatus::Completed->value)->update(['status' => OcrJobStatus::Expired->value, 'updated_at' => now()]);
                $job->refresh();
            }
        }

        return new OcrJobResource($job, $fields);
    }
}
