<?php

namespace SponsorHub\VideoAds\Contracts;

interface AdAuthorizationContract
{
    /**
     * Determine whether the authenticated host-app user can manage video ads
     * through the SponsorHub Admin Panel integration endpoints.
     */
    public function canManageAds(mixed $user): bool;
}
