<?php

namespace SponsorHub\VideoAds\Models;

use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use SponsorHub\VideoAds\Enums\EventType;

class AdTrackingEvent extends Model
{
    protected $table = 'sh_ads_tracking_events';

    protected $fillable = [
        'event_uuid',
        'dedupe_key',
        'manifest_id',
        'placement_id',
        'campaign_id',
        'creative_id',
        'api_client_id',
        'viewer_id',
        'video_id',
        'event_type',
        'playback_position_seconds',
        'ip_hash',
        'user_agent_hash',
        'metadata',
        'occurred_at',
    ];

    protected function casts(): array
    {
        return [
            'event_type' => EventType::class,
            'playback_position_seconds' => 'integer',
            'metadata' => 'array',
            'occurred_at' => 'datetime',
        ];
    }

    public static function makeRewardDedupeKey(string $rewardOpportunityId, string $viewerId): string
    {
        return hash('sha256', "{$rewardOpportunityId}:{$viewerId}");
    }

    public function apiClient(): BelongsTo
    {
        return $this->belongsTo(ApiClient::class, 'api_client_id');
    }

    public function campaign(): BelongsTo
    {
        return $this->belongsTo(AdCampaign::class, 'campaign_id');
    }

    public function creative(): BelongsTo
    {
        return $this->belongsTo(AdCreative::class, 'creative_id');
    }

    public function placement(): BelongsTo
    {
        return $this->belongsTo(AdPlacement::class, 'placement_id');
    }

    public function scopeOfType(Builder $query, EventType $type): Builder
    {
        return $query->where('event_type', $type);
    }

    public function scopeForManifest(Builder $query, string $manifestId): Builder
    {
        return $query->where('manifest_id', $manifestId);
    }
}
