<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Run the migrations.
     */
    public function up(): void
    {
        Schema::create('predictions', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->foreignId('fixture_id')->constrained()->cascadeOnDelete();
            $table->string('side', 10);
            $table->string('rail', 10);
            $table->unsignedBigInteger('stake_sats');
            $table->unsignedSmallInteger('fee_bps');
            $table->unsignedBigInteger('fee_sats');
            $table->unsignedBigInteger('net_pool_sats');
            $table->decimal('match_weight', 8, 4);
            $table->unsignedSmallInteger('early_bonus_pct');
            $table->decimal('effective_weight', 8, 4);
            $table->string('payment_status', 20)->default('pending_payment');
            $table->string('claim_status', 20)->default('none');
            $table->text('payment_request')->nullable();
            $table->unsignedBigInteger('payout_sats')->default(0);
            $table->text('payout_destination')->nullable();
            $table->string('payout_reference')->nullable();
            $table->json('settlement_metadata')->nullable();
            $table->timestamp('paid_at')->nullable();
            $table->timestamp('settled_at')->nullable();
            $table->timestamp('claimed_at')->nullable();
            $table->timestamps();
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('predictions');
    }
};
