<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Controllers;

use App\Modules\Audit\AuditLogger;
use App\Modules\Consent\Enums\ConsentEventType;
use App\Modules\Consent\Enums\ConsentFileKind;
use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Finalization\ConsentFileStore;
use App\Modules\Consent\Finalization\FinalizeConsent;
use App\Modules\Consent\Finalization\FinalSnapshot;
use App\Modules\Consent\Models\ConsentCustomization;
use App\Modules\Consent\Models\ConsentFile;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Consent\Models\ConsentSnapshot;
use App\Modules\Consent\Records\ConsentDirectory;
use App\Modules\Consent\Records\ConsentEvents;
use App\Modules\Consent\Records\ConsentPresenter;
use App\Modules\Consent\Records\PreviewConsent;
use App\Modules\Consent\Support\ConsentScope;
use App\Modules\Consent\Support\ValidationMessages;
use App\Modules\Identity\Models\User;
use App\Support\Api\ApiException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\URL;
use stdClass;
use Symfony\Component\HttpFoundation\Response;
use Throwable;

/**
 * Finalisation and the evidence of a consent (docs/dental-consent-api.md §12.1): finalise (the doctor only), the
 * document of any status, the stored files behind 5-minute links bound to the caller, and the verification of the
 * stored PDF. Every link issued is an event on the consent and an audit row; every opening is audited.
 */
final class FinalizationController
{
    public const URL_TTL_MINUTES = 5;

    /** Kinds served by `GET /dc/consent-files/{file}/file`. */
    private const SERVED = [ConsentFileKind::FinalPdf, ConsentFileKind::JsonExport, ConsentFileKind::LogoSnapshot, ConsentFileKind::ExamSheet];

    public function __construct(private readonly AuditLogger $audit, private readonly ConsentEvents $events) {}

    public function finalize(Request $request, string $consent, FinalizeConsent $finalize): JsonResponse
    {
        // The doctor only (`doctor_required` for an employee, whatever the grant), checked in FinalizeConsent.
        $consents = ConsentDirectory::for(ConsentScope::from($request));
        $data = $request->validate([
            'revision_no' => ['required', 'integer', 'min:1'],
            'document_sha256' => ['required', 'string', 'regex:/^[0-9a-fA-F]{64}$/'],
        ], ValidationMessages::with());
        $key = $request->header('Idempotency-Key');
        $key = is_string($key) && $key !== '' ? mb_substr($key, 0, 100) : null;

        $record = $finalize($consents, $consent, (int) $data['revision_no'], (string) $data['document_sha256'], $key);

        return response()->json(['data' => ConsentPresenter::consent($record)]);
    }

    /** The current revision before signing (no `preview_opened`), the frozen snapshot after. */
    public function document(Request $request, string $consent, PreviewConsent $preview): JsonResponse
    {
        $consents = ConsentDirectory::forAnyOf(ConsentScope::from($request), StaffPermission::ConsentsView);
        $record = $consents->query()->whereKey(strtolower($consent))->firstOrFail();
        if (! $record->status->wasSigned()) {
            $revision = ConsentCustomization::query()->where('consent_id', $record->id)->where('is_current', true)->firstOrFail();

            return response()->json(['data' => [...$preview->document($record, $revision), 'signed' => null]]);
        }

        $snapshot = ConsentSnapshot::query()->findOrFail($record->id);
        $document = FinalSnapshot::storedDocument($snapshot->content);
        $viewer = $consents->scope->user;
        if ($snapshot->logo_file_id !== null && ($document->header->clinic->logo ?? null) instanceof stdClass) {
            $document->header->clinic->logo->url = self::url($snapshot->logo_file_id, $viewer);
        }
        $document->signed = ['signed_at' => $record->signed_at?->toIso8601ZuluString(), 'verification_code' => $record->verification_code, 'pdf_sha256' => $record->pdf_sha256];
        $this->events->record($record, ConsentEventType::DocumentRetrieved, $viewer, $consents->scope->role->value, ['source' => 'snapshot']);

        return response()->json(['data' => $document]);
    }

