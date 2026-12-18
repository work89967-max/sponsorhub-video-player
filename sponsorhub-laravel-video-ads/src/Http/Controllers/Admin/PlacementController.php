<?php

namespace SponsorHub\VideoAds\Http\Controllers\Admin;

use Illuminate\Database\QueryException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Routing\Controller;
use Illuminate\Validation\Rule;
use SponsorHub\VideoAds\Enums\PlacementType;
use SponsorHub\VideoAds\Models\AdCampaign;
use SponsorHub\VideoAds\Models\AdCreative;
use SponsorHub\VideoAds\Models\AdPlacement;

class PlacementController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $query = AdPlacement::query()->with(['campaign', 'creative'])->orderByDesc('id');

        if ($request->filled('campaign_uuid')) {
            $campaign = AdCampaign::where('uuid', $request->string('campaign_uuid')->toString())->first();
            $query->where('campaign_id', $campaign?->id ?? 0);
        }

        return response()->json([
            'success' => true,
            'data' => $query->paginate(min(100, (int) $request->integer('per_page', 15))),
        ]);
    }

    public function store(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'campaign_uuid' => ['required', 'uuid'],
            'creative_uuid' => ['required', 'uuid'],
            'placement_type' => ['required', Rule::enum(PlacementType::class)],
            'trigger_at_seconds' => ['sometimes', 'integer', 'min:0'],
            'weight' => ['sometimes', 'integer', 'min:1', 'max:1000'],
            'is_active' => ['sometimes', 'boolean'],
        ]);

        $campaign = AdCampaign::where('uuid', $validated['campaign_uuid'])->first();
        $creative = AdCreative::where('uuid', $validated['creative_uuid'])->first();

        if ($campaign === null || $creative === null || $creative->campaign_id !== $campaign->id) {
            return response()->json([
                'success' => false,
                'error' => [
                    'code' => 'INVALID_PLACEMENT_TARGET',
                    'message' => 'Campaign and creative must exist and belong together.',
                ],
            ], 422);
        }

        $placement = AdPlacement::create([
            'campaign_id' => $campaign->id,
            'creative_id' => $creative->id,
            'placement_type' => $validated['placement_type'],
            'trigger_at_seconds' => $validated['trigger_at_seconds'] ?? 0,
            'weight' => $validated['weight'] ?? 100,
            'is_active' => $validated['is_active'] ?? true,
        ]);

        return response()->json(['success' => true, 'data' => $placement], 201);
    }

    public function update(Request $request, int $id): JsonResponse
    {
        $placement = AdPlacement::find($id);
        if ($placement === null) {
            return response()->json([
                'success' => false,
                'error' => ['code' => 'PLACEMENT_NOT_FOUND', 'message' => 'Placement not found.'],
            ], 404);
        }

        $validated = $request->validate([
            'trigger_at_seconds' => ['sometimes', 'integer', 'min:0'],
            'weight' => ['sometimes', 'integer', 'min:1', 'max:1000'],
            'is_active' => ['sometimes', 'boolean'],
        ]);

        $placement->update($validated);

        return response()->json(['success' => true, 'data' => $placement->fresh()]);
    }

    public function destroy(int $id): JsonResponse
    {
        $placement = AdPlacement::find($id);
        if ($placement === null) {
            return response()->json([
                'success' => false,
                'error' => ['code' => 'PLACEMENT_NOT_FOUND', 'message' => 'Placement not found.'],
            ], 404);
        }

        try {
            $placement->delete();
        } catch (QueryException $e) {
            if ($this->isForeignKeyConstraintViolation($e)) {
                return response()->json([
                    'success' => false,
                    'error' => [
                        'code' => 'ASSET_IN_USE',
                        'message' => 'Placement cannot be deleted because it has existing tracking history.',
                    ],
                ], 409);
            }

            throw $e;
        }

        return response()->json(['success' => true, 'data' => ['deleted' => true]]);
    }

    private function isForeignKeyConstraintViolation(QueryException $e): bool
    {
        $sqlState = (string) $e->getCode();
        $driverCode = (int) ($e->errorInfo[1] ?? 0);
        $message = $e->getMessage();

        return $sqlState === '23000'
            && (
                $driverCode === 1451
                || str_contains($message, 'FOREIGN KEY constraint failed')
                || str_contains($message, '1451')
            );
    }
}
