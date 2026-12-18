<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('sh_ads_campaigns', function (Blueprint $table): void {
            $table->id();
            $table->uuid('uuid')->unique();
            $table->string('title', 255);
            $table->string('status', 32)->default('draft');
            $table->timestamp('starts_at')->nullable();
            $table->timestamp('ends_at')->nullable();
            $table->unsignedSmallInteger('priority')->default(10);
            $table->unsignedBigInteger('total_budget_impressions')->nullable();
            $table->unsignedBigInteger('delivered_impressions')->default(0);
            $table->timestamps();
            $table->softDeletes();

            $table->index(['status', 'starts_at', 'ends_at', 'priority'], 'idx_campaign_eligibility');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('sh_ads_campaigns');
    }
};
