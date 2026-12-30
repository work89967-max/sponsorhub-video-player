# SwiftVideo Player
## Installation, Integration & Advertisement API Documentation

**Packages**
- Laravel: `sponsorhub/laravel-video-ads`
- Flutter: `sponsorhub_video_player`

---

# Table of Contents

1. System Overview
2. Laravel Package Installation
3. Flutter Package Installation
4. Web Player Integration
5. Flutter Player Integration
6. Admin API Authentication
7. Admin API Endpoints
8. Advertisement Campaign Creation
9. Advertisement Creative Creation
10. Placement Configuration
11. Advertisement Policy Configuration
12. SDK API Endpoints
13. Complete Advertisement Workflow
14. Security Guidelines

---

# 1. System Overview

SwiftVideo Player একটি Video Player এবং Advertisement Delivery System।

এখানে দুটি প্রধান অংশ রয়েছে:

**Laravel Backend**
- Advertisement management
- Campaign management
- Creative management
- Placement management
- Advertisement policy
- Media delivery
- Analytics and event tracking

**Flutter & Web Player**
- Video playback
- Pre-roll advertisements
- Mid-roll advertisements
- Post-roll advertisements
- L-Shape advertisements
- Fullscreen advertisements
- Corner Logo
- Bottom Ticker
- Overlay Banner
- Companion advertisements
- Rewarded advertisements

---

# 2. Laravel Package Installation

### Step 1: Install Package

```bash
composer require sponsorhub/laravel-video-ads
```

### Step 2: Publish Configuration

```bash
php artisan vendor:publish --tag=video-ads-config
```

### Step 3: Run Database Migration

```bash
php artisan migrate
```

### Step 4: Configure Environment

Laravel project-এর `.env` ফাইলে নিচের configuration যোগ করো:

```env
VIDEO_ADS_ADMIN_API_KEY=your_strong_secret_key_here
```

**Authentication Note:**

আগের User-based Authentication (`AdAuthorizationContract`) আগের মতোই কাজ করবে।

`VIDEO_ADS_ADMIN_API_KEY` ব্যবহার করলে বাইরের Server, Postman অথবা Dashboard থেকে `X-API-Key` Header দিয়ে Admin API ব্যবহার করা যাবে।

API Key কখনো Public Frontend বা Flutter App-এর মধ্যে সরাসরি রাখা যাবে না।

---

# 3. Flutter Package Installation

Flutter project-এর `pubspec.yaml` ফাইলে যোগ করো:

```yaml
dependencies:
  sponsorhub_video_player: ^0.1.1
```

তারপর Package install করো:

```bash
flutter pub get
```

---

# 4. Web Player Integration (Laravel Blade)

### 4.1 Advertisement Enabled Player

Laravel Blade file-এ নিচের component ব্যবহার করো:

```blade
<x-swiftvideo-player
    src="/videos/sample.mp4"
    api-base-url="https://your-domain.com"
    client-id="your_client_id"
    video-id="video_123"
    viewer-id="viewer_456"
    companion-target="#companionSlot"
    :subtitles-available="true"
/>
```

### 4.2 Advertisement Disabled Player

Advertisement ছাড়া Video Player চালাতে:

```blade
<x-swiftvideo-player
    src="/videos/sample.mp4"
    :ads-enabled="false"
/>
```

---

# 5. Flutter Player Integration

### 5.1 Required Import

```dart
import 'package:flutter/material.dart';
import 'package:sponsorhub_video_player/sponsorhub_video_player.dart';
```

### 5.2 Complete Player Implementation

