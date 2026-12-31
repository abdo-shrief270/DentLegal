<?php

declare(strict_types=1);

namespace App\Modules\Consent\Support;

use Illuminate\Contracts\Pagination\CursorPaginator;

/**
 * The `meta` of a cursor-paginated list, in the shape Laravel's resource collections give it, so hand-built lists
 * and resource lists answer alike: `{path, per_page, next_cursor, prev_cursor}`.
 */
final class CursorMeta
{
    /**
     * @param  CursorPaginator<array-key, mixed>  $page
     * @return array{path: string|null, per_page: int, next_cursor: string|null, prev_cursor: string|null}
     */
    public static function of(CursorPaginator $page): array
    {
        return [
            'path' => $page->path(),
            'per_page' => $page->perPage(),
            'next_cursor' => $page->nextCursor()?->encode(),
            'prev_cursor' => $page->previousCursor()?->encode(),
        ];
    }
}
