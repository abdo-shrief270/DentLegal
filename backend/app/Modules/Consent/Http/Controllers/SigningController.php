<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Controllers;

use App\Modules\Audit\AuditLogger;
use App\Modules\Consent\Enums\ConsentFileKind;
use App\Modules\Consent\Enums\SignatoryRole;
use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Models\ConsentFile;
use App\Modules\Consent\Models\ConsentSignatory;
use App\Modules\Consent\Models\ConsentWitness;
use App\Modules\Consent\Patients\PatientInput;
use App\Modules\Consent\Records\ConsentDirectory;
use App\Modules\Consent\Signing\SignatureImage;
use App\Modules\Consent\Signing\SigningSessionPresenter;
use App\Modules\Consent\Signing\SigningSessions;
use App\Modules\Consent\Support\BlindIndex;
use App\Modules\Consent\Support\ConsentScope;
use App\Modules\Consent\Support\ValidationMessages;
use App\Modules\Documents\DocumentVault;
use App\Modules\Identity\Models\User;
use App\Support\Api\FieldErrors;
use Closure;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\URL;
use Illuminate\Support\Facades\Validator;
use Illuminate\Validation\Rule;
use Symfony\Component\HttpFoundation\Response;

/**
 * The patient signing session (docs/dental-consent-api.md §11). Employees need `consents.sign_session` to present and
 * run it (adding and removing witnesses included) and `consents.view` for the evidence; sending back to draft is the
 * doctor's alone. The steps themselves are in SigningSessions.
 */
final class SigningController
{
    private const SIGNATURE_URL_TTL_MINUTES = 5;

    private const DOCUMENT_SHA256 = ['required', 'string', 'regex:/^[0-9a-fA-F]{64}$/'];

    public function __construct(private readonly SigningSessions $sessions, private readonly AuditLogger $audit) {}

    public function present(Request $request, string $consent): JsonResponse
    {
        $consents = $this->session($request);
        $input = $request->all();
        if (is_array($input['signatory'] ?? null) && is_string($input['signatory']['id_number'] ?? null)) {
            $input['signatory']['id_number'] = PatientInput::identifier($input['signatory']['id_number']);
        }
        $messages = ValidationMessages::with([
            'signatory.role.in' => 'اختر من يوقّع: المريض أو وليّ الأمر أو الممثل النظامي.',
            'signatory.full_name.required' => 'اكتب اسم الموقّع.',
            'signatory.relation.required' => 'اكتب صلة الموقّع بالمريض.',
            'signatory.id_number.required' => 'اكتب رقم هوية الموقّع.',
            'signatory.id_number.regex' => 'رقم الهوية يتكون من 10 أرقام ويبدأ بـ 1 أو 2.',
            'prohibited' => 'بيانات المريض تؤخذ من ملفه، فلا تُكتب هنا.',
        ]);
        $role = Validator::make($input, [
            'signatory' => ['required', 'array'],
            'signatory.role' => ['required', 'string', Rule::in([SignatoryRole::Patient->value, SignatoryRole::Guardian->value, SignatoryRole::Representative->value])],
        ], $messages)->validate()['signatory']['role'];
        // The patient's name comes from the patient record; a guardian or representative gives all three.
        $details = $role === SignatoryRole::Patient->value ? ['prohibited'] : ['required', 'string'];
        $data = Validator::make($input, [
            'signatory.full_name' => [...$details, 'max:160', self::nameWords(...)],
            'signatory.relation' => [...$details, 'max:80'],
            'signatory.id_number' => [...$details, 'regex:'.PatientInput::NATIONAL_ID_PATTERN],
        ], $messages)->validate();

        $signatory = ['role' => $role];
        if ($role !== SignatoryRole::Patient->value) {
            $signatory += [
                'full_name' => PatientInput::displayName((string) $data['signatory']['full_name']),
                'relation' => trim((string) $data['signatory']['relation']),
                'id_number' => (string) $data['signatory']['id_number'],
            ];
        }

        return response()->json(['data' => $this->sessions->present($consents, $consent, $signatory)]);
    }

