<?php

use Illuminate\Support\Facades\Blade;

it('renders the reusable sponsorhub-video-player blade component with ads enabled', function () {
    $html = Blade::render('<x-sponsorhub-video-player src="/video.mp4" client-id="sh_app" video-id="vid_99" :subtitles-available="true" />');

    expect($html)->toContain('data-sponsorhub-player="true"');
    expect($html)->toContain('data-client-id="sh_app"');
    expect($html)->toContain('data-video-id="vid_99"');
    expect($html)->toContain('data-ads-enabled="1"');
    expect($html)->toContain('sh-glass-menu');
    expect($html)->toContain('sh-lshape-bg');
    expect($html)->toContain('sh-bottom-ticker');
});

it('renders the blade component in standalone player-only mode when ads are disabled', function () {
    $html = Blade::render('<x-sponsorhub-video-player src="/video.mp4" :ads-enabled="false" />');

    expect($html)->toContain('data-sponsorhub-player="true"');
    expect($html)->toContain('data-ads-enabled="0"');
});
