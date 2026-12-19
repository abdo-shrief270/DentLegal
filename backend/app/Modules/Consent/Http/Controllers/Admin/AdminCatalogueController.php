<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Controllers\Admin;

use App\Modules\Audit\AuditLogger;
use App\Modules\Consent\Library\Import\TemplateImporter;
use App\Modules\Consent\Library\LibraryPresenter;
use App\Modules\Consent\Models\DentalSpecialty;
use App\Modules\Consent\Models\Procedure;
use App\Modules\Consent\Support\ValidationMessages;
use App\Support\Api\FieldErrors;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

/** Specialties and procedures of the library (docs/dental-consent-api.md §6). Deactivated, never deleted. */
final class AdminCatalogueController
{
    public function __construct(private readonly AuditLogger $audit) {}

    public function specialties(): JsonResponse
    {
        $rows = DentalSpecialty::query()->orderBy('ordinal')->orderBy('code')->get();

        return response()->json(['data' => $rows->map(fn (DentalSpecialty $s): array => LibraryPresenter::specialty($s, true))->values()]);
    }

    public function storeSpecialty(Request $request): JsonResponse
    {
        $specialty = DentalSpecialty::query()->create($this->specialtyRules($request, null));
        $this->audit->record('dc.specialty_created', null, $specialty, ['code' => $specialty->code]);

        return response()->json(['data' => LibraryPresenter::specialty($specialty, true)], 201);
    }

    public function updateSpecialty(Request $request, DentalSpecialty $specialty): JsonResponse
    {
        $specialty->update($this->specialtyRules($request, $specialty));
        $this->audit->record('dc.specialty_updated', null, $specialty, ['code' => $specialty->code, 'active' => $specialty->active]);

        return response()->json(['data' => LibraryPresenter::specialty($specialty, true)]);
    }

    public function procedures(Request $request): JsonResponse
    {
        $request->validate(['specialty_id' => ['sometimes', 'nullable', 'uuid']], ValidationMessages::with());
        $rows = Procedure::query()->select('procedures.*')
            ->join('dental_specialties', 'dental_specialties.id', '=', 'procedures.specialty_id')
            ->when($request->query('specialty_id'), fn ($q, mixed $id) => $q->where('procedures.specialty_id', $id))
            ->with(['templates' => fn ($q) => $q->orderBy('code')])
            ->orderBy('dental_specialties.ordinal')->orderBy('procedures.name_ar')->orderBy('procedures.code')->get();

        return response()->json(['data' => $rows->map(fn (Procedure $p): array => LibraryPresenter::procedure($p, $p->templates->first()?->id, true))->values()]);
    }

    public function storeProcedure(Request $request): JsonResponse
    {
        $procedure = Procedure::query()->create($this->procedureRules($request, null));
        $this->audit->record('dc.procedure_created', null, $procedure, ['code' => $procedure->code]);

        return response()->json(['data' => LibraryPresenter::procedure($procedure, null, true)], 201);
    }

    public function updateProcedure(Request $request, Procedure $procedure): JsonResponse
    {
        $procedure->update($this->procedureRules($request, $procedure));
        $this->audit->record('dc.procedure_updated', null, $procedure, ['code' => $procedure->code, 'active' => $procedure->active]);

        return response()->json(['data' => LibraryPresenter::procedure($procedure, $procedure->templates()->orderBy('code')->value('id'), true)]);
    }

    /** @return array<string, mixed> */
    private function specialtyRules(Request $request, ?DentalSpecialty $current): array
    {
        $required = $current === null ? 'required' : 'sometimes';

        return $request->validate([
            'code' => [$required, 'string', 'regex:/^[a-z0-9][a-z0-9_.-]{1,39}$/', Rule::unique('dental_specialties', 'code')->ignore($current?->id)],
            'name_ar' => [$required, 'string', 'min:2', 'max:120'],
            'name_en' => [$required, 'string', 'min:2', 'max:120'],
            'ordinal' => ['sometimes', 'integer', 'min:0', 'max:32000'],
            'active' => ['sometimes', 'boolean'],
        ], ValidationMessages::with());
    }

    /** @return array<string, mixed> */
    private function procedureRules(Request $request, ?Procedure $current): array
    {
        $required = $current === null ? 'required' : 'sometimes';
        $data = $request->validate([
            'specialty_id' => [$required, 'uuid', Rule::exists('dental_specialties', 'id')],
            'code' => [$required, 'string', 'regex:/^[A-Z0-9][A-Z0-9._-]{1,59}$/', Rule::unique('procedures', 'code')->ignore($current?->id)],
            'name_ar' => [$required, 'string', 'min:2', 'max:160'],
            'name_en' => [$required, 'string', 'min:2', 'max:160'],
            'local_anaesthesia_default' => ['sometimes', 'boolean'],
            'radiography_default' => ['sometimes', 'boolean'],
            'active' => ['sometimes', 'boolean'],
        ], ValidationMessages::with());
        if (isset($data['specialty_id']) && DentalSpecialty::query()->whereKey($data['specialty_id'])->value('code') === TemplateImporter::MODULES_ONLY_SPECIALTY) {
            FieldErrors::fail('specialty_id', 'modules_only_specialty', 'تخصص الأشعة يضم الوحدات فقط.');
        }

        return $data;
    }
}
