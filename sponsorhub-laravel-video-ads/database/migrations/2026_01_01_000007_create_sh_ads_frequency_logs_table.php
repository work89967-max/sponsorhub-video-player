<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('sh_ads_frequency_logs', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('campaign_id')
                ->constrained('sh_ads_campaigns')
                ->cascadeOnDelete();
            $table->string('viewer_id', 128);
            $table->unsignedInteger('impression_count')->default(0);
            $table->timestamp('window_start_at');
            $table->timestamp('window_expires_at');
            $table->timestamps();

            $table->unique(['campaign_id', 'viewer_id'], 'uq_freq_campaign_viewer');
            $table->index(['window_expires_at'], 'idx_freq_expires');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('sh_ads_frequency_logs');
    }
};
