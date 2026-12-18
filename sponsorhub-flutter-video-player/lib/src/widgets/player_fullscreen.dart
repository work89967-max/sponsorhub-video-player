import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Handles fullscreen route presentation and orientation/system UI restoration.
abstract final class PlayerFullscreen {
  static Future<void> push(
    BuildContext context, {
    required WidgetBuilder builder,
    required VoidCallback onExit,
  }) async {
    if (!kIsWeb) {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    }

    if (!context.mounted) {
      await restoreSystemUi();
      return;
    }

    try {
      await Navigator.of(context, rootNavigator: true).push<void>(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (routeContext) => Scaffold(
            backgroundColor: Colors.black,
            body: builder(routeContext),
          ),
        ),
      );
    } finally {
      await restoreSystemUi();
      onExit();
    }
  }

  static Future<void> restoreSystemUi() async {
    if (kIsWeb) return;
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
  }
}
