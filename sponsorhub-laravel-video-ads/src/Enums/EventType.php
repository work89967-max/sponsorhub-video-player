<?php

namespace SponsorHub\VideoAds\Enums;

enum EventType: string
{
    case Impression = 'impression';
    case Progress = 'progress';
    case Click = 'click';
    case Complete = 'complete';
    case Skip = 'skip';
    case RewardGranted = 'reward_granted';
    case Error = 'error';
}
