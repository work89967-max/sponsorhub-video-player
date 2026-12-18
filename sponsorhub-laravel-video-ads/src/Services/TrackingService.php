<?php

namespace SponsorHub\VideoAds\Services;

use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use RuntimeException;
use SponsorHub\VideoAds\Enums\EventType;
use SponsorHub\VideoAds\Models\AdTrackingEvent;
use SponsorHub\VideoAds\Models\ApiClient;

class TrackingService
{
    public function __construct(
        private readonly ManifestBuilderService $manifests,
        private readonly FrequencyCapService $frequencyCaps,
        private readonly PolicyResolverService $policies,
    ) {}

    /**
     * @param  array<string, mixed>  $sessionClaims
     * @param  array<int, array<string, mixed>>  $events
     * @return array{accepted: int, duplicates_ignored: int, rejected: int}
     */
    public function processBatch(
        string $manifestToken,
        array $events,
        array $sessionClaims,
        ?string $ipAddress = null,
        ?string $userAgent = null,
    ): array {
        $manifest = $this->manifests->verifyManifestToken($manifestToken);
        if ($manifest === null || ($manifest['viewer_id'] ?? null) !== ($sessionClaims['viewer_id'] ?? null)) {
            return [
                'accepted' => 0,
                'duplicates_ignored' => 0,
                'rejected' => count($events),
            ];
        }

        $client = ApiClient::where('client_id', (string) $sessionClaims['client_id'])->first();
        if ($client === null) {
            return [
                'accepted' => 0,
                'duplicates_ignored' => 0,
                'rejected' => count($events),
            ];
        }

        $issuedBySlot = [];
        foreach ((array) $manifest['issued_placements'] as $entry) {
            if (isset($entry['slot_id'])) {
                $issuedBySlot[(string) $entry['slot_id']] = $entry;
            }
        }

        $viewerId = (string) $sessionClaims['viewer_id'];
        $manifestId = (string) $manifest['manifest_id'];
        $secret = (string) config('video-ads.security.server_secret', '');
        $ipHash = $ipAddress !== null ? hash_hmac('sha256', $ipAddress, $secret) : null;
        $uaHash = $userAgent !== null ? hash_hmac('sha256', $userAgent, $secret) : null;

        $accepted = 0;
        $duplicatesIgnored = 0;
        $rejected = 0;

        foreach ($events as $event) {
            $result = $this->processSingleEvent(
                event: $event,
                issuedBySlot: $issuedBySlot,
                manifestId: $manifestId,
                expectedVideoId: (string) $manifest['video_id'],
                viewerId: $viewerId,
                apiClientId: $client->id,
                ipHash: $ipHash,
                uaHash: $uaHash,
            );

            match ($result) {
                'accepted' => $accepted++,
                'duplicate' => $duplicatesIgnored++,
                default => $rejected++,
            };
        }

        return [
            'accepted' => $accepted,
            'duplicates_ignored' => $duplicatesIgnored,
            'rejected' => $rejected,
        ];
    }