    public function reviewComplete(Request $request, string $consent): JsonResponse
    {
        $consents = $this->session($request);
        $data = $request->validate(['revision_no' => ['required', 'integer', 'min:1'], 'document_sha256' => self::DOCUMENT_SHA256], ValidationMessages::with());

        return response()->json(['data' => $this->sessions->reviewComplete($consents, $consent, (int) $data['revision_no'], (string) $data['document_sha256'])]);
    }

    public function signature(Request $request, string $consent): JsonResponse
    {
        $consents = $this->session($request);
        $data = $request->validate(['image' => ['required', 'file'], 'revision_no' => ['required', 'integer', 'min:1']], ValidationMessages::with([
            'image.required' => 'أرفق صورة التوقيع.',
            'image.file' => 'أرفق صورة التوقيع.',
        ]));
        /** @var UploadedFile $image */
        $image = $data['image'];
        if (! $image->isValid() || $image->getSize() > SignatureImage::MAX_BYTES) {
            throw SignatureImage::invalid('bad_image');
        }

        return response()->json(['data' => $this->sessions->signature($consents, $consent, (int) $data['revision_no'], (string) $image->get())]);
    }

    public function confirm(Request $request, string $consent): JsonResponse
    {
        $consents = $this->session($request);
        $data = $request->validate([
            'revision_no' => ['required', 'integer', 'min:1'],
            'document_sha256' => self::DOCUMENT_SHA256,
            'agreed' => ['required'],
        ], ValidationMessages::with(['agreed.required' => 'يجب أن يؤكد الموقّع موافقته.']));
        // An unticked box can't be sent: only the JSON value true counts.
        if ($request->input('agreed') !== true) {
            FieldErrors::fail('agreed', 'accepted', 'يجب أن يؤكد الموقّع موافقته.');
        }

        return response()->json(['data' => $this->sessions->confirm($consents, $consent, (int) $data['revision_no'], (string) $data['document_sha256'])]);
    }

    public function decline(Request $request, string $consent): JsonResponse
    {
        $consents = $this->session($request);
        $data = $request->validate(['reason_code' => ['sometimes', 'nullable', 'string', Rule::in(['not_ready', 'wants_time', 'other'])]], ValidationMessages::with());

        return response()->json(['data' => $this->sessions->decline($consents, $consent, $data['reason_code'] ?? null)]);
    }

    public function sendBack(Request $request, string $consent): JsonResponse
    {
        // Doctor only: SigningSessions refuses an employee with `doctor_required`, whatever the grant says.
        return response()->json(['data' => $this->sessions->sendBack(ConsentDirectory::for(ConsentScope::from($request)), $consent)]);
    }

    /** §12.1: back to draft from the patient's review or signature step, before the patient confirmed. */
    public function cancelSession(Request $request, string $consent): JsonResponse
    {
        return response()->json(['data' => $this->sessions->cancel($this->session($request), $consent)]);
    }

    /** §11.1: a witness's full name and drawing, between the confirmation and the finalisation. */
    public function addWitness(Request $request, string $consent): JsonResponse
    {
        $consents = $this->session($request);
        $data = $request->validate([
            'full_name' => ['required', 'string', 'max:160', self::witnessNameWords(...)],
            'image' => ['required', 'file'],
        ], ValidationMessages::with([
            'full_name.required' => 'اكتب اسم الشاهد.',
            'image.required' => 'أرفق صورة توقيع الشاهد.',
            'image.file' => 'أرفق صورة توقيع الشاهد.',
        ]));
        /** @var UploadedFile $image */
        $image = $data['image'];
        if (! $image->isValid() || $image->getSize() > SignatureImage::MAX_BYTES) {
            throw SignatureImage::invalid('bad_image');
        }
        [$witness, $created] = $this->sessions->addWitness($consents, $consent, PatientInput::displayName((string) $data['full_name']), (string) $image->get());

        return response()->json(['data' => $witness], $created ? 201 : 200);
    }