```dart
class VideoScreen extends StatefulWidget {
  const VideoScreen({super.key});

  @override
  State<VideoScreen> createState() => _VideoScreenState();
}

class _VideoScreenState extends State<VideoScreen> {
  late final SponsorHubPlayerController _playerController;
  late final SponsorHubAdController _adController;

  @override
  void initState() {
    super.initState();

    _playerController = SponsorHubPlayerController(
      configuration: SponsorHubPlayerConfiguration(
        autoplay: true,
      ),
    );

    _adController = SponsorHubAdController(
      configuration: SponsorHubAdConfiguration(
        apiBaseUrl: 'https://your-domain.com',
        clientId: 'your_client_id',
        videoId: 'video_123',
        viewerId: 'viewer_456',
      ),
      playerController: _playerController,
    );
  }

  @override
  void dispose() {
    _adController.dispose();
    _playerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SponsorHubPlayer(
          controller: _playerController,
          adController: _adController,
          source: VideoSource.network(
            'https://example.com/main.mp4',
          ),
        ),

        const SizedBox(height: 12),

        SponsorHubCompanionAdView(
          adController: _adController,
        ),
      ],
    );
  }
}
```

---

# 6. Admin API Authentication

সব Admin API-এর Base URL:

```text
https://your-domain.com/api/v1/ads/admin
```

প্রতিটি API Request-এ নিচের Header ব্যবহার করতে হবে:

```http
Accept: application/json
X-API-Key: your_strong_secret_key_here
```

**Important:** Admin API Key শুধু trusted backend, Postman বা secured Dashboard থেকে ব্যবহার করবে।

---

# 7. Admin API Endpoint Reference

## 7.1 Campaign APIs

| Method | Endpoint | Description |
|---|---|---|
| GET | `/campaigns` | Campaign List |
| POST | `/campaigns` | Create Campaign |
| GET | `/campaigns/{uuid}` | View Campaign |
| PUT | `/campaigns/{uuid}` | Update Campaign |
| DELETE | `/campaigns/{uuid}` | Delete Campaign |

## 7.2 Creative APIs

| Method | Endpoint | Description |
|---|---|---|
| GET | `/creatives` | Creative List |
| POST | `/creatives` | Create Creative |
| GET | `/creatives/{uuid}` | View Creative |
| PUT | `/creatives/{uuid}` | Update Creative |
| DELETE | `/creatives/{uuid}` | Delete Creative |

## 7.3 Policy APIs

| Method | Endpoint | Description |
|---|---|---|
| GET | `/policies` | View Policies |
| PUT | `/policies` | Set or Update Policies |

## 7.4 Placement APIs

| Method | Endpoint | Description |
|---|---|---|
| GET | `/placements` | Placement List |
| POST | `/placements` | Create Placement |
| PUT | `/placements/{id}` | Update Placement |
| DELETE | `/placements/{id}` | Delete Placement |

## 7.5 Analytics API

| Method | Endpoint | Description |
|---|---|---|
| GET | `/analytics/summary` | Analytics Summary |

---

# 8. Advertisement Campaign Creation

Campaign তৈরি করার জন্য:

**Method:** POST

**Endpoint:**

```text
/api/v1/ads/admin/campaigns
```

### cURL Request

```bash
curl -X POST https://your-domain.com/api/v1/ads/admin/campaigns \
  -H "Content-Type: application/json" \
  -H "Accept: application/json" \
  -H "X-API-Key: your_strong_secret_key_here" \
  -d '{
    "title": "Winter Campaign",
    "status": "active",
    "priority": 20,
    "starts_at": "2026-12-01T00:00:00Z",
    "ends_at": "2027-01-31T23:59:59Z",
    "total_budget_impressions": 50000
  }'
```

**Important:** API Response থেকে `data.uuid` সংগ্রহ করে `CAMPAIGN_UUID` হিসেবে সংরক্ষণ করবে।

---

# 9. Advertisement Creative Creation

SwiftVideo Player মোট ১০টি Advertisement Format Support করে।

### Supported Advertisement Formats

