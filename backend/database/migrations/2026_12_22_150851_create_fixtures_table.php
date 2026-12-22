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
        Schema::create('fixtures', function (Blueprint $table) {
            $table->id();
            $table->string('league');
            $table->string('home_team');
            $table->string('away_team');
            $table->string('home_code', 10);
            $table->string('away_code', 10);
            $table->timestamp('kickoff_at');
            $table->string('status', 20)->default('upcoming');
            $table->string('home_score', 10)->nullable();
            $table->string('away_score', 10)->nullable();
            $table->string('result_side', 10)->nullable();
            $table->unsignedInteger('min_sats');
            $table->unsignedInteger('max_sats');
            $table->unsignedSmallInteger('fee_bps')->default(700);
            $table->decimal('base_weight', 8, 4)->default(1);
            $table->unsignedSmallInteger('early_bonus_pct')->default(12);
            $table->unsignedBigInteger('pool_sats')->default(0);
            $table->decimal('pool_xmr', 24, 12)->default(0);
            $table->json('pool_breakdown')->nullable();
            $table->timestamp('settled_at')->nullable();
            $table->timestamps();
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('fixtures');
    }
};