    public function removeWitness(Request $request, string $consent, string $witness): Response
    {
        $this->sessions->removeWitness($this->session($request), $consent, $witness);

        return response()->noContent();
    }

    /** What the signing left behind until finalisation; the signature itself only behind a 5-minute link. */
    public function evidence(Request $request, string $consent): JsonResponse
    {
        $consents = ConsentDirectory::forAnyOf(ConsentScope::from($request), StaffPermission::ConsentsView);
        $record = $consents->query()->whereKey(strtolower($consent))->firstOrFail();
        $party = ConsentSignatory::query()->where('consent_id', $record->id)->where('role', '!=', SignatoryRole::Doctor->value)->first();

        $viewer = $consents->scope->user;
        $link = function (?string $fileId) use ($record, $viewer): ?string {
            if ($fileId === null || $record->status->wasSigned()) {
                return null;
            }
            $this->audit->record('dc.signature.url_issued', $viewer, $record, ['file_id' => $fileId]);

            return URL::temporarySignedRoute('dc.signatures.file', now()->addMinutes(self::SIGNATURE_URL_TTL_MINUTES), ['file' => $fileId, 'u' => $viewer->id]);
        };
        $url = $link($party?->signature_file_id);
        $witnesses = ConsentWitness::ofConsent($record->id)->get()->map(fn (ConsentWitness $w): array => [
            ...SigningSessionPresenter::witness($w), 'signature_url' => $link($w->signature_file_id),
        ])->values()->all();

        return response()->json(['data' => [
            'signatory' => $party === null ? null : SigningSessionPresenter::signatory($party),
            'signature_url' => $url,
            'review_completed_at' => SigningSessionPresenter::time($party?->review_completed_at),
            'signature_captured_at' => SigningSessionPresenter::time($party?->signature_captured_at),
            'confirmed_at' => SigningSessionPresenter::time($party?->confirmed_at),
            'revision_no' => $party?->confirmed_revision_no,
            'document_sha256' => $party?->document_sha256,
            'witnesses' => $witnesses,
        ]]);
    }

    /** The decrypted signature behind a 5-minute signed link bound to the viewer; every opening is audited. */
    public function file(Request $request, string $file, DocumentVault $vault): Response
    {
        $model = ConsentFile::query()->whereKey($file)->where('kind', ConsentFileKind::Signature->value)->firstOrFail();
        $this->audit->record('dc.signature.viewed', User::query()->find($request->query('u')), $model, ['consent_id' => $model->consent_id]);

        return response($vault->read($model->id, $model->storage_key, $model->wrapped_key), 200, [
            'Content-Type' => 'image/png',
            'Content-Disposition' => 'inline; filename="signature.png"',
            'Cache-Control' => 'private, no-store, max-age=0',
            'X-Content-Type-Options' => 'nosniff',
            'Content-Security-Policy' => "default-src 'none'; sandbox",
            'Referrer-Policy' => 'no-referrer',
        ]);
    }

    /** Presenting and running the session: the doctor, or an employee with `consents.sign_session`. */
    private function session(Request $request): ConsentDirectory
    {
        return ConsentDirectory::forAnyOf(ConsentScope::from($request), StaffPermission::ConsentsSignSession);
    }

    private static function nameWords(string $attribute, mixed $value, Closure $fail): void
    {
        if (is_string($value) && BlindIndex::nameWords($value) === []) {
            $fail('اسم الموقّع يجب أن يحتوي على حروف.');
        }
    }

    private static function witnessNameWords(string $attribute, mixed $value, Closure $fail): void
    {
        if (is_string($value) && BlindIndex::nameWords($value) === []) {
            $fail('اسم الشاهد يجب أن يحتوي على حروف.');
        }
    }
}
