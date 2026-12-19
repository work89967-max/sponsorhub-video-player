<?php

namespace SponsorHub\VideoAds\Services;

/**
 * Evaluates optional campaign/placement targeting rules against playback request context.
 *
 * Backward-compatible: empty or omitted targeting rules match all requests.
 */
class TargetingEvaluator
{
    /**
     * @param  array<string, mixed>  $rules
     * @param  array<string, mixed>  $context
     */
    public function matches(array $rules, array $context): bool
    {
        if ($rules === []) {
            return true;
        }

        $listChecks = [
            'countries' => 'country',
            'regions' => 'region',
            'platforms' => 'platform',
            'devices' => 'device',
            'os' => 'os',
            'browsers' => 'browser',
            'video_categories' => 'video_category',
            'languages' => 'language',
            'publishers' => 'publisher_id',
        ];

        foreach ($listChecks as $ruleKey => $contextKey) {
            $allowed = $rules[$ruleKey] ?? null;
            if (! is_array($allowed) || $allowed === []) {
                continue;
            }

            $actual = $context[$contextKey] ?? null;
            if (! is_string($actual) || $actual === '') {
                return false;
            }

            $normalizedAllowed = array_map(
                static fn ($v): string => strtolower(trim((string) $v)),
                $allowed
            );

            if (! in_array(strtolower(trim($actual)), $normalizedAllowed, true)) {
                return false;
            }
        }

        if (isset($rules['require_consent']) && $rules['require_consent'] === true) {
            if (($context['consent_granted'] ?? false) !== true) {
                return false;
            }
        }

        return true;
    }
}
