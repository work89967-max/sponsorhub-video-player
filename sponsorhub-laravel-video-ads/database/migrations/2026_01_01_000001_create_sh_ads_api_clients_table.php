<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('sh_ads_api_clients', function (Blueprint $table): void {
            $table->id();
            $table->string('client_id', 64)->unique();
            $table->string('name', 120);
            $table->json('allowed_origins')->nullable();
            $table->json('allowed_bundle_ids')->nullable();
            $table->unsignedInteger('token_ttl_seconds')->default(1800);
            $table->boolean('is_active')->default(true);
            $table->timestamps();

            $table->index(['client_id', 'is_active'], 'idx_client_active');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('sh_ads_api_clients');
    }
};
