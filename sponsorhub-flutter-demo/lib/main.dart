import 'dart:async';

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
      title: 'SponsorHub Video Player Demo',
      theme: ThemeData(
        colorSchemeSeed: Colors.indigo,
        useMaterial3: true,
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
        title: const Text('SponsorHub Player Demo'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SponsorHubPlayer(
              controller: _playerController,
              adController: _adController,
              source: source,
            ),
            const SizedBox(height: 16),
            SponsorHubCompanionAdView(adController: _adController),
            const SizedBox(height: 16),
            ListenableBuilder(
              listenable: _adController,
              builder: (context, _) {
                final adState = _adController.state;
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Ad Status: ${adState.status.name}'),
                        Text('Reward Status: ${adState.rewardStatus.name}'),
                        const SizedBox(height: 8),
                        FilledButton(
                          onPressed: () {
                            unawaited(_adController.showRewardedAd());
                          },
                          child: const Text('Watch Rewarded Ad'),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}