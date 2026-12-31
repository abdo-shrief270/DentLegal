<?php

declare(strict_types=1);

namespace App\Modules\Credits\Http\Controllers;

use App\Modules\Credits\Models\CreditTransaction;
use App\Modules\Credits\Support\CreditLedger;
use App\Modules\Identity\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/** The dentist's own AI credits: balance, what a request holds, and the history of where credits went. */
final class CreditController
{
    public function show(Request $request, CreditLedger $ledger): JsonResponse
    {
        return response()->json(['data' => self::balance($ledger, $this->user($request)->id)]);
    }

    public function history(Request $request): JsonResponse
    {
        return response()->json(self::historyPage($this->user($request)->id, $request, false));
    }

    /** @return array<string, mixed> */
    public static function balance(CreditLedger $ledger, string $userId): array
    {
        return [
            ...$ledger->account($userId)->summary(),
            'credit_usd' => 0.01,
            // Reserved while a request runs; whatever it doesn't use comes back.
            'holds' => ['consult' => (int) config('dentlegal.credits.hold.consult'), 'case' => (int) config('dentlegal.credits.hold.case')],
        ];
    }

    /** @return array<string, mixed> */
    public static function historyPage(string $userId, Request $request, bool $forAdmin): array
    {
        $type = $request->query('type');
        $query = CreditTransaction::query()->with(['runs', 'actor'])->where('user_id', $userId);
        if (in_array($type, ['usage', 'allowance', 'addon'], true)) {
            $query->where('type', $type);
        }
        $page = $query->orderByDesc('created_at')->orderByDesc('id')->cursorPaginate(30);

        return [
            'data' => collect($page->items())->map(fn (CreditTransaction $t): array => $t->toApi($forAdmin))->values(),
            'meta' => ['next_cursor' => $page->nextCursor()?->encode()],
        ];
    }

    private function user(Request $request): User
    {
        /** @var User $user */
        $user = $request->user();

        return $user;
    }
}