| # | Format | Description |
|---|---|---|
| 1 | `pre_roll` | Video শুরু হওয়ার আগে |
| 2 | `mid_roll` | Video চলাকালীন |
| 3 | `post_roll` | Video শেষ হওয়ার পরে |
| 4 | `l_shape` | L-Shape Advertisement |
| 5 | `fullscreen` | Fullscreen Advertisement |
| 6 | `corner_logo` | Corner Logo Advertisement |
| 7 | `bottom_ticker` | Bottom Ticker |
| 8 | `overlay_banner` | Overlay Banner |
| 9 | `companion` | Companion Advertisement |
| 10 | `rewarded` | Rewarded Advertisement |

### Supported Creative Types

- `video`
- `image`
- `html`
- `text`

## 9.1 Video Advertisement

Pre-roll, Mid-roll, Post-roll, Rewarded অথবা Fullscreen Video Ad যোগ করার উদাহরণ:

```bash
curl -X POST https://your-domain.com/api/v1/ads/admin/creatives \
  -H "Content-Type: application/json" \
  -H "Accept: application/json" \
  -H "X-API-Key: your_strong_secret_key_here" \
  -d '{
    "campaign_uuid": "CAMPAIGN_UUID",
    "ad_format": "pre_roll",
    "creative_type": "video",
    "media_url": "https://cdn.example.com/ads/preroll.webm",
    "fallback_media_url": "https://cdn.example.com/ads/preroll.mp4",
    "click_url": "https://example.com/offer",
    "duration_seconds": 15,
    "is_active": true
  }'
```

## 9.2 L-Shape Advertisement

L-Shape Advertisement-এর জন্য দুটি Media URL ব্যবহার করা হয়।

- Vertical Media
- Bottom Media

```bash
curl -X POST https://your-domain.com/api/v1/ads/admin/creatives \
  -H "Content-Type: application/json" \
  -H "Accept: application/json" \
  -H "X-API-Key: your_strong_secret_key_here" \
  -d '{
    "campaign_uuid": "CAMPAIGN_UUID",
    "ad_format": "l_shape",
    "creative_type": "image",
    "media_url": "https://cdn.example.com/ads/lshape-vertical.png",
    "bottom_media_url": "https://cdn.example.com/ads/lshape-bottom.png",
    "click_url": "https://example.com/offer",
    "duration_seconds": 15
  }'
```

## 9.3 Image Advertisement

Corner Logo, Overlay Banner এবং Companion Advertisement-এর জন্য:

```bash
curl -X POST https://your-domain.com/api/v1/ads/admin/creatives \
  -H "Content-Type: application/json" \
  -H "Accept: application/json" \
  -H "X-API-Key: your_strong_secret_key_here" \
  -d '{
    "campaign_uuid": "CAMPAIGN_UUID",
    "ad_format": "overlay_banner",
    "creative_type": "image",
    "media_url": "https://cdn.example.com/ads/banner.png",
    "click_url": "https://example.com/offer",
    "duration_seconds": 12
  }'
```

## 9.4 Bottom Ticker Advertisement

```bash
curl -X POST https://your-domain.com/api/v1/ads/admin/creatives \
  -H "Content-Type: application/json" \
  -H "Accept: application/json" \
  -H "X-API-Key: your_strong_secret_key_here" \
  -d '{
    "campaign_uuid": "CAMPAIGN_UUID",
    "ad_format": "bottom_ticker",
    "creative_type": "text",
    "ticker_text": "Special Offer: 50% Discount Today!",
    "click_url": "https://example.com/deal",
    "duration_seconds": 20
  }'
```

## 9.5 HTML Advertisement

```bash
curl -X POST https://your-domain.com/api/v1/ads/admin/creatives \
  -H "Content-Type: application/json" \
  -H "Accept: application/json" \
  -H "X-API-Key: your_strong_secret_key_here" \
  -d '{
    "campaign_uuid": "CAMPAIGN_UUID",
    "ad_format": "overlay_banner",
    "creative_type": "html",
    "html_content": "<div><h3>Special Sponsor</h3></div>",
    "click_url": "https://example.com/sponsor",
    "duration_seconds": 15
  }'
```

