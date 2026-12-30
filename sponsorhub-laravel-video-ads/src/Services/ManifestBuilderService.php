<?php

namespace SponsorHub\VideoAds\Services;

use Illuminate\Support\Collection;
use Illuminate\Support\Str;
use RuntimeException;
use SponsorHub\VideoAds\Enums\AdFormat;
use SponsorHub\VideoAds\Enums\PlacementType;
use SponsorHub\VideoAds\Models\AdCampaign;
use SponsorHub\VideoAds\Models\AdPlacement;

class ManifestBuilderService
{
    public function __construct(
        private readonly PolicyResolverService $policies,
        private readonly FrequencyCapService $frequencyCaps,
        private readonly MediaStreamService $mediaStream,
    ) {}

    /**
     * @param  array<int, string>  $supportedCodecs
     * @return array<string, mixed>
     */
    public function build(
        string $videoId,
        int $videoDurationSeconds,
        string $viewerId,
        string $platform = 'android',
        string $engine = 'media_kit',
        array $supportedCodecs = [],
    ): array {
        $eligibleCampaigns = AdCampaign::eligibleAt()
            ->withinBudget()
            ->orderByDesc('priority')
            ->get()
            ->filter(function (AdCampaign $campaign) use ($viewerId): bool {
                $cap = $this->policies->resolveFrequencyCap($campaign->id);

                return ! $this->frequencyCaps->hasReachedCap($campaign->id, $viewerId, $cap['count']);
            })
            ->values();

        $topCampaignId = $eligibleCampaigns->first()?->id;
        $policy = $this->policies->resolve($videoId, $topCampaignId);

        $campaignIds = $eligibleCampaigns->pluck('id')->all();
        $placements = $campaignIds === []
            ? collect()
            : AdPlacement::active()
                ->whereIn('campaign_id', $campaignIds)
                ->with(['campaign', 'creative'])
                ->get()
                ->filter(fn (AdPlacement $p): bool => $p->creative !== null && $p->creative->is_active);

        $ads = [];
        $issuedPlacements = [];

        // 1. Linear slots (pre_roll, mid_roll, post_roll)
        $linearSlots = $this->buildLinearSlots($policy, $videoDurationSeconds);
        foreach ($linearSlots as $slot) {
            $pool = $placements->where('placement_type', $slot['type'])->values();
            $selected = $this->pickWeightedPlacement($pool);

            if ($selected === null) {
                continue;
            }

            $item = $this->formatAdItem($selected, $slot['trigger_at_seconds'], $policy, $viewerId);
            $ads[] = $item;
            $issuedPlacements[] = $this->toTokenEntry($item, $selected);
        }

        // 2. Non-linear / Overlay / Companion / Rewarded placements
        $nonLinearPools = $placements->whereIn('placement_type', [
            PlacementType::Overlay,
            PlacementType::Companion,
        ])->values();

        foreach ($nonLinearPools as $placement) {
            $format = $placement->creative->ad_format;
            if ($format === AdFormat::CornerLogo && ! $policy['logo_visible']) {
                continue;
            }

            $item = $this->formatAdItem($placement, $placement->trigger_at_seconds, $policy, $viewerId);
            $ads[] = $item;
            $issuedPlacements[] = $this->toTokenEntry($item, $placement);
        }

        $manifestId = 'man_'.Str::ulid();
        $manifestToken = $this->signManifestToken([
            'iss' => (string) config('video-ads.security.issuer', 'sponsorhub-video-ads'),
            'aud' => (string) config('video-ads.security.audience', 'sponsorhub-sdk'),
            'manifest_id' => $manifestId,
            'viewer_id' => $viewerId,
            'video_id' => $videoId,
            'issued_placements' => $issuedPlacements,
            'iat' => now()->timestamp,
            'exp' => now()->timestamp + (int) config('video-ads.security.manifest_ttl_seconds', 7200),
        ]);

        return [
            'manifest_id' => $manifestId,
            'manifest_token' => $manifestToken,
            'generated_at' => now()->toIso8601ZuluString(),
            'policy' => [
                'preroll_enabled' => $policy['preroll_enabled'],
                'postroll_enabled' => $policy['postroll_enabled'],
                'midroll_interval_seconds' => $policy['midroll_interval_seconds'],
                'midroll_timestamps' => $policy['midroll_timestamps'],
                'max_ads_per_video' => $policy['max_ads_per_video'],
                'skip_after_seconds' => $policy['skip_after_seconds'],
                'min_gap_seconds' => $policy['min_gap_seconds'],
                'banner_duration_seconds' => $policy['banner_duration_seconds'],
                'fullscreen_duration_seconds' => $policy['fullscreen_duration_seconds'],
                'logo_visible' => $policy['logo_visible'],
                'bottom_text_repeat_seconds' => $policy['bottom_text_repeat_seconds'],
            ],
            'ads' => $ads,
        ];
    }

