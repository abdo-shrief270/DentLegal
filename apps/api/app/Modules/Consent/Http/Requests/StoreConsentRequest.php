<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Requests;

use App\Modules\Consent\Composition\ProcedureSelection;
use App\Modules\Consent\Enums\ConsentKind;
use App\Modules\Consent\Enums\IdentitySource;
use App\Modules\Consent\Enums\LanguageLayout;
use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Library\ContentRules;
use App\Modules\Consent\Records\ConsentDirectory;
use App\Modules\Consent\Records\NewConsent;
use App\Modules\Consent\Support\ConsentScope;
use App\Modules\Consent\Support\ValidationMessages;
use Illuminate\Foundation\Http\FormRequest;

/** The body of `POST /dc/consents` (docs/dental-consent-api.md §8); a correction (§12.3) reuses it. */
class StoreConsentRequest extends FormRequest
{
    public const PROCEDURES_MAX = 10;

    public const PLACEHOLDER_MAX = 40;

    /** The tooth blank holds the teeth marked on the chart: all 52 FDI numbers, `11, 12, …`, fit. */
    public const TOOTH_MAX = 220;

    /** «القسم / الوحدة / Dept.» of the form's header: free text, optional. */
    public const DEPARTMENT_MAX = 60;

    /** Checked before validation, so a caller without the grant learns nothing from validation errors. */
    public function authorize(): bool
    {
        ConsentDirectory::forAnyOf(ConsentScope::from($this), StaffPermission::ConsentsPrepare);

        return true;
    }

    /** The department as shown: trimmed, runs of whitespace collapsed; empty is no department. */
    protected function prepareForValidation(): void
    {
        $department = $this->input('department');
        if (is_string($department)) {
            $department = trim((string) preg_replace('/[\s\p{Z}]+/u', ' ', $department));
            $this->merge(['department' => $department === '' ? null : $department]);
        }
    }

    /** @return array<string, list<mixed>> */
    public function rules(): array
    {
        return [
            'patient_id' => ['required', 'uuid'],
            'kind' => ['required', 'in:treatment,general'],
            'general_template_id' => ['nullable', 'required_if:kind,general', 'prohibited_unless:kind,general', 'uuid'],
            'procedures' => ['nullable', 'required_if:kind,treatment', 'prohibited_unless:kind,treatment', 'array', 'max:'.self::PROCEDURES_MAX],
            'procedures.*' => ['required', 'array:procedure_id,placeholders,fields'],
            'procedures.*.procedure_id' => ['required', 'uuid'],
            'procedures.*.placeholders' => ['nullable', 'array:'.implode(',', ContentRules::PROCEDURE_PLACEHOLDERS)],
            'procedures.*.placeholders.tooth' => ['nullable', 'string', 'max:'.self::TOOTH_MAX],
            'procedures.*.placeholders.area' => ['nullable', 'string', 'max:'.self::PLACEHOLDER_MAX],
            // The template's own fields, `{key: answer}`: checked against the resolved version (TemplateFields).
            'procedures.*.fields' => ['nullable', 'array'],
            // A general consent's template fields, `{key: answer}`, the same way.
            'fields' => ['nullable', 'prohibited_unless:kind,general', 'array'],
            'local_anaesthesia' => ['required', 'boolean'],
            'radiography' => ['required', 'boolean'],
            // A GA record hangs off a treatment record (plan §4.4), so GA is planned only with a treatment consent.
            'ga_planned' => ['sometimes', 'boolean', 'declined_if:kind,general'],
            'is_minor' => ['sometimes', 'boolean'],
            'language_layout' => ['required', 'in:side_by_side,sequential'],
            'identity_source' => ['required', 'in:ocr,manual'],
            'ocr_job_id' => ['nullable', 'required_if:identity_source,ocr', 'prohibited_unless:identity_source,ocr', 'uuid'],
            // Staff looked at an identity document (§9.2): recorded as who and when, never as a government check.
            'id_document_checked' => ['sometimes', 'boolean'],
            'department' => ['sometimes', 'nullable', 'string', 'max:'.self::DEPARTMENT_MAX],
        ];
    }

