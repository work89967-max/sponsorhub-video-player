import 'package:flutter/material.dart';

import '../core/player_controller.dart';

/// Renders the underlying engine's video surface filling the player container.
class PlayerSurface extends StatelessWidget {
  const PlayerSurface({
    super.key,
    required this.controller,
    this.fit = BoxFit.cover,
  });

  final SponsorHubPlayerController controller;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black,
      child: SizedBox.expand(
        child: controller.buildVideoView(context, fit: fit),
      ),
    );
  }
}