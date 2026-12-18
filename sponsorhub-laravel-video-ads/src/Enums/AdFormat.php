<?php

namespace SponsorHub\VideoAds\Enums;

enum AdFormat: string
{
    case PreRoll = 'pre_roll';
    case MidRoll = 'mid_roll';
    case PostRoll = 'post_roll';
    case LShape = 'l_shape';
    case Fullscreen = 'fullscreen';
    case CornerLogo = 'corner_logo';
    case BottomTicker = 'bottom_ticker';
    case OverlayBanner = 'overlay_banner';
    case Companion = 'companion';
    case Rewarded = 'rewarded';
}