    /**
     * @return array<string, mixed>|null
     */
    public function verifyManifestToken(string $token): ?array
    {
        $parts = explode('.', $token);
        if (count($parts) !== 3) {
            return null;
        }

        [$header, $payload, $signature] = $parts;
        $headerData = json_decode($this->base64UrlDecode($header), true);
        if (! is_array($headerData)
            || ($headerData['alg'] ?? null) !== 'HS256'
            || ($headerData['typ'] ?? null) !== 'JWT') {
            return null;
        }

        if (! hash_equals($this->sign("{$header}.{$payload}"), $signature)) {
            return null;
        }

        $decoded = json_decode($this->base64UrlDecode($payload), true);
        if (! is_array($decoded)) {
            return null;
        }

        $expectedIssuer = (string) config('video-ads.security.issuer', 'sponsorhub-video-ads');
        $expectedAudience = (string) config('video-ads.security.audience', 'sponsorhub-sdk');

        if (($decoded['iss'] ?? null) !== $expectedIssuer
            || ($decoded['aud'] ?? null) !== $expectedAudience) {
            return null;
        }

        if (! isset($decoded['exp'], $decoded['manifest_id'], $decoded['viewer_id'], $decoded['video_id'], $decoded['issued_placements'])) {
            return null;
        }

        if ((int) $decoded['exp'] <= now()->timestamp) {
            return null;
        }

        return $decoded;
    }

    /**
     * @param  array<string, mixed>  $policy
     * @return array<int, array{type: PlacementType, trigger_at_seconds: int}>
     */
    private function buildLinearSlots(array $policy, int $videoDurationSeconds): array
    {
        $maxAds = (int) $policy['max_ads_per_video'];
        if ($maxAds <= 0) {
            return [];
        }

        $minGap = max(0, (int) $policy['min_gap_seconds']);
        $slots = [];

        if ($policy['preroll_enabled']) {
            $slots[] = ['type' => PlacementType::PreRoll, 'trigger_at_seconds' => 0];
        }

        $midrollTimes = [];
        foreach ((array) ($policy['midroll_timestamps'] ?? []) as $ts) {
            $t = (int) $ts;
            if ($t > 0 && $t < $videoDurationSeconds) {
                $midrollTimes[] = $t;
            }
        }

        $interval = $policy['midroll_interval_seconds'];
        if ($interval !== null && (int) $interval > 0) {
            $step = (int) $interval;
            for ($t = $step; $t < $videoDurationSeconds; $t += $step) {
                $midrollTimes[] = $t;
            }
        }

        $midrollTimes = array_values(array_unique($midrollTimes));
        sort($midrollTimes);

        $lastAcceptedTime = $policy['preroll_enabled'] ? 0 : null;
        foreach ($midrollTimes as $t) {
            if ($lastAcceptedTime === null || ($t - $lastAcceptedTime) >= $minGap) {
                $slots[] = ['type' => PlacementType::MidRoll, 'trigger_at_seconds' => $t];
                $lastAcceptedTime = $t;
            }
        }

        if ($policy['postroll_enabled']) {
            while ($slots !== []) {
                $lastSlot = $slots[array_key_last($slots)];
                if ($lastSlot['type'] === PlacementType::MidRoll
                    && ($videoDurationSeconds - $lastSlot['trigger_at_seconds']) < $minGap) {
                    array_pop($slots);
                } else {
                    break;
                }
            }

            $slots[] = ['type' => PlacementType::PostRoll, 'trigger_at_seconds' => $videoDurationSeconds];
        }

        return array_slice($slots, 0, $maxAds);
    }

    private function pickWeightedPlacement(Collection $pool): ?AdPlacement
    {
        if ($pool->isEmpty()) {
            return null;
        }

        $totalWeight = (int) $pool->sum(fn (AdPlacement $p): int => max(1, (int) $p->weight));
        $roll = random_int(1, max(1, $totalWeight));
        $running = 0;

        foreach ($pool as $placement) {
            $running += max(1, (int) $placement->weight);
            if ($roll <= $running) {
                return $placement;
            }
        }

        return $pool->first();
    }