    /** @return array<string, string|array<string, string>> */
    public function messages(): array
    {
        return ValidationMessages::with([
            'patient_id.required' => 'اختر المريض.',
            'general_template_id.required_if' => 'اختر نموذج الإقرار العام.',
            'procedures.required_if' => 'اختر إجراءً واحدًا على الأقل.',
            'procedures.max' => 'يمكن اختيار '.self::PROCEDURES_MAX.' إجراءات على الأكثر في الإقرار الواحد.',
            'ga_planned.declined_if' => 'لا يُخطَّط للتخدير العام إلا مع إقرار العلاج.',
            'ocr_job_id.required_if' => 'أكّد قراءة ورقة الفحص أولًا أو أدخل بيانات المريض يدويًا.',
            'ocr_job_id.prohibited_unless' => 'رقم قراءة ورقة الفحص يُرسل فقط عند اختيار القراءة الآلية.',
            'general_template_id.prohibited_unless' => 'نموذج الإقرار العام يُرسل مع الإقرار العام فقط.',
            'procedures.prohibited_unless' => 'الإجراءات تُرسل مع إقرار العلاج فقط.',
            'procedures.*.array' => 'بيانات الإجراء غير صالحة.',
            'procedures.*.placeholders.array' => 'الحقول المتاحة هي رقم السن والمنطقة فقط.',
            'department.max' => 'اسم القسم أو الوحدة أطول من '.self::DEPARTMENT_MAX.' حرفًا.',
            'department.string' => 'اسم القسم أو الوحدة غير صالح.',
            'procedures.*.fields.array' => 'حقول الإجراء تُرسل كائنًا: {"المفتاح": القيمة}.',
            'fields.array' => 'حقول الإقرار تُرسل كائنًا: {"المفتاح": القيمة}.',
            'fields.prohibited_unless' => 'حقول النموذج تُرسل مع الإقرار العام فقط؛ حقول الإجراء داخل procedures.',
        ]);
    }

    /** The body as a NewConsent; a correction passes the parent's patient and its own id as `supersedesId`. */
    public function newConsent(?string $patientId = null, ?string $supersedesId = null): NewConsent
    {
        $kind = ConsentKind::from($this->string('kind')->toString());
        $procedures = [];
        if ($kind === ConsentKind::Treatment) {
            foreach ((array) $this->validated('procedures', []) as $p) {
                $placeholders = [];
                foreach ((array) ($p['placeholders'] ?? []) as $name => $value) {
                    $placeholders[(string) $name] = is_string($value) ? $value : null;
                }
                $procedures[] = new ProcedureSelection((string) $p['procedure_id'], $placeholders, (array) ($p['fields'] ?? []));
            }
        }
        $ocrJobId = $this->validated('ocr_job_id');
        $department = $this->validated('department');

        return new NewConsent(
            patientId: $patientId ?? strtolower($this->string('patient_id')->toString()),
            kind: $kind,
            generalTemplateId: $kind === ConsentKind::General ? strtolower($this->string('general_template_id')->toString()) : null,
            procedures: $procedures,
            localAnaesthesia: $this->boolean('local_anaesthesia'),
            radiography: $this->boolean('radiography'),
            gaPlanned: $this->boolean('ga_planned'),
            isMinor: $this->boolean('is_minor'),
            layout: LanguageLayout::from($this->string('language_layout')->toString()),
            identitySource: IdentitySource::from($this->string('identity_source')->toString()),
            ocrJobId: is_string($ocrJobId) ? strtolower($ocrJobId) : null,
            idDocumentChecked: $this->boolean('id_document_checked'),
            supersedesId: $supersedesId,
            fields: $kind === ConsentKind::General ? (array) ($this->validated('fields') ?? []) : [],
            department: is_string($department) ? $department : null,
        );
    }

    public function idempotencyKey(): ?string
    {
        $key = $this->header('Idempotency-Key');

        return is_string($key) && $key !== '' ? mb_substr($key, 0, 100) : null;
    }
}
