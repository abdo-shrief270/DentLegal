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
        // Several model/effort settings over the same questions, started together: the runs share a batch and run one
        // after another (one active run at a time still holds). A run waiting for its turn is `waiting`; the admin can
        // cancel the ones that haven't started (`canceled`).
        Schema::table('eval_runs', function (Blueprint $table): void {
            $table->uuid('batch_id')->nullable()->after('id');
            $table->unsignedSmallInteger('batch_position')->nullable()->after('batch_id');
            $table->index(['batch_id', 'batch_position']);
        });
        DB::statement('ALTER TABLE eval_runs DROP CONSTRAINT eval_runs_status_check');
        DB::statement("ALTER TABLE eval_runs ADD CONSTRAINT eval_runs_status_check CHECK (status IN ('waiting','queued','running','succeeded','failed','canceled'))");
    }

    public function down(): void
    {
        DB::statement("UPDATE eval_runs SET status = 'failed' WHERE status IN ('waiting','canceled')");
        DB::statement('ALTER TABLE eval_runs DROP CONSTRAINT eval_runs_status_check');
        DB::statement("ALTER TABLE eval_runs ADD CONSTRAINT eval_runs_status_check CHECK (status IN ('queued','running','succeeded','failed'))");
        Schema::table('eval_runs', function (Blueprint $table): void {
            $table->dropIndex(['batch_id', 'batch_position']);
            $table->dropColumn(['batch_id', 'batch_position']);
        });
    }
};
