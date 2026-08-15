<?php
use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;
return new class extends Migration {
    public function up(): void {
        Schema::table('users', function (Blueprint $table) {
            $table->string('role', 20)->default('user')->after('password')->index();
            $table->string('phone', 30)->nullable()->after('email');
            $table->string('device_id', 120)->nullable()->unique()->after('phone');
        });
    }
    public function down(): void {
        Schema::table('users', function (Blueprint $table) {
            $table->dropUnique(['device_id']);
            $table->dropColumn(['role','phone','device_id']);
        });
    }
};
