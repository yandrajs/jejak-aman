<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration {
    public function up(): void {
        Schema::table('groups', function (Blueprint $table) {
            $table->string('session_status', 20)->default('not_started')->index()->after('member_limit');
            $table->timestamp('session_started_at')->nullable()->after('session_status');
            $table->timestamp('session_ended_at')->nullable()->after('session_started_at');
        });
    }

    public function down(): void {
        Schema::table('groups', function (Blueprint $table) {
            $table->dropColumn(['session_status', 'session_started_at', 'session_ended_at']);
        });
    }
};
