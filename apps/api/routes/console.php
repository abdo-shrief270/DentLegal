<?php

use Illuminate\Foundation\Inspiring;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Schedule;

Artisan::command('inspire', function () {
    $this->comment(Inspiring::quote());
})->purpose('Display an inspiring quote');

// Nightly roll-up for «إحصائيات الاستخدام» (S6.3), after midnight Riyadh time.
Schedule::command('stats:roll-up')->dailyAt('00:20')->timezone('Asia/Riyadh')->onOneServer()->withoutOverlapping();

// Retention (§9.7, S9.2): nightly, after the stats roll-up.
Schedule::command('retention:purge')->dailyAt('01:10')->timezone('Asia/Riyadh')->onOneServer()->withoutOverlapping();

// Daily AI health digest (§8.6): the last 24 hours, emailed before the working day starts.
Schedule::command('ai:health-digest')->dailyAt('07:40')->timezone('Asia/Riyadh')->onOneServer()->withoutOverlapping();

// AI spend alert: today's Claude spend against the admin's daily limit, at 80% and 100%, once each a day.
Schedule::command('ai:spend-alert')->everyFifteenMinutes()->onOneServer()->withoutOverlapping();

// Dental Consent (DC-D10): examination-sheet images of unconfirmed OCR jobs after a day, kept ones after retention.
Schedule::command('dc:ocr-cleanup')->hourly()->onOneServer()->withoutOverlapping();

// Dental Consent (§12.1): files a failed finalisation left behind, and signature images of signed consents.
Schedule::command('dc:files:prune-orphans')->dailyAt('02:40')->timezone('Asia/Riyadh')->onOneServer()->withoutOverlapping();

// Security monitoring (docs/runbook.md «تنبيهات الأمان»): the daily digest next to the AI health digest, and AI usage spikes.
Schedule::command('security:digest')->dailyAt('07:45')->timezone('Asia/Riyadh')->onOneServer()->withoutOverlapping();
Schedule::command('security:scan-ai-usage')->everyFifteenMinutes()->onOneServer()->withoutOverlapping();

// Doctors whose facts changed, to Dental Consent's own program. Does nothing until CONSENT_EVENTS_URL and _KEY are set.
Schedule::command('partner:send-doctors')->everyTenSeconds()->onOneServer()->withoutOverlapping(5)
    ->when(fn (): bool => (string) config('dentlegal.consent_program.events_url') !== '');
