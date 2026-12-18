<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('sh_ads_placements', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('campaign_id')
                ->constrained('sh_ads_campaigns')
                ->cascadeOnDelete();
            $table->foreignId('creative_id')
                ->constrained('sh_ads_creatives')
                ->cascadeOnDelete();
            $table->string('placement_type', 32);
            $table->unsignedInteger('trigger_at_seconds')->default(0);
            $table->unsignedSmallInteger('weight')->default(100);
            $table->boolean('is_active')->default(true);
            $table->timestamps();

            $table->unique(
                ['campaign_id', 'creative_id', 'placement_type', 'trigger_at_seconds'],
                'uq_placement_slot'
            );
            $table->index(['campaign_id', 'placement_type', 'is_active'], 'idx_placement_active');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('sh_ads_placements');
    }
};
