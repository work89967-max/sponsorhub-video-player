<?php

use SponsorHub\VideoAds\Contracts\AdAnalyticsContract;
use SponsorHub\VideoAds\Contracts\AdAuthorizationContract;
use SponsorHub\VideoAds\Contracts\SessionTokenContract;
use SponsorHub\VideoAds\Models\AdPolicy;
use SponsorHub\VideoAds\Models\AdTrackingEvent;

it('loads package config defaults', function (): void {
    expect(config('video-ads.table_prefix'))->toBe('sh_ads_')
        ->and(config('video-ads.security.session_ttl_seconds'))->toBe(1800)
        ->and(config('video-ads.defaults.max_ads_per_video'))->toBe(5);
});

it('generates deterministic scope keys and reward dedupe keys', function (): void {
    expect(AdPolicy::makeScopeKey())->toBe('global')
        ->and(AdPolicy::makeScopeKey(42, null))->toBe('campaign:42')
        ->and(AdPolicy::makeScopeKey(42, 'vid_9'))->toBe('video:vid_9');

    $key1 = AdTrackingEvent::makeRewardDedupeKey('rew_1', 'usr_1');
    $key2 = AdTrackingEvent::makeRewardDedupeKey('rew_1', 'usr_1');
    $key3 = AdTrackingEvent::makeRewardDedupeKey('rew_2', 'usr_1');

    expect($key1)->toBe($key2)
        ->and($key1)->not->toBe($key3)
        ->and(strlen($key1))->toBe(64);
});

it('exposes foundational contracts', function (): void {
    expect(interface_exists(AdAuthorizationContract::class))->toBeTrue()
        ->and(interface_exists(SessionTokenContract::class))->toBeTrue()
        ->and(interface_exists(AdAnalyticsContract::class))->toBeTrue();
});
