<?php
use Illuminate\Database\Migrations\Migration; use Illuminate\Database\Schema\Blueprint; use Illuminate\Support\Facades\Schema;
return new class extends Migration { public function up(): void { Schema::create('groups', function(Blueprint $t){ $t->id(); $t->foreignId('expedition_id')->constrained()->cascadeOnDelete(); $t->string('name'); $t->string('code',8)->unique(); $t->unsignedTinyInteger('member_limit')->default(20); $t->timestamps(); }); } public function down(): void { Schema::dropIfExists('groups'); } };
