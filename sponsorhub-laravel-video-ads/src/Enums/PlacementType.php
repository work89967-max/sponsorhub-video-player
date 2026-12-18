<?php

namespace SponsorHub\VideoAds\Enums;

enum PlacementType: string
{
    case PreRoll = 'pre_roll';
    case MidRoll = 'mid_roll';
    case PostRoll = 'post_roll';
    case Overlay = 'overlay';
    case Companion = 'companion';
}