## 9.6 Direct Advertisement File Upload

Multipart Form Data ব্যবহার করে সরাসরি Media Upload করা যাবে।

```bash
curl -X POST https://your-domain.com/api/v1/ads/admin/creatives \
  -H "Accept: application/json" \
  -H "X-API-Key: your_strong_secret_key_here" \
  -F "campaign_uuid=CAMPAIGN_UUID" \
  -F "ad_format=pre_roll" \
  -F "creative_type=video" \
  -F "file=@/path/to/ad.webm" \
  -F "fallback_file=@/path/to/ad.mp4" \
  -F "duration_seconds=15"
```

---

# 10. Advertisement Placement Configuration

Campaign এবং Creative তৈরি করার পরে Placement তৈরি করতে হবে।

**Method:** POST

**Endpoint:**

```text
/api/v1/ads/admin/placements
```

### Request Example

```bash
curl -X POST https://your-domain.com/api/v1/ads/admin/placements \
  -H "Content-Type: application/json" \
  -H "Accept: application/json" \
  -H "X-API-Key: your_strong_secret_key_here" \
  -d '{
    "campaign_uuid": "CAMPAIGN_UUID",
    "creative_uuid": "CREATIVE_UUID",
    "placement_type": "pre_roll",
    "trigger_at_seconds": 0
  }'
```

### Supported Placement Types

| Placement | Description |
|---|---|
| `pre_roll` | Before Video |
| `mid_roll` | During Video |
| `post_roll` | After Video |
| `overlay` | Overlay Position |
| `companion` | Companion Position |

---

# 11. Advertisement Policy Configuration

Advertisement-এর বিভিন্ন নিয়ম নিয়ন্ত্রণ করতে Policy API ব্যবহার করা হয়।

**Method:** PUT

**Endpoint:**

```text
/api/v1/ads/admin/policies
```

### Request Example

```bash
curl -X PUT https://your-domain.com/api/v1/ads/admin/policies \
  -H "Content-Type: application/json" \
  -H "Accept: application/json" \
  -H "X-API-Key: your_strong_secret_key_here" \
  -d '{
    "preroll_enabled": true,
    "postroll_enabled": true,
    "max_ads_per_video": 5,
    "skip_after_seconds": 5,
    "min_gap_seconds": 120
  }'
```

### Policy Parameters

| Parameter | Description |
|---|---|
| `preroll_enabled` | Pre-roll চালু বা বন্ধ |
| `postroll_enabled` | Post-roll চালু বা বন্ধ |
| `max_ads_per_video` | প্রতি ভিডিওতে সর্বোচ্চ Ad |
| `skip_after_seconds` | Skip করার সময় |
| `min_gap_seconds` | দুটি Ad-এর মধ্যবর্তী সময় |

---

# 12. SDK API Endpoints

Web Player এবং Flutter Player নিজেরাই Backend-এর প্রয়োজনীয় SDK API কল করে।

| Method | Endpoint | Purpose | Authentication |
|---|---|---|---|
| POST | `/api/v1/ads/session` | Session Token | `X-SH-Client-Id` |
| POST | `/api/v1/ads/manifest` | Advertisement Manifest | Bearer Token |
| GET | `/api/v1/ads/media/{creative_uuid}` | Advertisement Media Streaming | Signed URL |
| POST | `/api/v1/ads/events` | Event Tracking | Bearer Token |

### API Details

**Session API**

Player-এর জন্য Session Token তৈরি করে।

**Manifest API**

কোন Advertisement কখন এবং কীভাবে চলবে, তার তথ্য প্রদান করে।

**Media API**

Advertisement Media Streaming পরিচালনা করে এবং HTTP Range Request Support করে।

**Events API**

নিচের Event Track করে:

- Impression
- Click
- Skip

