<?php

namespace SponsorHub\VideoAds\Services;

use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;
use RuntimeException;
use SponsorHub\VideoAds\Models\AdCreative;
use Symfony\Component\HttpFoundation\Response;

class MediaStreamService
{
    private const CHUNK_SIZE = 65536; // 64 KB

    public function generateSignedUrl(
        AdCreative $creative,
        string $variant = 'primary',
        ?string $viewerId = null,
        ?int $ttlSeconds = null,
    ): string {
        $ttl = $ttlSeconds ?? (int) config('video-ads.storage.signed_url_ttl_seconds', 7200);
        $expires = now()->timestamp + $ttl;
        $vh = $viewerId !== null ? hash('sha256', $viewerId) : '';
        $sig = $this->computeSignature($creative->uuid, $variant, $expires, $vh);

        $query = array_filter([
            'variant' => $variant,
            'expires' => $expires,
            'vh' => $vh !== '' ? $vh : null,
            'sig' => $sig,
        ], static fn ($v) => $v !== null);

        return url("/api/v1/ads/media/{$creative->uuid}").'?'.http_build_query($query);
    }

    public function verifySignedUrl(
        string $creativeUuid,
        string $variant,
        int $expires,
        string $vh,
        string $signature,
    ): bool {
        if ($expires <= now()->timestamp) {
            return false;
        }

        if (! in_array($variant, ['primary', 'fallback', 'bottom'], true)) {
            return false;
        }

        $expected = $this->computeSignature($creativeUuid, $variant, $expires, $vh);

        return hash_equals($expected, $signature);
    }

    public function stream(Request $request, AdCreative $creative, string $variant = 'primary'): Response
    {
        $diskName = (string) config('video-ads.storage.disk', 'video_ads_local');
        $disk = Storage::disk($diskName);

        $metadata = is_array($creative->metadata) ? $creative->metadata : [];
        if ($variant === 'bottom') {
            $rawPath = is_string($metadata['bottom_file_path'] ?? null) ? $metadata['bottom_file_path'] : null;
            $mimeType = is_string($metadata['bottom_mime_type'] ?? null) ? $metadata['bottom_mime_type'] : 'image/png';
        } elseif ($variant === 'fallback') {
            $rawPath = $creative->fallback_file_path;
            $mimeType = $creative->fallback_mime_type ?? 'video/mp4';
        } else {
            $rawPath = $creative->file_path;
            $mimeType = $creative->mime_type ?? 'application/octet-stream';
        }

        $path = $this->sanitizeAndValidatePath($rawPath, $diskName);
        if ($path === null) {
            return response()->json([
                'success' => false,
                'error' => [
                    'code' => 'INVALID_MEDIA_PATH',
                    'message' => 'Media asset path is invalid or outside storage root.',
                ],
            ], 403);
        }

        if (! $disk->exists($path)) {
            return response()->json([
                'success' => false,
                'error' => [
                    'code' => 'MEDIA_NOT_FOUND',
                    'message' => 'Requested media asset does not exist.',
                ],
            ], 404);
        }

        $size = (int) $disk->size($path);
        $lastModified = (int) $disk->lastModified($path);
        $etag = '"'.md5("{$path}:{$size}:{$lastModified}").'"';

        $baseHeaders = [
            'Content-Type' => $mimeType === 'text/html' ? 'text/html; charset=utf-8' : $mimeType,
            'Accept-Ranges' => 'bytes',
            'Cache-Control' => 'private, max-age=3600',
            'ETag' => $etag,
            'X-Content-Type-Options' => 'nosniff',
        ];

        if ($mimeType === 'text/html') {
            $baseHeaders['Content-Security-Policy'] = "default-src 'self' data: https:; object-src 'none'; frame-ancestors 'none';";
        }

        $driver = (string) config('video-ads.storage.streaming_driver', 'php');
        if ($driver === 'nginx') {
            $prefix = rtrim((string) config('video-ads.storage.nginx_internal_prefix', '/_internal_ads'), '/');

            return response('', 200, array_merge($baseHeaders, [
                'X-Accel-Redirect' => "{$prefix}/{$path}",
                'Content-Length' => (string) $size,
            ]));
        }

        if ($driver === 'apache') {
            return response('', 200, array_merge($baseHeaders, [
                'X-Sendfile' => $disk->path($path),
                'Content-Length' => (string) $size,
            ]));
        }

        $rangeHeader = $request->header('Range');
        $start = 0;
        $end = $size > 0 ? $size - 1 : 0;
        $status = 200;

        if ($rangeHeader !== null && $rangeHeader !== '') {
            $parsed = $this->parseRangeHeader($rangeHeader, $size);
            if ($parsed === null) {
                return response('', 416, array_merge($baseHeaders, [
                    'Content-Range' => "bytes */{$size}",
                ]));
            }

            [$start, $end] = $parsed;
            $status = 206;
            $baseHeaders['Content-Range'] = "bytes {$start}-{$end}/{$size}";
        }

        $length = $size === 0 ? 0 : ($end - $start + 1);
        $baseHeaders['Content-Length'] = (string) $length;

        return response()->stream(function () use ($disk, $path, $start, $length): void {
            if ($length === 0) {
                return;
            }

            $stream = $disk->readStream($path);
            if ($stream === null) {
                return;
            }

            try {
                if ($start > 0) {
                    fseek($stream, $start);
                }

                $remaining = $length;
                while ($remaining > 0 && ! feof($stream)) {
                    $readSize = min(self::CHUNK_SIZE, $remaining);
                    $chunk = fread($stream, $readSize);
                    if ($chunk === false || $chunk === '') {
                        break;
                    }
                    echo $chunk;
                    $remaining -= strlen($chunk);
                    if (ob_get_level() > 0) {
                        ob_flush();
                    }
                    flush();
                }
            } finally {
                fclose($stream);
            }
        }, $status, $baseHeaders);
    }

