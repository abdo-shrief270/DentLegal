<?php

declare(strict_types=1);

namespace App\Modules\Security\Support;

use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Throwable;

/**
 * Posts to ALERT_WEBHOOK_URL in the format the AI health digest and spend alert already use: `{"text": "..."}`, which
 * Slack and Mattermost incoming webhooks accept as is, and Discord at its `/slack` endpoint (docs/runbook.md). A
 * failing webhook is logged, never thrown: an alert must not break the request or job that raised it.
 */
final class AlertWebhook
{
    public static function configured(): bool
    {
        return filled(config('dentlegal.ai_health.webhook_url'));
    }

    public static function send(string $text): bool
    {
        if (! self::configured()) {
            return false;
        }
        try {
            return Http::timeout(10)->post((string) config('dentlegal.ai_health.webhook_url'), ['text' => $text])->successful();
        } catch (Throwable $e) {
            Log::warning('security.alert_webhook_failed', ['error' => class_basename($e)]);

            return false;
        }
    }
}
