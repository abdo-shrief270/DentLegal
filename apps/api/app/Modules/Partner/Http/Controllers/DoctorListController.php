<?php

declare(strict_types=1);

namespace App\Modules\Partner\Http\Controllers;

use App\Modules\Partner\DoctorFacts;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/**
 * `GET /api/v1/partner/doctors?after=<id>`: every doctor with the facts of the events, in pages. Dental Consent compares
 * its copy with it every night. Behind RequirePartnerClient.
 */
final class DoctorListController
{
    public const PAGE = 500;

    public function __invoke(Request $request): JsonResponse
    {
        /** @var array{after?: string|null} $data */
        $data = $request->validate(['after' => ['nullable', 'uuid']]);

        $rows = DoctorFacts::query()->when($data['after'] ?? null, fn ($q, $after) => $q->where('f.user_id', '>', $after))
            ->orderBy('f.user_id')->limit(self::PAGE + 1)->get();
        $page = $rows->take(self::PAGE)->map(fn (\stdClass $row): array => DoctorFacts::fromRow($row)->toArray())->values();

        return response()->json(
            ['data' => $page, 'next' => $rows->count() > self::PAGE ? $page->last()['id'] : null],
            headers: ['Cache-Control' => 'no-store'],
        );
    }
}
