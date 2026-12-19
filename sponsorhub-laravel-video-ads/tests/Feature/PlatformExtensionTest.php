<?php

use SponsorHub\VideoAds\Services\AdFormatRegistry;
use SponsorHub\VideoAds\Services\TargetingEvaluator;

it('exposes all 10 core formats plus extended formats and supports custom registration', function () {
    $registry = app(AdFormatRegistry::class);

    foreach ([
        'pre_roll', 'mid_roll', 'post_roll', 'l_shape', 'fullscreen',
        'corner_logo', 'bottom_ticker', 'overlay_banner', 'companion', 'rewarded',
        'pause_ad', 'end_card', 'qr_code', 'audio_preroll', 'ad_pod',
    ] as $format) {
        expect($registry->has($format))->toBeTrue();
    }

    $registry->register('shoppable_carousel', [
        'category' => 'interactive',
        'linear' => false,
        'skippable' => true,
        'supported_creative_types' => ['image', 'html'],
    ]);

    expect($registry->has('shoppable_carousel'))->toBeTrue();
    expect($registry->get('shoppable_carousel')['category'])->toBe('interactive');
});

it('evaluates country, platform, category, language, and consent-aware targeting rules', function () {
    $evaluator = app(TargetingEvaluator::class);

    expect($evaluator->matches([], ['country' => 'BD']))->toBeTrue();

    $rules = [
        'countries' => ['BD', 'US'],
        'platforms' => ['android', 'web'],
        'video_categories' => ['sports', 'tech'],
        'require_consent' => true,
    ];

    expect($evaluator->matches($rules, [
        'country' => 'bd',
        'platform' => 'web',
        'video_category' => 'sports',
        'consent_granted' => true,
    ]))->toBeTrue();

    expect($evaluator->matches($rules, [
        'country' => 'UK',
        'platform' => 'web',
        'video_category' => 'sports',
        'consent_granted' => true,
    ]))->toBeFalse();

    expect($evaluator->matches($rules, [
        'country' => 'BD',
        'platform' => 'web',
        'video_category' => 'sports',
        'consent_granted' => false,
    ]))->toBeFalse();
});
