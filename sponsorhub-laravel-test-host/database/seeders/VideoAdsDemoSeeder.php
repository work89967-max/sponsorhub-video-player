<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;
use SponsorHub\VideoAds\Enums\AdFormat;
use SponsorHub\VideoAds\Enums\CampaignStatus;
use SponsorHub\VideoAds\Enums\CreativeType;
use SponsorHub\VideoAds\Enums\PlacementType;
use SponsorHub\VideoAds\Models\AdCampaign;
use SponsorHub\VideoAds\Models\AdCreative;
use SponsorHub\VideoAds\Models\AdPlacement;
use SponsorHub\VideoAds\Models\AdPolicy;
use SponsorHub\VideoAds\Models\ApiClient;

class VideoAdsDemoSeeder extends Seeder
{
    public function run(): void
    {
        ApiClient::firstOrCreate(
            ['client_id' => 'sh_demo_app'],
            [
                'name' => 'SponsorHub Flutter Demo App',
                'token_ttl_seconds' => 1800,
                'is_active' => true,
            ]
        );

        // Policy calibrated for the 52s Sintel demo stream so Pre-roll, Mid-roll (12s, 32s),
        // Post-roll (52s), L-Shape, Ticker, Banner, Logo, Companion, and Rewarded all trigger cleanly.
        AdPolicy::updateOrCreate(
            ['scope_key' => 'global'],
            [
                'preroll_enabled' => true,
                'postroll_enabled' => true,
                'midroll_interval_seconds' => 5,
                'midroll_timestamps' => [5],
                'max_ads_per_video' => 8,
                'skip_after_seconds' => 5,
                'min_gap_seconds' => 3,
                'banner_duration_seconds' => 12,
                'fullscreen_duration_seconds' => 8,
                'logo_visible' => true,
                'bottom_text_repeat_seconds' => 25,
                'frequency_cap_count' => 100,
                'frequency_cap_window_hours' => 24,
            ]
        );

        // Pause legacy test campaigns so only the 6 clean commercial demo advertisers are eligible.
        AdCampaign::whereIn('title', [
            'SponsorHub Live Demo Campaign',
            'SponsorHub Enterprise Showcase',
        ])->update(['status' => CampaignStatus::Paused]);

        $startsAt = now()->subDay();
        $endsAt = now()->addDays(90);

        $campaigns = [
            [
                'title' => 'NovaTech — Consumer Electronics Showcase',
                'priority' => 100,
                'items' => [
                    [
                        'format' => AdFormat::PreRoll,
                        'type' => CreativeType::Video,
                        'placement' => PlacementType::PreRoll,
                        'file_path' => 'video/demo-preroll.webm',
                        'mime_type' => 'video/webm',
                        'fallback_file_path' => 'video/demo-preroll.mp4',
                        'fallback_mime_type' => 'video/mp4',
                        'duration' => 30,
                        'click_url' => 'https://example.com/novatech/novabook-pro',
                        'metadata' => [
                            'advertiser_name' => 'NovaTech',
                            'campaign_title' => 'NovaBook Pro 16',
                            'headline' => 'OLED 120Hz Creator Laptop',
                            'description' => 'Ultra-thin aluminum chassis with 18-hour battery life.',
                            'cta_text' => 'Shop NovaBook',
                        ],
                    ],
                    [
                        'format' => AdFormat::LShape,
                        'type' => CreativeType::Image,
                        'placement' => PlacementType::Overlay,
                        'file_path' => 'image/novatech-lshape-vertical.png',
                        'mime_type' => 'image/png',
                        'duration' => 15,
                        'trigger_at_seconds' => 2,
                        'click_url' => 'https://example.com/novatech/deals',
                        'metadata' => [
                            'advertiser_name' => 'NovaTech',
                            'campaign_title' => 'NovaBook Pro 16',
                            'headline' => 'Save $200 This Week',
                            'description' => 'Free next-day shipping on all NovaTech creator gear.',
                            'cta_text' => 'Shop Now',
                            'side' => 'left',
                            'side_bar_width_ratio' => 0.22,
                            'bottom_bar_height_ratio' => 0.18,
                            'allow_close' => true,
                            'bottom_file_path' => 'image/novatech-lshape-bottom.png',
                            'bottom_mime_type' => 'image/png',
                        ],
                    ],
                    [
                        'format' => AdFormat::CornerLogo,
                        'type' => CreativeType::Image,
                        'placement' => PlacementType::Overlay,
                        'file_path' => 'image/novatech-logo.png',
                        'mime_type' => 'image/png',
                        'duration' => 30,
                        'click_url' => 'https://example.com/novatech',
                        'metadata' => [
                            'advertiser_name' => 'NovaTech',
                            'campaign_title' => 'NovaTech Audio',
                            'position' => 'top_right',
                        ],
                    ],
                ],
            ],
            [
                'title' => 'FreshMart — Online Grocery Delivery',
                'priority' => 95,
                'items' => [
                    [
                        'format' => AdFormat::OverlayBanner,
                        'type' => CreativeType::Image,
                        'placement' => PlacementType::Overlay,
                        'file_path' => 'image/freshmart-banner.png',
                        'mime_type' => 'image/png',
                        'duration' => 12,
                        'trigger_at_seconds' => 7,
                        'click_url' => 'https://example.com/freshmart/order',
                        'metadata' => [
                            'advertiser_name' => 'FreshMart',
                            'campaign_title' => '30-Min Organic Delivery',
                            'headline' => 'Farm-Fresh Groceries at Your Door',
                            'description' => 'Free delivery on your first 3 FreshMart orders.',
                            'cta_text' => 'Order Now',
                        ],
                    ],
                ],
            ],
            [
                'title' => 'SkyTravel — Global Flight & Hotel Booking',
                'priority' => 90,
                'items' => [
                    [
                        'format' => AdFormat::MidRoll,
                        'type' => CreativeType::Video,
                        'placement' => PlacementType::MidRoll,
                        'file_path' => 'video/demo-preroll.webm',
                        'mime_type' => 'video/webm',
                        'fallback_file_path' => 'video/demo-preroll.mp4',
                        'fallback_mime_type' => 'video/mp4',
                        'duration' => 30,
                        'click_url' => 'https://example.com/skytravel/flights',
                        'metadata' => [
                            'advertiser_name' => 'SkyTravel',
                            'campaign_title' => 'Fly Nonstop to Tokyo & Bali',
                            'headline' => 'Up to 35% Off Seasonal Fares',
                            'description' => 'Flexible booking with zero change fees.',
                            'cta_text' => 'Book Flight',
                        ],
                    ],
                    [
                        'format' => AdFormat::Fullscreen,
                        'type' => CreativeType::Image,
                        'placement' => PlacementType::MidRoll,
                        'file_path' => 'image/skytravel-fullscreen.png',
                        'mime_type' => 'image/png',
                        'duration' => 8,
                        'click_url' => 'https://example.com/skytravel/deals',
                        'metadata' => [
                            'advertiser_name' => 'SkyTravel',
                            'campaign_title' => 'SkyTravel Summer Escapes',
                            'headline' => 'Explore 180+ Destinations Worldwide',
                            'description' => 'Bundle flight + hotel and save up to $450.',
                            'cta_text' => 'Explore Deals',
                        ],
                    ],
                ],
            ],
            [
                'title' => 'UrbanStyle — Minimalist Fashion',
                'priority' => 85,
                'items' => [
                    [
                        'format' => AdFormat::Companion,
                        'type' => CreativeType::Html,
                        'placement' => PlacementType::Companion,
                        'html_content' => '<div style="background:linear-gradient(135deg,#271038,#581c87);color:#fff;padding:16px;font-family:sans-serif;"><strong>UrbanStyle — Autumn Minimalist Collection</strong><p>Handcrafted outerwear &amp; everyday sneakers — 20% off with code URBAN20.</p></div>',
                        'duration' => 30,
                        'click_url' => 'https://example.com/urbanstyle/collection',
                        'metadata' => [
                            'advertiser_name' => 'UrbanStyle',
                            'campaign_title' => 'Autumn Minimalist Collection',
                            'headline' => 'Handcrafted Outerwear & Sneakers',
                            'description' => '20% off sitewide for new members with code URBAN20.',
                            'cta_text' => 'Shop Look',
                        ],
                    ],
                ],
            ],
            [
                'title' => 'CloudHost — High-Speed Web Hosting',
                'priority' => 80,
                'items' => [
                    [
                        'format' => AdFormat::PostRoll,
                        'type' => CreativeType::Video,
                        'placement' => PlacementType::PostRoll,
                        'file_path' => 'video/demo-preroll.webm',
                        'mime_type' => 'video/webm',
                        'fallback_file_path' => 'video/demo-preroll.mp4',
                        'fallback_mime_type' => 'video/mp4',
                        'duration' => 30,
                        'click_url' => 'https://example.com/cloudhost/deploy',
                        'metadata' => [
                            'advertiser_name' => 'CloudHost',
                            'campaign_title' => 'NVMe Edge Cloud Hosting',
                            'headline' => 'Deploy Apps Globally in 30 Seconds',
                            'description' => '99.99% uptime SLA with automated SSL and daily backups.',
                            'cta_text' => 'Start Free',
                        ],
                    ],
                    [
                        'format' => AdFormat::BottomTicker,
                        'type' => CreativeType::Text,
                        'placement' => PlacementType::Overlay,
                        'ticker_text' => 'CloudHost: Deploy NVMe Cloud Servers in 30s — 50% OFF Annual Plans with code CLOUD50',
                        'duration' => 30,
                        'click_url' => 'https://example.com/cloudhost/promo',
                        'metadata' => [
                            'advertiser_name' => 'CloudHost',
                            'campaign_title' => 'NVMe Cloud Promo',
                            'cta_text' => 'Claim 50% Off',
                        ],
                    ],
                ],
            ],
            [
                'title' => 'FitLife — Smart Fitness Gear',
                'priority' => 75,
                'items' => [
                    [
                        'format' => AdFormat::Rewarded,
                        'type' => CreativeType::Video,
                        'placement' => PlacementType::Overlay,
                        'file_path' => 'video/demo-preroll.webm',
                        'mime_type' => 'video/webm',
                        'fallback_file_path' => 'video/demo-preroll.mp4',
                        'fallback_mime_type' => 'video/mp4',
                        'duration' => 10,
                        'click_url' => 'https://example.com/fitlife/tracker',
                        'metadata' => [
                            'advertiser_name' => 'FitLife',
                            'campaign_title' => 'FitLife Pulse Band 3',
                            'headline' => 'Unlock 24h Ad-Free HD Streaming',
                            'description' => 'Watch this FitLife spot completely to earn your reward.',
                            'reward_description' => 'Watch 10s to unlock 24h Ad-Free HD Pass',
                            'cta_text' => 'Explore FitLife',
                        ],
                    ],
                ],
            ],
        ];

        foreach ($campaigns as $campaignData) {
            $campaign = AdCampaign::updateOrCreate(
                ['title' => $campaignData['title']],
                [
                    'status' => CampaignStatus::Active,
                    'priority' => $campaignData['priority'],
                    'starts_at' => $startsAt,
                    'ends_at' => $endsAt,
                    'total_budget_impressions' => 50000,
                    'delivered_impressions' => 0,
                ]
            );

            foreach ($campaignData['items'] as $item) {
                $creative = AdCreative::updateOrCreate(
                    [
                        'campaign_id' => $campaign->id,
                        'ad_format' => $item['format'],
                    ],
                    [
                        'creative_type' => $item['type'],
                        'file_path' => $item['file_path'] ?? null,
                        'mime_type' => $item['mime_type'] ?? null,
                        'fallback_file_path' => $item['fallback_file_path'] ?? null,
                        'fallback_mime_type' => $item['fallback_mime_type'] ?? null,
                        'html_content' => $item['html_content'] ?? null,
                        'ticker_text' => $item['ticker_text'] ?? null,
                        'duration_seconds' => $item['duration'],
                        'click_url' => $item['click_url'],
                        'metadata' => $item['metadata'] ?? [],
                        'is_active' => true,
                    ]
                );

                AdPlacement::updateOrCreate(
                    [
                        'campaign_id' => $campaign->id,
                        'creative_id' => $creative->id,
                        'placement_type' => $item['placement'],
                    ],
                    [
                        'trigger_at_seconds' => $item['trigger_at_seconds'] ?? 0,
                    ]
                );
            }
        }
    }
}