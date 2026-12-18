<?php

namespace SponsorHub\VideoAds\Services;

use Illuminate\Support\Facades\DB;
use SponsorHub\VideoAds\Models\AdFrequencyLog;

class FrequencyCapService
{
    public function hasReachedCap(int $campaignId, string $viewerId, int $capCount): bool
    {
        if ($capCount <= 0) {
            return false;
        }

        $log = AdFrequencyLog::where('campaign_id', $campaignId)
            ->forViewer($viewerId)
            ->activeWindow()
            ->first();

        return $log !== null && $log->impression_count >= $capCount;
    }

    /**
     * Atomically create or increment the viewer's frequency log inside an active DB transaction.
     * Returns null if the viewer has already reached $capCount in the active window.
     */
    public function recordImpression(int $campaignId, string $viewerId, int $windowHours, ?int $capCount = null): ?int
    {
        $now = now();
        $expiresAt = $now->copy()->addHours(max(1, $windowHours));

        // Ensure row exists atomically without throwing on concurrent first-time inserts
        DB::table('sh_ads_frequency_logs')->insertOrIgnore([
            'campaign_id' => $campaignId,
            'viewer_id' => $viewerId,
            'impression_count' => 0,
            'window_start_at' => $now,
            'window_expires_at' => $expiresAt,
            'created_at' => $now,
            'updated_at' => $now,
        ]);

        /** @var AdFrequencyLog $log */
        $log = AdFrequencyLog::where('campaign_id', $campaignId)
            ->where('viewer_id', $viewerId)
            ->lockForUpdate()
            ->firstOrFail();

        if ($log->window_expires_at === null || $log->window_expires_at->lte($now)) {
            if ($capCount !== null && $capCount <= 0) {
                return null;
            }

            $log->update([
                'impression_count' => 1,
                'window_start_at' => $now,
                'window_expires_at' => $expiresAt,
            ]);

            return 1;
        }

        if ($capCount !== null && $log->impression_count >= $capCount) {
            return null;
        }

        $nextCount = $log->impression_count + 1;
        $log->update(['impression_count' => $nextCount]);

        return $nextCount;
    }

    /**
     * Atomically increment campaign delivered_impressions only if within budget.
     */
    public function incrementCampaignBudget(int $campaignId): bool
    {
        $affected = DB::table('sh_ads_campaigns')
            ->where('id', $campaignId)
            ->where(function ($query): void {
                $query->whereNull('total_budget_impressions')
                    ->orWhereColumn('delivered_impressions', '<', 'total_budget_impressions');
            })
            ->increment('delivered_impressions');

        return $affected > 0;
    }
}
