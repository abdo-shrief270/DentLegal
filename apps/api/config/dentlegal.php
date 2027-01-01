<?php

return [
    // The dentist app built for the browser (app.<domain>): bearer tokens, no cookies. CORS allows this origin without
    // credentials (WithholdCredentialsFromDentistWeb), so a script there can never ride a portal session cookie.
    'dentist_web_url' => env('DENTIST_WEB_URL'),
    // The Dental Consent app built for the browser (consent.<domain>): the same rule, bearer tokens and no cookies.
    'consent_web_url' => env('CONSENT_WEB_URL'),

    // Dental Consent as a program of its own (the module Partner). All empty: nothing is sent and nothing is answered.
    'consent_program' => [
        // From moving day on: Dental Consent is at its own address, and an app that still asks here is told to update.
        'moved' => (bool) env('CONSENT_MOVED', false),
        'events_url' => env('CONSENT_EVENTS_URL'),
        'events_key' => env('CONSENT_EVENTS_KEY'),
        'client_secret' => env('CONSENT_CLIENT_SECRET'),
    ],

    // Oldest app build that may call the API; older ones get 426 app_update_required.
    'min_app_version' => env('DENTLEGAL_MIN_APP_VERSION', '1.0.0'),

    'otp' => [
        'length' => 6,
        'ttl_seconds' => 300,
        'resend_after_seconds' => 60,
        'max_attempts' => 5,
        // Rate limits from PROJECT1_PLAN.md §4.7.
        'per_phone_per_hour' => 5,
        'per_ip_per_hour' => 20,
        'verify_per_phone_per_hour' => 10,
        // App Store review number with a fixed code. Off unless both are set (§8.9).
        'review_phone' => env('OTP_REVIEW_PHONE'),
        'review_code' => env('OTP_REVIEW_CODE'),
    ],

    // Dentist sign-in (decided 6 Dec 2026): password + activation codes sent by the admin. The SMS code endpoints stay
    // in the code for a later SMS provider (D13) and answer 404 until AUTH_OTP=true.
    'auth' => [
        'otp_enabled' => (bool) env('AUTH_OTP', false),
        'login_per_identifier_per_hour' => 10,
        'activate_per_phone_per_hour' => 10,
    ],

    'tokens' => [
        'abilities' => ['dentist'],
        'ttl_days' => 30,
    ],

    // Bump a version when its text changes; users are asked again.
    'consent_versions' => [
        'terms' => '2026-11',
        'privacy' => '2026-11',
        'ai_processing' => '2026-11',
        'lawyer_access' => '2026-11',
    ],

    'sms' => [
        'driver' => env('SMS_DRIVER', 'log'),
        'log_channel' => 'sms',
    ],

    'ai_service' => [
        'url' => env('AI_SERVICE_URL', 'http://ai-svc:8000'),
        'token' => env('AI_SERVICE_TOKEN'),
        'connect_timeout' => 3,
        // Long routes (analysis, draft) are called from queued jobs with their own timeout.
        'timeout' => (int) env('AI_SERVICE_TIMEOUT', 30),
        'consult_timeout' => 90,
        // Analysis and draft run with effort high and up to 32k output tokens, plus one repair call (§5.6).
        'case_timeout' => (int) env('AI_SERVICE_CASE_TIMEOUT', 600),
        // OCR runs at about 3 s per scanned page on CPU; a 50-page case document stays well inside this.
        'extract_timeout' => (int) env('AI_SERVICE_EXTRACT_TIMEOUT', 300),
        // A 40-page source with OCR-guided repair took about 2 minutes in testing; Claude transcription is slower.
        'ingest_timeout' => (int) env('AI_SERVICE_INGEST_TIMEOUT', 1800),
        // An eval run from the dashboard: 50 consultant questions or 10 case analyses, one after another.
        'eval_timeout' => (int) env('AI_SERVICE_EVAL_TIMEOUT', 1800),
        'retries' => 2,
    ],

    'push' => [
        // log until the client's Firebase project exists (§8.8); fcm with the service-account JSON on the server.
        'driver' => env('PUSH_DRIVER', 'log'),
        'fcm_credentials' => env('FCM_CREDENTIALS', storage_path('app/private/fcm-service-account.json')),
    ],

    'documents' => [
        'disk' => env('DOCUMENTS_DISK', 'documents'),
        // 32 random bytes, base64. Separate from APP_KEY; kept offline with the backup key (§8.7). Losing it loses the files.
        'master_key' => env('DOCUMENT_MASTER_KEY'),
    ],

    // Dental Consent patient search (DC-D4): the HMAC key of the keyed hashes of names and identifiers. At least 32
    // bytes (`base64:` prefix allowed), separate from APP_KEY. Required in production; elsewhere a key is derived from
    // APP_KEY. Changing it means re-indexing every patient.
    'dc_blind_index_key' => env('DC_BLIND_INDEX_KEY'),
    // Dental Consent: the librsvg binary that rasterises SVG clinic logos (Debian package librsvg2-bin).
    'consent' => [
        'rsvg_convert' => env('DC_RSVG_CONVERT', 'rsvg-convert'),
        // Days an examination-sheet image is kept after the patient is confirmed (docs/dental-consent-api.md §9.4).
        // Unset (null) keeps it for good, with the patient and the consent (owner decision Q-C6). A number deletes it
        // that many days after confirmation (`dc:ocr-cleanup`); 0 deletes it on confirmation. A sheet a consent links
        // to is never deleted.
        'exam_image_retention_days' => is_numeric(env('DC_EXAM_IMAGE_RETENTION_DAYS')) ? (int) env('DC_EXAM_IMAGE_RETENTION_DAYS') : null,
        // How long the values read from a sheet stay (encrypted) in the cache for the user to review (§7).
        'ocr_result_ttl_minutes' => 15,
        // An unconfirmed job's image is deleted, and the job expired, after this many hours.
        'ocr_unconfirmed_hours' => 24,
    ],

    // docgen (docs/dental-consent-api.md §7): OCR of the examination sheet and PDF rendering, on the private network,
    // no internet route. Shared token in `X-Docgen-Token`. Bodies are never logged (they hold patient data).
    'docgen' => [
        'url' => env('DOCGEN_URL', 'http://docgen:8000'),
        'token' => env('DOCGEN_TOKEN'),
        'connect_timeout' => 3,
        'timeout' => 10,
        // Deskew, threshold and Tesseract ara+eng on a 2,400 px sheet take a few seconds on CPU.
        'ocr_timeout' => (int) env('DOCGEN_OCR_TIMEOUT', 40),
        'pdf_timeout' => (int) env('DOCGEN_PDF_TIMEOUT', 30),
        // The final consent PDF's archival variant (DC-D3): `pdf/a-3b`, or empty for a plain PDF.
        'pdf_variant' => env('DOCGEN_PDF_VARIANT', 'pdf/a-3b'),
    ],

    // AI credits: 1 credit = $0.01 of Claude usage at list price. Each dentist gets a one-time allowance (admins
    // can change it per dentist) and add-ons on top. Holds reserve the worst case of a request before it runs; the
    // exact cost is charged afterwards and the rest released, so a dentist can never spend more than they have.
    // The Claude models an admin can pick per use in «إعدادات الذكاء الاصطناعي», and each use's default. ai-svc keeps
    // the same ids with the prices it charges (ai/app/core/config.py MODELS); the prices here are for display only.
    // USD per million tokens, platform.claude.com/docs/en/about-claude/pricing (9 Dec 2026).
    'ai' => [
        'models' => [
            'claude-opus-5-5' => ['label' => 'Claude Opus 5.5', 'input' => 4.0, 'output' => 20.0, 'cache_read' => 0.20],
            'claude-fable-5-2' => ['label' => 'Claude Fable 5.2', 'input' => 8.0, 'output' => 40.0, 'cache_read' => 0.20],
            'claude-sonnet-5-5' => ['label' => 'Claude Sonnet 5.5', 'input' => 2.0, 'output' => 10.0, 'cache_read' => 0.10],
            // Up to 100 000 prompt tokens; above that $0.50 / $2.50.
            'claude-haiku-5-5' => ['label' => 'Claude Haiku 5.5', 'input' => 0.10, 'output' => 0.50, 'cache_read' => 0.01],
        ],
        'efforts' => ['low', 'medium', 'high', 'xhigh', 'max'],
        'uses' => [
            'consult' => ['model' => 'claude-opus-5-5', 'effort' => 'low'],
            'case_followup' => ['model' => 'claude-opus-5-5', 'effort' => 'low'],
            'case_analysis' => ['model' => 'claude-opus-5-5', 'effort' => 'high'],
            'case_draft' => ['model' => 'claude-opus-5-5', 'effort' => 'high'],
            'kb_transcribe' => ['model' => 'claude-opus-5-5', 'effort' => 'low'],
        ],
    ],

    'credits' => [
        'default_allowance' => (int) env('CREDITS_DEFAULT_ALLOWANCE', 1000),
        'hold' => [
            // A consultation: up to 3 calls of ≤ 8 000 output tokens over a small prompt.
            'consult' => (int) env('CREDITS_HOLD_CONSULT', 75),
            // A case: analysis + draft, each up to 32 000 output tokens over a bundle of up to 150 000 tokens.
            'case' => (int) env('CREDITS_HOLD_CASE', 400),
        ],
        // The analysis may use at most this much of the case hold, so the draft always has room.
        'analysis_max' => (int) env('CREDITS_ANALYSIS_MAX', 200),
    ],

    'consultant' => [
        // §4.7: per dentist.
        'per_hour' => 20,
        'per_day' => 100,
        'history_turns' => 3,
        // «أسئلة مقترحة» on the empty chat. Admin-editable with the admin API; these are the defaults.
        'suggested_questions' => [
            'هل يحق لي الإفصاح عن ملف المريض للدفاع عن نفسي؟',
            'هل التأمين ضد الأخطاء الطبية إلزامي لطبيب الأسنان؟',
            'ما المهلة المتاحة للتظلم من قرار الهيئة الصحية الشرعية؟',
            'ما الذي يُعد خطأً مهنيًا صحيًا؟',
            'هل يمكن تأجيل سفري بسبب شكوى؟ وكيف أعترض؟',
        ],
    ],

    'invitations' => [
        'dentist_days' => 30,
        // A new code for a dentist who forgot their password («رمز دخول جديد»).
        'access_code_days' => 3,
        'dashboard_days' => 7,
        // The SMS a dentist receives with the invite; the store links come with D9/D10.
        'app_download_url' => env('APP_DOWNLOAD_URL', 'https://dentlegal.app/download'),
        'dashboard_url' => env('DASHBOARD_URL', 'http://localhost:3000'),
        'resend_cooldown_s' => 60,
    ],

    'queues' => [
        // The queue connection for long AI jobs (`redis-long` in config/queue.php); tests use the default (sync).
        'long_connection' => env('QUEUE_LONG_CONNECTION', 'redis-long'),
    ],

    'knowledge' => [
        'disk' => env('KNOWLEDGE_DISK', 'knowledge'),
        'max_mb' => 50,
        // Pages that need a Claude transcription go through the Message Batches API at half price. Ingestion then
        // takes minutes to an hour (at most 24 h) instead of a few minutes; false transcribes page by page at once.
        'batch_transcription' => (bool) env('KB_BATCH_TRANSCRIPTION', true),
        'batch_poll_seconds' => 120,
        'batch_give_up_hours' => 25,
    ],

    // Error tracking (§8.6, D14): a Sentry or GlitchTip DSN; empty turns it off. RELEASE is set by the deploy.
    'error_tracking' => [
        'dsn' => env('ERROR_TRACKING_DSN'),
        'release' => env('APP_RELEASE'),
    ],

    // Daily AI health digest (PROJECT1_PLAN.md §8.6): thresholds that flag a day, and who gets the email.
    'ai_health' => [
        'recipients' => array_values(array_filter(array_map('trim', explode(',', (string) env('AI_HEALTH_RECIPIENTS', ''))))),
        'webhook_url' => env('ALERT_WEBHOOK_URL'),
        'refusal_rate_max' => 0.10,
        'citation_validity_min' => 0.95,
        'daily_cost_max_usd' => (float) env('AI_DAILY_COST_ALERT_USD', 20),
        // Rates on fewer questions (answered + refused) than this are reported but not flagged (one in three is noise).
        'min_answers' => 10,
    ],

    // Security monitoring (docs/runbook.md «تنبيهات الأمان»): thresholds that turn single failures into a recorded
    // `security_events` row, the account lock-out, and the real-time alert throttle. Windows are in minutes.
    'security' => [
        'window_minutes' => 10,
        'failed_logins_per_account' => 5,
        'failed_logins_per_ip' => 10,
        'two_factor_failures' => 5,
        'code_failures' => 5, // activation codes, staff codes, OTPs, the consent app lock: per phone/account and per IP
        'denials_per_actor' => 30, // 401/403 answers to one user or IP
        // Lock-out: after `failed_logins_per_account` failures in the window, the account is locked for `lock_base_minutes`,
        // doubling with each further lock within `lock_reset_hours`, up to `lock_max_minutes`.
        'lock_base_minutes' => 5,
        'lock_max_minutes' => 60,
        'lock_reset_hours' => 24,
        // AI usage spike: one user's charged AI usage (credits) in the last hour / the last 24 hours.
        'ai_spike_credits_hour' => (int) env('SECURITY_AI_SPIKE_CREDITS_HOUR', 300),
        'ai_spike_credits_day' => (int) env('SECURITY_AI_SPIKE_CREDITS_DAY', 1500),
        // Real-time webhook for high-severity events: one message per event type per this many minutes.
        'alert_throttle_minutes' => 15,
        // Extra digest recipients on top of the active admins (comma-separated); the AI health recipients get it too.
        'digest_recipients' => array_values(array_filter(array_map('trim', explode(',', (string) env('SECURITY_DIGEST_RECIPIENTS', ''))))),
    ],

    // Deep health check for the uptime monitor (GET /up/deep with X-Health-Token). Empty token: the route answers 404.
    'health' => [
        'token' => env('HEALTH_TOKEN'),
        // connection:queue pairs whose waiting jobs count as backlog (config/queue.php, config/horizon.php).
        'queues' => ['redis:default', 'redis:consent', 'redis-long:ai', 'redis-long:ingest'],
        'max_queue_backlog' => (int) env('HEALTH_MAX_QUEUE_BACKLOG', 500),
        'min_free_disk_ratio' => (float) env('HEALTH_MIN_FREE_DISK_RATIO', 0.10),
        'disk_path' => env('HEALTH_DISK_PATH', env('DOCUMENTS_ROOT', storage_path())),
        'cache_seconds' => 20,
    ],

    // §9.7 (proposal; D18 to confirm). The grace period lets support undo a mistaken deletion; it stays under 30 days.
    'retention' => [
        'otp_hours' => 24,
        'token_idle_days' => 30,
        'account_grace_days' => (int) env('RETENTION_ACCOUNT_GRACE_DAYS', 7),
        'ai_runs_months' => 12,
        'audit_years' => 2,
    ],

    'cases' => [
        'code_prefix' => 'DL',
    ],
];
