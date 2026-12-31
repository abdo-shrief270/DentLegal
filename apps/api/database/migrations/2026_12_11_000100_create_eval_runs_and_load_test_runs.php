<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        // Eval runs started from the dashboard («التقييم الآلي»): ai-svc runs a synthetic dataset through one route;
        // the summary (what compare reads), the per-item results and the markdown report are kept here.
        Schema::create('eval_runs', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->string('dataset', 60); // a set in tests/eval/datasets, or `feedback` (the eval questions, sent inline)
            $table->string('route', 16);
            $table->string('model', 60)->nullable();
            $table->string('effort', 12)->nullable();
            $table->unsignedInteger('item_limit')->nullable();
            $table->decimal('estimated_cost_usd', 10, 4)->nullable();
            $table->decimal('max_cost_usd', 10, 4)->nullable(); // the cap the admin approved; the run never spends more
            $table->string('status', 16)->default('queued');
            $table->unsignedInteger('items_total')->default(0);
            $table->unsignedInteger('items_done')->default(0);
            $table->unsignedInteger('passed')->nullable();
            $table->unsignedInteger('skipped')->nullable();
            $table->decimal('cost_usd', 10, 6)->default(0);
            $table->boolean('verified')->default(false); // the set's gold labels were lawyer-verified
            $table->jsonb('summary')->nullable();
            $table->jsonb('items')->nullable();
            $table->jsonb('notes')->nullable();
            $table->text('report')->nullable();
            $table->text('error')->nullable();
            $table->foreignUuid('started_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamp('started_at')->nullable();
            $table->timestamp('finished_at')->nullable();
            $table->timestamps();
            $table->index('created_at');
        });
        DB::statement("ALTER TABLE eval_runs ADD CONSTRAINT eval_runs_status_check CHECK (status IN ('queued','running','succeeded','failed'))");
        // One run at a time: they share ai-svc with dentists' requests, and paid runs spend real money.
        DB::statement("CREATE UNIQUE INDEX eval_runs_one_active ON eval_runs ((true)) WHERE status IN ('queued','running')");

        // Load tests started from the dashboard («اختبار الحمل»): the consultation path under concurrency, against a
        // scratch database (never the live one). Parameters, the summary table and the invariant checks are kept.
        Schema::create('load_test_runs', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->string('status', 16)->default('queued');
            $table->jsonb('params'); // {dentists, workers, requests, credits}
            $table->jsonb('summary')->nullable(); // {sent, answered, replayed, exhausted, errors, rps, p50_ms, p95_ms, p99_ms, seconds}
            $table->jsonb('checks')->nullable(); // [{name, pass}]
            $table->boolean('passed')->nullable();
            $table->text('output')->nullable(); // the command's output, for a failed run
            $table->text('error')->nullable();
            $table->foreignUuid('started_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamp('started_at')->nullable();
            $table->timestamp('finished_at')->nullable();
            $table->timestamps();
            $table->index('created_at');
        });
        DB::statement("ALTER TABLE load_test_runs ADD CONSTRAINT load_test_runs_status_check CHECK (status IN ('queued','running','succeeded','failed'))");
        DB::statement("CREATE UNIQUE INDEX load_test_runs_one_active ON load_test_runs ((true)) WHERE status IN ('queued','running')");
    }

    public function down(): void
    {
        Schema::dropIfExists('load_test_runs');
        Schema::dropIfExists('eval_runs');
    }
};
