<?php

namespace SponsorHub\VideoAds\Models;

use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Str;
use SponsorHub\VideoAds\Enums\AdFormat;
use SponsorHub\VideoAds\Enums\CreativeType;

class AdCreative extends Model
{
    protected $table = 'sh_ads_creatives';

    protected $fillable = [
        'uuid',
        'campaign_id',
        'ad_format',
        'creative_type',
        'file_path',
        'fallback_file_path',
        'mime_type',
        'fallback_mime_type',
        'file_size_bytes',
        'duration_seconds',
        'html_content',
        'ticker_text',
        'click_url',
        'metadata',
        'is_active',
    ];

    protected static function booted(): void
    {
        static::creating(function (self $creative): void {
            if (empty($creative->uuid)) {
                $creative->uuid = (string) Str::uuid();
            }
        });
    }

    protected function casts(): array
    {
        return [
            'ad_format' => AdFormat::class,
            'creative_type' => CreativeType::class,
            'file_size_bytes' => 'integer',
            'duration_seconds' => 'integer',
            'metadata' => 'array',
            'is_active' => 'boolean',
        ];
    }

    public function campaign(): BelongsTo
    {
        return $this->belongsTo(AdCampaign::class, 'campaign_id');
    }

    public function placements(): HasMany
    {
        return $this->hasMany(AdPlacement::class, 'creative_id');
    }

    public function trackingEvents(): HasMany
    {
        return $this->hasMany(AdTrackingEvent::class, 'creative_id');
    }

    public function scopeActive(Builder $query): Builder
    {
        return $query->where('is_active', true);
    }

    public function scopeFormat(Builder $query, AdFormat $format): Builder
    {
        return $query->where('ad_format', $format);
    }
}
