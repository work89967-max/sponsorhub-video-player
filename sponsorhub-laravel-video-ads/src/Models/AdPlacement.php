<?php

namespace SponsorHub\VideoAds\Models;

use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use SponsorHub\VideoAds\Enums\PlacementType;

class AdPlacement extends Model
{
    protected $table = 'sh_ads_placements';

    protected $fillable = [
        'campaign_id',
        'creative_id',
        'placement_type',
        'trigger_at_seconds',
        'weight',
        'is_active',
    ];

    protected function casts(): array
    {
        return [
            'placement_type' => PlacementType::class,
            'trigger_at_seconds' => 'integer',
            'weight' => 'integer',
            'is_active' => 'boolean',
        ];
    }

    public function campaign(): BelongsTo
    {
        return $this->belongsTo(AdCampaign::class, 'campaign_id');
    }

    public function creative(): BelongsTo
    {
        return $this->belongsTo(AdCreative::class, 'creative_id');
    }

    public function trackingEvents(): HasMany
    {
        return $this->hasMany(AdTrackingEvent::class, 'placement_id');
    }

    public function scopeActive(Builder $query): Builder
    {
        return $query->where('is_active', true);
    }

    public function scopeOfType(Builder $query, PlacementType $type): Builder
    {
        return $query->where('placement_type', $type);
    }
}