    /**
     * @param  array<string, mixed>  $policy
     * @return array<string, mixed>
     */
    private function formatAdItem(AdPlacement $placement, int $triggerAt, array $policy, string $viewerId): array
    {
        $creative = $placement->creative;
        $campaign = $placement->campaign;
        $mediaUrl = null;
        $fallbackMediaUrl = null;

        $rawMetadata = is_array($creative->metadata) ? $creative->metadata : [];

        if (! empty($creative->file_path)) {
            $mediaUrl = $this->mediaStream->generateSignedUrl($creative, 'primary', $viewerId);
        } elseif (is_string($rawMetadata['external_media_url'] ?? null) && $rawMetadata['external_media_url'] !== '') {
            $mediaUrl = $rawMetadata['external_media_url'];
        }

        if (! empty($creative->fallback_file_path)) {
            $fallbackMediaUrl = $this->mediaStream->generateSignedUrl($creative, 'fallback', $viewerId);
        } elseif (is_string($rawMetadata['external_fallback_media_url'] ?? null) && $rawMetadata['external_fallback_media_url'] !== '') {
            $fallbackMediaUrl = $rawMetadata['external_fallback_media_url'];
        }

        $bottomMediaUrl = null;
        if ($creative->ad_format === AdFormat::LShape) {
            if (is_string($rawMetadata['bottom_file_path'] ?? null) && $rawMetadata['bottom_file_path'] !== '') {
                $bottomMediaUrl = $this->mediaStream->generateSignedUrl($creative, 'bottom', $viewerId);
            } elseif (is_string($rawMetadata['external_bottom_media_url'] ?? null) && $rawMetadata['external_bottom_media_url'] !== '') {
                $bottomMediaUrl = $rawMetadata['external_bottom_media_url'];
            }
        }

        $publicMetadata = $rawMetadata;
        unset($publicMetadata['bottom_file_path'], $publicMetadata['external_media_url'], $publicMetadata['external_fallback_media_url'], $publicMetadata['external_bottom_media_url']);
        if ($bottomMediaUrl !== null) {
            $publicMetadata['bottom_media_url'] = $bottomMediaUrl;
        }

        $slotId = 'slot_'.bin2hex(random_bytes(16));
        $rewardOpportunityId = $creative->ad_format === AdFormat::Rewarded
            ? 'rew_'.Str::ulid()
            : null;

        return [
            'slot_id' => $slotId,
            'placement_id' => $placement->id,
            'campaign_uuid' => $campaign->uuid,
            'creative_uuid' => $creative->uuid,
            'ad_format' => $creative->ad_format->value,
            'creative_type' => $creative->creative_type->value,
            'media_url' => $mediaUrl,
            'mime_type' => $creative->mime_type,
            'fallback_media_url' => $fallbackMediaUrl,
            'fallback_mime_type' => $creative->fallback_mime_type,
            'bottom_media_url' => $bottomMediaUrl,
            'html_content' => $creative->html_content,
            'ticker_text' => $creative->ticker_text,
            'duration_seconds' => $creative->duration_seconds,
            'skip_after_seconds' => $creative->ad_format === AdFormat::Rewarded ? 0 : $policy['skip_after_seconds'],
            'click_url' => $creative->click_url,
            'trigger_at_seconds' => $triggerAt,
            'reward_opportunity_id' => $rewardOpportunityId,
            'metadata' => $publicMetadata !== [] ? $publicMetadata : (object) [],
        ];
    }

    /**
     * @param  array<string, mixed>  $item
     * @return array<string, mixed>
     */
    private function toTokenEntry(array $item, AdPlacement $placement): array
    {
        return [
            'slot_id' => $item['slot_id'],
            'placement_id' => $placement->id,
            'campaign_id' => $placement->campaign_id,
            'creative_id' => $placement->creative_id,
            'campaign_uuid' => $item['campaign_uuid'],
            'creative_uuid' => $item['creative_uuid'],
            'ad_format' => $item['ad_format'],
            'trigger_at_seconds' => $item['trigger_at_seconds'],
            'duration_seconds' => (int) ($placement->creative->duration_seconds ?? 0),
            'reward_opportunity_id' => $item['reward_opportunity_id'],
        ];
    }

    /**
     * @param  array<string, mixed>  $claims
     */
    private function signManifestToken(array $claims): string
    {
        $header = $this->base64UrlEncode(json_encode(['alg' => 'HS256', 'typ' => 'JWT'], JSON_THROW_ON_ERROR));
        $payload = $this->base64UrlEncode(json_encode($claims, JSON_THROW_ON_ERROR));
        $sig = $this->sign("{$header}.{$payload}");

        return "{$header}.{$payload}.{$sig}";
    }

    private function sign(string $data): string
    {
        $secret = (string) config('video-ads.security.server_secret');
        if ($secret === '') {
            throw new RuntimeException('VIDEO_ADS_SERVER_SECRET (or APP_KEY) must be configured.');
        }

        return $this->base64UrlEncode(hash_hmac('sha256', $data, $secret, true));
    }

    private function base64UrlEncode(string $data): string
    {
        return rtrim(strtr(base64_encode($data), '+/', '-_'), '=');
    }

    private function base64UrlDecode(string $data): string
    {
        $padded = str_pad(strtr($data, '-_', '+/'), strlen($data) % 4 === 0 ? strlen($data) : strlen($data) + 4 - (strlen($data) % 4), '=');

        return (string) base64_decode($padded, true);
    }
}
