<?php

declare(strict_types=1);

namespace App\Modules\Credits\Support;

use App\Modules\Credits\Models\AddonPack;
use App\Modules\Credits\Models\CreditAccount;
use App\Modules\Credits\Models\CreditHold;
use App\Modules\Credits\Models\CreditTransaction;
use App\Modules\Identity\Models\User;
use App\Support\Api\ApiException;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Facades\DB;

/**
 * The only writer of credit balances. Every change locks the account row, so concurrent requests can never
 * spend the same credits twice.
 *
 *   hold   → before an AI request: reserves its worst case, or refuses with 402 credits_exhausted.
 *   usage  → after it: charges the exact cost (allowance first, then add-ons), or records it as waived when the
 *            request failed or was refused. The charge never exceeds the hold.
 *   release→ returns what the hold did not use.
 */
final class CreditLedger
{
    /** The dentist's account, created on first use with the default one-time allowance. */
    public function account(string $userId): CreditAccount
    {
        return $this->ensure($userId) ?? CreditAccount::query()->findOrFail($userId);
    }

    public function hold(User $dentist, string $purpose, Model $subject, int $amountMicros): CreditHold
    {
        return DB::transaction(function () use ($dentist, $purpose, $subject, $amountMicros): CreditHold {
            $account = $this->locked($dentist->id);
            if ($account->available() < $amountMicros) {
                throw new ApiException(402, 'credits_exhausted', 'رصيدك من نقاط الذكاء الاصطناعي لا يكفي لهذا الطلب. تواصل مع الإدارة لإضافة رصيد.', [
                    'available' => Credits::fromMicros($account->available()),
                    'required' => Credits::fromMicros($amountMicros),
                ]);
            }
            $account->increment('held_micros', $amountMicros);

            return CreditHold::query()->create([
                'user_id' => $dentist->id, 'purpose' => $purpose, 'subject_type' => class_basename($subject),
                'subject_id' => (string) $subject->getKey(), 'amount_micros' => $amountMicros,
            ]);
        });
    }

    /**
     * Records one AI request's cost. Charged when `$charge` (the request produced a result), otherwise waived.
     * Without a hold (a request queued before credits existed) nothing is charged.
     */
    public function usage(
        ?CreditHold $hold,
        string $userId,
        int $costMicros,
        string $operation,
        string $outcome,
        bool $charge,
        ?Model $subject = null,
        ?string $caseId = null,
    ): CreditTransaction {
        return DB::transaction(function () use ($hold, $userId, $costMicros, $operation, $outcome, $charge, $subject, $caseId): CreditTransaction {
            $account = $this->locked($userId);
            $hold = $hold !== null ? CreditHold::query()->lockForUpdate()->findOrFail($hold->id) : null;
            $fromAllowance = $fromAddon = 0;
            $charge = $charge && $hold !== null && $hold->status === 'active';
            if ($charge && $hold !== null) {
                $amount = min(max(0, $costMicros), $hold->remaining());
                $fromAllowance = min($amount, $account->allowanceRemaining());
                $fromAddon = min($amount - $fromAllowance, $account->addonRemaining());
                $charged = $fromAllowance + $fromAddon;
                $account->forceFill([
                    'allowance_used_micros' => $account->allowance_used_micros + $fromAllowance,
                    'addon_used_micros' => $account->addon_used_micros + $fromAddon,
                    'held_micros' => max(0, $account->held_micros - $charged),
                ])->save();
                $hold->forceFill(['charged_micros' => $hold->charged_micros + $charged])->save();
            }

            return CreditTransaction::query()->create([
                'user_id' => $userId, 'type' => 'usage',
                'allowance_delta_micros' => -$fromAllowance, 'addon_delta_micros' => -$fromAddon,
                'balance_after_micros' => $account->balance(),
                'operation' => $operation, 'cost_micros' => max(0, $costMicros), 'waived' => ! $charge, 'outcome' => $outcome,
                'subject_type' => $subject ? class_basename($subject) : null, 'subject_id' => $subject ? (string) $subject->getKey() : null,
                'case_id' => $caseId, 'hold_id' => $hold?->id, 'created_at' => now(),
            ]);
        });
    }

    /** Returns what the hold did not use. Idempotent. */
    public function release(?CreditHold $hold): void
    {
        if ($hold === null) {
            return;
        }
        DB::transaction(function () use ($hold): void {
            $account = $this->locked($hold->user_id);
            $hold = CreditHold::query()->lockForUpdate()->findOrFail($hold->id);
            if ($hold->status !== 'active') {
                return;
            }
            $account->forceFill(['held_micros' => max(0, $account->held_micros - $hold->remaining())])->save();
            $hold->forceFill(['status' => 'closed'])->save();
        });
    }

    /** Sets the one-time allowance (credits used so far stay used). */
    public function setAllowance(User $dentist, int $micros, User $actor, ?string $note): CreditTransaction
    {
        return DB::transaction(function () use ($dentist, $micros, $actor, $note): CreditTransaction {
            $account = $this->locked($dentist->id);
            $before = $account->allowanceRemaining();
            $account->forceFill(['allowance_micros' => max(0, $micros)])->save();

            return $this->grantLine($account, 'allowance', $account->allowanceRemaining() - $before, 0, $actor, $note);
        });
    }

    public function grantAddon(User $dentist, int $micros, ?AddonPack $pack, ?float $priceSar, User $actor, ?string $note): CreditTransaction
    {
        return DB::transaction(function () use ($dentist, $micros, $pack, $priceSar, $actor, $note): CreditTransaction {
            $account = $this->locked($dentist->id);
            $account->forceFill(['addon_micros' => $account->addon_micros + $micros])->save();

            return $this->grantLine($account, 'addon', 0, $micros, $actor, $note, $pack, $priceSar ?? ($pack?->price_sar !== null ? (float) $pack->price_sar : null));
        });
    }

    private function grantLine(CreditAccount $account, string $type, int $allowanceDelta, int $addonDelta, ?User $actor, ?string $note, ?AddonPack $pack = null, ?float $priceSar = null): CreditTransaction
    {
        return CreditTransaction::query()->create([
            'user_id' => $account->user_id, 'type' => $type,
            'allowance_delta_micros' => $allowanceDelta, 'addon_delta_micros' => $addonDelta,
            'balance_after_micros' => $account->balance(),
            'addon_pack_id' => $pack?->id, 'pack_name' => $pack?->name, 'price_sar' => $priceSar,
            'note' => $note, 'actor_id' => $actor?->id, 'created_at' => now(),
        ]);
    }

    private function locked(string $userId): CreditAccount
    {
        $this->ensure($userId);

        return CreditAccount::query()->whereKey($userId)->lockForUpdate()->firstOrFail();
    }

    /** Creates the account with the default allowance if it doesn't exist; returns it only when it was just created. */
    private function ensure(string $userId): ?CreditAccount
    {
        if (CreditAccount::query()->whereKey($userId)->exists()) {
            return null;
        }
        $allowance = Credits::toMicros((int) config('dentlegal.credits.default_allowance'));

        return DB::transaction(function () use ($userId, $allowance): ?CreditAccount {
            $inserted = DB::table('credit_accounts')->insertOrIgnore([
                'user_id' => $userId, 'allowance_micros' => $allowance, 'created_at' => now(), 'updated_at' => now(),
            ]);
            if ($inserted === 0) {
                return null;
            }
            $account = CreditAccount::query()->findOrFail($userId);
            if ($allowance > 0) {
                $this->grantLine($account, 'allowance', $allowance, 0, null, 'الرصيد الابتدائي');
            }

            return $account;
        });
    }
}