    public function sanitizeAndValidatePath(?string $rawPath, string $diskName): ?string
    {
        if ($rawPath === null || $rawPath === '') {
            return null;
        }

        if (str_contains($rawPath, "\0")) {
            return null;
        }

        if (str_starts_with($rawPath, '/') || str_starts_with($rawPath, '\\') || preg_match('/^[a-zA-Z]:/', $rawPath)) {
            return null;
        }

        $segments = preg_split('/[\/\\\\]+/', $rawPath);
        if ($segments === false) {
            return null;
        }

        $normalizedSegments = [];
        foreach ($segments as $segment) {
            if ($segment === '' || $segment === '.') {
                continue;
            }
            if ($segment === '..') {
                return null;
            }
            $normalizedSegments[] = $segment;
        }

        if ($normalizedSegments === []) {
            return null;
        }

        $normalized = implode('/', $normalizedSegments);

        // Verify resolved real path stays strictly inside the local storage root when present
        $disk = Storage::disk($diskName);
        $rootRealPath = realpath($disk->path(''));
        if ($rootRealPath !== false) {
            $candidatePath = $disk->path($normalized);
            $candidateRealPath = realpath($candidatePath);
            if ($candidateRealPath !== false) {
                $prefix = rtrim($rootRealPath, DIRECTORY_SEPARATOR).DIRECTORY_SEPARATOR;
                if (! str_starts_with($candidateRealPath, $prefix)) {
                    return null;
                }
            }
        }

        return $normalized;
    }

    /**
     * @return array{0: int, 1: int}|null
     */
    private function parseRangeHeader(string $header, int $size): ?array
    {
        if ($size <= 0 || ! preg_match('/^bytes=(\d*)-(\d*)$/i', trim($header), $matches)) {
            return null;
        }

        $rawStart = $matches[1];
        $rawEnd = $matches[2];

        if ($rawStart === '' && $rawEnd === '') {
            return null;
        }

        if ($rawStart === '') {
            $suffixLength = (int) $rawEnd;
            if ($suffixLength <= 0) {
                return null;
            }
            $start = max(0, $size - $suffixLength);
            $end = $size - 1;

            return [$start, $end];
        }

        $start = (int) $rawStart;
        $end = $rawEnd === '' ? $size - 1 : (int) $rawEnd;

        if ($start >= $size || $end < $start) {
            return null;
        }

        $end = min($end, $size - 1);

        return [$start, $end];
    }

    private function computeSignature(string $creativeUuid, string $variant, int $expires, string $vh): string
    {
        $secret = (string) config('video-ads.security.server_secret');
        if ($secret === '') {
            throw new RuntimeException('VIDEO_ADS_SERVER_SECRET (or APP_KEY) must be configured.');
        }

        return hash_hmac('sha256', "{$creativeUuid}|{$variant}|{$expires}|{$vh}", $secret);
    }
}
