<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Controllers;

use App\Modules\Consent\Customization\ChangeApplier;
use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Http\Requests\StoreCorrectionRequest;
use App\Modules\Consent\Library\ContentRules;
use App\Modules\Consent\Records\ConsentDirectory;
use App\Modules\Consent\Records\ConsentPresenter;
use App\Modules\Consent\Records\LinkedConsents;
use App\Modules\Consent\Support\ConsentScope;
use App\Modules\Consent\Support\ValidationMessages;
use App\Support\Api\FieldErrors;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/**
 * Withdrawal, addendum and corrected consent (docs/dental-consent-api.md §12.3, plan story C7.6). Withdrawal and
 * addendum: the doctor, or an employee with `consents.prepare`; a correction: the doctor only. All three take
 * `dc.entitled` (they create a record) and answer 201 with the new record as a Consent.
 */
final class LinkedConsentController
{
    public const REASON_MAX = 500;

    public const TEXT_MAX = 2000;

    public function __construct(private readonly LinkedConsents $linked) {}

    public function withdrawal(Request $request, string $consent): JsonResponse
    {
        $consents = $this->preparer($request);
        $data = $request->validate([
            'reason' => ['sometimes', 'nullable', 'string', 'max:'.self::REASON_MAX],
        ], ValidationMessages::with());
        $reason = ChangeApplier::text($data['reason'] ?? null);
        self::checkText(['reason' => $reason]);

        $record = $this->linked->withdrawal($consents, strtolower($consent), $reason === '' ? null : $reason);

        return response()->json(['data' => ConsentPresenter::consent($record)], 201);
    }

    public function addendum(Request $request, string $consent): JsonResponse
    {
        $consents = $this->preparer($request);
        $data = $request->validate([
            'text_ar' => ['required', 'string', 'max:'.self::TEXT_MAX],
            'text_en' => ['sometimes', 'nullable', 'string', 'max:'.self::TEXT_MAX],
            'reason' => ['required', 'string', 'max:'.self::REASON_MAX],
        ], ValidationMessages::with([
            'text_ar.required' => 'اكتب نص الملحق بالعربية.',
            'reason.required' => 'اكتب سبب الملحق.',
        ]));
        $texts = [
            'text_ar' => ChangeApplier::text($data['text_ar']),
            'text_en' => ChangeApplier::text($data['text_en'] ?? null),
        ];
        $reason = ChangeApplier::text($data['reason']);
        self::checkText($texts, required: ['text_ar']);
        if ($reason === '') {
            FieldErrors::fail('reason', 'required', 'اكتب سبب الملحق.');
        }

        $record = $this->linked->addendum($consents, strtolower($consent), $texts['text_ar'], $texts['text_en'], $reason);

        return response()->json(['data' => ConsentPresenter::consent($record)], 201);
    }

    public function correction(StoreCorrectionRequest $request, string $consent): JsonResponse
    {
        $consents = ConsentDirectory::for(ConsentScope::from($request));
        $record = $this->linked->correction($consents, strtolower($consent), $request->newConsent(''));

        return response()->json(['data' => ConsentPresenter::consent($record)], 201);
    }

    private function preparer(Request $request): ConsentDirectory
    {
        return ConsentDirectory::forAnyOf(ConsentScope::from($request), StaffPermission::ConsentsPrepare);
    }

    /**
     * The doctor's text stays inside the template subset (§10): paragraphs, bullets, bold, no HTML, no `{{…}}`.
     *
     * @param  array<string, string>  $texts  field => trimmed text
     * @param  list<string>  $required  fields that may not be blank once trimmed
     */
    private static function checkText(array $texts, array $required = []): void
    {
        $errors = FieldErrors::make();
        foreach ($texts as $field => $text) {
            if ($text === '' && in_array($field, $required, true)) {
                $errors->add($field, 'required', 'هذا الحقل مطلوب.');
            }
            foreach (ContentRules::freeText($text) as $e) {
                $errors->add($field, $e['code'], $e['message']);
            }
        }
        $errors->throwIfAny();
    }
}
