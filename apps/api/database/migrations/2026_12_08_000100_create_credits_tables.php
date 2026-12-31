<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * AI credits: each dentist has a one-time allowance plus add-ons granted by admins. Amounts are micro-USD
 * (1 credit = $0.01 = 10 000 µUSD) so costs from ai_runs convert without rounding. A hold reserves the worst
 * case before an AI request; the exact cost is charged afterwards (allowance first, then add-ons) and the rest
 * released. Failed and refused requests are not charged; their cost is still recorded in the ledger.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('credit_accounts', function (Blueprint $table): void {
            $table->foreignUuid('user_id')->primary()->constrained('users')->cascadeOnDelete();
            $table->bigInteger('allowance_micros')->default(0);
            $table->bigInteger('allowance_used_micros')->default(0);
            $table->bigInteger('addon_micros')->default(0);
            $table->bigInteger('addon_used_micros')->default(0);
            $table->bigInteger('held_micros')->default(0);
            $table->timestamps();
        });
        DB::statement('ALTER TABLE credit_accounts ADD CONSTRAINT credit_accounts_amounts_check CHECK (
            allowance_micros >= 0 AND allowance_used_micros >= 0 AND addon_used_micros >= 0 AND held_micros >= 0
            AND addon_used_micros <= addon_micros)');

        Schema::create('addon_packs', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->string('name', 80);
            $table->unsignedInteger('credits');
            $table->decimal('price_sar', 10, 2)->nullable(); // reference price: payment happens outside the app
            $table->string('description', 240)->nullable();
            $table->boolean('active')->default(true);
            $table->timestamps();
        });

        Schema::create('credit_holds', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->foreignUuid('user_id')->constrained('users')->cascadeOnDelete();
            $table->string('purpose', 12);
            $table->string('subject_type', 32);
            $table->string('subject_id', 64);
            $table->bigInteger('amount_micros');
            $table->bigInteger('charged_micros')->default(0);
            $table->string('status', 10)->default('active');
            $table->timestamps();
            $table->index(['subject_type', 'subject_id']);
            $table->index(['user_id', 'status']);
        });
        DB::statement("ALTER TABLE credit_holds ADD CONSTRAINT credit_holds_status_check CHECK (status IN ('active','closed'))");
        DB::statement('ALTER TABLE credit_holds ADD CONSTRAINT credit_holds_amounts_check CHECK (amount_micros > 0 AND charged_micros BETWEEN 0 AND amount_micros)');

        Schema::create('credit_transactions', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->foreignUuid('user_id')->constrained('users')->cascadeOnDelete();
            $table->string('type', 16);
            // Signed changes to each bucket: grants are positive, usage negative.
            $table->bigInteger('allowance_delta_micros')->default(0);
            $table->bigInteger('addon_delta_micros')->default(0);
            $table->bigInteger('balance_after_micros');
            // Usage: the real cost of the AI calls, charged or not.
            $table->string('operation', 12)->nullable();
            $table->bigInteger('cost_micros')->nullable();
            $table->boolean('waived')->default(false);
            $table->string('outcome', 24)->nullable();
            $table->string('subject_type', 32)->nullable();
            $table->string('subject_id', 64)->nullable();
            $table->uuid('case_id')->nullable();
            $table->foreignUuid('hold_id')->nullable()->constrained('credit_holds')->nullOnDelete();
            // Grants
            $table->foreignUuid('addon_pack_id')->nullable()->constrained('addon_packs')->nullOnDelete();
            $table->string('pack_name', 80)->nullable();
            $table->decimal('price_sar', 10, 2)->nullable();
            $table->string('note', 240)->nullable();
            $table->foreignUuid('actor_id')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamp('created_at');
            $table->index(['user_id', 'created_at']);
        });
        DB::statement("ALTER TABLE credit_transactions ADD CONSTRAINT credit_transactions_type_check CHECK (type IN ('allowance','addon','usage'))");

        Schema::table('ai_runs', function (Blueprint $table): void {
            $table->foreignUuid('user_id')->nullable()->constrained('users')->nullOnDelete();
            $table->foreignUuid('credit_transaction_id')->nullable()->constrained('credit_transactions')->nullOnDelete();
            $table->index(['user_id', 'created_at']);
        });
    }

    public function down(): void
    {
        Schema::table('ai_runs', function (Blueprint $table): void {
            $table->dropConstrainedForeignId('credit_transaction_id');
            $table->dropConstrainedForeignId('user_id');
        });
        Schema::dropIfExists('credit_transactions');
        Schema::dropIfExists('credit_holds');
        Schema::dropIfExists('addon_packs');
        Schema::dropIfExists('credit_accounts');
    }
};
