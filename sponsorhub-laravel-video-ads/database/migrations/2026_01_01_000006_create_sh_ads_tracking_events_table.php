<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('sh_ads_tracking_events', function (Blueprint $table): void {
            $table->id();
            $table->uuid('event_uuid')->unique();
            $table->char('dedupe_key', 64)->nullable()->unique();
            $table->string('manifest_id', 64);
            $table->foreignId('placement_id')
                ->constrained('sh_ads_placements')
                ->restrictOnDelete();
            $table->foreignId('campaign_id')
                ->constrained('sh_ads_campaigns')
                ->restrictOnDelete();
            $table->foreignId('creative_id')
                ->constrained('sh_ads_creatives')
                ->restrictOnDelete();
            $table->foreignId('api_client_id')
                ->constrained('sh_ads_api_clients')
                ->restrictOnDelete();
            $table->string('viewer_id', 128);
            $table->string('video_id', 120);
            $table->string('event_type', 32);
            $table->unsignedInteger('playback_position_seconds')->default(0);
            $table->char('ip_hash', 64)->nullable();
            $table->char('user_agent_hash', 64)->nullable();
            $table->json('metadata')->nullable();
            $table->timestamp('occurred_at')->nullable();
            $table->timestamp('created_at')->useCurrent();
            $table->timestamp('updated_at')->nullable();

            $table->index(['campaign_id', 'event_type', 'occurred_at'], 'idx_analytics');
            $table->index(['manifest_id', 'placement_id', 'creative_id', 'event_type'], 'idx_manifest_placement');
            $table->index(['viewer_id', 'creative_id', 'occurred_at'], 'idx_viewer_history');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('sh_ads_tracking_events');
    }
};