    /**
     * @param  array<string, mixed>  $event
     * @param  array<string, array<string, mixed>>  $issuedBySlot
     */
    private function processSingleEvent(
        array $event,
        array $issuedBySlot,
        string $manifestId,
        string $expectedVideoId,
        string $viewerId,
        int $apiClientId,
        ?string $ipHash,
        ?string $uaHash,
    ): string {
        $slotId = (string) ($event['slot_id'] ?? '');
        $issued = $slotId !== '' ? ($issuedBySlot[$slotId] ?? null) : null;

        if ($issued === null
            || (int) ($event['placement_id'] ?? 0) !== (int) $issued['placement_id']
            || ($event['creative_uuid'] ?? null) !== $issued['creative_uuid']
            || ($event['campaign_uuid'] ?? null) !== $issued['campaign_uuid']
            || ($event['video_id'] ?? null) !== $expectedVideoId) {
            return 'rejected';
        }

        $eventUuid = (string) ($event['event_uuid'] ?? '');
        $eventType = EventType::tryFrom((string) ($event['event_type'] ?? ''));
        if ($eventUuid === '' || $eventType === null) {
            return 'rejected';
        }

        try {
            return DB::transaction(function () use (
                $event,
                $eventUuid,
                $eventType,
                $slotId,
                $issued,
                $manifestId,
                $expectedVideoId,
                $viewerId,
                $apiClientId,
                $ipHash,
                $uaHash,
            ): string {
                if (DB::table('sh_ads_tracking_events')->where('event_uuid', $eventUuid)->exists()) {
                    return 'duplicate';
                }

                $now = now();
                $campaignId = (int) $issued['campaign_id'];
                $creativeId = (int) $issued['creative_id'];
                $placementId = (int) $issued['placement_id'];
                $durationSeconds = (int) ($issued['duration_seconds'] ?? 0);
                $position = (int) ($event['playback_position_seconds'] ?? 0);
                $dedupeKey = null;

                if (in_array($eventType, [EventType::Impression, EventType::Click, EventType::Complete], true)) {
                    $dedupeKey = $this->makeSlotDedupeKey($manifestId, $slotId, $eventType);
                }

                if (in_array($eventType, [EventType::Click, EventType::Complete], true)) {
                    $impression = $this->findLockedSlotImpression($manifestId, $slotId, $placementId, $viewerId);
                    if ($impression === null) {
                        return 'rejected';
                    }
                }

                if ($eventType === EventType::Progress) {
                    $rewardOppId = $issued['reward_opportunity_id'] ?? null;
                    if ($rewardOppId === null || ($event['reward_opportunity_id'] ?? null) !== $rewardOppId) {
                        return 'rejected';
                    }

                    if (! $this->validateProgressEvent($manifestId, $slotId, $placementId, $creativeId, $viewerId, $position, $durationSeconds, $now)) {
                        return 'rejected';
                    }
                }

                if ($eventType === EventType::RewardGranted) {
                    $rewardOppId = $issued['reward_opportunity_id'] ?? null;
                    if ($rewardOppId === null || ($event['reward_opportunity_id'] ?? null) !== $rewardOppId) {
                        return 'rejected';
                    }

                    if (! $this->validateRewardEligibility($manifestId, $slotId, $placementId, $creativeId, $viewerId, $durationSeconds, $now)) {
                        return 'rejected';
                    }

                    $dedupeKey = AdTrackingEvent::makeRewardDedupeKey((string) $rewardOppId, $viewerId);
                }

                if ($dedupeKey !== null && DB::table('sh_ads_tracking_events')->where('dedupe_key', $dedupeKey)->exists()) {
                    return 'rejected';
                }

                $metadata = is_array($event['metadata'] ?? null) ? $event['metadata'] : [];
                $metadata['_slot_id'] = $slotId;

                $occurredAt = isset($event['occurred_at']) ? Carbon::parse((string) $event['occurred_at']) : null;

                $inserted = DB::table('sh_ads_tracking_events')->insertOrIgnore([
                    'event_uuid' => $eventUuid,
                    'dedupe_key' => $dedupeKey,
                    'manifest_id' => $manifestId,
                    'placement_id' => $placementId,
                    'campaign_id' => $campaignId,
                    'creative_id' => $creativeId,
                    'api_client_id' => $apiClientId,
                    'viewer_id' => $viewerId,
                    'video_id' => $expectedVideoId,
                    'event_type' => $eventType->value,
                    'playback_position_seconds' => $position,
                    'ip_hash' => $ipHash,
                    'user_agent_hash' => $uaHash,
                    'metadata' => json_encode($metadata, JSON_THROW_ON_ERROR),
                    'occurred_at' => $occurredAt,
                    'created_at' => $now,
                    'updated_at' => $now,
                ]);

                if ($inserted === 0) {
                    return $dedupeKey !== null ? 'rejected' : 'duplicate';
                }

                if ($eventType === EventType::Impression) {
                    $cap = $this->policies->resolveFrequencyCap($campaignId);

                    if ($this->frequencyCaps->recordImpression($campaignId, $viewerId, $cap['window_hours'], $cap['count']) === null) {
                        throw new RuntimeException('FREQUENCY_CAP_REACHED');
                    }

                    if (! $this->frequencyCaps->incrementCampaignBudget($campaignId)) {
                        throw new RuntimeException('BUDGET_EXHAUSTED');
                    }
                }

                return 'accepted';
            });
        } catch (RuntimeException $e) {
            if (in_array($e->getMessage(), ['FREQUENCY_CAP_REACHED', 'BUDGET_EXHAUSTED'], true)) {
                return 'rejected';
            }

            throw $e;
        }
    }

