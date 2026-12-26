<?php

declare(strict_types=1);

namespace App\Modules\Consent\Models;

use App\Modules\Consent\Enums\ConsentKind;
use App\Modules\Consent\Enums\ConsentStatus;
use App\Modules\Consent\Enums\IdentitySource;
use App\Modules\Consent\Enums\LanguageLayout;
use App\Modules\Identity\Models\User;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Support\Carbon;

/**
 * One consent of one patient, doctor and clinic. Frozen by the database once signed: only withdrawal and supersession remain.
 *
 * @property string $id
 * @property string $number
 * @property string $episode_id
 * @property ConsentKind $kind
 * @property string|null $parent_id
 * @property string|null $supersedes_id
 * @property string $doctor_id
 * @property string $clinic_id
 * @property string $patient_id
 * @property string|null $specialty_id
 * @property ConsentStatus $status
 * @property bool $local_anaesthesia
 * @property bool $radiography
 * @property bool $is_minor
 * @property string|null $department «القسم / الوحدة», as typed; part of the document header
 * @property array<string, mixed> $fields A general consent's answers to its template's fields (App\Modules\Consent\Library\TemplateFields); empty otherwise
 * @property string|null $general_template_version_id The general template version a general record was composed from
 * @property bool $uses_draft_content
 * @property LanguageLayout $language_layout
 * @property IdentitySource|null $identity_source
 * @property string|null $identity_confirmed_by
 * @property Carbon|null $identity_confirmed_at
 * @property string|null $identity_document_checked_by
 * @property Carbon|null $identity_document_checked_at
 * @property string|null $exam_sheet_file_id
 * @property Carbon|null $patient_ack_at
 * @property string $created_by
 * @property string|null $finalized_by
 * @property Carbon|null $signed_at
 * @property string|null $pdf_file_id
 * @property string|null $pdf_sha256
 * @property string|null $verification_code
 * @property Carbon|null $declined_at
 * @property Carbon|null $withdrawn_at
 * @property Carbon|null $superseded_at
 * @property Carbon $created_at
 * @property Carbon $updated_at
 */
class ConsentRecord extends Model
{
    use HasUuids;

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'kind' => ConsentKind::class,
            'status' => ConsentStatus::class,
            'local_anaesthesia' => 'boolean',
            'radiography' => 'boolean',
            'is_minor' => 'boolean',
            'uses_draft_content' => 'boolean',
            'language_layout' => LanguageLayout::class,
            'identity_source' => IdentitySource::class,
            'identity_confirmed_at' => 'datetime',
            'identity_document_checked_at' => 'datetime',
            'patient_ack_at' => 'datetime',
            'signed_at' => 'datetime',
            'declined_at' => 'datetime',
            'withdrawn_at' => 'datetime',
            'superseded_at' => 'datetime',
            'fields' => 'array',
        ];
    }

    /** @return BelongsTo<TreatmentEpisode, $this> */
    public function episode(): BelongsTo
    {
        return $this->belongsTo(TreatmentEpisode::class, 'episode_id');
    }

    /** @return BelongsTo<ConsentRecord, $this> */
    public function parent(): BelongsTo
    {
        return $this->belongsTo(ConsentRecord::class, 'parent_id');
    }

    /** @return HasMany<ConsentRecord, $this> */
    public function children(): HasMany
    {
        return $this->hasMany(ConsentRecord::class, 'parent_id');
    }

    /** @return BelongsTo<ConsentRecord, $this> */
    public function supersedes(): BelongsTo
    {
        return $this->belongsTo(ConsentRecord::class, 'supersedes_id');
    }

    /** @return BelongsTo<TemplateVersion, $this> */
    public function generalTemplateVersion(): BelongsTo
    {
        return $this->belongsTo(TemplateVersion::class, 'general_template_version_id');
    }

    /** @return BelongsTo<User, $this> */
    public function doctor(): BelongsTo
    {
        return $this->belongsTo(User::class, 'doctor_id');
    }

    /** @return BelongsTo<Clinic, $this> */
    public function clinic(): BelongsTo
    {
        return $this->belongsTo(Clinic::class);
    }

    /** @return BelongsTo<Patient, $this> */
    public function patient(): BelongsTo
    {
        return $this->belongsTo(Patient::class);
    }

    /** @return BelongsTo<DentalSpecialty, $this> */
    public function specialty(): BelongsTo
    {
        return $this->belongsTo(DentalSpecialty::class, 'specialty_id');
    }

    /** @return BelongsTo<User, $this> */
    public function finalizer(): BelongsTo
    {
        return $this->belongsTo(User::class, 'finalized_by');
    }

    /** @return HasOne<ConsentRecord, $this> The signed correction that replaced this record (§12.1). */
    public function supersededBy(): HasOne
    {
        return $this->hasOne(ConsentRecord::class, 'supersedes_id')->whereNotNull('signed_at');
    }

    /** @return HasMany<ConsentProcedure, $this> */
    public function procedures(): HasMany
    {
        return $this->hasMany(ConsentProcedure::class, 'consent_id');
    }

    /** @return HasMany<ConsentCustomization, $this> */
    public function customizations(): HasMany
    {
        return $this->hasMany(ConsentCustomization::class, 'consent_id');
    }

    /** @return HasOne<ConsentCustomization, $this> */
    public function currentRevision(): HasOne
    {
        return $this->hasOne(ConsentCustomization::class, 'consent_id')->where('is_current', true);
    }

    /** @return HasOne<ConsentRecord, $this> The linked general-anaesthesia record of a treatment record. */
    public function gaConsent(): HasOne
    {
        return $this->hasOne(ConsentRecord::class, 'parent_id')->where('kind', ConsentKind::Ga->value);
    }

    /** @return HasMany<ConsentSignatory, $this> */
    public function signatories(): HasMany
    {
        return $this->hasMany(ConsentSignatory::class, 'consent_id');
    }

    /** @return HasMany<ConsentFile, $this> */
    public function files(): HasMany
    {
        return $this->hasMany(ConsentFile::class, 'consent_id');
    }

    /** @return BelongsTo<ConsentFile, $this> */
    public function pdf(): BelongsTo
    {
        return $this->belongsTo(ConsentFile::class, 'pdf_file_id');
    }

    /** @return HasOne<ConsentSnapshot, $this> */
    public function snapshot(): HasOne
    {
        return $this->hasOne(ConsentSnapshot::class, 'consent_id');
    }

    /** @return HasMany<ConsentEvent, $this> */
    public function events(): HasMany
    {
        return $this->hasMany(ConsentEvent::class, 'consent_id');
    }
}