    public function files(Request $request, string $consent): JsonResponse
    {
        $consents = ConsentDirectory::forAnyOf(ConsentScope::from($request), StaffPermission::ConsentsDownload);
        $record = $consents->query()->whereKey(strtolower($consent))->firstOrFail();
        $ids = array_filter([$record->exam_sheet_file_id]);
        if ($record->status->wasSigned()) {
            $snapshot = ConsentSnapshot::query()->find($record->id);
            $ids = [$record->pdf_file_id, $snapshot?->json_file_id, ...$ids];
        }
        $byId = ConsentFile::query()->whereIn('id', array_filter($ids))->get()->keyBy('id');
        $viewer = $consents->scope->user;

        $data = [];
        foreach (array_filter($ids) as $id) {
            $file = $byId->get($id);
            if ($file === null) {
                continue; // e.g. an examination sheet removed under a retention period
            }
            $event = $file->kind === ConsentFileKind::FinalPdf ? ConsentEventType::PdfDownloaded : ConsentEventType::DocumentRetrieved;
            $this->events->record($record, $event, $viewer, $consents->scope->role->value, ['file_id' => $file->id, 'kind' => $file->kind->value]);
            $this->audit->record('dc.consent_file.link_issued', $viewer, $file, ['consent_id' => $record->id, 'kind' => $file->kind->value]);
            $data[] = [
                'id' => $file->id, 'kind' => $file->kind->value, 'size' => $file->size_bytes, 'sha256' => $file->sha256,
                'created_at' => $file->created_at->toIso8601ZuluString(), 'url' => self::url($file->id, $viewer),
            ];
        }

        return response()->json(['data' => $data]);
    }

    /** Re-reads and re-hashes the stored PDF, and re-checks the event chain. */
    public function verification(Request $request, string $consent, ConsentFileStore $files): JsonResponse
    {
        $consents = ConsentDirectory::forAnyOf(ConsentScope::from($request), StaffPermission::ConsentsView);
        $record = $consents->query()->whereKey(strtolower($consent))->firstOrFail();
        if (! $record->status->wasSigned() || $record->pdf_file_id === null) {
            throw new ApiException(409, 'consent_not_signed', 'لم يُعتمد هذا الإقرار بعد.', ['status' => $record->status->value]);
        }
        $pdf = ConsentFile::query()->findOrFail($record->pdf_file_id);
        try {
            $computed = hash('sha256', $files->read($pdf));
        } catch (Throwable) {
            $computed = null; // missing or altered blob: the AEAD refuses it
        }
        $this->audit->record('dc.consent.verified', $consents->scope->user, $record, ['matches' => $computed === $record->pdf_sha256]);

        return response()->json(['data' => [
            'number' => $record->number,
            'signed_at' => $record->signed_at?->toIso8601ZuluString(),
            'verification_code' => $record->verification_code,
            'stored_sha256' => $record->pdf_sha256,
            'computed_sha256' => $computed,
            'matches' => $computed !== null && hash_equals((string) $record->pdf_sha256, $computed),
            'chain_ok' => $this->events->verify($record->id)->ok,
        ]]);
    }

    /** A stored file behind a 5-minute signed link bound to the viewer; every opening is audited. */
    public function file(Request $request, string $file, ConsentFileStore $files): Response
    {
        $model = ConsentFile::query()->whereKey($file)->whereIn('kind', array_map(fn (ConsentFileKind $k): string => $k->value, self::SERVED))->firstOrFail();
        $this->audit->record('dc.consent_file.viewed', User::query()->find($request->query('u')), $model, ['consent_id' => $model->consent_id, 'kind' => $model->kind->value]);
        $number = $model->consent_id === null ? null : ConsentRecord::query()->whereKey($model->consent_id)->value('number');
        $name = match ($model->kind) {
            ConsentFileKind::FinalPdf => ($number ?? 'consent').'.pdf',
            ConsentFileKind::JsonExport => ($number ?? 'consent').'.json',
            ConsentFileKind::ExamSheet => 'exam-sheet.jpg',
            default => 'logo.png',
        };
        $disposition = in_array($model->kind, [ConsentFileKind::FinalPdf, ConsentFileKind::JsonExport], true) ? 'attachment' : 'inline';

        return response($files->read($model), 200, [
            'Content-Type' => $model->mime,
            'Content-Disposition' => "{$disposition}; filename=\"{$name}\"",
            'Cache-Control' => 'private, no-store, max-age=0',
            'X-Content-Type-Options' => 'nosniff',
            'Content-Security-Policy' => "default-src 'none'; sandbox",
            'Referrer-Policy' => 'no-referrer',
        ]);
    }

    public static function url(string $fileId, User $viewer): string
    {
        return URL::temporarySignedRoute('dc.consent-files.file', now()->addMinutes(self::URL_TTL_MINUTES), ['file' => $fileId, 'u' => $viewer->id]);
    }
}
