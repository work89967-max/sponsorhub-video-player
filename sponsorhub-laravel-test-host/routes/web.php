<?php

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
        ],
    ]);
});