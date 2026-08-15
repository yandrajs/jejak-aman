<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration {
    public function up(): void {
        Schema::create('hiking_sessions', function (Blueprint $table) {
            $table->id(); $table->uuid('client_uuid')->unique(); $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->foreignId('group_id')->nullable()->constrained()->nullOnDelete(); $table->string('mode', 10); $table->string('name')->nullable();
            $table->timestamp('started_at'); $table->timestamp('ended_at')->nullable(); $table->unsignedInteger('duration')->default(0); $table->decimal('distance', 10, 2)->default(0);
            $table->string('status', 20)->default('active'); $table->decimal('last_latitude', 10, 7)->nullable(); $table->decimal('last_longitude', 10, 7)->nullable();
            $table->unsignedTinyInteger('battery')->nullable(); $table->string('gps_status', 20)->nullable(); $table->string('safety_status', 30)->nullable(); $table->timestamps();
            $table->index(['user_id', 'started_at']);
        });
        Schema::create('gps_points', function (Blueprint $table) {
            $table->id(); $table->uuid('client_uuid')->unique(); $table->foreignId('hiking_session_id')->constrained()->cascadeOnDelete();
            $table->decimal('latitude', 10, 7); $table->decimal('longitude', 10, 7); $table->decimal('accuracy', 8, 2)->nullable(); $table->decimal('speed', 8, 2)->nullable(); $table->decimal('altitude', 8, 2)->nullable(); $table->timestamp('recorded_at'); $table->timestamps();
            $table->index(['hiking_session_id', 'recorded_at']);
        });
        Schema::create('safety_events', function (Blueprint $table) {
            $table->id(); $table->uuid('client_uuid')->unique(); $table->foreignId('hiking_session_id')->nullable()->constrained()->nullOnDelete(); $table->foreignId('user_id')->constrained()->cascadeOnDelete(); $table->foreignId('group_member_id')->nullable()->constrained()->nullOnDelete();
            $table->string('type', 40); $table->string('status', 30); $table->decimal('latitude', 10, 7)->nullable(); $table->decimal('longitude', 10, 7)->nullable(); $table->json('metadata')->nullable(); $table->timestamp('occurred_at'); $table->timestamps(); $table->index(['user_id', 'occurred_at']);
        });
        Schema::create('emergency_contacts', function (Blueprint $table) {
            $table->id(); $table->foreignId('user_id')->constrained()->cascadeOnDelete(); $table->string('name'); $table->string('phone', 30); $table->string('relationship')->nullable(); $table->boolean('is_primary')->default(false); $table->timestamps(); $table->index('user_id');
        });
    }
    public function down(): void { Schema::dropIfExists('emergency_contacts'); Schema::dropIfExists('safety_events'); Schema::dropIfExists('gps_points'); Schema::dropIfExists('hiking_sessions'); }
};
