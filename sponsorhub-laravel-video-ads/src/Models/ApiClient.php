<?php

namespace SponsorHub\VideoAds\Models;

use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class ApiClient extends Model
{
    protected $table = 'sh_ads_api_clients';

    protected $fillable = [
        'client_id',
        'name',
        'allowed_origins',
        'allowed_bundle_ids',
        'token_ttl_seconds',
        'is_active',
    ];

    protected function casts(): array
    {
        return [
            'allowed_origins' => 'array',
            'allowed_bundle_ids' => 'array',
            'token_ttl_seconds' => 'integer',
            'is_active' => 'boolean',
        ];
    }

    public function trackingEvents(): HasMany
    {
        return $this->hasMany(AdTrackingEvent::class, 'api_client_id');
    }

    public function scopeActive(Builder $query): Builder
    {
        return $query->where('is_active', true);
    }
}
