<?php

namespace SponsorHub\VideoAds\Models;

use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class AdPolicy extends Model
{
    protected $table = 'sh_ads_policies';

    protected $fillable = [
        'scope_key',
        'campaign_id',
        'target_video_id',
        'preroll_enabled',
        'postroll_enabled',
        'midroll_interval_seconds',
        'midroll_timestamps',
        'max_ads_per_video',
        'skip_after_seconds',
        'min_gap_seconds',
        'banner_duration_seconds',
        'fullscreen_duration_seconds',
        'logo_visible',
        'bottom_text_repeat_seconds',
        'frequency_cap_count',
        'frequency_cap_window_hours',
    ];

    protected static function booted(): void
    {
        static::saving(function (self $policy): void {
            if (empty($policy->scope_key)) {
                $policy->scope_key = self::makeScopeKey(
                    $policy->campaign_id,
                    $policy->target_video_id
                );
            }
        });
    }

    public static function makeScopeKey(?int $campaignId = null, ?string $videoId = null): string
    {
        if ($videoId !== null && $videoId !== '') {
            return "video:{$videoId}";
        }

        if ($campaignId !== null) {
            return "campaign:{$campaignId}";
        }

        return 'global';
    }

    protected function casts(): array
    {
        return [
            'preroll_enabled' => 'boolean',
            'postroll_enabled' => 'boolean',
            'midroll_interval_seconds' => 'integer',
            'midroll_timestamps' => 'array',
            'max_ads_per_video' => 'integer',
            'skip_after_seconds' => 'integer',
            'min_gap_seconds' => 'integer',
            'banner_duration_seconds' => 'integer',
            'fullscreen_duration_seconds' => 'integer',
            'logo_visible' => 'boolean',
            'bottom_text_repeat_seconds' => 'integer',
            'frequency_cap_count' => 'integer',
            'frequency_cap_window_hours' => 'integer',
        ];
    }

    public function campaign(): BelongsTo
    {
        return $this->belongsTo(AdCampaign::class, 'campaign_id');
    }

    public function scopeGlobal(Builder $query): Builder
    {
        return $query->where('scope_key', 'global');
    }

    public function scopeForVideo(Builder $query, string $videoId): Builder
    {
        return $query->where('scope_key', self::makeScopeKey(null, $videoId));
    }

    public function scopeForCampaign(Builder $query, int $campaignId): Builder
    {
        return $query->where('scope_key', self::makeScopeKey($campaignId, null));
    }
}
