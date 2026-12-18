<?php

namespace SponsorHub\VideoAds\Services;

use SponsorHub\VideoAds\Contracts\AdAuthorizationContract;

class DefaultAdAuthorization implements AdAuthorizationContract
{
    /**
     * Fail-closed by default: the host application must bind its own
     * AdAuthorizationContract implementation to grant admin access.
     */
    public function canManageAds(mixed $user): bool
    {
        return false;
    }
}
