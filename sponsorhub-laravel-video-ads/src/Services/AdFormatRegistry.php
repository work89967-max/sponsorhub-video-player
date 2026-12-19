<?php

namespace SponsorHub\VideoAds\Services;

use InvalidArgumentException;

/**
 * Extensible advertisement format registry.
 *
 * Preserves all 10 core SponsorHub formats and allows host applications to register
 * additional video, overlay, display, audio, interactive, and rewarded formats
 * without modifying package internals.
 */
class AdFormatRegistry
{
    /** @var array<string, array<string, mixed>> */
    private array $formats = [];

    public function __construct()
    {
        $this->registerDefaults();
    }

    /**
     * @param  array<string, mixed>  $definition
     */
    public function register(string $key, array $definition): void
    {
        $normalized = strtolower(trim($key));
        if ($normalized === '') {
            throw new InvalidArgumentException('Ad format key cannot be empty.');
        }

        $this->formats[$normalized] = array_merge([
            'key' => $normalized,
            'category' => 'custom',
            'linear' => false,
            'skippable' => true,
            'supported_creative_types' => ['image', 'html'],
        ], $definition, ['key' => $normalized]);
    }

    public function has(string $key): bool
    {
        return isset($this->formats[strtolower(trim($key))]);
    }

    /**
     * @return array<string, mixed>|null
     */
    public function get(string $key): ?array
    {
        return $this->formats[strtolower(trim($key))] ?? null;
    }

    /**
     * @return array<string, array<string, mixed>>
     */
    public function all(): array
    {
        return $this->formats;
    }

    /**
     * @return list<string>
     */
    public function keys(): array
    {
        return array_keys($this->formats);
    }

    private function registerDefaults(): void
    {
        // Core 10 SponsorHub formats
        $this->register('pre_roll', ['category' => 'video', 'linear' => true, 'skippable' => true, 'supported_creative_types' => ['video']]);
        $this->register('mid_roll', ['category' => 'video', 'linear' => true, 'skippable' => true, 'supported_creative_types' => ['video']]);
        $this->register('post_roll', ['category' => 'video', 'linear' => true, 'skippable' => true, 'supported_creative_types' => ['video']]);
        $this->register('l_shape', ['category' => 'overlay', 'linear' => false, 'skippable' => true, 'supported_creative_types' => ['image', 'html']]);
        $this->register('fullscreen', ['category' => 'video', 'linear' => true, 'skippable' => true, 'supported_creative_types' => ['video', 'image', 'html']]);
        $this->register('corner_logo', ['category' => 'overlay', 'linear' => false, 'skippable' => false, 'supported_creative_types' => ['image']]);
        $this->register('bottom_ticker', ['category' => 'overlay', 'linear' => false, 'skippable' => false, 'supported_creative_types' => ['text', 'html']]);
        $this->register('overlay_banner', ['category' => 'overlay', 'linear' => false, 'skippable' => true, 'supported_creative_types' => ['image', 'html']]);
        $this->register('companion', ['category' => 'display', 'linear' => false, 'skippable' => false, 'supported_creative_types' => ['image', 'html']]);
        $this->register('rewarded', ['category' => 'rewarded', 'linear' => true, 'skippable' => false, 'supported_creative_types' => ['video', 'image', 'html']]);

        // Extended universal platform formats
        $this->register('skippable_video', ['category' => 'video', 'linear' => true, 'skippable' => true, 'supported_creative_types' => ['video']]);
        $this->register('non_skippable_video', ['category' => 'video', 'linear' => true, 'skippable' => false, 'supported_creative_types' => ['video']]);
        $this->register('bumper', ['category' => 'video', 'linear' => true, 'skippable' => false, 'supported_creative_types' => ['video']]);
        $this->register('pause_ad', ['category' => 'overlay', 'linear' => false, 'skippable' => true, 'supported_creative_types' => ['image', 'html']]);
        $this->register('end_card', ['category' => 'display', 'linear' => false, 'skippable' => true, 'supported_creative_types' => ['image', 'html']]);
        $this->register('qr_code', ['category' => 'interactive', 'linear' => false, 'skippable' => true, 'supported_creative_types' => ['image', 'html']]);
        $this->register('product_card', ['category' => 'interactive', 'linear' => false, 'skippable' => true, 'supported_creative_types' => ['image', 'html']]);
        $this->register('audio_preroll', ['category' => 'audio', 'linear' => true, 'skippable' => true, 'supported_creative_types' => ['audio']]);
        $this->register('audio_midroll', ['category' => 'audio', 'linear' => true, 'skippable' => true, 'supported_creative_types' => ['audio']]);
        $this->register('audio_postroll', ['category' => 'audio', 'linear' => true, 'skippable' => true, 'supported_creative_types' => ['audio']]);
        $this->register('ad_pod', ['category' => 'video', 'linear' => true, 'skippable' => true, 'supported_creative_types' => ['video']]);
        $this->register('interactive_poll', ['category' => 'interactive', 'linear' => false, 'skippable' => true, 'supported_creative_types' => ['html']]);
    }
}
