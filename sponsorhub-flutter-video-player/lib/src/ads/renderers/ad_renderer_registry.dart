import 'package:flutter/widgets.dart';

import '../lifecycle/ad_controller.dart';
import '../models/ad_item.dart';

/// Builder signature for custom or extended SponsorHub ad format renderers.
typedef AdFormatRendererBuilder = Widget Function(
  BuildContext context,
  SponsorHubAdController adController,
  AdItem ad,
);

/// Extensible registry allowing host apps to register custom ad format renderers
/// without modifying core player widgets.
class AdRendererRegistry {
  final Map<String, AdFormatRendererBuilder> _builders =
      <String, AdFormatRendererBuilder>{};

  void register(String formatKey, AdFormatRendererBuilder builder) {
    final normalized = formatKey.trim().toLowerCase();
    if (normalized.isEmpty) {
      throw ArgumentError.value(formatKey, 'formatKey', 'Cannot be empty.');
    }
    _builders[normalized] = builder;
  }

  bool has(String formatKey) =>
      _builders.containsKey(formatKey.trim().toLowerCase());

  AdFormatRendererBuilder? resolve(String formatKey) =>
      _builders[formatKey.trim().toLowerCase()];

  void unregister(String formatKey) {
    _builders.remove(formatKey.trim().toLowerCase());
  }

  List<String> get registeredFormats => List<String>.unmodifiable(_builders.keys);
}