    private function makeSlotDedupeKey(string $manifestId, string $slotId, EventType $eventType): string
    {
        return hash('sha256', "{$manifestId}:{$slotId}:{$eventType->value}");
    }

    private function findLockedSlotImpression(string $manifestId, string $slotId, int $placementId, string $viewerId): ?object
    {
        return DB::table('sh_ads_tracking_events')
            ->where('dedupe_key', $this->makeSlotDedupeKey($manifestId, $slotId, EventType::Impression))
            ->where('manifest_id', $manifestId)
            ->where('placement_id', $placementId)
            ->where('viewer_id', $viewerId)
            ->lockForUpdate()
            ->first();
    }

    private function validateProgressEvent(
        string $manifestId,
        string $slotId,
        int $placementId,
        int $creativeId,
        string $viewerId,
        int $newPosition,
        int $durationSeconds,
        Carbon $now,
    ): bool {
        if ($durationSeconds < 1 || $newPosition <= 0 || $newPosition > $durationSeconds + 2) {
            return false;
        }

        $impression = $this->findLockedSlotImpression($manifestId, $slotId, $placementId, $viewerId);
        if ($impression === null) {
            return false;
        }

        $lastProgress = DB::table('sh_ads_tracking_events')
            ->where('manifest_id', $manifestId)
            ->where('placement_id', $placementId)
            ->where('creative_id', $creativeId)
            ->where('viewer_id', $viewerId)
            ->where('event_type', EventType::Progress->value)
            ->orderByDesc('id')
            ->first();

        $lastPosition = $lastProgress !== null ? (int) $lastProgress->playback_position_seconds : 0;
        $lastServerAt = $lastProgress !== null
            ? Carbon::parse($lastProgress->created_at)
            : Carbon::parse($impression->created_at);

        if ($newPosition <= $lastPosition) {
            return false;
        }

        $tolerance = (int) config('video-ads.security.progress_jitter_tolerance_seconds', 2);
        $serverElapsed = max(0, $now->timestamp - $lastServerAt->timestamp);

        return ($newPosition - $lastPosition) <= ($serverElapsed + $tolerance);
    }

    private function validateRewardEligibility(
        string $manifestId,
        string $slotId,
        int $placementId,
        int $creativeId,
        string $viewerId,
        int $durationSeconds,
        Carbon $now,
    ): bool {
        if ($durationSeconds < 1) {
            return false;
        }

        $impression = $this->findLockedSlotImpression($manifestId, $slotId, $placementId, $viewerId);
        if ($impression === null) {
            return false;
        }

        $requiredSeconds = max(1, $durationSeconds - 1);
        $serverElapsed = max(0, $now->timestamp - Carbon::parse($impression->created_at)->timestamp);

        if ($serverElapsed < $requiredSeconds) {
            return false;
        }

        $maxProgress = DB::table('sh_ads_tracking_events')
            ->where('manifest_id', $manifestId)
            ->where('placement_id', $placementId)
            ->where('creative_id', $creativeId)
            ->where('viewer_id', $viewerId)
            ->where('event_type', EventType::Progress->value)
            ->max('playback_position_seconds');

        return $maxProgress !== null && (int) $maxProgress >= $requiredSeconds;
    }
}
