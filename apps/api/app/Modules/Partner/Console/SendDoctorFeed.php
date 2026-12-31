<?php

declare(strict_types=1);

namespace App\Modules\Partner\Console;

use App\Modules\Partner\DoctorFacts;
use Illuminate\Console\Command;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

/**
 * Sends Dental Consent the newest facts of every doctor whose facts changed (event `doctor.changed`). Off until both
 * CONSENT_EVENTS_URL and CONSENT_EVENTS_KEY are set; the changes are counted meanwhile and all sent once it is on.
 * The log names a doctor by id only.
 */
final class SendDoctorFeed extends Command
{
    /** Seconds until the next try, after the first failure, the second, …; then the last one again and again. */
    public const WAITS = [60, 300, 1800, 7200];

    /** About five hours of failures: then it is an error that somebody has to look at. Said once per change. */
    public const ALARM_AT = 6;

    protected $signature = 'partner:send-doctors {--limit=100}';

    protected $description = 'Send changed doctors to Dental Consent';

    public function handle(): int
    {
        $url = (string) config('dentlegal.consent_program.events_url');
        $key = (string) config('dentlegal.consent_program.events_key');
        if ($url === '' || $key === '') {
            return self::SUCCESS;
        }
        if (strlen($key) < 32 || (app()->isProduction() && ! str_starts_with($url, 'https://'))) {
            $this->error('CONSENT_EVENTS_URL must be https and CONSENT_EVENTS_KEY at least 32 characters: nothing was sent.');

            return self::FAILURE;
        }

        $due = DoctorFacts::query()->whereColumn('f.version', '>', 'f.sent_version')
            ->where(fn ($q) => $q->whereNull('f.next_try_at')->orWhere('f.next_try_at', '<=', now()))
            ->orderBy('f.changed_at')->limit((int) $this->option('limit'))->get();
        foreach ($due as $row) {
            $facts = DoctorFacts::fromRow($row);
            $why = $this->send($facts, $url, $key);
            if ($why === null) {
                DB::table('doctor_feed')->where('user_id', $facts->id)->where('sent_version', '<', $facts->version)
                    ->update(['sent_version' => $facts->version, 'attempts' => 0, 'next_try_at' => null]);

                continue;
            }
            $this->failed($facts, $why);
            if ($why === 'no answer' || $why >= 500) {
                break; // It is down: the others wait for the next run instead of each running into the same wall.
            }
        }

        return self::SUCCESS;
    }

    /** @return int|string|null null when it arrived, otherwise the answer's status or "no answer" */
    private function send(DoctorFacts $facts, string $url, string $key): int|string|null
    {
        $body = json_encode(['type' => 'doctor.changed', 'doctor' => $facts->toArray()], JSON_THROW_ON_ERROR | JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
        $time = (string) now()->getTimestamp();
        try {
            $answer = Http::timeout(5)->connectTimeout(3)->withoutRedirecting()->withHeaders([
                'X-DentLegal-Event' => $facts->id.':'.$facts->version,
                'X-DentLegal-Time' => $time,
                'X-DentLegal-Signature' => 'v1='.self::sign($key, $time, $body),
            ])->withBody($body, 'application/json')->post($url);
        } catch (ConnectionException) {
            return 'no answer';
        }

        return $answer->successful() ? null : $answer->status();
    }

    public static function sign(string $key, string $time, string $body): string
    {
        return hash_hmac('sha256', $time.'.'.$body, $key);
    }

    private function failed(DoctorFacts $facts, int|string $why): void
    {
        $attempts = (int) DB::table('doctor_feed')->where('user_id', $facts->id)->value('attempts') + 1;
        // Changed again meanwhile? Then the newer facts have their own first try, at once.
        DB::table('doctor_feed')->where('user_id', $facts->id)->where('version', $facts->version)
            ->update(['attempts' => $attempts, 'next_try_at' => now()->addSeconds(self::WAITS[min($attempts, count(self::WAITS)) - 1])]);
        $context = ['doctor_id' => $facts->id, 'version' => $facts->version, 'answer' => $why, 'attempts' => $attempts];
        $attempts === self::ALARM_AT ? Log::error('partner.doctor_feed.stuck', $context) : Log::warning('partner.doctor_feed.not_sent', $context);
    }
}
