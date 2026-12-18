<?php

use Illuminate\Support\Facades\Route;
use SponsorHub\VideoAds\Http\Controllers\Admin\AnalyticsController;
use SponsorHub\VideoAds\Http\Controllers\Admin\CampaignController;
use SponsorHub\VideoAds\Http\Controllers\Admin\CreativeController;
use SponsorHub\VideoAds\Http\Controllers\Admin\PlacementController;
use SponsorHub\VideoAds\Http\Controllers\Admin\PolicyController;
use SponsorHub\VideoAds\Http\Controllers\Sdk\ManifestController;
use SponsorHub\VideoAds\Http\Controllers\Sdk\MediaController;
use SponsorHub\VideoAds\Http\Controllers\Sdk\SessionController;
use SponsorHub\VideoAds\Http\Controllers\Sdk\TrackingController;
use SponsorHub\VideoAds\Http\Middleware\RateLimitSdkRequests;
use SponsorHub\VideoAds\Http\Middleware\VerifyHostAdmin;
use SponsorHub\VideoAds\Http\Middleware\VerifySessionToken;

Route::prefix('api/v1/ads')->group(function (): void {
    // SDK Public / Signed Endpoints
    Route::post('/session', [SessionController::class, 'store'])
        ->middleware(RateLimitSdkRequests::class.':session')
        ->name('video-ads.sdk.session');

    Route::get('/media/{creative_uuid}', [MediaController::class, 'show'])
        ->middleware(RateLimitSdkRequests::class.':media')
        ->name('video-ads.sdk.media');

    // SDK Session-Authenticated Endpoints
    Route::post('/manifest', [ManifestController::class, 'store'])
        ->middleware([VerifySessionToken::class, RateLimitSdkRequests::class.':manifest'])
        ->name('video-ads.sdk.manifest');

    Route::post('/events', [TrackingController::class, 'store'])
        ->middleware([VerifySessionToken::class, RateLimitSdkRequests::class.':events'])
        ->name('video-ads.sdk.events');

    // Admin Integration Endpoints (Host App Auth + AdAuthorizationContract)
    Route::prefix('admin')->middleware([VerifyHostAdmin::class])->group(function (): void {
        Route::apiResource('campaigns', CampaignController::class)
            ->parameters(['campaigns' => 'uuid'])
            ->names('video-ads.admin.campaigns');

        Route::apiResource('creatives', CreativeController::class)
            ->parameters(['creatives' => 'uuid'])
            ->names('video-ads.admin.creatives');

        Route::get('policies', [PolicyController::class, 'index'])
            ->name('video-ads.admin.policies.index');
        Route::put('policies', [PolicyController::class, 'upsert'])
            ->name('video-ads.admin.policies.upsert');

        Route::apiResource('placements', PlacementController::class)
            ->except(['show'])
            ->names('video-ads.admin.placements');

        Route::get('analytics/summary', [AnalyticsController::class, 'summary'])
            ->name('video-ads.admin.analytics.summary');
    });
});
