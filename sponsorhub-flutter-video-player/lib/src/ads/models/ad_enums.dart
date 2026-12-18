/// Supported advertisement formats returned by the Laravel backend.
enum AdFormat {
  preRoll('pre_roll'),
  midRoll('mid_roll'),
  postRoll('post_roll'),
  lShape('l_shape'),
  fullscreen('fullscreen'),
  cornerLogo('corner_logo'),
  bottomTicker('bottom_ticker'),
  overlayBanner('overlay_banner'),
  companion('companion'),
  rewarded('rewarded');

  const AdFormat(this.wireValue);

  final String wireValue;

  bool get isLinear =>
      this == preRoll ||
      this == midRoll ||
      this == postRoll ||
      this == fullscreen ||
      this == rewarded;

  static AdFormat fromWire(String value) {
    for (final item in values) {
      if (item.wireValue == value) return item;
    }
    throw FormatException('Unknown ad_format: $value');
  }
}

/// Supported creative asset types.
enum CreativeType {
  video('video'),
  image('image'),
  html('html'),
  text('text');

  const CreativeType(this.wireValue);

  final String wireValue;

  static CreativeType fromWire(String value) {
    for (final item in values) {
      if (item.wireValue == value) return item;
    }
    throw FormatException('Unknown creative_type: $value');
  }
}

/// Event types accepted by `POST /api/v1/ads/events`.
enum AdEventType {
  impression('impression'),
  progress('progress'),
  click('click'),
  complete('complete'),
  skip('skip'),
  rewardGranted('reward_granted'),
  error('error');

  const AdEventType(this.wireValue);

  final String wireValue;
}
