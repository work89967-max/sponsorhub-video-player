<?php

namespace SponsorHub\VideoAds\Services;

use SponsorHub\VideoAds\Models\AdPolicy;

class PolicyResolverService
{
    /**
     * Resolve effective policy in strict 3-tier order:
     * Video Override -> Campaign Override -> Global Default -> config defaults.
     *
     * @return array<string, mixed>
     */
    public function resolve(?string $videoId = null, ?int $campaignId = null): array
    {
        $policy = null;

        if ($videoId !== null && $videoId !== '') {
            $policy = AdPolicy::forVideo($videoId)->first();
        }

        if ($policy === null && $campaignId !== null) {
            $policy = AdPolicy::forCampaign($campaignId)->first();
        }

        if ($policy === null) {
            $policy = AdPolicy::global()->first();
        }

        return $this->normalizePolicy($policy);
    }

    /**
     * Resolve frequency cap settings for a specific campaign:
     * Campaign Override -> Global Default -> config defaults.
     *
     * @return array{count: int, window_hours: int}
     */
    public function resolveFrequencyCap(int $campaignId): array
    {
        $policy = AdPolicy::forCampaign($campaignId)->first()
            ?? AdPolicy::global()->first();

        return [
            'count' => (int) ($policy?->frequency_cap_count ?? config('video-ads.defaults.frequency_cap_count', 3)),
            'window_hours' => (int) ($policy?->frequency_cap_window_hours ?? config('video-ads.defaults.frequency_cap_window_hours', 24)),
        ];
    }

    /**
     * @return array<string, mixed>
     */
    private function normalizePolicy(?AdPolicy $policy): array
    {
        $defaults = (array) config('video-ads.defaults', []);

        return [
            'preroll_enabled' => (bool) ($policy?->preroll_enabled ?? $defaults['preroll_enabled'] ?? true),
            'postroll_enabled' => (bool) ($policy?->postroll_enabled ?? $defaults['postroll_enabled'] ?? true),
            'midroll_interval_seconds' => $policy?->midroll_interval_seconds,
            'midroll_timestamps' => $policy?->midroll_timestamps ?? [],
            'max_ads_per_video' => (int) ($policy?->max_ads_per_video ?? $defaults['max_ads_per_video'] ?? 5),
            'skip_after_seconds' => (int) ($policy?->skip_after_seconds ?? $defaults['skip_after_seconds'] ?? 5),
            'min_gap_seconds' => (int) ($policy?->min_gap_seconds ?? $defaults['min_gap_seconds'] ?? 120),
            'banner_duration_seconds' => (int) ($policy?->banner_duration_seconds ?? $defaults['banner_duration_seconds'] ?? 15),
            'fullscreen_duration_seconds' => (int) ($policy?->fullscreen_duration_seconds ?? $defaults['fullscreen_duration_seconds'] ?? 10),
            'logo_visible' => (bool) ($policy?->logo_visible ?? $defaults['logo_visible'] ?? true),
            'bottom_text_repeat_seconds' => (int) ($policy?->bottom_text_repeat_seconds ?? $defaults['bottom_text_repeat_seconds'] ?? 180),
            'frequency_cap_count' => (int) ($policy?->frequency_cap_count ?? $defaults['frequency_cap_count'] ?? 3),
            'frequency_cap_window_hours' => (int) ($policy?->frequency_cap_window_hours ?? $defaults['frequency_cap_window_hours'] ?? 24),
        ];
    }
}
