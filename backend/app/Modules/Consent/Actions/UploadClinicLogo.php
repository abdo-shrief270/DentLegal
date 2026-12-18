<?php

declare(strict_types=1);

namespace App\Modules\Consent\Actions;

use App\Modules\Audit\AuditLogger;
use App\Modules\Consent\Enums\ConsentFileKind;
use App\Modules\Consent\Logos\LogoProcessor;
use App\Modules\Consent\Models\ClinicLogo;
use App\Modules\Consent\Models\ClinicMembership;
use App\Modules\Consent\Models\ConsentFile;
use App\Modules\Documents\DocumentVault;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

/**
 * POST /dc/clinics/{clinic}/branding/logo: the logo is checked and re-encoded (LogoProcessor), encrypted in the
 * document vault as a `consent_files` row of kind `logo` with no consent, and listed in `clinic_logos`.
 */
final class UploadClinicLogo
{
    public function __construct(
        private readonly LogoProcessor $processor,
        private readonly DocumentVault $vault,
        private readonly AuditLogger $audit,
    ) {}

    public function __invoke(ClinicMembership $by, string $contents, bool $activate): ClinicLogo
    {
        $logo = $this->processor->process($contents);

        return DB::transaction(function () use ($by, $logo, $activate): ClinicLogo {
            $id = (string) Str::uuid7();
            // The file id is bound into the ciphertext, so it is set here, not by HasUuids.
            $stored = $this->vault->store($id, $logo['png'], 'consent');
            DB::afterRollBack(fn () => $this->vault->delete($stored['storage_key']));
            $file = (new ConsentFile)->forceFill([
                'id' => $id, 'consent_id' => null, 'clinic_id' => $by->clinic_id, 'kind' => ConsentFileKind::Logo,
                'mime' => 'image/png', 'size_bytes' => strlen($logo['png']), 'sha256' => hash('sha256', $logo['png']),
                'created_by' => $by->user_id, ...$stored,
            ]);
            $file->save();
            $clinicLogo = ClinicLogo::query()->create([
                'clinic_id' => $by->clinic_id, 'file_id' => $file->id, 'width_px' => $logo['width'], 'height_px' => $logo['height'],
                'original_mime' => $logo['original_mime'], 'uploaded_by' => $by->user_id,
            ]);
            if ($activate) {
                $by->clinic->forceFill(['active_logo_id' => $clinicLogo->id])->save();
            }
            $this->audit->record('dc.logo.uploaded', null, $clinicLogo, [
                'clinic_id' => $by->clinic_id, 'file_id' => $file->id, 'original_mime' => $logo['original_mime'], 'activated' => $activate,
            ]);

            return $clinicLogo->refresh();
        });
    }
}
