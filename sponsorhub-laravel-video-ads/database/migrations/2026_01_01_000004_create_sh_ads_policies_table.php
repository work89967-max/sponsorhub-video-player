<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('sh_ads_policies', function (Blueprint $table): void {
            $table->id();
            $table->string('scope_key', 160)->unique();
            $table->foreignId('campaign_id')
                ->nullable()
                ->constrained('sh_ads_campaigns')
                ->cascadeOnDelete();
            $table->string('target_video_id', 120)->nullable();
            $table->boolean('preroll_enabled')->default(true);
            $table->boolean('postroll_enabled')->default(true);
            $table->unsignedInteger('midroll_interval_seconds')->nullable();
            $table->json('midroll_timestamps')->nullable();
            $table->unsignedSmallInteger('max_ads_per_video')->default(5);
            $table->unsignedSmallInteger('skip_after_seconds')->default(5);
            $table->unsignedInteger('min_gap_seconds')->default(120);
            $table->unsignedSmallInteger('banner_duration_seconds')->default(15);
            $table->unsignedSmallInteger('fullscreen_duration_seconds')->default(10);
            $table->boolean('logo_visible')->default(true);
            $table->unsignedInteger('bottom_text_repeat_seconds')->default(180);
            $table->unsignedSmallInteger('frequency_cap_count')->default(3);
            $table->unsignedSmallInteger('frequency_cap_window_hours')->default(24);
            $table->timestamps();

            $table->index(['target_video_id'], 'idx_policy_video');
            $table->index(['campaign_id'], 'idx_policy_campaign');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('sh_ads_policies');
    }
};
