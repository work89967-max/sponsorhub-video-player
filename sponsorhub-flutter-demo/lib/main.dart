import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:sponsorhub_video_player/sponsorhub_video_player.dart';

void main() {
  runApp(const SponsorHubDemoApp());
}

class SponsorHubDemoApp extends StatelessWidget {
  const SponsorHubDemoApp({
    super.key,
    this.playerController,
    this.adController,
    this.videoSource,
  });

  final SponsorHubPlayerController? playerController;
  final SponsorHubAdController? adController;
  final VideoSource? videoSource;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'SponsorHub Video Player SDK',
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0B0F17),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF6366F1),
          secondary: Color(0xFFF59E0B),
          surface: Color(0xFF131A26),
        ),
        cardTheme: CardThemeData(
          color: const Color(0xFF131A26),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: Color(0x1FFFFFFF)),
          ),
        ),
      ),
      home: DemoPlayerScreen(
        playerController: playerController,
        adController: adController,
        videoSource: videoSource,
      ),
    );
  }
}

class DemoPlayerScreen extends StatefulWidget {
  const DemoPlayerScreen({
    super.key,
    this.playerController,
    this.adController,
    this.videoSource,
  });

  final SponsorHubPlayerController? playerController;
  final SponsorHubAdController? adController;
  final VideoSource? videoSource;

  @override
  State<DemoPlayerScreen> createState() => _DemoPlayerScreenState();
}

class _DemoPlayerScreenState extends State<DemoPlayerScreen> {
  static const String _defaultApiUrl = String.fromEnvironment(
    'AD_API_URL',
    defaultValue: 'http://127.0.0.1:8000',
  );

  late final SponsorHubPlayerController _playerController;
  late final SponsorHubAdController _adController;
  late final bool _ownsControllers;
  String _selectedQuality = 'Auto (1080p)';
  bool _subtitlesEnabled = false;
  bool _autoplayEnabled = true;

