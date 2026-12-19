<?php

use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Route;
use SponsorHub\VideoAds\Models\AdCampaign;
use SponsorHub\VideoAds\Models\AdCreative;
use SponsorHub\VideoAds\Models\AdPlacement;
use SponsorHub\VideoAds\Models\AdPolicy;
use SponsorHub\VideoAds\Models\ApiClient;

Route::get('/', function () {
    return response()->json([
        'service' => 'SponsorHub Laravel Video Ads — Live Test Host',
        'status' => 'running',
        'demo_client_id' => 'sh_demo_app',
        'counts' => [
            'api_clients' => ApiClient::count(),
            'campaigns' => AdCampaign::count(),
            'creatives' => AdCreative::count(),
            'placements' => AdPlacement::count(),
            'policies' => AdPolicy::count(),
            'tracking_events' => DB::table('sh_ads_tracking_events')->count(),
            'frequency_logs' => DB::table('sh_ads_frequency_logs')->count(),
        ],
        'endpoints' => [
            'session' => url('/api/v1/ads/session'),
            'manifest' => url('/api/v1/ads/manifest'),
            'events' => url('/api/v1/ads/events'),
            'media' => url('/api/v1/ads/media/{creative_uuid}'),
            'demo_video' => url('/demo-main-video.mp4'),
            'demo_page' => url('/demo'),
        ],
    ]);
});

Route::match(['GET', 'HEAD'], '/demo-main-video.mp4', function () {
    $path = storage_path('app/demo-main-video.mp4');
    if (! is_file($path)) {
        abort(404);
    }

    return response()->file($path, [
        'Content-Type' => 'video/mp4',
        'Accept-Ranges' => 'bytes',
        'Cache-Control' => 'public, max-age=3600',
        'Access-Control-Allow-Origin' => '*',
    ]);
});

Route::get('/demo', fn () => view('demo'));

Route::get('/demo/ads', function () {
    $placements = AdPlacement::with(['creative', 'campaign'])
        ->where('is_active', true)
        ->whereHas('campaign', fn ($q) => $q->where('status', 'active'))
        ->orderBy('id')
        ->get()
        ->map(function ($pl) {
            $cr = $pl->creative;
            $fmt = $cr?->ad_format instanceof \BackedEnum
                ? $cr->ad_format->value
                : ($pl->placement_type instanceof \BackedEnum ? $pl->placement_type->value : (string) $pl->placement_type);
            return [
                'placement_id' => $pl->id,
                'ad_format' => $fmt,
                'creative_id' => $cr?->id,
                'creative_uuid' => $cr?->uuid,
                'creative_type' => $cr?->creative_type instanceof \BackedEnum
                    ? $cr->creative_type->value
                    : (string) $cr?->creative_type,
                'file_path' => $cr?->file_path ?? '',
                'click_url' => $cr?->click_url ?? '',
                'ticker_text' => $cr?->ticker_text ?? '',
                'advertiser_name' => $cr?->metadata['advertiser_name'] ?? '',
                'campaign_title' => $cr?->metadata['campaign_title'] ?? '',
                'cta_text' => $cr?->metadata['cta_text'] ?? 'Learn More',
            ];
        })->values();
    $policy = AdPolicy::first();

    return response()->json([
        'ads' => $placements,
        'policy' => $policy ? [
            'skip_after_seconds' => $policy->skip_after_seconds,
            'preroll_enabled' => $policy->preroll_enabled,
            'postroll_enabled' => $policy->postroll_enabled,
            'logo_visible' => $policy->logo_visible,
        ] : null,
    ])->header('Access-Control-Allow-Origin', '*');
});

Route::match(['POST', 'OPTIONS'], '/demo/ads/update', function (Request $request) {
    if ($request->isMethod('OPTIONS')) {
        return response('', 204)
            ->header('Access-Control-Allow-Origin', '*')
            ->header('Access-Control-Allow-Methods', 'POST, OPTIONS')
            ->header('Access-Control-Allow-Headers', 'Content-Type, Accept');
    }

    if ($request->filled('creative_id')) {
        $creative = AdCreative::find($request->input('creative_id'));
        if ($creative) {
            if ($request->has('click_url')) {
                $creative->click_url = (string) $request->input('click_url');
            }
            if ($request->has('ticker_text') && $request->input('ticker_text') !== null) {
                $creative->ticker_text = (string) $request->input('ticker_text');
            }
            $meta = is_array($creative->metadata) ? $creative->metadata : [];
            if ($request->filled('advertiser_name')) {
                $meta['advertiser_name'] = (string) $request->input('advertiser_name');
            }
            if ($request->filled('campaign_title')) {
                $meta['campaign_title'] = (string) $request->input('campaign_title');
            }
            if ($request->filled('cta_text')) {
                $meta['cta_text'] = (string) $request->input('cta_text');
            }

            $uploadDir = storage_path('app/sponsorhub-ads/uploads');
            if (! is_dir($uploadDir)) {
                mkdir($uploadDir, 0775, true);
            }

            if ($request->hasFile('media_file') && $request->file('media_file')->isValid()) {
                $file = $request->file('media_file');
                $ext = strtolower($file->getClientOriginalExtension() ?: 'png');
                $allowed = ['png', 'jpg', 'jpeg', 'webp', 'gif', 'webm', 'mp4'];
                if (in_array($ext, $allowed, true)) {
                    $name = 'custom-' . $creative->id . '-' . time() . '.' . $ext;
                    $file->move($uploadDir, $name);
                    $relPath = 'uploads/' . $name;
                    $creative->file_path = $relPath;
                    $creative->mime_type = match ($ext) {
                        'webm' => 'video/webm',
                        'mp4' => 'video/mp4',
                        'jpg', 'jpeg' => 'image/jpeg',
                        'webp' => 'image/webp',
                        'gif' => 'image/gif',
                        default => 'image/png',
                    };
                    $creative->file_size_bytes = filesize($uploadDir . DIRECTORY_SEPARATOR . $name) ?: 0;
                    if (in_array($ext, ['webm', 'mp4'], true)) {
                        $creative->creative_type = 'video';
                    } else {
                        $creative->creative_type = 'image';
                    }
                }
            }

            if ($request->hasFile('bottom_media_file') && $request->file('bottom_media_file')->isValid()) {
                $bFile = $request->file('bottom_media_file');
                $bExt = strtolower($bFile->getClientOriginalExtension() ?: 'png');
                if (in_array($bExt, ['png', 'jpg', 'jpeg', 'webp', 'gif'], true)) {
                    $bName = 'custom-bottom-' . $creative->id . '-' . time() . '.' . $bExt;
                    $bFile->move($uploadDir, $bName);
                    $meta['bottom_file_path'] = 'uploads/' . $bName;
                }
            }

            $creative->metadata = $meta;
            $creative->save();
        }
    }

    $policy = AdPolicy::first();
    if ($policy) {
        if ($request->has('skip_after_seconds')) {
            $policy->skip_after_seconds = max(1, min(30, (int) $request->input('skip_after_seconds')));
        }
        if ($request->has('logo_visible')) {
            $policy->logo_visible = filter_var($request->input('logo_visible'), FILTER_VALIDATE_BOOLEAN);
        }
        $policy->save();
    }

    return response()->json(['success' => true])
        ->header('Access-Control-Allow-Origin', '*');
})->withoutMiddleware([\Illuminate\Foundation\Http\Middleware\VerifyCsrfToken::class]);