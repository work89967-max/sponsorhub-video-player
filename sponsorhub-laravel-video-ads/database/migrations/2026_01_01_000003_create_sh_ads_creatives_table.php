<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('sh_ads_creatives', function (Blueprint $table): void {
            $table->id();
            $table->uuid('uuid')->unique();
            $table->foreignId('campaign_id')
                ->constrained('sh_ads_campaigns')
                ->cascadeOnDelete();
            $table->string('ad_format', 40);
            $table->string('creative_type', 20);
            $table->string('file_path', 500)->nullable();
            $table->string('fallback_file_path', 500)->nullable();
            $table->string('mime_type', 100)->nullable();
            $table->string('fallback_mime_type', 100)->nullable();
            $table->unsignedBigInteger('file_size_bytes')->nullable();
            $table->unsignedInteger('duration_seconds')->nullable();
            $table->mediumText('html_content')->nullable();
            $table->string('ticker_text', 500)->nullable();
            $table->string('click_url', 1000)->nullable();
            $table->json('metadata')->nullable();
            $table->boolean('is_active')->default(true);
            $table->timestamps();

            $table->index(['campaign_id', 'ad_format', 'is_active'], 'idx_creative_lookup');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('sh_ads_creatives');
    }
};
