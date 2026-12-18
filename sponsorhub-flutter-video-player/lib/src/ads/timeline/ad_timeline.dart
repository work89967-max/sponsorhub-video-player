import '../models/ad_enums.dart';
import '../models/ad_item.dart';
import '../models/ad_manifest.dart';

/// Ordered, categorized view of an [AdManifest]'s placements.
class AdTimeline {
  AdTimeline({
    required this.preRoll,
    required this.midRolls,
    required this.postRoll,
    required this.fullscreens,
    required this.lShapes,
    required this.overlayBanners,
    required this.cornerLogo,
    required this.bottomTicker,
    required this.companions,
    required this.rewardedAds,
  });

  factory AdTimeline.fromManifest(AdManifest manifest) {
    AdItem? preRoll;
    final midRolls = <AdItem>[];
    AdItem? postRoll;
    final fullscreens = <AdItem>[];
    final lShapes = <AdItem>[];
    final overlayBanners = <AdItem>[];
    AdItem? cornerLogo;
    AdItem? bottomTicker;
    final companions = <AdItem>[];
    final rewardedAds = <AdItem>[];

    for (final ad in manifest.ads) {
      switch (ad.adFormat) {
        case AdFormat.preRoll:
          preRoll ??= ad;
        case AdFormat.midRoll:
          midRolls.add(ad);
        case AdFormat.postRoll:
          postRoll ??= ad;
        case AdFormat.fullscreen:
          fullscreens.add(ad);
        case AdFormat.lShape:
          lShapes.add(ad);
        case AdFormat.overlayBanner:
          overlayBanners.add(ad);
        case AdFormat.cornerLogo:
          cornerLogo ??= ad;
        case AdFormat.bottomTicker:
          bottomTicker ??= ad;
        case AdFormat.companion:
          companions.add(ad);
        case AdFormat.rewarded:
          rewardedAds.add(ad);
      }
    }

    midRolls.sort((a, b) => a.triggerAtSeconds.compareTo(b.triggerAtSeconds));
    fullscreens
        .sort((a, b) => a.triggerAtSeconds.compareTo(b.triggerAtSeconds));
    lShapes.sort((a, b) => a.triggerAtSeconds.compareTo(b.triggerAtSeconds));
    overlayBanners
        .sort((a, b) => a.triggerAtSeconds.compareTo(b.triggerAtSeconds));

    return AdTimeline(
      preRoll: preRoll,
      midRolls: List.unmodifiable(midRolls),
      postRoll: postRoll,
      fullscreens: List.unmodifiable(fullscreens),
      lShapes: List.unmodifiable(lShapes),
      overlayBanners: List.unmodifiable(overlayBanners),
      cornerLogo: cornerLogo,
      bottomTicker: bottomTicker,
      companions: List.unmodifiable(companions),
      rewardedAds: List.unmodifiable(rewardedAds),
    );
  }

  final AdItem? preRoll;
  final List<AdItem> midRolls;
  final AdItem? postRoll;
  final List<AdItem> fullscreens;
  final List<AdItem> lShapes;
  final List<AdItem> overlayBanners;
  final AdItem? cornerLogo;
  final AdItem? bottomTicker;
  final List<AdItem> companions;
  final List<AdItem> rewardedAds;
}
