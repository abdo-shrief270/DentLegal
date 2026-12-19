<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Controllers;

use App\Modules\Consent\Enums\IdentifierType;
use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Http\Requests\MatchPatientRequest;
use App\Modules\Consent\Http\Requests\StorePatientRequest;
use App\Modules\Consent\Http\Resources\PatientResource;
use App\Modules\Consent\Patients\PatientDirectory;
use App\Modules\Consent\Patients\RegisterPatient;
use App\Modules\Consent\Support\ConsentScope;
use App\Modules\Consent\Support\ValidationMessages;
use Illuminate\Database\Eloquent\ModelNotFoundException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

/**
 * Patients of the acting doctor in the selected clinic (docs/dental-consent-api.md §4, plan story C2.1). Employees
 * need `patients.manage` to check and create, and `patients.manage` or `consents.view` to read and search.
 */
final class PatientController
{
    /** Read-only duplicate check before creating (§7). Writes and logs nothing. */
    public function match(MatchPatientRequest $request): JsonResponse
    {
        $patients = $this->directory($request, StaffPermission::PatientsManage);
        $input = $request->patientInput();

        $byId = $input->nationalId === null ? null
            : $patients->presentable($patients->withIdentifier(IdentifierType::NationalId, $input->nationalId))->first();
        $byFileNo = $input->medicalFileNo === null ? null
            : $patients->presentable($patients->withIdentifier(IdentifierType::MedicalFileNo, $input->medicalFileNo))
                ->orderByDesc('patients.created_at')->orderByDesc('patients.id')->first();
        $byName = $input->fullName === null ? collect()
            : $patients->similarNames($input->fullName, array_values(array_filter([$byId?->id, $byFileNo?->id])));

        return response()->json(['data' => [
            'national_id_match' => $byId === null ? null : new PatientResource($byId),
            'file_no_match' => $byFileNo === null ? null : new PatientResource($byFileNo),
            'name_matches' => PatientResource::collection($byName),
        ]]);
    }

    public function store(StorePatientRequest $request, RegisterPatient $register): JsonResponse
    {
        $patients = $this->directory($request, StaffPermission::PatientsManage);
        $patient = $register($patients, $request->patientInput(), $request->boolean('confirm_file_no_duplicate'));

        return (new PatientResource($patient))->response()->setStatusCode(201);
    }

    public function search(Request $request): AnonymousResourceCollection
    {
        $patients = $this->directory($request, StaffPermission::PatientsManage, StaffPermission::ConsentsView);
        $request->validate([
            'q' => ['required', 'string', 'max:160'],
            'per_page' => ['nullable', 'integer', 'between:1,50'],
        ], ValidationMessages::with([
            'q.required' => 'اكتب اسمًا أو رقم هوية أو رقم ملف.',
            'q.max' => 'نص البحث أطول من المسموح.',
            'q.string' => 'نص البحث غير صالح.',
        ]));

        $found = $patients->presentable($patients->search($request->string('q')->toString()))
            ->orderByDesc('patients.created_at')->orderByDesc('patients.id')
            ->cursorPaginate($request->integer('per_page', 20));

        return PatientResource::collection($found);
    }

    public function show(Request $request, string $patient): PatientResource
    {
        $found = $this->directory($request, StaffPermission::PatientsManage, StaffPermission::ConsentsView)->find($patient);
        if ($found === null) {
            throw new ModelNotFoundException;
        }

        return new PatientResource($found);
    }

    private function directory(Request $request, StaffPermission ...$anyOf): PatientDirectory
    {
        return PatientDirectory::forAnyOf(ConsentScope::from($request), ...$anyOf);
    }
}
