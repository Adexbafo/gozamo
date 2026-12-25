<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->string('nip05')->nullable()->after('name');
            $table->string('nip05_status', 20)->default('unverified')->after('nip05');
            $table->timestamp('nip05_verified_at')->nullable()->after('nip05_status');
            $table->string('lud16')->nullable()->after('nip05_verified_at');
        });
    }

    public function down(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->dropColumn(['nip05', 'nip05_status', 'nip05_verified_at', 'lud16']);
        });
    }
};
