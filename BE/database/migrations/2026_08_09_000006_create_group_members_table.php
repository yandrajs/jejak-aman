<?php
use Illuminate\Database\Migrations\Migration; use Illuminate\Database\Schema\Blueprint; use Illuminate\Support\Facades\Schema;
return new class extends Migration { public function up(): void { Schema::create('group_members', function(Blueprint $t){ $t->id(); $t->foreignId('group_id')->constrained()->cascadeOnDelete(); $t->foreignId('user_id')->constrained()->cascadeOnDelete(); $t->string('role',10)->default('member'); $t->timestamps(); $t->unique(['group_id','user_id']); $t->index(['user_id','group_id']); }); } public function down(): void { Schema::dropIfExists('group_members'); } };
