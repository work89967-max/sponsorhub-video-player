<?php

namespace SponsorHub\VideoAds\View\Components;

use Illuminate\Contracts\View\View;
use Illuminate\Support\Str;
use Illuminate\View\Component;

class VideoPlayer extends Component
{
    public string $playerId;

    /**
     * @param  list<string>  $qualities
     */
    public function __construct(
        public string $src,
        public ?string $poster = null,
        public ?string $apiBaseUrl = null,
        public ?string $clientId = null,
        public string $videoId = 'default_video',
        public string $viewerId = 'guest_viewer',
        public bool $adsEnabled = true,
        public ?string $companionTarget = null,
        public array $qualities = ['Auto (1080p)', '720p', '480p'],
        public bool $subtitlesAvailable = false,
        public ?string $subtitleText = null,
        public bool $autoplayToggle = true,
        public bool $autoplayDefault = true,
    ) {
        $this->playerId = 'shp_'.Str::lower(Str::random(8));
        $this->apiBaseUrl = rtrim($apiBaseUrl ?? url('/'), '/');
    }

    public function render(): View
    {
        return view('video-ads::components.video-player');
    }
}
