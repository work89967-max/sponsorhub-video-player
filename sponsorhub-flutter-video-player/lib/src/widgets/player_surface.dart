import 'package:flutter/material.dart';

import '../core/player_controller.dart';

/// Renders the underlying engine's video surface inside a black letterboxed container.
class PlayerSurface extends StatelessWidget {
  const PlayerSurface({
    super.key,
    required this.controller,
    this.fit = BoxFit.contain,
  });

  final SponsorHubPlayerController controller;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: controller.buildVideoView(context, fit: fit),
      ),
    );
  }
}
