<?php

namespace SponsorHub\VideoAds;

use Illuminate\Support\Facades\Blade;
use Illuminate\Support\ServiceProvider;
use SponsorHub\VideoAds\Contracts\AdAnalyticsContract;
use SponsorHub\VideoAds\Contracts\AdAuthorizationContract;
use SponsorHub\VideoAds\Contracts\SessionTokenContract;
use SponsorHub\VideoAds\Services\AdAnalyticsService;
use SponsorHub\VideoAds\Services\AdFormatRegistry;
use SponsorHub\VideoAds\Services\CreativeStorageService;
use SponsorHub\VideoAds\Services\DefaultAdAuthorization;
use SponsorHub\VideoAds\Services\FrequencyCapService;
use SponsorHub\VideoAds\Services\ManifestBuilderService;
use SponsorHub\VideoAds\Services\MediaStreamService;
use SponsorHub\VideoAds\Services\PolicyResolverService;
use SponsorHub\VideoAds\Services\SessionTokenService;
use SponsorHub\VideoAds\Services\TargetingEvaluator;
use SponsorHub\VideoAds\Services\TrackingService;
use SponsorHub\VideoAds\View\Components\VideoPlayer;

class VideoAdsServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        $this->mergeConfigFrom(
            __DIR__.'/../config/video-ads.php',
            'video-ads'
        );

        $this->app->singletonIf(SessionTokenContract::class, SessionTokenService::class);
        $this->app->singletonIf(AdAuthorizationContract::class, DefaultAdAuthorization::class);
        $this->app->singletonIf(AdAnalyticsContract::class, AdAnalyticsService::class);

        $this->app->singleton(AdFormatRegistry::class);
        $this->app->singleton(TargetingEvaluator::class);
        $this->app->singleton(MediaStreamService::class);
        $this->app->singleton(CreativeStorageService::class);
        $this->app->singleton(PolicyResolverService::class);
        $this->app->singleton(FrequencyCapService::class);
        $this->app->singleton(ManifestBuilderService::class);
        $this->app->singleton(TrackingService::class);
    }

    public function boot(): void
    {
        $this->configureLocalDisk();

        $this->loadMigrationsFrom(__DIR__.'/../database/migrations');
        $this->loadRoutesFrom(__DIR__.'/../routes/api.php');
        $this->loadViewsFrom(__DIR__.'/../resources/views', 'video-ads');
        Blade::component('sponsorhub-video-player', VideoPlayer::class);
        Blade::component('swiftvideo-player', VideoPlayer::class);

        if ($this->app->runningInConsole()) {
            $this->publishes([
                __DIR__.'/../config/video-ads.php' => config_path('video-ads.php'),
            ], 'video-ads-config');

            $this->publishes([
                __DIR__.'/../database/migrations' => database_path('migrations'),
            ], 'video-ads-migrations');
        }
    }

    private function configureLocalDisk(): void
    {
        $diskName = (string) config('video-ads.storage.disk', 'video_ads_local');

        if ($diskName === 'video_ads_local' && ! config()->has('filesystems.disks.video_ads_local')) {
            config()->set('filesystems.disks.video_ads_local', [
                'driver' => 'local',
                'root' => config('video-ads.storage.root', storage_path('app/sponsorhub-ads')),
                'throw' => false,
            ]);
        }
    }
}
