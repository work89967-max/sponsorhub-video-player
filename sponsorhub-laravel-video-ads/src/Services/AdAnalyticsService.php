<?php

namespace SponsorHub\VideoAds\Services;

use Carbon\CarbonInterface;
use Illuminate\Support\Facades\DB;
use SponsorHub\VideoAds\Contracts\AdAnalyticsContract;
use SponsorHub\VideoAds\Enums\EventType;
use SponsorHub\VideoAds\Models\AdCampaign;

class AdAnalyticsService implements AdAnalyticsContract
{
    public function getCampaignSummary(
        string $campaignUuid,
        ?CarbonInterface $from = null,
        ?CarbonInterface $to = null,
    ): array {
        $campaign = AdCampaign::where('uuid', $campaignUuid)->firstOrFail();

        $query = DB::table('sh_ads_tracking_events')
            ->selectRaw('event_type, COUNT(*) as total')
            ->where('campaign_id', $campaign->id)
            ->groupBy('event_type');

        if ($from !== null) {
            $query->where('created_at', '>=', $from);
        }

        if ($to !== null) {
            $query->where('created_at', '<=', $to);
        }

        $counts = $query->pluck('total', 'event_type')->all();

        $impressions = (int) ($counts[EventType::Impression->value] ?? 0);
        $clicks = (int) ($counts[EventType::Click->value] ?? 0);
        $completions = (int) ($counts[EventType::Complete->value] ?? 0);
        $skips = (int) ($counts[EventType::Skip->value] ?? 0);
        $rewards = (int) ($counts[EventType::RewardGranted->value] ?? 0);
        $errors = (int) ($counts[EventType::Error->value] ?? 0);

        $ctr = $impressions > 0 ? round(($clicks / $impressions) * 100, 2) : 0.0;

        return [
            'campaign_uuid' => $campaign->uuid,
            'impressions' => $impressions,
            'clicks' => $clicks,
            'ctr' => $ctr,
            'completions' => $completions,
            'skips' => $skips,
            'rewards_granted' => $rewards,
            'errors' => $errors,
        ];
    }
}
