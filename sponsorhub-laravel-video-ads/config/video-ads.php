<?php

return [
    /*
    |--------------------------------------------------------------------------
    | Table Prefix
    |--------------------------------------------------------------------------
    | All package tables are prefixed to prevent collisions with host app tables.
    */
    'table_prefix' => 'sh_ads_',

    /*
    |--------------------------------------------------------------------------
    | Local Media Storage & Streaming
    |--------------------------------------------------------------------------
    */
    'storage' => [
        'disk' => env('VIDEO_ADS_DISK', 'video_ads_local'),
        'root' => storage_path('app/sponsorhub-ads'),
        'streaming_driver' => env('VIDEO_ADS_STREAMING_DRIVER', 'php'), // php | nginx | apache
        'signed_url_ttl_seconds' => (int) env('VIDEO_ADS_SIGNED_URL_TTL', 7200),
        'max_upload_bytes' => [
            'video' => 50 * 1024 * 1024, // 50 MB
            'image' => 5 * 1024 * 1024,  // 5 MB
            'html' => 1 * 1024 * 1024,   // 1 MB
        ],
    ],

    /*
    |--------------------------------------------------------------------------
    | Session & Manifest Security
    |--------------------------------------------------------------------------
    */
    'security' => [
        'server_secret' => env('VIDEO_ADS_SERVER_SECRET', env('APP_KEY')),
        'admin_api_key' => env('VIDEO_ADS_ADMIN_API_KEY'),
        'issuer' => env('VIDEO_ADS_JWT_ISSUER', 'sponsorhub-video-ads'),
        'audience' => env('VIDEO_ADS_JWT_AUDIENCE', 'sponsorhub-sdk'),
        'session_ttl_seconds' => (int) env('VIDEO_ADS_SESSION_TTL', 1800),
        'manifest_ttl_seconds' => (int) env('VIDEO_ADS_MANIFEST_TTL', 7200),
        'progress_jitter_tolerance_seconds' => 2,
    ],

    /*
    |--------------------------------------------------------------------------
    | Default Global Policy Fallbacks
    |--------------------------------------------------------------------------
    */
    'defaults' => [
        'preroll_enabled' => true,
        'postroll_enabled' => true,
        'max_ads_per_video' => 5,
        'skip_after_seconds' => 5,
        'min_gap_seconds' => 120,
        'banner_duration_seconds' => 15,
        'fullscreen_duration_seconds' => 10,
        'logo_visible' => true,
        'bottom_text_repeat_seconds' => 180,
        'frequency_cap_count' => 3,
        'frequency_cap_window_hours' => 24,
    ],

    /*
    |--------------------------------------------------------------------------
    | Rate Limits (requests per minute)
    |--------------------------------------------------------------------------
    */
    'rate_limits' => [
        'session' => 20,
        'media' => 120,
        'manifest' => 60,
        'events' => 120,
    ],
];
