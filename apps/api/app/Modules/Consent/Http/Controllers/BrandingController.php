<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Controllers;

use App\Modules\Audit\AuditLogger;
use App\Modules\Consent\Actions\UploadClinicLogo;
use App\Modules\Consent\Http\Resources\LogoResource;
use App\Modules\Consent\Models\Clinic;
use App\Modules\Consent\Models\ClinicLogo;
use App\Modules\Consent\Support\ClinicAccess;
use App\Modules\Consent\Support\ConsentCaller;
use App\Modules\Consent\Support\ValidationMessages;
use App\Modules\Documents\DocumentVault;
use Illuminate\Database\Eloquent\ModelNotFoundException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\UploadedFile;
use Symfony\Component\HttpFoundation\Response;

/** Branding and logos (docs/dental-consent-api.md §3). Every member may see them; the owner and admins change them. */
final class BrandingController
{
    public function __construct(private readonly AuditLogger $audit) {}

    public function show(Request $request, string $clinic): JsonResponse
    {
        $membership = ClinicAccess::membership(ConsentCaller::from($request)->user, $clinic);

        return $this->branding($request, $membership->clinic);
    }

    public function upload(Request $request, string $clinic, UploadClinicLogo $upload): JsonResponse
    {
        $by = ClinicAccess::manager(ConsentCaller::from($request)->user, $clinic);
        $request->validate(['file' => ['required', 'file'], 'activate' => ['sometimes', 'boolean']], ValidationMessages::with());
        /** @var UploadedFile $file */
        $file = $request->file('file');
        $logo = $upload($by, (string) file_get_contents($file->getRealPath()), $request->boolean('activate'));

        return (new LogoResource($logo))->response()->setStatusCode(201);
    }

    public function update(Request $request, string $clinic): JsonResponse
    {
        $by = ClinicAccess::manager(ConsentCaller::from($request)->user, $clinic);
        $model = $by->clinic;
        $data = $request->validate([
            'active_logo_id' => ['sometimes', 'nullable', 'uuid'],
            'logo_max_height_mm' => ['sometimes', 'integer', 'between:12,30'],
        ], ValidationMessages::with());
        // Another clinic's logo is reported as missing, like any id outside the caller's clinic.
        if (isset($data['active_logo_id']) && ! ClinicLogo::query()->whereKey($data['active_logo_id'])->where('clinic_id', $model->id)->exists()) {
            throw new ModelNotFoundException;
        }
        $model->fill($data);
        $changed = array_keys($model->getDirty());
        if ($changed !== []) {
            $model->save();
            $this->audit->record('dc.branding.updated', null, $model, ['fields' => $changed, 'active_logo_id' => $model->active_logo_id]);
        }

        return $this->branding($request, $model);
    }

    /** The decrypted PNG behind a 5-minute signed link; the signature and expiry are the only check. */
    public function file(string $logo, DocumentVault $vault): Response
    {
        $model = ClinicLogo::query()->with('file')->findOrFail($logo);
        $file = $model->file;

        return response($vault->read($file->id, $file->storage_key, $file->wrapped_key), 200, [
            'Content-Type' => 'image/png',
            'Content-Disposition' => 'inline; filename="logo.png"',
            'Cache-Control' => 'private, max-age='.(LogoResource::URL_TTL_MINUTES * 60),
            'X-Content-Type-Options' => 'nosniff',
            'Content-Security-Policy' => "default-src 'none'; sandbox",
            'Referrer-Policy' => 'no-referrer',
        ]);
    }

    private function branding(Request $request, Clinic $clinic): JsonResponse
    {
        $logos = ClinicLogo::query()->where('clinic_id', $clinic->id)->orderByDesc('created_at')->orderByDesc('id')->get();

        return response()->json(['data' => [
            'logos' => LogoResource::collection($logos)->resolve($request),
            'active_logo_id' => $clinic->active_logo_id,
            'logo_max_height_mm' => $clinic->logo_max_height_mm,
        ]]);
    }
}
