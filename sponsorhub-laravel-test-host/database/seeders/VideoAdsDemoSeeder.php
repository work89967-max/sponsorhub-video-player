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

        AdPolicy::updateOrCreate(
            ['scope_key' => 'global'],
            [
                'preroll_enabled' => true,
                'postroll_enabled' => true,
                'midroll_interval_seconds' => 300,
                'midroll_timestamps' => [180, 360],
                'max_ads_per_video' => 5,
                'skip_after_seconds' => 5,
                'min_gap_seconds' => 120,
                'banner_duration_seconds' => 15,
                'fullscreen_duration_seconds' => 10,
                'logo_visible' => true,
                'bottom_text_repeat_seconds' => 180,
                'frequency_cap_count' => 10,
                'frequency_cap_window_hours' => 24,
            ]
        );

        $campaign = AdCampaign::firstOrCreate(
            ['title' => 'SponsorHub Live Demo Campaign'],
            [
                'status' => CampaignStatus::Active,
                'priority' => 100,
                'total_budget_impressions' => 10000,
                'delivered_impressions' => 0,
            ]
        );

        $items = [
            [
                'format' => AdFormat::PreRoll,
                'type' => CreativeType::Video,
                'placement' => PlacementType::PreRoll,
                'file_path' => 'video/demo-preroll.webm',
                'mime_type' => 'video/webm',
                'fallback_file_path' => 'video/demo-preroll.mp4',
                'fallback_mime_type' => 'video/mp4',
                'duration' => 15,
            ],
            [
                'format' => AdFormat::MidRoll,
                'type' => CreativeType::Video,
                'placement' => PlacementType::MidRoll,
                'file_path' => 'video/demo-preroll.webm',
                'mime_type' => 'video/webm',
                'fallback_file_path' => 'video/demo-preroll.mp4',
                'fallback_mime_type' => 'video/mp4',
                'duration' => 15,
            ],
            [
                'format' => AdFormat::PostRoll,
                'type' => CreativeType::Video,
                'placement' => PlacementType::PostRoll,
                'file_path' => 'video/demo-preroll.webm',
                'mime_type' => 'video/webm',
                'fallback_file_path' => 'video/demo-preroll.mp4',
                'fallback_mime_type' => 'video/mp4',
                'duration' => 15,
            ],
            [
                'format' => AdFormat::CornerLogo,
                'type' => CreativeType::Image,
                'placement' => PlacementType::Overlay,
                'file_path' => 'image/demo-logo.png',
                'mime_type' => 'image/png',
                'duration' => 30,
            ],
            [
                'format' => AdFormat::BottomTicker,
                'type' => CreativeType::Text,
                'placement' => PlacementType::Overlay,
                'ticker_text' => 'SponsorHub Live Demo: 50% OFF Pro Plan!',
                'duration' => 15,
            ],
            [
                'format' => AdFormat::OverlayBanner,
                'type' => CreativeType::Html,
                'placement' => PlacementType::Overlay,
                'file_path' => 'html/demo-banner.html',
                'mime_type' => 'text/html',
                'html_content' => '<div style="background:#1e1b4b;color:#fff;padding:8px;">SponsorHub Demo Banner</div>',
                'duration' => 15,
            ],
            [
                'format' => AdFormat::Companion,
                'type' => CreativeType::Html,
                'placement' => PlacementType::Companion,
                'html_content' => '<div style="background:#312e81;color:#fff;padding:12px;">SponsorHub Companion Ad</div>',
                'duration' => 30,
            ],
            [
                'format' => AdFormat::Rewarded,
                'type' => CreativeType::Video,
                'placement' => PlacementType::Overlay,
                'file_path' => 'video/demo-preroll.webm',
                'mime_type' => 'video/webm',
                'fallback_file_path' => 'video/demo-preroll.mp4',
                'fallback_mime_type' => 'video/mp4',
                'duration' => 15,
            ],
        ];

        foreach ($items as $item) {
            $creative = AdCreative::firstOrCreate(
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
                    'click_url' => 'https://sponsorhub.example.com/demo',
                    'is_active' => true,
                ]
            );

            AdPlacement::firstOrCreate([
                'campaign_id' => $campaign->id,
                'creative_id' => $creative->id,
                'placement_type' => $item['placement'],
                'trigger_at_seconds' => 0,
            ]);
        }
    }
}