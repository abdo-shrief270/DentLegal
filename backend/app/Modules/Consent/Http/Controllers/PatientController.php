<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Controllers;

use App\Modules\Audit\AuditLogger;
use App\Modules\Consent\Enums\ConsentFileKind;
use App\Modules\Consent\Enums\IdentifierType;
use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Http\Requests\MatchPatientRequest;
use App\Modules\Consent\Http\Requests\StorePatientRequest;
use App\Modules\Consent\Http\Resources\PatientResource;
use App\Modules\Consent\Models\ConsentFile;
use App\Modules\Consent\Ocr\ExamSheetImages;
use App\Modules\Consent\Patients\PatientDirectory;
use App\Modules\Consent\Patients\PatientRules;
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
        // A shared number is normal (a guardian's phone), so these are shown, never refused.
        $byMobile = $input->mobile === null ? collect() : $patients->withMobile($input->mobile);

        return response()->json(['data' => [
            'national_id_match' => $byId === null ? null : new PatientResource($byId),
            'file_no_match' => $byFileNo === null ? null : new PatientResource($byFileNo),
            'name_matches' => PatientResource::collection($byName),
            'mobile_matches' => PatientResource::collection($byMobile),
        ]]);
    }

    public function store(StorePatientRequest $request, RegisterPatient $register): JsonResponse
    {
        $patients = $this->directory($request, StaffPermission::PatientsManage);
        $patient = $register($patients, $request->patientInput(), $request->boolean('confirm_file_no_duplicate'), $request->boolean('id_document_checked'));

        return (new PatientResource($patient))->response()->setStatusCode(201);
    }

    public function search(Request $request): AnonymousResourceCollection
    {
        $patients = $this->directory($request, StaffPermission::PatientsManage, StaffPermission::ConsentsView);
        $request->validate([
            'q' => ['required', 'string', 'max:160'],
            'per_page' => ['nullable', 'integer', 'between:1,50'],
            'age' => ['nullable', 'integer', 'between:'.PatientRules::AGE_MIN.','.PatientRules::AGE_MAX],
        ], ValidationMessages::with([
            'q.required' => 'اكتب اسمًا أو رقم هوية أو رقم جوال أو رقم ملف.',
            'age.integer' => 'العمر يُكتب بالسنوات رقمًا صحيحًا.',
            'q.max' => 'نص البحث أطول من المسموح.',
            'q.string' => 'نص البحث غير صالح.',
        ]));

        $age = $request->filled('age') ? $request->integer('age') : null;
        $found = $patients->presentable($patients->search($request->string('q')->toString(), $age))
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

        return (new PatientResource($found))->withMaskedMobile();
    }

    /**
     * `GET /dc/patients/{patient}/exam-sheets` (§9.4): the examination sheets confirmed for this patient, newest first,
     * each behind a 5-minute signed link. Every link issued is audited (ids only).
     */
    public function examSheets(Request $request, string $patient, AuditLogger $audit): JsonResponse
    {
        $patients = $this->directory($request, StaffPermission::PatientsManage, StaffPermission::ConsentsView);
        $found = $patients->query()->whereKey($patient)->first(['patients.id', 'patients.doctor_id', 'patients.clinic_id']);
        if ($found === null) {
            throw new ModelNotFoundException;
        }
        $sheets = ConsentFile::query()->where('patient_id', $found->id)->where('clinic_id', $patients->clinicId())
            ->where('kind', ConsentFileKind::ExamSheet->value)->orderByDesc('created_at')->orderByDesc('id')->get();

        $user = $patients->scope->user;
        $data = $sheets->map(function (ConsentFile $file) use ($audit, $user, $found): array {
            $audit->record('dc.exam_sheet.link_issued', $user, $file, [
                'clinic_id' => $found->clinic_id, 'doctor_id' => $found->doctor_id, 'patient_id' => $found->id,
            ]);

            return ['id' => $file->id, 'created_at' => $file->created_at->toIso8601ZuluString(), 'url' => ExamSheetImages::url($file)];
        })->values()->all();

        return response()->json(['data' => $data]);
    }

    private function directory(Request $request, StaffPermission ...$anyOf): PatientDirectory
    {
        return PatientDirectory::forAnyOf(ConsentScope::from($request), ...$anyOf);
    }
}
