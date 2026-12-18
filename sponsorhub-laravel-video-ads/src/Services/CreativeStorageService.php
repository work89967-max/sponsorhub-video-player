<?php

namespace SponsorHub\VideoAds\Services;

use finfo;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use InvalidArgumentException;
use SponsorHub\VideoAds\Enums\CreativeType;

class CreativeStorageService
{
    private const ALLOWED_MIMES = [
        'video' => ['video/webm', 'video/mp4'],
        'image' => ['image/png', 'image/jpeg', 'image/webp', 'image/gif'],
        'html' => ['text/html', 'text/plain'],
    ];

    /**
     * Validate magic bytes and size, then store the uploaded file on the configured local disk.
     *
     * @return array{file_path: string, mime_type: string, file_size_bytes: int}
     */
    public function store(UploadedFile $file, CreativeType $creativeType): array
    {
        $typeKey = $creativeType->value;
        if (! isset(self::ALLOWED_MIMES[$typeKey])) {
            throw new InvalidArgumentException("Creative type [{$typeKey}] does not accept file uploads.");
        }

        $maxBytes = (int) config("video-ads.storage.max_upload_bytes.{$typeKey}", 52428800);
        $size = (int) $file->getSize();
        if ($size <= 0 || $size > $maxBytes) {
            throw new InvalidArgumentException("Uploaded file exceeds maximum allowed size ({$maxBytes} bytes).");
        }

        $detectedMime = $this->detectMagicMime($file->getRealPath());
        if (! in_array($detectedMime, self::ALLOWED_MIMES[$typeKey], true)) {
            throw new InvalidArgumentException("Invalid file content MIME type [{$detectedMime}] for [{$typeKey}].");
        }

        // Normalize text/plain HTML detection when file starts with HTML markup
        $storedMime = ($typeKey === 'html' && $detectedMime === 'text/plain') ? 'text/html' : $detectedMime;
        $extension = $this->extensionForMime($storedMime);
        $filename = Str::uuid().'.'.$extension;
        $diskName = (string) config('video-ads.storage.disk', 'video_ads_local');

        $storedPath = Storage::disk($diskName)->putFileAs($typeKey, $file, $filename);
        if ($storedPath === false) {
            throw new InvalidArgumentException('Failed to store uploaded creative file.');
        }

        return [
            'file_path' => $storedPath,
            'mime_type' => $storedMime,
            'file_size_bytes' => $size,
        ];
    }

    public function delete(?string $path): void
    {
        if (empty($path)) {
            return;
        }

        $diskName = (string) config('video-ads.storage.disk', 'video_ads_local');
        Storage::disk($diskName)->delete($path);
    }

    private function detectMagicMime(string $realPath): string
    {
        $finfo = new finfo(FILEINFO_MIME_TYPE);
        $mime = $finfo->file($realPath);

        return is_string($mime) ? $mime : 'application/octet-stream';
    }

    private function extensionForMime(string $mime): string
    {
        return match ($mime) {
            'video/webm' => 'webm',
            'video/mp4' => 'mp4',
            'image/png' => 'png',
            'image/jpeg' => 'jpg',
            'image/webp' => 'webp',
            'image/gif' => 'gif',
            'text/html' => 'html',
            default => 'bin',
        };
    }
}
