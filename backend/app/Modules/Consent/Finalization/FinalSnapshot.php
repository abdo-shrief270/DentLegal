<?php

declare(strict_types=1);

namespace App\Modules\Consent\Finalization;

use App\Modules\Consent\Models\ConsentFile;
use Illuminate\Support\Facades\Crypt;

/**
 * Everything the final PDF and the evidence are made of, read once under the finalisation lock (docs/dental-consent-api.md
 * §12.1): the exact document the patient confirmed, the signing party, the witnesses (§11.1), the doctor, the clinic,
 * the template versions and the identity record. The PDF is rendered from this and nothing else, and it is stored as `consent_snapshots`.
 */
final class FinalSnapshot
{
    /**
     * @param  array<string, mixed>  $document  the ConsentDocument of the confirmed revision (logo link removed)
     * @param  array{role: string, full_name: string, relation: string|null, id_last4: string|null, review_completed_at: string|null, signature_captured_at: string|null, confirmed_at: string, revision_no: int, signature_sha256: string, signature_file_id: string}  $signatory
     * @param  array{id: string, name: string, licence_no: string|null}  $doctor
     * @param  array{id: string, name_ar: string, name_en: string|null, timezone: string, logo_max_height_mm: int, logo_id: string|null}  $clinic
     * @param  array{source: string|null, confirmed_by: array{id: string, name: string}|null, confirmed_at: string|null, document_checked_by: array{id: string, name: string}|null, document_checked_at: string|null}  $identity
     * @param  list<array{template_id: string, code: string, version_id: string, version_no: int, status: string}>  $templateVersions
     * @param  list<array{full_name: string, signature_file_id: string, signature_sha256: string, signed_at: string}>  $witnesses  in the order they were added
     */
    public function __construct(
        public readonly array $document,
        public readonly string $documentSha256,
        public readonly array $signatory,
        public readonly array $doctor,
        public readonly array $clinic,
        public readonly array $identity,
        public readonly array $templateVersions,
        public readonly ?ConsentFile $logo,
        public readonly array $witnesses = [],
    ) {}

    /** `CODE vN` for each version, in document order. */
    public function versionLabels(): string
    {
        return implode(', ', array_map(fn (array $v): string => "{$v['code']} v{$v['version_no']}", $this->templateVersions));
    }

    /**
     * The `content` column. The document and the names of the signatory and the witnesses carry personal data, so they
     * are stored encrypted (like every patient value in the database); the block list beside them keeps the structure
     * and sources readable. The temporary drawings are deleted after finalisation, so their file ids are not kept.
     *
     * @return array<string, mixed>
     */
    public function content(string $verificationCode, string $finalizedAt): array
    {
        $signatory = $this->signatory;
        $name = $signatory['full_name'];
        unset($signatory['full_name'], $signatory['signature_file_id']);

        return [
            'document_encrypted' => Crypt::encryptString(json_encode($this->document, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_THROW_ON_ERROR)),
            'document_sha256' => $this->documentSha256,
            'revision_no' => $this->document['revision_no'],
            'layout' => $this->document['layout'],
            'watermark' => $this->document['watermark'],
            'blocks' => array_map(fn (array $b): array => [
                'key' => $b['key'], 'group' => $b['group'], 'section_type' => $b['section_type'], 'source' => $b['source'],
            ], $this->document['blocks']),
            'signatory' => [...$signatory, 'full_name_encrypted' => Crypt::encryptString($name)],
            'witnesses' => array_map(fn (array $w): array => [
                'signature_sha256' => $w['signature_sha256'], 'signed_at' => $w['signed_at'], 'full_name_encrypted' => Crypt::encryptString($w['full_name']),
            ], $this->witnesses),
            'identity' => $this->identity,
            'verification_code' => $verificationCode,
            'finalized_at' => $finalizedAt,
        ];
    }

    /**
     * The document as stored in a snapshot's `content`, decoded to objects so `{}` and `[]` stay what they were (the
     * canonical hash tells them apart).
     *
     * @param  array<string, mixed>  $content
     */
    public static function storedDocument(array $content): \stdClass
    {
        $document = json_decode(Crypt::decryptString((string) $content['document_encrypted']), false, 512, JSON_THROW_ON_ERROR);

        return $document instanceof \stdClass ? $document : throw new \UnexpectedValueException('A stored document is an object.');
    }
}
