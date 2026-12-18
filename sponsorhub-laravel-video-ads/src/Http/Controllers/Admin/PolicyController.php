<?php

namespace SponsorHub\VideoAds\Http\Controllers\Admin;

use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Routing\Controller;
use SponsorHub\VideoAds\Models\AdCampaign;
use SponsorHub\VideoAds\Models\AdPolicy;

class PolicyController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        if ($request->filled('target_video_id')) {
            $policy = AdPolicy::forVideo($request->string('target_video_id')->toString())->first();

            return response()->json(['success' => true, 'data' => $policy]);
        }

        if ($request->filled('campaign_uuid')) {
            $campaign = AdCampaign::where('uuid', $request->string('campaign_uuid')->toString())->first();
            $policy = $campaign ? AdPolicy::forCampaign($campaign->id)->first() : null;

            return response()->json(['success' => true, 'data' => $policy]);
        }

        return response()->json([
            'success' => true,
            'data' => AdPolicy::global()->first(),
        ]);
    }

    public function upsert(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'campaign_uuid' => ['nullable', 'uuid'],
            'target_video_id' => ['nullable', 'string', 'max:120'],
            'preroll_enabled' => ['sometimes', 'boolean'],
            'postroll_enabled' => ['sometimes', 'boolean'],
            'midroll_interval_seconds' => ['nullable', 'integer', 'min:10'],
            'midroll_timestamps' => ['nullable', 'array'],
            'midroll_timestamps.*' => ['integer', 'min:1'],
            'max_ads_per_video' => ['sometimes', 'integer', 'min:0', 'max:50'],
            'skip_after_seconds' => ['sometimes', 'integer', 'min:0', 'max:120'],
            'min_gap_seconds' => ['sometimes', 'integer', 'min:0', 'max:3600'],
            'banner_duration_seconds' => ['sometimes', 'integer', 'min:1', 'max:300'],
            'fullscreen_duration_seconds' => ['sometimes', 'integer', 'min:1', 'max:300'],
            'logo_visible' => ['sometimes', 'boolean'],
            'bottom_text_repeat_seconds' => ['sometimes', 'integer', 'min:10', 'max:3600'],
            'frequency_cap_count' => ['sometimes', 'integer', 'min:1', 'max:100'],
            'frequency_cap_window_hours' => ['sometimes', 'integer', 'min:1', 'max:720'],
        ]);

        if (! empty($validated['campaign_uuid']) && ! empty($validated['target_video_id'])) {
            return response()->json([
                'success' => false,
                'error' => [
                    'code' => 'AMBIGUOUS_POLICY_SCOPE',
                    'message' => 'Provide either campaign_uuid or target_video_id, not both.',
                ],
            ], 422);
        }

        $campaignId = null;
        if (! empty($validated['campaign_uuid'])) {
            $campaign = AdCampaign::where('uuid', $validated['campaign_uuid'])->first();
            if ($campaign === null) {
                return response()->json([
                    'success' => false,
                    'error' => ['code' => 'CAMPAIGN_NOT_FOUND', 'message' => 'Campaign not found.'],
                ], 404);
            }
            $campaignId = $campaign->id;
        }

        $videoId = $validated['target_video_id'] ?? null;
        $scopeKey = AdPolicy::makeScopeKey($campaignId, $videoId);

        unset($validated['campaign_uuid']);
        $validated['campaign_id'] = $campaignId;
        $validated['scope_key'] = $scopeKey;

        $policy = AdPolicy::updateOrCreate(
            ['scope_key' => $scopeKey],
            $validated
        );

        return response()->json(['success' => true, 'data' => $policy]);
    }
}
