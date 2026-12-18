<?php

namespace SponsorHub\VideoAds\Http\Controllers\Admin;

use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Routing\Controller;
use Illuminate\Support\Carbon;
use SponsorHub\VideoAds\Contracts\AdAnalyticsContract;
use SponsorHub\VideoAds\Models\AdCampaign;

class AnalyticsController extends Controller
{
    public function __construct(
        private readonly AdAnalyticsContract $analytics,
    ) {}

    public function summary(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'campaign_uuid' => ['required', 'uuid'],
            'from' => ['nullable', 'date'],
            'to' => ['nullable', 'date', 'after_or_equal:from'],
        ]);

        if (! AdCampaign::where('uuid', $validated['campaign_uuid'])->exists()) {
            return response()->json([
                'success' => false,
                'error' => ['code' => 'CAMPAIGN_NOT_FOUND', 'message' => 'Campaign not found.'],
            ], 404);
        }

        $from = isset($validated['from']) ? Carbon::parse($validated['from']) : null;
        $to = isset($validated['to']) ? Carbon::parse($validated['to']) : null;

        return response()->json([
            'success' => true,
            'data' => $this->analytics->getCampaignSummary($validated['campaign_uuid'], $from, $to),
        ]);
    }
}
