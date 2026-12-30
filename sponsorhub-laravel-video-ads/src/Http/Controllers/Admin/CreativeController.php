<?php

namespace SponsorHub\VideoAds\Http\Controllers\Admin;

use Illuminate\Database\QueryException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Routing\Controller;
use Illuminate\Validation\Rule;
use InvalidArgumentException;
use SponsorHub\VideoAds\Enums\AdFormat;
use SponsorHub\VideoAds\Enums\CreativeType;
use SponsorHub\VideoAds\Models\AdCampaign;
use SponsorHub\VideoAds\Models\AdCreative;
use SponsorHub\VideoAds\Services\CreativeStorageService;

class CreativeController extends Controller
{
    public function __construct(
        private readonly CreativeStorageService $storage,
    ) {}

    public function index(Request $request): JsonResponse
    {
        $query = AdCreative::query()->orderByDesc('id');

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
            'ad_format' => ['required', Rule::enum(AdFormat::class)],
            'creative_type' => ['required', Rule::enum(CreativeType::class)],
            'file' => ['nullable', 'file'],
            'fallback_file' => ['nullable', 'file'],
            'duration_seconds' => ['nullable', 'integer', 'min:1'],
            'html_content' => ['nullable', 'string', 'max:1048576'],
            'ticker_text' => ['nullable', 'string', 'max:500'],
            'click_url' => ['nullable', 'url', 'max:1000'],
            'media_url' => ['nullable', 'url', 'max:2000'],
            'fallback_media_url' => ['nullable', 'url', 'max:2000'],
            'bottom_media_url' => ['nullable', 'url', 'max:2000'],
            'metadata' => ['nullable', 'array'],
            'is_active' => ['sometimes', 'boolean'],
        ]);

        $campaign = AdCampaign::where('uuid', $validated['campaign_uuid'])->first();
        if ($campaign === null) {
            return response()->json([
                'success' => false,
                'error' => ['code' => 'CAMPAIGN_NOT_FOUND', 'message' => 'Campaign not found.'],
            ], 404);
        }

        $creativeType = CreativeType::from($validated['creative_type']);
        $attributes = [
            'campaign_id' => $campaign->id,
            'ad_format' => $validated['ad_format'],
            'creative_type' => $creativeType,
            'duration_seconds' => $validated['duration_seconds'] ?? null,
            'html_content' => $validated['html_content'] ?? null,
            'ticker_text' => $validated['ticker_text'] ?? null,
            'click_url' => $validated['click_url'] ?? null,
            'metadata' => $this->mergeExternalMediaMetadata($validated['metadata'] ?? [], $validated),
            'is_active' => $validated['is_active'] ?? true,
        ];

        try {
            if ($request->hasFile('file')) {
                $stored = $this->storage->store($request->file('file'), $creativeType);
                $attributes['file_path'] = $stored['file_path'];
                $attributes['mime_type'] = $stored['mime_type'];
                $attributes['file_size_bytes'] = $stored['file_size_bytes'];
            }

            if ($request->hasFile('fallback_file')) {
                $fallback = $this->storage->store($request->file('fallback_file'), $creativeType);
                $attributes['fallback_file_path'] = $fallback['file_path'];
                $attributes['fallback_mime_type'] = $fallback['mime_type'];
            }
        } catch (InvalidArgumentException $e) {
            $this->storage->delete($attributes['file_path'] ?? null);
            $this->storage->delete($attributes['fallback_file_path'] ?? null);

            return response()->json([
                'success' => false,
                'error' => ['code' => 'INVALID_CREATIVE_FILE', 'message' => $e->getMessage()],
            ], 422);
        }

        $creative = AdCreative::create($attributes);

        return response()->json(['success' => true, 'data' => $creative], 201);
    }

    public function show(string $uuid): JsonResponse
    {
        $creative = AdCreative::where('uuid', $uuid)->first();
        if ($creative === null) {
            return response()->json([
                'success' => false,
                'error' => ['code' => 'CREATIVE_NOT_FOUND', 'message' => 'Creative not found.'],
            ], 404);
        }

        return response()->json(['success' => true, 'data' => $creative]);
    }

    public function update(Request $request, string $uuid): JsonResponse
    {
        $creative = AdCreative::where('uuid', $uuid)->first();
        if ($creative === null) {
            return response()->json([
                'success' => false,
                'error' => ['code' => 'CREATIVE_NOT_FOUND', 'message' => 'Creative not found.'],
            ], 404);
        }

        $validated = $request->validate([
            'duration_seconds' => ['nullable', 'integer', 'min:1'],
            'html_content' => ['nullable', 'string', 'max:1048576'],
            'ticker_text' => ['nullable', 'string', 'max:500'],
            'click_url' => ['nullable', 'url', 'max:1000'],
            'media_url' => ['nullable', 'url', 'max:2000'],
            'fallback_media_url' => ['nullable', 'url', 'max:2000'],
            'bottom_media_url' => ['nullable', 'url', 'max:2000'],
            'metadata' => ['nullable', 'array'],
            'is_active' => ['sometimes', 'boolean'],
        ]);

        $creative->update($validated);

        return response()->json(['success' => true, 'data' => $creative->fresh()]);
    }

    public function destroy(string $uuid): JsonResponse
    {
        $creative = AdCreative::where('uuid', $uuid)->first();
        if ($creative === null) {
            return response()->json([
                'success' => false,
                'error' => ['code' => 'CREATIVE_NOT_FOUND', 'message' => 'Creative not found.'],
            ], 404);
        }

        $filePath = $creative->file_path;
        $fallbackPath = $creative->fallback_file_path;

        try {
            $creative->delete();
        } catch (QueryException $e) {
            if ($this->isForeignKeyConstraintViolation($e)) {
                return response()->json([
                    'success' => false,
                    'error' => [
                        'code' => 'ASSET_IN_USE',
                        'message' => 'Creative cannot be deleted because it has existing tracking history.',
                    ],
                ], 409);
            }

            throw $e;
        }

        $this->storage->delete($filePath);
        $this->storage->delete($fallbackPath);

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

    /**
     * @param  array<string, mixed>  $metadata
     * @param  array<string, mixed>  $validated
     * @return array<string, mixed>|null
     */
    private function mergeExternalMediaMetadata(array $metadata, array $validated): ?array
    {
        if (! empty($validated['media_url'])) {
            $metadata['external_media_url'] = $validated['media_url'];
        }
        if (! empty($validated['fallback_media_url'])) {
            $metadata['external_fallback_media_url'] = $validated['fallback_media_url'];
        }
        if (! empty($validated['bottom_media_url'])) {
            $metadata['external_bottom_media_url'] = $validated['bottom_media_url'];
        }

        return $metadata !== [] ? $metadata : null;
    }
}