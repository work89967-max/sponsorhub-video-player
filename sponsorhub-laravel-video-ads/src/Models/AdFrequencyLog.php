<?php

namespace SponsorHub\VideoAds\Models;

use Carbon\CarbonInterface;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class AdFrequencyLog extends Model
{
    protected $table = 'sh_ads_frequency_logs';

    protected $fillable = [
        'campaign_id',
        'viewer_id',
        'impression_count',
        'window_start_at',
        'window_expires_at',
    ];

    protected function casts(): array
    {
        return [
            'impression_count' => 'integer',
            'window_start_at' => 'datetime',
            'window_expires_at' => 'datetime',
        ];
    }

    public function campaign(): BelongsTo
    {
        return $this->belongsTo(AdCampaign::class, 'campaign_id');
    }

    public function scopeActiveWindow(Builder $query, ?CarbonInterface $at = null): Builder
    {
        return $query->where('window_expires_at', '>', $at ?? now());
    }

    public function scopeForViewer(Builder $query, string $viewerId): Builder
    {
        return $query->where('viewer_id', $viewerId);
    }
}
