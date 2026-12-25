<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->string('display_name', 100)->nullable()->after('name');
            $table->text('about')->nullable()->after('display_name');
            $table->string('avatar_url', 2048)->nullable()->after('about');
        });

        Schema::table('fixtures', function (Blueprint $table) {
            $table->string('home_logo_url', 2048)->nullable()->after('home_code');
            $table->string('away_logo_url', 2048)->nullable()->after('away_code');
        });

        Schema::table('clubs', function (Blueprint $table) {
            $table->string('logo_url', 2048)->nullable()->after('short_name');
        });

        Schema::create('idempotency_keys', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->string('route', 120);
            $table->string('idempotency_key', 128);
            $table->string('request_hash', 64);
            $table->unsignedSmallInteger('status_code')->default(200);
            $table->json('response_body');
            $table->timestamp('expires_at');
            $table->timestamps();

            $table->unique(['user_id', 'route', 'idempotency_key'], 'idempotency_unique_user_route_key');
            $table->index('expires_at');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('idempotency_keys');

        Schema::table('clubs', function (Blueprint $table) {
            $table->dropColumn('logo_url');
        });

        Schema::table('fixtures', function (Blueprint $table) {
            $table->dropColumn(['home_logo_url', 'away_logo_url']);
        });

        Schema::table('users', function (Blueprint $table) {
            $table->dropColumn(['display_name', 'about', 'avatar_url']);
        });
    }
};
