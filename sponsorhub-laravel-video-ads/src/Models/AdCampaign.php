<?php

namespace SponsorHub\VideoAds\Models;

use Carbon\CarbonInterface;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Database\Eloquent\SoftDeletes;
use Illuminate\Support\Str;
use SponsorHub\VideoAds\Enums\CampaignStatus;

class AdCampaign extends Model
{
    use SoftDeletes;

    protected $table = 'sh_ads_campaigns';

    protected $fillable = [
        'uuid',
        'title',
        'status',
        'starts_at',
        'ends_at',
        'priority',
        'total_budget_impressions',
        'delivered_impressions',
    ];

    protected static function booted(): void
    {
        static::creating(function (self $campaign): void {
            if (empty($campaign->uuid)) {
                $campaign->uuid = (string) Str::uuid();
            }
        });
    }

    protected function casts(): array
    {
        return [
            'status' => CampaignStatus::class,
            'starts_at' => 'datetime',
            'ends_at' => 'datetime',
            'priority' => 'integer',
            'total_budget_impressions' => 'integer',
            'delivered_impressions' => 'integer',
        ];
    }

    public function creatives(): HasMany
    {
        return $this->hasMany(AdCreative::class, 'campaign_id');
    }

    public function policy(): HasOne
    {
        return $this->hasOne(AdPolicy::class, 'campaign_id');
    }

    public function placements(): HasMany
    {
        return $this->hasMany(AdPlacement::class, 'campaign_id');
    }

    public function trackingEvents(): HasMany
    {
        return $this->hasMany(AdTrackingEvent::class, 'campaign_id');
    }

    public function frequencyLogs(): HasMany
    {
        return $this->hasMany(AdFrequencyLog::class, 'campaign_id');
    }

    public function scopeActive(Builder $query): Builder
    {
        return $query->where('status', CampaignStatus::Active);
    }

    public function scopeEligibleAt(Builder $query, ?CarbonInterface $at = null): Builder
    {
        $now = $at ?? now();

        return $query
            ->active()
            ->where(function (Builder $q) use ($now): void {
                $q->whereNull('starts_at')->orWhere('starts_at', '<=', $now);
            })
            ->where(function (Builder $q) use ($now): void {
                $q->whereNull('ends_at')->orWhere('ends_at', '>=', $now);
            });
    }

    public function scopeWithinBudget(Builder $query): Builder
    {
        return $query->where(function (Builder $q): void {
            $q->whereNull('total_budget_impressions')
                ->orWhereColumn('delivered_impressions', '<', 'total_budget_impressions');
        });
    }
}
