<?php

namespace SponsorHub\VideoAds\Http\Controllers\Sdk;

use Illuminate\Http\Request;
use Illuminate\Routing\Controller;
use SponsorHub\VideoAds\Models\AdCreative;
use SponsorHub\VideoAds\Services\MediaStreamService;
use Symfony\Component\HttpFoundation\Response;

class MediaController extends Controller
{
    public function __construct(
        private readonly MediaStreamService $mediaStream,
    ) {}

    public function show(Request $request, string $creativeUuid): Response
    {
        $variant = (string) $request->query('variant', 'primary');
        $expires = (int) $request->query('expires', 0);
        $vh = (string) $request->query('vh', '');
        $sig = (string) $request->query('sig', '');

        if ($sig === '' || ! $this->mediaStream->verifySignedUrl($creativeUuid, $variant, $expires, $vh, $sig)) {
            return response()->json([
                'success' => false,
                'error' => [
                    'code' => 'INVALID_MEDIA_SIGNATURE',
                    'message' => 'Signed media URL is invalid or expired.',
                ],
            ], 403);
        }

        $creative = AdCreative::where('uuid', $creativeUuid)->first();
        if ($creative === null) {
            return response()->json([
                'success' => false,
                'error' => [
                    'code' => 'CREATIVE_NOT_FOUND',
                    'message' => 'Creative not found.',
                ],
            ], 404);
        }

        return $this->mediaStream->stream($request, $creative, $variant);
    }
}