---

# 13. Complete Advertisement Workflow

Advertisement Delivery System-এর সম্পূর্ণ Workflow:

### Step 1: Campaign Creation

Admin API দিয়ে নতুন Campaign তৈরি করবে।

### Step 2: Creative Creation

Campaign-এর অধীনে Video, Image, HTML অথবা Text Advertisement যোগ করবে।

### Step 3: Placement Creation

Advertisement কোথায় এবং কখন দেখানো হবে তা নির্ধারণ করবে।

### Step 4: Policy Configuration

Advertisement-এর Frequency, Skip Time এবং অন্যান্য নিয়ম সেট করবে।

### Step 5: Player Session

Web অথবা Flutter Player Session API কল করে Token সংগ্রহ করবে।

### Step 6: Manifest Request

Player Manifest API থেকে Advertisement Information সংগ্রহ করবে।

### Step 7: Advertisement Playback

Player নির্ধারিত নিয়ম অনুযায়ী Advertisement প্রদর্শন করবে।

### Step 8: Event Tracking

Advertisement-এর Impression, Click এবং Skip Event Backend-এ পাঠাবে।

---

# 14. System Architecture

```text
External Admin / Dashboard / Server
              |
              | X-API-Key
              |
              v
       Laravel Admin API
              |
       +------+------+
       |      |      |
       v      v      v
    Campaign Creative Policy
              |
              v
          Placement
              |
              v
      Laravel Ads Server
        (Database + Storage)
              |
       +------+------+
       |      |      |
       v      v      v
    Session Manifest Media
              |
              v
       Advertisement Events
              |
       +------+------+
       |             |
       v             v
   Web Player    Flutter Player
```

---

# 15. Security Guidelines

Production Environment-এ নিচের বিষয়গুলো অনুসরণ করতে হবে:

1. Admin API Key নিরাপদ রাখতে হবে।
2. HTTPS ব্যবহার করতে হবে।
3. Public Frontend বা Flutter App-এ Admin API Key রাখা যাবে না।
4. Media URL এবং Signed URL-এর মেয়াদ ও Access Control নিশ্চিত করতে হবে।
5. Advertisement Upload-এর File Type ও Size Validate করতে হবে।
6. HTML Advertisement-এর ক্ষেত্রে নিরাপদ Rendering এবং Sanitization নিশ্চিত করতে হবে।
7. Admin API-তে প্রয়োজন অনুযায়ী Rate Limiting ব্যবহার করতে হবে।
8. Production Environment-এ Debug Mode বন্ধ রাখতে হবে।

---

# 16. Final Integration Checklist

### Laravel Backend

- [ ] Laravel package installed
- [ ] Configuration published
- [ ] Database migration completed
- [ ] Admin API Key configured
- [ ] Campaign API tested
- [ ] Creative API tested
- [ ] Placement API tested
- [ ] Policy API tested
- [ ] Analytics API tested
- [ ] Media streaming tested

### Web Player

- [ ] Blade component integrated
- [ ] Video playback tested
- [ ] Advertisement session tested
- [ ] Manifest integration tested
- [ ] Advertisement playback tested
- [ ] Event tracking tested

### Flutter Player

- [ ] Flutter package installed
- [ ] Player controller configured
- [ ] Advertisement controller configured
- [ ] Network video playback tested
- [ ] Companion Advertisement tested
- [ ] Advertisement event tracking tested

---

**Documentation:** SwiftVideo Player — Installation, Integration & Advertisement API Guide

**Package Names:**
- `sponsorhub/laravel-video-ads`
- `sponsorhub_video_player`

**Note:** এই ডকুমেন্টে দেওয়া API, parameters এবং code examples হলো integration reference। Production deployment-এর আগে সংশ্লিষ্ট package-এর বাস্তব implementation-এর সঙ্গে endpoint ও request validation মিলিয়ে পরীক্ষা করতে হবে।
