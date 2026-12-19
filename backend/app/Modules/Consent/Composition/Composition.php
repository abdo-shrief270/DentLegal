<?php

declare(strict_types=1);

namespace App\Modules\Consent\Composition;

/**
 * The composer's output: the ordered blocks of docs/dental-consent-api.md §8 (stored as revision 1), the watermark,
 * and the versions behind them, so the record can point at what it was built from.
 */
final class Composition
{
    public const WATERMARK_DRAFT = 'draft';

    /**
     * @param  list<array<string, mixed>>  $blocks
     * @param  array<int, ResolvedVersion>  $procedureVersions  1-based procedure index => its template version
     */
    public function __construct(
        public readonly array $blocks,
        public readonly ?string $watermark,
        public readonly array $procedureVersions,
        public readonly ?ResolvedVersion $main,
        public readonly ?string $specialtyId,
    ) {}

    public function usesDraftContent(): bool
    {
        return $this->watermark === self::WATERMARK_DRAFT;
    }
}