  Future<void> _switchQuality(String quality) async {
    setState(() => _selectedQuality = quality);
    final st = _playerController.state;
    final wasPlaying = st.isPlaying;
    final pos = st.position;
    final speed = st.playbackSpeed;
    final vol = st.volume;
    final nextSource = VideoSource.network(
      '$_defaultApiUrl/demo-main-video.mp4?quality=${Uri.encodeComponent(quality)}',
    );
    await _playerController.initialize(nextSource);
    if (pos > Duration.zero) {
      await _playerController.seekTo(pos);
    }
    await _playerController.setPlaybackSpeed(speed);
    await _playerController.setVolume(vol);
    if (wasPlaying) {
      await _playerController.play();
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Quality switched to $quality'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _openAdEditorDialog() async {
    try {
      final res = await http.get(Uri.parse('$_defaultApiUrl/demo/ads'));
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final ads = (data['ads'] as List<dynamic>? ?? []);
      if (ads.isEmpty || !mounted) return;
      var idx = 0;
      final urlCtrl = TextEditingController(text: ads[0]['click_url']?.toString() ?? '');
      final titleCtrl = TextEditingController(
        text: ads[0]['ad_format'] == 'bottom_ticker'
            ? (ads[0]['ticker_text']?.toString() ?? '')
            : (ads[0]['campaign_title']?.toString() ?? ''),
      );
      final skipCtrl = TextEditingController(
        text: (data['policy']?['skip_after_seconds'] ?? 5).toString(),
      );
      await showDialog<void>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDlg) => AlertDialog(
            backgroundColor: const Color(0xFF131A26),
            title: const Text('Edit Live Demo Ad'),
            content: SizedBox(
              width: 380,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<int>(
                    initialValue: idx,
                    dropdownColor: const Color(0xFF1E293B),
                    items: List.generate(
                      ads.length,
                      (i) => DropdownMenuItem(
                        value: i,
                        child: Text('${ads[i]['ad_format']} — ${ads[i]['advertiser_name']}'),
                      ),
                    ),
                    onChanged: (v) {
                      if (v == null) return;
                      setDlg(() {
                        idx = v;
                        urlCtrl.text = ads[idx]['click_url']?.toString() ?? '';
                        titleCtrl.text = ads[idx]['ad_format'] == 'bottom_ticker'
                            ? (ads[idx]['ticker_text']?.toString() ?? '')
                            : (ads[idx]['campaign_title']?.toString() ?? '');
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: urlCtrl,
                    decoration: const InputDecoration(labelText: 'Click URL'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(labelText: 'Title / Ticker Text'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: skipCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Skip After (seconds)'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () async {
                  final sel = ads[idx];
                  final body = <String, dynamic>{
                    'creative_id': sel['creative_id'],
                    'click_url': urlCtrl.text.trim(),
                    'skip_after_seconds': int.tryParse(skipCtrl.text.trim()) ?? 5,
                  };
                  if (sel['ad_format'] == 'bottom_ticker') {
                    body['ticker_text'] = titleCtrl.text.trim();
                  } else {
                    body['campaign_title'] = titleCtrl.text.trim();
                  }
                  await http.post(
                    Uri.parse('$_defaultApiUrl/demo/ads/update'),
                    headers: {'Content-Type': 'application/json'},
                    body: jsonEncode(body),
                  );
                  if (ctx.mounted) Navigator.of(ctx).pop();
                  await _adController.loadManifest(videoDurationSeconds: 52);
                },
                child: const Text('Save & Reload'),
              ),
            ],
          ),
        ),
      );
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    if (widget.playerController != null && widget.adController != null) {
      _playerController = widget.playerController!;
      _adController = widget.adController!;
      _ownsControllers = false;
    } else {
      _ownsControllers = true;
      _playerController = SponsorHubPlayerController(
        configuration: SponsorHubPlayerConfiguration(
          autoplay: false,
          showControls: true,
        ),
      );
      _adController = SponsorHubAdController(
        configuration: SponsorHubAdConfiguration(
          apiBaseUrl: _defaultApiUrl,
          clientId: 'sh_demo_app',
          videoId: 'demo_vid_1',
          viewerId: 'demo_viewer_1',
        ),
        playerController: _playerController,
        httpClient: http.Client(),
      );
    }
  }

  @override
  void dispose() {
    if (_ownsControllers) {
      _adController.dispose();
      _playerController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final source = widget.videoSource ??
        VideoSource.network('$_defaultApiUrl/demo-main-video.mp4');

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F1623),
        elevation: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF6366F1), Color(0xFF4F46E5)],
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.play_circle_filled_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'SponsorHub',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 18,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0x266366F1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0x4D818CF8)),
              ),
              child: const Text(
                'Video Ads SDK',
                style: TextStyle(
                  color: Color(0xFFA5B4FC),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: ListenableBuilder(
              listenable: _adController,
              builder: (context, _) {
                final st = _adController.state.status;
                final hasError = _adController.state.lastErrorMessage != null &&
                    st == AdPlaybackStatus.adFailed;
                return Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: hasError
                        ? const Color(0x26EF4444)
                        : const Color(0x2610B981),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: hasError
                          ? const Color(0x66EF4444)
                          : const Color(0x6610B981),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.circle,
                        size: 8,
                        color: hasError
                            ? const Color(0xFFEF4444)
                            : const Color(0xFF10B981),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        hasError ? 'Ad Error' : 'Live • ${st.name}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 960;
          final playerSection = _buildPlayerColumn(source);
          final sidebarSection = _buildSidebarColumn();

          if (isWide) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1320),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 7, child: playerSection),
                      const SizedBox(width: 24),
                      Expanded(flex: 4, child: sidebarSection),
                    ],
                  ),
                ),
              ),
            );
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                playerSection,
                const SizedBox(height: 16),
                sidebarSection,
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildPlayerColumn(VideoSource source) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0x26FFFFFF)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x66000000),
                blurRadius: 24,
                offset: Offset(0, 10),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: SponsorHubPlayer(
            controller: _playerController,
            adController: _adController,
            source: source,
            availableQualities: const ['Auto (1080p)', '720p', '480p', '360p'],
            selectedQuality: _selectedQuality,
            onQualitySelected: (q) => unawaited(_switchQuality(q)),
            subtitlesAvailable: true,
            subtitlesEnabled: _subtitlesEnabled,
            autoplayEnabled: _autoplayEnabled,
            onToggleAutoplay: () => setState(() => _autoplayEnabled = !_autoplayEnabled),
            onToggleSubtitles: () =>
                setState(() => _subtitlesEnabled = !_subtitlesEnabled),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Live Ad Switcher & Editor (Demo)',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => unawaited(_openAdEditorDialog()),
                      icon: const Icon(Icons.edit_rounded, size: 16),
                      label: const Text('Edit Ads'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final entry in const <String, AdFormat>{
                      'Pre-roll': AdFormat.preRoll,
                      'Mid-roll': AdFormat.midRoll,
                      'Post-roll': AdFormat.postRoll,
                      'L-Shape': AdFormat.lShape,
                      'Fullscreen': AdFormat.fullscreen,
                      'Banner': AdFormat.overlayBanner,
                      'Corner Logo': AdFormat.cornerLogo,
                      'Ticker': AdFormat.bottomTicker,
                      'Rewarded': AdFormat.rewarded,
                    }.entries)
                      ActionChip(
                        label: Text(entry.key, style: const TextStyle(fontSize: 12)),
                        onPressed: () => unawaited(_adController.triggerAdFormat(entry.value)),
                      ),
                    ActionChip(
                      avatar: const Icon(Icons.refresh_rounded, size: 16, color: Color(0xFF34D399)),
                      label: const Text('Reload Ads', style: TextStyle(fontSize: 12, color: Color(0xFF34D399))),
                      onPressed: () => unawaited(_adController.loadManifest(videoDurationSeconds: 52)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'SponsorHub Commercial Showcase Stream',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Server-driven ad manifest, WEBM/MP4 HTTP Range streaming, and playback-integrity tracking powered by Laravel ($_defaultApiUrl).',
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF94A3B8),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSidebarColumn() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SponsorHubCompanionAdView(adController: _adController),
        const SizedBox(height: 16),
        ListenableBuilder(
          listenable: _adController,
          builder: (context, _) {
            final adState = _adController.state;
            final rewardStatus = adState.rewardStatus;
            final policy = adState.policy;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0x26F59E0B),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.card_giftcard_rounded,
                                color: Color(0xFFF59E0B),
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Rewarded Video Experience',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    'Server-verified playback completion',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF94A3B8),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _RewardStatusBanner(status: rewardStatus),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF4F46E5),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            onPressed: () {
                              unawaited(_adController.showRewardedAd());
                            },
                            icon: const Icon(Icons.play_circle_outline_rounded),
                            label: const Text('Watch Rewarded Ad'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Server Ad Policy (Laravel)',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _PolicyRow('Pre-roll / Post-roll',
                            '${policy.prerollEnabled ? "On" : "Off"} / ${policy.postrollEnabled ? "On" : "Off"}'),
                        _PolicyRow('Skip After', '${policy.skipAfterSeconds}s'),
                        _PolicyRow(
                            'Max Ads / Video', '${policy.maxAdsPerVideo}'),
                        _PolicyRow(
                            'Min Gap', '${policy.minGapSeconds}s'),
                        _PolicyRow('Banner / Fullscreen',
                            '${policy.bannerDurationSeconds}s / ${policy.fullscreenDurationSeconds}s'),
                        _PolicyRow('Corner Logo',
                            policy.logoVisible ? 'Visible' : 'Hidden'),
                        _PolicyRow('Ticker Repeat',
                            '${policy.bottomTextRepeatSeconds}s'),
                        if (adState.lastErrorMessage != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            adState.lastErrorMessage!,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFFFCA5A5),
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _RewardStatusBanner extends StatelessWidget {
  const _RewardStatusBanner({required this.status});

  final RewardStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, color, icon) = switch (status) {
      RewardStatus.granted => (
          'Reward Confirmed by Server',
          const Color(0xFF10B981),
          Icons.verified_rounded,
        ),
      RewardStatus.verifying => (
          'Verifying Playback Integrity...',
          const Color(0xFFF59E0B),
          Icons.hourglass_top_rounded,
        ),
      RewardStatus.inProgress => (
          'Tracking Rewarded Playback...',
          const Color(0xFF818CF8),
          Icons.play_arrow_rounded,
        ),
      RewardStatus.rejected => (
          'Reward Not Granted',
          const Color(0xFFEF4444),
          Icons.cancel_outlined,
        ),
      RewardStatus.none => (
          'Watch a rewarded ad to unlock HD pass',
          const Color(0xFF94A3B8),
          Icons.info_outline_rounded,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withAlpha(28),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withAlpha(90)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PolicyRow extends StatelessWidget {
  const _PolicyRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12.5),
          ),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}