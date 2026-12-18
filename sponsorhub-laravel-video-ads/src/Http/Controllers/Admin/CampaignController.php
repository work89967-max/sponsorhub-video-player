<?php

namespace SponsorHub\VideoAds\Http\Controllers\Admin;

use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Routing\Controller;
use Illuminate\Validation\Rule;
use SponsorHub\VideoAds\Enums\CampaignStatus;
use SponsorHub\VideoAds\Models\AdCampaign;

class CampaignController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $query = AdCampaign::query()->orderByDesc('priority')->orderByDesc('id');

        if ($request->filled('status')) {
            $query->where('status', $request->string('status')->toString());
        }

        return response()->json([
            'success' => true,
            'data' => $query->paginate(min(100, (int) $request->integer('per_page', 15))),
        ]);
    }

    public function store(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'title' => ['required', 'string', 'max:255'],
            'status' => ['sometimes', Rule::enum(CampaignStatus::class)],
            'starts_at' => ['nullable', 'date'],
            'ends_at' => ['nullable', 'date', 'after_or_equal:starts_at'],
            'priority' => ['sometimes', 'integer', 'min:0', 'max:65535'],
            'total_budget_impressions' => ['nullable', 'integer', 'min:1'],
        ]);

        $campaign = AdCampaign::create($validated);

        return response()->json([
            'success' => true,
            'data' => $campaign,
        ], 201);
    }

    public function show(string $uuid): JsonResponse
    {
        $campaign = AdCampaign::where('uuid', $uuid)->with(['creatives', 'policy', 'placements'])->first();
        if ($campaign === null) {
            return response()->json([
                'success' => false,
                'error' => ['code' => 'CAMPAIGN_NOT_FOUND', 'message' => 'Campaign not found.'],
            ], 404);
        }

        return response()->json(['success' => true, 'data' => $campaign]);
    }

    public function update(Request $request, string $uuid): JsonResponse
    {
        $campaign = AdCampaign::where('uuid', $uuid)->first();
        if ($campaign === null) {
            return response()->json([
                'success' => false,
                'error' => ['code' => 'CAMPAIGN_NOT_FOUND', 'message' => 'Campaign not found.'],
            ], 404);
        }

        $validated = $request->validate([
            'title' => ['sometimes', 'string', 'max:255'],
            'status' => ['sometimes', Rule::enum(CampaignStatus::class)],
            'starts_at' => ['nullable', 'date'],
            'ends_at' => ['nullable', 'date'],
            'priority' => ['sometimes', 'integer', 'min:0', 'max:65535'],
            'total_budget_impressions' => ['nullable', 'integer', 'min:1'],
        ]);

        $campaign->update($validated);

        return response()->json(['success' => true, 'data' => $campaign->fresh()]);
    }

    public function destroy(string $uuid): JsonResponse
    {
        $campaign = AdCampaign::where('uuid', $uuid)->first();
        if ($campaign === null) {
            return response()->json([
                'success' => false,
                'error' => ['code' => 'CAMPAIGN_NOT_FOUND', 'message' => 'Campaign not found.'],
            ], 404);
        }

        $campaign->delete();

        return response()->json(['success' => true, 'data' => ['deleted' => true]]);
    }
}
