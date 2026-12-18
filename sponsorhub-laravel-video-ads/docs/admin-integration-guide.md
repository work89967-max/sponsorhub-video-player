# SponsorHub Admin Panel Integration Guide

## 1. Bind `AdAuthorizationContract`
In your host application's `AppServiceProvider::register()`:

```php
use SponsorHub\VideoAds\Contracts\AdAuthorizationContract;

$this->app->singleton(AdAuthorizationContract::class, function () {
    return new class implements AdAuthorizationContract {
        public function canManageAds(mixed $user): bool
        {
            return $user && $user->hasRole('admin');
        }
    };
});
```

## 2. Optional: Bridge Host User Auth (`SessionTokenContract`)
By default `SessionTokenService` resolves `$request->user()->getAuthIdentifier()`. Override `SessionTokenContract` only if you need custom viewer resolution.

## 3. Query Campaign Analytics in PHP (`AdAnalyticsContract`)
Inject `AdAnalyticsContract` into any controller or dashboard widget to call `getCampaignSummary($campaignUuid, $from, $to)`.