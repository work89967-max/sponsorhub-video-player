import 'package:flutter/material.dart';

/// Default loading and buffering indicator for [SponsorHubPlayer].
class PlayerLoading extends StatelessWidget {
  const PlayerLoading({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: CircularProgressIndicator(
        strokeWidth: 3.0,
        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
      ),
    );
  }
}
