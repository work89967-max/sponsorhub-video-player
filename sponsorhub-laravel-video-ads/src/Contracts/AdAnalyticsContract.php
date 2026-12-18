<?php

namespace SponsorHub\VideoAds\Contracts;

use Carbon\CarbonInterface;

interface AdAnalyticsContract
{
    /**
     * Return aggregated ad performance metrics for a campaign within an optional date range.
     *
     * @return array{
     *     campaign_uuid: string,
     *     impressions: int,
     *     clicks: int,
     *     ctr: float,
     *     completions: int,
     *     skips: int,
     *     rewards_granted: int,
     *     errors: int
     * }
     */
    public function getCampaignSummary(
        string $campaignUuid,
        ?CarbonInterface $from = null,
        ?CarbonInterface $to = null,
    ): array;
}
