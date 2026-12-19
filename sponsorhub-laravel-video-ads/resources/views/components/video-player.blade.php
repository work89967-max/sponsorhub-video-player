@once
<style>
  .sh-player-wrap { position: relative; width: 100%; aspect-ratio: 16/9; background: #000; border-radius: 14px; overflow: hidden; border: 1px solid rgba(255,255,255,.14); box-shadow: 0 12px 32px rgba(0,0,0,.55); user-select: none; font-family: "Segoe UI", system-ui, sans-serif; color: #f8fafc; }
  .sh-lshape-bg { position: absolute; inset: 0; display: none; background: linear-gradient(135deg,#061026,#0d275c,#081633); z-index: 1; }
  .sh-lshape-bg.active { display: block; }
  .sh-lshape-vertical { position: absolute; top: 0; left: 0; width: 22%; height: 82%; cursor: pointer; overflow: hidden; }
  .sh-lshape-vertical img, .sh-lshape-bottom img { width: 100%; height: 100%; object-fit: cover; display: block; }
  .sh-lshape-bottom { position: absolute; left: 0; right: 0; bottom: 0; height: 18%; cursor: pointer; overflow: hidden; }
  .sh-lshape-close { position: absolute; top: 8px; left: 8px; z-index: 6; width: 26px; height: 26px; border-radius: 50%; border: 1px solid rgba(255,255,255,.3); background: rgba(0,0,0,.7); color: #fff; cursor: pointer; font-weight: 700; }
  .sh-video-slot { position: absolute; top: 0; left: 0; right: 0; bottom: 0; z-index: 2; background: #000; }
  .sh-video-slot.lshape-open { left: 22%; bottom: 18%; }
  .sh-video-slot video { width: 100%; height: 100%; object-fit: cover; display: block; background: #000; }
  .sh-corner-logo { position: absolute; top: 12px; right: 14px; z-index: 8; width: 112px; height: 36px; opacity: .92; cursor: pointer; display: none; }
  .sh-corner-logo img { width: 100%; height: 100%; object-fit: contain; }
  .sh-bottom-ticker { position: absolute; left: 0; right: 0; bottom: 0; height: 26px; z-index: 4; background: rgba(9,13,22,.88); border-top: 1px solid rgba(56,189,248,.25); display: none; align-items: center; overflow: hidden; cursor: pointer; }
  .sh-ticker-tag { background: #f59e0b; color: #000; font-size: 9.5px; font-weight: 800; padding: 0 8px; height: 100%; display: flex; align-items: center; flex-shrink: 0; }
  .sh-ticker-track { flex: 1; overflow: hidden; white-space: nowrap; }
  .sh-ticker-text { display: inline-block; padding-left: 100%; font-size: 12px; color: #fff; animation: sh-marquee 14s linear infinite; }
  .sh-bottom-ticker.paused .sh-ticker-text { animation-play-state: paused; }
  @keyframes sh-marquee { 0% { transform: translateX(0); } 100% { transform: translateX(-100%); } }
  .sh-overlay-banner { position: absolute; left: 50%; transform: translateX(-50%); bottom: 70px; width: min(520px, 88%); height: 78px; z-index: 5; border-radius: 10px; overflow: hidden; border: 1px solid rgba(129,140,248,.45); box-shadow: 0 8px 24px rgba(0,0,0,.6); display: none; }
  .sh-overlay-banner img { width: 100%; height: 100%; object-fit: cover; cursor: pointer; }
  .sh-overlay-close { position: absolute; top: 4px; right: 4px; width: 22px; height: 22px; border-radius: 50%; border: none; background: rgba(15,23,42,.85); color: #fff; cursor: pointer; }
  .sh-controls { position: absolute; inset: 0; z-index: 6; opacity: 0; pointer-events: none; transition: opacity .2s ease; }
  .sh-player-wrap.show-controls .sh-controls { opacity: 1; }
  .sh-controls-grad { position: absolute; inset: 0; background: linear-gradient(to bottom, rgba(0,0,0,.35) 0%, transparent 50%, rgba(0,0,0,.78) 100%); pointer-events: none; }
  .sh-center-controls { position: absolute; top: 50%; left: 50%; transform: translate(-50%,-50%); display: flex; align-items: center; gap: 18px; pointer-events: auto; }
  .sh-circle-btn { width: 44px; height: 44px; border-radius: 50%; border: none; background: rgba(0,0,0,.45); color: #fff; cursor: pointer; display: grid; place-items: center; transition: background .15s; }
  .sh-circle-btn:hover { background: rgba(0,0,0,.68); }
  .sh-circle-btn.play { width: 58px; height: 58px; background: rgba(0,0,0,.54); }
  .sh-bottom-controls { position: absolute; left: 10px; right: 10px; bottom: 8px; pointer-events: auto; }
  .sh-seek-wrap { position: relative; height: 22px; display: flex; align-items: center; cursor: pointer; }
  .sh-seek-bg { width: 100%; height: 3.5px; background: rgba(255,255,255,.3); border-radius: 2px; position: relative; transition: height .12s; }
  .sh-seek-wrap:hover .sh-seek-bg { height: 5px; }
  .sh-seek-buf { position: absolute; left: 0; top: 0; bottom: 0; background: rgba(255,255,255,.52); border-radius: 2px; width: 0%; pointer-events: none; }
  .sh-seek-played { position: absolute; left: 0; top: 0; bottom: 0; background: #ff1744; border-radius: 2px; width: 0%; }
  .sh-seek-thumb { position: absolute; right: -6px; top: 50%; transform: translateY(-50%); width: 12px; height: 12px; border-radius: 50%; background: #ff1744; }
  .sh-seek-preview { position: absolute; top: -28px; transform: translateX(-50%); background: rgba(15,23,42,.92); color: #fff; font-size: 11px; font-weight: 600; font-variant-numeric: tabular-nums; padding: 3px 7px; border-radius: 4px; border: 1px solid rgba(255,255,255,.2); pointer-events: none; display: none; }
  .sh-ctrl-row { display: flex; align-items: center; justify-content: space-between; margin-top: 4px; }
  .sh-pill { display: flex; align-items: center; gap: 4px; height: 36px; padding: 0 8px; border-radius: 20px; background: rgba(15,23,42,.72); border: 1px solid rgba(255,255,255,.16); }
  .sh-icon-btn { background: none; border: none; color: #fff; cursor: pointer; font-size: 13px; font-weight: 700; padding: 4px 6px; display: inline-flex; align-items: center; justify-content: center; }
  .sh-icon-btn.active { color: #ff1744; }
  [data-tip] { position: relative; }
  [data-tip]:hover::after { content: attr(data-tip); position: absolute; bottom: calc(100% + 8px); left: 50%; transform: translateX(-50%); background: rgba(15,23,42,.92); color: #fff; font-size: 11px; font-weight: 600; white-space: nowrap; padding: 4px 8px; border-radius: 5px; border: 1px solid rgba(255,255,255,.16); pointer-events: none; z-index: 20; box-shadow: 0 4px 12px rgba(0,0,0,.45); }
  .sh-autoplay-btn { width: 34px; height: 18px; border-radius: 12px; border: none; background: rgba(255,255,255,.32); padding: 2px; cursor: pointer; display: inline-flex; align-items: center; transition: background .18s; margin: 0 4px; }
  .sh-autoplay-btn.on { background: rgba(255,255,255,.82); }
  .sh-autoplay-knob { width: 14px; height: 14px; border-radius: 50%; background: #0f172a; color: #fff; font-size: 8px; display: grid; place-items: center; transition: transform .18s; }
  .sh-autoplay-btn.on .sh-autoplay-knob { transform: translateX(16px); }
  .sh-time-txt { font-size: 12px; font-variant-numeric: tabular-nums; color: #fff; }
  input[type=range].sh-vol { -webkit-appearance: none; appearance: none; width: 62px; height: 2.5px; border-radius: 2px; background: linear-gradient(to right, #fff 100%, rgba(255,255,255,.3) 100%); outline: none; cursor: pointer; margin: 0 4px; }
  input[type=range].sh-vol::-webkit-slider-thumb { -webkit-appearance: none; appearance: none; width: 10px; height: 10px; border-radius: 50%; background: #fff; cursor: pointer; box-shadow: 0 0 4px rgba(0,0,0,.4); }
  input[type=range].sh-vol::-moz-range-thumb { width: 10px; height: 10px; border-radius: 50%; background: #fff; border: none; cursor: pointer; }
  .sh-glass-menu { position: absolute; right: 12px; bottom: 60px; width: 256px; z-index: 9; border-radius: 12px; background: rgba(15,23,42,.82); backdrop-filter: blur(16px); -webkit-backdrop-filter: blur(16px); border: 1px solid rgba(255,255,255,.2); box-shadow: 0 12px 28px rgba(0,0,0,.6); overflow: hidden; display: none; pointer-events: auto; }
  .sh-gm-list { max-height: 210px; overflow-y: auto; padding: 4px 0; }
  .sh-gm-left { display: flex; align-items: center; gap: 10px; min-width: 0; }
  .sh-switch { width: 32px; height: 18px; border-radius: 12px; background: rgba(255,255,255,.28); padding: 2px; display: inline-flex; align-items: center; transition: background .18s; }
  .sh-switch.on { background: #ff1744; }
  .sh-switch-dot { width: 14px; height: 14px; border-radius: 50%; background: #fff; transition: transform .18s; }
  .sh-switch.on .sh-switch-dot { transform: translateX(14px); }
  .sh-glass-menu.open { display: block; }
  .sh-gm-head { padding: 9px 12px; font-size: 12.5px; font-weight: 700; border-bottom: 1px solid rgba(255,255,255,.15); display: flex; align-items: center; gap: 8px; cursor: pointer; }
  .sh-gm-item { padding: 9px 12px; font-size: 12.5px; display: flex; justify-content: space-between; align-items: center; cursor: pointer; }
  .sh-gm-item:hover { background: rgba(255,255,255,.1); }
  .sh-gm-val { color: #cbd5e1; font-size: 11.5px; }
  .sh-linear-overlay { position: absolute; inset: 0; z-index: 7; background: #070a12; display: none; cursor: pointer; }
  .sh-toast { position: absolute; top: 14px; left: 14px; z-index: 10; background: rgba(15,23,42,.88); color: #fff; font-size: 12px; font-weight: 600; padding: 6px 12px; border-radius: 8px; border: 1px solid rgba(255,255,255,.2); pointer-events: none; opacity: 0; transition: opacity .2s ease; }
  .sh-toast.show { opacity: 1; }
  .sh-linear-overlay.active { display: block; }
  .sh-linear-overlay video, .sh-linear-overlay img { width: 100%; height: 100%; object-fit: cover; display: block; }
  .sh-ad-top-badge { position: absolute; top: 12px; left: 12px; background: rgba(15,23,42,.82); border: 1px solid rgba(255,255,255,.2); padding: 6px 10px; border-radius: 6px; font-size: 12px; display: flex; align-items: center; gap: 8px; }
  .sh-ad-tag { background: #f59e0b; color: #000; font-size: 10px; font-weight: 800; padding: 2px 5px; border-radius: 3px; }
  .sh-ad-cta { position: absolute; bottom: 18px; left: 12px; background: #4f46e5; color: #fff; border: none; padding: 8px 14px; border-radius: 8px; font-weight: 600; cursor: pointer; font-size: 12.5px; }
  .sh-ad-skip { position: absolute; bottom: 18px; right: 12px; background: rgba(15,23,42,.88); color: #fff; border: 1px solid rgba(255,255,255,.35); padding: 8px 14px; border-radius: 8px; font-weight: 600; cursor: pointer; font-size: 12.5px; }
  .sh-ad-play-gate { position: absolute; top: 50%; left: 50%; transform: translate(-50%,-50%); background: rgba(15,23,42,.9); color: #fff; border: 1px solid rgba(129,140,248,.6); padding: 12px 20px; border-radius: 99px; font-weight: 700; cursor: pointer; display: none; }
  .sh-ad-progress { position: absolute; left: 0; right: 0; bottom: 0; height: 3px; background: rgba(255,255,255,.2); }
  .sh-ad-progress-fill { height: 100%; background: #f59e0b; width: 0%; }
  .sh-cc-overlay { position: absolute; left: 50%; transform: translateX(-50%); bottom: 68px; z-index: 5; background: rgba(0,0,0,.8); color: #fff; padding: 5px 12px; border-radius: 4px; font-size: 13.5px; display: none; pointer-events: none; }
</style>
@endonce

<div id="{{ $playerId }}" class="sh-player-wrap show-controls" tabindex="0"
     data-sponsorhub-player="true"
     data-api-base-url="{{ $apiBaseUrl }}"
     data-client-id="{{ $clientId ?? '' }}"
     data-video-id="{{ $videoId }}"
     data-viewer-id="{{ $viewerId }}"
     data-ads-enabled="{{ ($adsEnabled && !empty($clientId)) ? '1' : '0' }}">
  <div class="sh-lshape-bg" data-role="lshape-bg">
    <div class="sh-lshape-vertical" data-role="lshape-vert"></div>
    <div class="sh-lshape-bottom" data-role="lshape-bot"></div>
    <button type="button" class="sh-lshape-close" data-role="lshape-close" title="Close Ad">×</button>
  </div>
  <div class="sh-video-slot" data-role="video-slot">
    <video data-role="main-video" src="{{ $src }}" @if($poster) poster="{{ $poster }}" @endif playsinline preload="metadata"></video>
  </div>
  <div class="sh-corner-logo" data-role="corner-logo"></div>
  <div class="sh-bottom-ticker paused" data-role="bottom-ticker">
    <div class="sh-ticker-tag">AD</div>
    <div class="sh-ticker-track"><span class="sh-ticker-text" data-role="ticker-text"></span></div>
  </div>
  <div class="sh-overlay-banner" data-role="overlay-banner">
    <img data-role="overlay-banner-img" alt="Banner Ad">
    <button type="button" class="sh-overlay-close" data-role="overlay-banner-close">×</button>
  </div>
  <div class="sh-toast" data-role="toast"></div>
  <div class="sh-cc-overlay" data-role="cc-overlay">{{ $subtitleText ?? 'Subtitles enabled' }}</div>
  <div class="sh-controls" data-role="controls">
    <div class="sh-controls-grad"></div>
    <div class="sh-center-controls">
      <button type="button" class="sh-circle-btn" data-role="btn-rew" data-tip="Rewind 10s (j)"><svg width="26" height="26" viewBox="0 0 24 24" fill="currentColor"><path d="M12 5V1L7 6l5 5V7c3.31 0 6 2.69 6 6s-2.69 6-6 6-6-2.69-6-6H4c0 4.42 3.58 8 8 8s8-3.58 8-8-3.58-8-8-8zm-1.1 11H10v-3.26l-1.01.31v-.69l1.77-.63h.14V16zm4.27-1.8c0 .59-.12 1.04-.35 1.35-.24.31-.58.47-1.03.47-.44 0-.78-.15-1.02-.46-.24-.31-.36-.75-.37-1.32v-.71c0-.59.12-1.04.35-1.35.24-.31.58-.46 1.03-.46s.79.15 1.03.46c.24.31.36.75.36 1.33v.69zm-.85-.82c0-.38-.05-.66-.14-.84-.09-.18-.23-.27-.41-.27s-.31.09-.4.26c-.09.17-.14.44-.14.8v.93c0 .38.05.66.14.84.09.18.23.27.41.27.18 0 .32-.09.41-.26.09-.17.13-.44.13-.81v-.92z"/></svg></button>
      <button type="button" class="sh-circle-btn play" data-role="btn-center-play" data-tip="Play (k)"><svg width="34" height="34" viewBox="0 0 24 24" fill="currentColor"><path d="M8 5v14l11-7z"/></svg></button>
      <button type="button" class="sh-circle-btn" data-role="btn-fwd" data-tip="Forward 10s (l)"><svg width="26" height="26" viewBox="0 0 24 24" fill="currentColor"><path d="M18 13c0 3.31-2.69 6-6 6s-6-2.69-6-6 2.69-6 6-6v4l5-5-5-5v4c-4.42 0-8 3.58-8 8s3.58 8 8 8 8-3.58 8-8h-2zm-7.1 3H10v-3.26l-1.01.31v-.69l1.77-.63h.14V16zm4.27-1.8c0 .59-.12 1.04-.35 1.35-.24.31-.58.47-1.03.47-.44 0-.78-.15-1.02-.46-.24-.31-.36-.75-.37-1.32v-.71c0-.59.12-1.04.35-1.35.24-.31.58-.46 1.03-.46s.79.15 1.03.46c.24.31.36.75.36 1.33v.69zm-.85-.82c0-.38-.05-.66-.14-.84-.09-.18-.23-.27-.41-.27s-.31.09-.4.26c-.09.17-.14.44-.14.8v.93c0 .38.05.66.14.84.09.18.23.27.41.27.18 0 .32-.09.41-.26.09-.17.13-.44.13-.81v-.92z"/></svg></button>
    </div>
    <div class="sh-glass-menu" data-role="glass-menu"></div>
    <div class="sh-bottom-controls">
      <div class="sh-seek-wrap" data-role="seek-wrap">
        <div class="sh-seek-preview" data-role="seek-preview">0:00</div>
        <div class="sh-seek-bg"><div class="sh-seek-buf" data-role="seek-buf"></div><div class="sh-seek-played" data-role="seek-played"><div class="sh-seek-thumb"></div></div></div>
      </div>
      <div class="sh-ctrl-row">
        <div class="sh-pill">
          <button type="button" class="sh-icon-btn" data-role="btn-play" data-tip="Play (k)"><svg width="20" height="20" viewBox="0 0 24 24" fill="currentColor"><path d="M8 5v14l11-7z"/></svg></button>
          <button type="button" class="sh-icon-btn" data-role="btn-mute" data-tip="Mute (m)"><svg width="19" height="19" viewBox="0 0 24 24" fill="currentColor"><path d="M3 9v6h4l5 5V4L7 9H3zm13.5 3c0-1.77-1.02-3.29-2.5-4.03v8.05c1.48-.73 2.5-2.25 2.5-4.02zM14 3.23v2.06c2.89.86 5 3.54 5 6.71s-2.11 5.85-5 6.71v2.06c4.01-.91 7-4.49 7-8.77s-2.99-7.86-7-8.77z"/></svg></button>
          <input class="sh-vol" data-role="vol-slider" type="range" min="0" max="1" step="0.05" value="1">
          <span class="sh-time-txt" data-role="time-txt">0:00 / 0:00</span>
        </div>
        <div class="sh-pill">
          @if($autoplayToggle)<button type="button" class="sh-autoplay-btn {{ $autoplayDefault ? 'on' : '' }}" data-role="btn-autoplay" data-tip="Autoplay is on"><span class="sh-autoplay-knob">▶</span></button>@endif
          @if($subtitlesAvailable)<button type="button" class="sh-icon-btn" data-role="btn-cc" data-tip="Subtitles/CC (c)"><svg width="19" height="19" viewBox="0 0 24 24" fill="currentColor"><path d="M19 4H5a2 2 0 0 0-2 2v12a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2V6a2 2 0 0 0-2-2zm-8 7H9.5v-.5h-2v3h2V13H11v1c0 .55-.45 1-1 1H7c-.55 0-1-.45-1-1v-4c0-.55.45-1 1-1h3c.55 0 1 .45 1 1v1zm7 0h-1.5v-.5h-2v3h2V13H18v1c0 .55-.45 1-1 1h-3c-.55 0-1-.45-1-1v-4c0-.55.45-1 1-1h3c.55 0 1 .45 1 1v1z"/></svg></button>@endif
          <button type="button" class="sh-icon-btn" data-role="btn-speed" data-tip="Playback speed">1x</button>
          <button type="button" class="sh-icon-btn" data-role="btn-settings" data-tip="Settings"><svg width="19" height="19" viewBox="0 0 24 24" fill="currentColor"><path d="M19.14 12.94c.04-.31.06-.63.06-.94 0-.31-.02-.63-.06-.94l2.03-1.58a.49.49 0 0 0 .12-.61l-1.92-3.32a.49.49 0 0 0-.59-.22l-2.39.96a7.02 7.02 0 0 0-1.62-.94l-.36-2.54a.48.48 0 0 0-.48-.41h-3.84a.48.48 0 0 0-.48.41l-.36 2.54c-.59.24-1.13.57-1.62.94l-2.39-.96a.49.49 0 0 0-.59.22L2.74 8.87a.48.48 0 0 0 .12.61l2.03 1.58c-.05.31-.07.63-.07.94s.02.63.07.94l-2.03 1.58a.49.49 0 0 0-.12.61l1.92 3.32c.12.22.37.29.59.22l2.39-.96c.5.38 1.03.7 1.62.94l.36 2.54c.05.24.24.41.48.41h3.84c.24 0 .44-.17.48-.41l.36-2.54c.59-.24 1.13-.56 1.62-.94l2.39.96c.22.08.47 0 .59-.22l1.92-3.32a.49.49 0 0 0-.12-.61l-2.01-1.58zM12 15.6A3.6 3.6 0 1 1 12 8.4a3.6 3.6 0 0 1 0 7.2z"/></svg></button>
          <button type="button" class="sh-icon-btn" data-role="btn-fs" data-tip="Full screen (f)"><svg width="19" height="19" viewBox="0 0 24 24" fill="currentColor"><path d="M7 14H5v5h5v-2H7v-3zm-2-4h2V7h3V5H5v5zm12 7h-3v2h5v-5h-2v3zM14 5v2h3v3h2V5h-5z"/></svg></button>
        </div>
      </div>
    </div>
  </div>
  <div class="sh-linear-overlay" data-role="linear-overlay">
    <video data-role="ad-video" playsinline style="display:none"></video>
    <img data-role="ad-image" alt="Ad Creative" style="display:none">
    <div class="sh-ad-top-badge"><span class="sh-ad-tag" data-role="ad-tag">AD</span><span data-role="ad-title">Sponsored</span></div>
    <button type="button" class="sh-ad-play-gate" data-role="ad-play-gate">▶ Play Sponsored Ad</button>
    <button type="button" class="sh-ad-cta" data-role="ad-cta">Learn More</button>
    <button type="button" class="sh-ad-skip" data-role="ad-skip">Skip in 5s</button>
    <div class="sh-ad-progress"><div class="sh-ad-progress-fill" data-role="ad-prog-fill"></div></div>
  </div>
</div>

<script>
(() => {
  const root = document.getElementById(@json($playerId));
  if (!root) return;
  const q = r => root.querySelector(`[data-role="${r}"]`);
  const video = q('main-video'), adVideo = q('ad-video'), adImage = q('ad-image'), gm = q('glass-menu');
  const cfg = {
    apiBaseUrl: @json($apiBaseUrl), clientId: @json($clientId), videoId: @json($videoId),
    viewerId: @json($viewerId), adsEnabled: @json($adsEnabled && !empty($clientId)),
    companionTarget: @json($companionTarget), qualities: @json($qualities), subtitlesAvailable: @json($subtitlesAvailable),
  };
  let sessionToken = null, manifest = null, activeLinear = null, activeOverlay = null;
  let firedSlots = new Set(), skipTimer = null, fsTimer = null, hideTimer = null, canSkip = false;
  let selectedQuality = cfg.qualities[0] || 'Auto (1080p)', ccOn = false, autoplayOn = @json($autoplayDefault), ambientOn = true, loopOn = false, sleepMin = 0, sleepHandle = null, menuPage = 'root', showRemaining = false;
  const svgPlay20 = '<svg width="20" height="20" viewBox="0 0 24 24" fill="currentColor"><path d="M8 5v14l11-7z"/></svg>';
  const svgPause20 = '<svg width="20" height="20" viewBox="0 0 24 24" fill="currentColor"><path d="M6 19h4V5H6v14zm8-14v14h4V5h-4z"/></svg>';
  const svgPlay34 = '<svg width="34" height="34" viewBox="0 0 24 24" fill="currentColor"><path d="M8 5v14l11-7z"/></svg>';
  const svgPause34 = '<svg width="34" height="34" viewBox="0 0 24 24" fill="currentColor"><path d="M6 19h4V5H6v14zm8-14v14h4V5h-4z"/></svg>';
  const mi = {
    sleep: '<svg width="17" height="17" viewBox="0 0 24 24" fill="currentColor"><path d="M12.34 2.02C6.59 1.82 2 6.42 2 12c0 5.52 4.48 10 10 10 3.71 0 6.93-2.02 8.66-5.02-7.51-.25-12.09-8.43-8.32-14.96z"/></svg>',
    speed: '<svg width="17" height="17" viewBox="0 0 24 24" fill="currentColor"><path d="M20.38 8.57l-1.23 1.85a8 8 0 0 1-.22 7.58H5.07A8 8 0 0 1 15.58 6.85l1.85-1.23A10 10 0 0 0 3.35 19a2 2 0 0 0 1.72 1h13.85a2 2 0 0 0 1.74-1 10 10 0 0 0-.27-10.44zm-9.79 6.84a2 2 0 0 0 2.83 0l5.66-8.49-8.49 5.66a2 2 0 0 0 0 2.83z"/></svg>',
    cc: '<svg width="17" height="17" viewBox="0 0 24 24" fill="currentColor"><path d="M19 4H5a2 2 0 0 0-2 2v12a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2V6a2 2 0 0 0-2-2zm-8 7H9.5v-.5h-2v3h2V13H11v1c0 .55-.45 1-1 1H7c-.55 0-1-.45-1-1v-4c0-.55.45-1 1-1h3c.55 0 1 .45 1 1v1zm7 0h-1.5v-.5h-2v3h2V13H18v1c0 .55-.45 1-1 1h-3c-.55 0-1-.45-1-1v-4c0-.55.45-1 1-1h3c.55 0 1 .45 1 1v1z"/></svg>',
    amb: '<svg width="17" height="17" viewBox="0 0 24 24" fill="currentColor"><path d="M19 9l1.25-2.75L23 5l-2.75-1.25L19 1l-1.25 2.75L15 5l2.75 1.25L19 9zm-7.5.5L9 4 6.5 9.5 1 12l5.5 2.5L9 20l2.5-5.5L17 12l-5.5-2.5z"/></svg>',
    loop: '<svg width="17" height="17" viewBox="0 0 24 24" fill="currentColor"><path d="M7 7h10v3l4-4-4-4v3H5v6h2V7zm10 10H7v-3l-4 4 4 4v-3h12v-6h-2v4z"/></svg>',
    tune: '<svg width="17" height="17" viewBox="0 0 24 24" fill="currentColor"><path d="M3 17v2h6v-2H3zM3 5v2h10V5H3zm10 16v-2h8v-2h-8v-2h-2v6h2zM7 9v2H3v2h4v2h2V9H7zm14 4v-2H11v2h10zm-6-4h2V7h4V5h-4V3h-2v6z"/></svg>',
    chk: '<svg width="16" height="16" viewBox="0 0 24 24" fill="currentColor"><path d="M9 16.17L4.83 12l-1.42 1.41L9 19 21 7l-1.41-1.41z"/></svg>',
  };

  const emit = (n, d) => root.dispatchEvent(new CustomEvent(n, { detail: d, bubbles: true }));
  const fmt = s => (!isFinite(s) || s < 0) ? '0:00' : `${Math.floor(s/60)}:${Math.floor(s%60)<10?'0':''}${Math.floor(s%60)}`;
  const uuidv4 = () => crypto.randomUUID ? crypto.randomUUID() : 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, c => { const r = Math.random()*16|0; return (c==='x'?r:(r&0x3|0x8)).toString(16); });

  async function track(ad, eventType, pos = 0) {
    if (!sessionToken || !manifest || !ad) return;
    try {
      const res = await fetch(`${cfg.apiBaseUrl}/api/v1/ads/events`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', 'Accept': 'application/json', 'Authorization': `Bearer ${sessionToken}` },
        body: JSON.stringify({ manifest_token: manifest.manifest_token, events: [{ event_uuid: uuidv4(), slot_id: ad.slot_id, placement_id: ad.placement_id, creative_id: ad.creative_uuid, event_type: eventType, position_seconds: Math.floor(pos) }] })
      });
      emit('sponsorhub:ad-event', { eventType, ad, response: await res.json() });
    } catch (e) { emit('sponsorhub:error', { message: e.message }); }
  }

  function showControls() {
    root.classList.add('show-controls'); clearTimeout(hideTimer);
    if (!video.paused && !activeLinear && !gm.classList.contains('open')) hideTimer = setTimeout(() => root.classList.remove('show-controls'), 2500);
  }
  const togglePlay = () => { if (!activeLinear) { if (video.paused) video.play(); else video.pause(); } };
  function setVol(v) { const c = Math.max(0, Math.min(1, Math.round(v*20)/20)); video.volume = c; video.muted = c === 0; q('vol-slider').value = c; updateVolIcon(); showControls(); }

  root.addEventListener('mousemove', showControls);
  root.addEventListener('mouseleave', () => { if (!video.paused && !gm.classList.contains('open')) root.classList.remove('show-controls'); });
  q('video-slot').onclick = () => { if (gm.classList.contains('open')) { gm.classList.remove('open'); return; } togglePlay(); showControls(); };
  q('btn-play').onclick = q('btn-center-play').onclick = e => { e.stopPropagation(); togglePlay(); };
  q('btn-rew').onclick = e => { e.stopPropagation(); video.currentTime = Math.max(0, video.currentTime - 10); showControls(); };
  q('btn-fwd').onclick = e => { e.stopPropagation(); video.currentTime = Math.min(video.duration || 0, video.currentTime + 10); showControls(); };
  q('btn-mute').onclick = e => { e.stopPropagation(); video.muted = !video.muted; updateVolIcon(); };
  q('vol-slider').oninput = e => setVol(parseFloat(e.target.value));
  if (q('btn-autoplay')) q('btn-autoplay').onclick = e => { e.stopPropagation(); autoplayOn = !autoplayOn; q('btn-autoplay').classList.toggle('on', autoplayOn); q('btn-autoplay').querySelector('.sh-autoplay-knob').textContent = autoplayOn ? '▶' : '⏸'; q('btn-autoplay').dataset.tip = autoplayOn ? 'Autoplay is on' : 'Autoplay is off'; emit('sponsorhub:autoplay-change', { enabled: autoplayOn }); };
  if (q('btn-cc')) q('btn-cc').onclick = e => { e.stopPropagation(); ccOn = !ccOn; q('btn-cc').classList.toggle('active', ccOn); q('cc-overlay').style.display = ccOn ? 'block' : 'none'; };
  const svgFsEnter = '<svg width="19" height="19" viewBox="0 0 24 24" fill="currentColor"><path d="M7 14H5v5h5v-2H7v-3zm-2-4h2V7h3V5H5v5zm12 7h-3v2h5v-5h-2v3zM14 5v2h3v3h2V5h-5z"/></svg>';
  const svgFsExit = '<svg width="19" height="19" viewBox="0 0 24 24" fill="currentColor"><path d="M5 16h3v3h2v-5H5v2zm3-8H5v2h5V5H8v3zm6 11h2v-3h3v-2h-5v5zm2-11V5h-2v5h5V8h-3z"/></svg>';
  const svgVolOn = '<svg width="19" height="19" viewBox="0 0 24 24" fill="currentColor"><path d="M3 9v6h4l5 5V4L7 9H3zm13.5 3c0-1.77-1.02-3.29-2.5-4.03v8.05c1.48-.73 2.5-2.25 2.5-4.02zM14 3.23v2.06c2.89.86 5 3.54 5 6.71s-2.11 5.85-5 6.71v2.06c4.01-.91 7-4.49 7-8.77s-2.99-7.86-7-8.77z"/></svg>';
  const svgVolOff = '<svg width="19" height="19" viewBox="0 0 24 24" fill="currentColor"><path d="M16.5 12c0-1.77-1.02-3.29-2.5-4.03v2.21l2.45 2.45c.03-.2.05-.41.05-.63zm2.5 0c0 .94-.2 1.82-.54 2.64l1.51 1.51C20.63 14.91 21 13.5 21 12c0-4.28-2.99-7.86-7-8.77v2.06c2.89.86 5 3.54 5 6.71zM4.27 3L3 4.27 7.73 9H3v6h4l5 5v-6.73l4.25 4.25c-.67.52-1.42.93-2.25 1.18v2.06c1.38-.31 2.63-.95 3.69-1.81L19.73 21 21 19.73l-9-9L4.27 3zM12 4L9.91 6.09 12 8.18V4z"/></svg>';
  const paintVol = () => { const pct = Math.round((video.muted ? 0 : video.volume) * 100); q('vol-slider').style.background = `linear-gradient(to right, #fff ${pct}%, rgba(255,255,255,.3) ${pct}%)`; };
  const updateVolIcon = () => { const m = video.muted || video.volume === 0; q('btn-mute').innerHTML = m ? svgVolOff : svgVolOn; q('btn-mute').dataset.tip = m ? 'Unmute (m)' : 'Mute (m)'; paintVol(); };
  q('time-txt').style.cursor = 'pointer'; q('time-txt').onclick = e => { e.stopPropagation(); showRemaining = !showRemaining; };
  paintVol();
  const updateFsIcon = () => {
    const isFs = document.fullscreenElement === root;
    q('btn-fs').innerHTML = isFs ? svgFsExit : svgFsEnter;
    q('btn-fs').dataset.tip = isFs ? 'Exit full screen (f)' : 'Full screen (f)';
  };
  document.addEventListener('fullscreenchange', updateFsIcon);
  q('btn-fs').onclick = e => { e.stopPropagation(); if (!document.fullscreenElement) root.requestFullscreen(); else document.exitFullscreen(); };
  q('seek-wrap').onclick = e => { const r = q('seek-wrap').getBoundingClientRect(); if (video.duration) video.currentTime = Math.max(0, Math.min(1, (e.clientX - r.left)/r.width)) * video.duration; };
  q('seek-wrap').onmousemove = e => { if (!video.duration) return; const r = q('seek-wrap').getBoundingClientRect(); const f = Math.max(0, Math.min(1, (e.clientX - r.left)/r.width)); const sp = q('seek-preview'); sp.textContent = fmt(f * video.duration); sp.style.left = `${Math.max(22, Math.min(r.width - 22, f * r.width))}px`; sp.style.display = 'block'; };
  q('seek-wrap').onmouseleave = () => { q('seek-preview').style.display = 'none'; };

  document.addEventListener('keydown', e => {
    if (['INPUT','TEXTAREA','SELECT'].includes(document.activeElement?.tagName) || activeLinear) return;
    const k = e.key;
    if (k === ' ' || k === 'k' || k === 'K') { e.preventDefault(); togglePlay(); showControls(); }
    else if (k === 'ArrowLeft' || k === 'j' || k === 'J') { e.preventDefault(); video.currentTime = Math.max(0, video.currentTime - 10); showControls(); }
    else if (k === 'ArrowRight' || k === 'l' || k === 'L') { e.preventDefault(); video.currentTime = Math.min(video.duration || 0, video.currentTime + 10); showControls(); }
    else if (k === 'ArrowUp') { e.preventDefault(); setVol((video.muted ? 0 : video.volume) + 0.1); }
    else if (k === 'ArrowDown') { e.preventDefault(); setVol((video.muted ? 0 : video.volume) - 0.1); }
    else if (k === 'm' || k === 'M') { e.preventDefault(); video.muted = !video.muted; updateVolIcon(); showControls(); }
    else if (k === 'f' || k === 'F') { e.preventDefault(); q('btn-fs').click(); }
    else if ((k === 'c' || k === 'C') && q('btn-cc')) { e.preventDefault(); q('btn-cc').click(); }
  });

  function renderMenu() {
    if (menuPage === 'sleep') {
      gm.innerHTML = `<div class="sh-gm-head" data-back="1">‹ Sleep timer</div><div class="sh-gm-list">` + [0,10,15,30,45,60].map(m => `<div class="sh-gm-item" data-sl="${m}"><span class="sh-gm-left">${sleepMin===m?mi.chk:mi.sleep}<span>${m===0?'Off':(m===60?'1 hour':m+' minutes')}</span></span></div>`).join('') + `</div>`;
      gm.querySelector('[data-back]').onclick = () => { menuPage = 'root'; renderMenu(); };
      gm.querySelectorAll('[data-sl]').forEach(el => el.onclick = () => {
        sleepMin = parseInt(el.dataset.sl, 10); clearTimeout(sleepHandle);
        if (sleepMin > 0) sleepHandle = setTimeout(() => video.pause(), sleepMin * 60000);
        gm.classList.remove('open'); q('btn-settings').classList.remove('active'); menuPage = 'root';
      });
    } else if (menuPage === 'speed') {
      gm.innerHTML = `<div class="sh-gm-head" data-back="1">‹ Playback speed</div><div class="sh-gm-list">` + [0.25,0.5,0.75,1,1.25,1.5,1.75,2].map(s => `<div class="sh-gm-item" data-s="${s}"><span class="sh-gm-left">${video.playbackRate===s?mi.chk:mi.speed}<span>${s===1?'Normal (1x)':s+'x'}</span></span></div>`).join('') + `</div>`;
      gm.querySelector('[data-back]').onclick = () => { menuPage = 'root'; renderMenu(); };
      gm.querySelectorAll('[data-s]').forEach(el => el.onclick = () => { video.playbackRate = parseFloat(el.dataset.s); q('btn-speed').textContent = video.playbackRate + 'x'; gm.classList.remove('open'); q('btn-settings').classList.remove('active'); menuPage = 'root'; });
    } else if (menuPage === 'quality') {
      gm.innerHTML = `<div class="sh-gm-head" data-back="1">‹ Quality</div><div class="sh-gm-list">` + cfg.qualities.map(ql => `<div class="sh-gm-item" data-q="${ql}"><span class="sh-gm-left">${selectedQuality===ql?mi.chk:mi.tune}<span>${ql}</span></span></div>`).join('') + `</div>`;
      gm.querySelector('[data-back]').onclick = () => { menuPage = 'root'; renderMenu(); };
      gm.querySelectorAll('[data-q]').forEach(el => el.onclick = () => {
        selectedQuality = el.dataset.q;
        gm.classList.remove('open'); q('btn-settings').classList.remove('active'); menuPage = 'root';
        const t = video.currentTime || 0, wasPlaying = !video.paused, rate = video.playbackRate, vol = video.volume, muted = video.muted;
        const baseSrc = video.getAttribute('data-base-src') || video.src.split('?')[0];
        video.setAttribute('data-base-src', baseSrc);
        video.src = `${baseSrc}?quality=${encodeURIComponent(selectedQuality)}`;
        video.load();
        const restore = () => { video.currentTime = t; video.playbackRate = rate; video.volume = vol; video.muted = muted; if (wasPlaying) video.play().catch(() => {}); };
        video.addEventListener('loadedmetadata', restore, { once: true });
        const toast = q('toast'); toast.textContent = `Quality: ${selectedQuality}`; toast.classList.add('show'); clearTimeout(root._toastTimer); root._toastTimer = setTimeout(() => toast.classList.remove('show'), 1800);
        emit('sponsorhub:quality-change', { quality: selectedQuality });
      });
    } else {
      gm.innerHTML = `<div class="sh-gm-head">Playback Settings</div><div class="sh-gm-list">` +
        `<div class="sh-gm-item" data-nav="sleep"><span class="sh-gm-left">${mi.sleep}<span>Sleep timer</span></span><span class="sh-gm-val">${sleepMin===0?'Off':(sleepMin===60?'1h':sleepMin+'m')} ›</span></div>` +
        `<div class="sh-gm-item" data-nav="speed"><span class="sh-gm-left">${mi.speed}<span>Playback speed</span></span><span class="sh-gm-val">${video.playbackRate===1?'Normal':video.playbackRate+'x'} ›</span></div>` +
        (cfg.subtitlesAvailable ? `<div class="sh-gm-item" data-cc="1"><span class="sh-gm-left">${mi.cc}<span>Subtitles/CC</span></span><span class="sh-gm-val">${ccOn?'On':'Off'} ›</span></div>` : '') +
        `<div class="sh-gm-item" data-amb="1"><span class="sh-gm-left">${mi.amb}<span>Ambient mode</span></span><span class="sh-switch ${ambientOn?'on':''}"><span class="sh-switch-dot"></span></span></div>` +
        `<div class="sh-gm-item" data-loop="1"><span class="sh-gm-left">${mi.loop}<span>Loop video</span></span><span class="sh-switch ${loopOn?'on':''}"><span class="sh-switch-dot"></span></span></div>` +
        (cfg.qualities.length ? `<div class="sh-gm-item" data-nav="quality"><span class="sh-gm-left">${mi.tune}<span>Quality</span></span><span class="sh-gm-val">${selectedQuality} ›</span></div>` : '') + `</div>`;
      const sl = gm.querySelector('[data-nav="sleep"]'); if (sl) sl.onclick = () => { menuPage = 'sleep'; renderMenu(); };
      const sp = gm.querySelector('[data-nav="speed"]'); if (sp) sp.onclick = () => { menuPage = 'speed'; renderMenu(); };
      const ql = gm.querySelector('[data-nav="quality"]'); if (ql) ql.onclick = () => { menuPage = 'quality'; renderMenu(); };
      const cc = gm.querySelector('[data-cc]'); if (cc) cc.onclick = () => { q('btn-cc').click(); renderMenu(); };
      const amb = gm.querySelector('[data-amb]'); if (amb) amb.onclick = () => { ambientOn = !ambientOn; root.style.boxShadow = ambientOn ? '0 12px 48px rgba(99,102,241,.35)' : '0 12px 32px rgba(0,0,0,.55)'; renderMenu(); };
      const lp = gm.querySelector('[data-loop]'); if (lp) lp.onclick = () => { loopOn = !loopOn; video.loop = loopOn; renderMenu(); };
    }
  }
  q('btn-settings').onclick = e => { e.stopPropagation(); gm.classList.toggle('open'); if (gm.classList.contains('open')) { menuPage = 'root'; renderMenu(); } };
  q('btn-speed').onclick = e => { e.stopPropagation(); gm.classList.add('open'); menuPage = 'speed'; renderMenu(); };

  function startLinearAd(ad, resumeAfter) {
    if (activeLinear) return;
    activeLinear = { ad, resumeAfter }; firedSlots.add(ad.slot_id);
    video.pause(); closeOverlay();
    q('linear-overlay').classList.add('active');
    q('ad-tag').textContent = ad.ad_format === 'rewarded' ? 'REWARDED' : 'AD';
    q('ad-title').textContent = `${ad.metadata?.advertiser_name || 'SponsorHub'} • ${ad.metadata?.campaign_title || ad.ad_format}`;
    q('ad-cta').textContent = ad.metadata?.cta_text || 'Learn More';
    const openAdLink = e => { if (e) e.stopPropagation(); track(ad, 'click', adVideo.currentTime || 0); if (ad.click_url) window.open(ad.click_url, '_blank', 'noopener,noreferrer'); };
    q('linear-overlay').onclick = openAdLink;
    q('ad-cta').onclick = openAdLink;
    canSkip = false;
    let skipSec = ad.ad_format === 'rewarded' ? 0 : (ad.skip_after_seconds || 5);
    q('ad-skip').style.display = ad.ad_format === 'rewarded' ? 'none' : 'block';
    clearInterval(skipTimer);
    if (ad.ad_format !== 'rewarded') {
      q('ad-skip').textContent = `Skip in ${skipSec}s`;
      skipTimer = setInterval(() => { skipSec--; if (skipSec <= 0) { clearInterval(skipTimer); canSkip = true; q('ad-skip').textContent = 'Skip Ad ⏭'; } else q('ad-skip').textContent = `Skip in ${skipSec}s`; }, 1000);
    }
    if (ad.creative_type === 'video' && ad.media_url) {
      adImage.style.display = 'none'; adVideo.style.display = 'block'; adVideo.src = ad.media_url; adVideo.currentTime = 0;
      adVideo.play().then(() => { q('ad-play-gate').style.display = 'none'; track(ad, 'impression', 0); })
        .catch(() => { q('ad-play-gate').style.display = 'block'; q('ad-play-gate').onclick = e => { e.stopPropagation(); q('ad-play-gate').style.display = 'none'; adVideo.play(); track(ad, 'impression', 0); }; });
    } else {
      adVideo.style.display = 'none'; adImage.style.display = 'block'; adImage.src = ad.media_url || '';
      track(ad, 'impression', 0); clearTimeout(fsTimer); fsTimer = setTimeout(() => finishLinearAd('complete'), (ad.duration_seconds || 8) * 1000);
    }
  }
  function finishLinearAd(reason) {
    if (!activeLinear) return;
    const { ad, resumeAfter } = activeLinear;
    clearInterval(skipTimer); clearTimeout(fsTimer); adVideo.pause();
    track(ad, reason, adVideo.currentTime || 0);
    q('linear-overlay').classList.remove('active'); activeLinear = null;
    if (resumeAfter) video.play().catch(() => {});
  }
  q('ad-skip').onclick = e => { e.stopPropagation(); if (canSkip) finishLinearAd('skip'); };
  adVideo.onended = () => finishLinearAd('complete');
  adVideo.ontimeupdate = () => { if (adVideo.duration) q('ad-prog-fill').style.width = `${(adVideo.currentTime/adVideo.duration)*100}%`; };

  function openLShape(ad) {
    activeOverlay = ad; firedSlots.add(ad.slot_id);
    q('lshape-vert').innerHTML = `<img src="${ad.media_url}" alt="Vertical Ad">`;
    q('lshape-bot').innerHTML = `<img src="${ad.bottom_media_url || ad.media_url}" alt="Bottom Ad">`;
    q('lshape-vert').onclick = q('lshape-bot').onclick = () => { track(ad, 'click', video.currentTime); if (ad.click_url) window.open(ad.click_url, '_blank'); };
    q('lshape-close').style.display = ad.metadata?.allow_close === false ? 'none' : 'block';
    q('lshape-bg').classList.add('active'); q('video-slot').classList.add('lshape-open'); q('bottom-ticker').style.display = 'none';
    track(ad, 'impression', video.currentTime);
  }
  function openBanner(ad) {
    activeOverlay = ad; firedSlots.add(ad.slot_id);
    q('overlay-banner-img').src = ad.media_url;
    q('overlay-banner-img').onclick = () => { track(ad, 'click', video.currentTime); if (ad.click_url) window.open(ad.click_url, '_blank'); };
    q('overlay-banner').style.display = 'block'; track(ad, 'impression', video.currentTime);
  }
  function closeOverlay() {
    q('lshape-bg').classList.remove('active'); q('video-slot').classList.remove('lshape-open'); q('overlay-banner').style.display = 'none'; activeOverlay = null;
    if (manifest?.ads?.some(a => a.ad_format === 'bottom_ticker')) q('bottom-ticker').style.display = 'flex';
  }
  q('lshape-close').onclick = q('overlay-banner-close').onclick = e => { e.stopPropagation(); closeOverlay(); };

  video.onplay = () => { q('btn-play').innerHTML = svgPause20; q('btn-center-play').innerHTML = svgPause34; q('btn-play').dataset.tip = q('btn-center-play').dataset.tip = 'Pause (k)'; q('bottom-ticker').classList.remove('paused'); showControls(); };
  video.onpause = () => { q('btn-play').innerHTML = svgPlay20; q('btn-center-play').innerHTML = svgPlay34; q('btn-play').dataset.tip = q('btn-center-play').dataset.tip = 'Play (k)'; q('bottom-ticker').classList.add('paused'); root.classList.add('show-controls'); };
  video.onprogress = () => { if (video.duration && video.buffered.length) q('seek-buf').style.width = `${(video.buffered.end(video.buffered.length - 1)/video.duration)*100}%`; };
  video.ontimeupdate = () => {
    const pos = video.currentTime, dur = video.duration || 0;
    q('time-txt').textContent = showRemaining ? `-${fmt(Math.max(0, dur - pos))} / ${fmt(dur)}` : `${fmt(pos)} / ${fmt(dur)}`;
    if (dur) q('seek-played').style.width = `${(pos/dur)*100}%`;
    if (!manifest || activeLinear || video.paused) return;
    for (const ad of manifest.ads) {
      if (firedSlots.has(ad.slot_id)) continue;
      if ((ad.ad_format === 'mid_roll' || ad.ad_format === 'fullscreen') && pos >= ad.trigger_at_seconds) { startLinearAd(ad, true); break; }
      if (ad.ad_format === 'l_shape' && !activeOverlay && pos >= ad.trigger_at_seconds) { openLShape(ad); break; }
      if (ad.ad_format === 'overlay_banner' && !activeOverlay && pos >= ad.trigger_at_seconds) { openBanner(ad); break; }
    }
  };
  video.onended = () => {
    if (!manifest) return;
    const post = manifest.ads.find(a => a.ad_format === 'post_roll' && !firedSlots.has(a.slot_id));
    if (post) startLinearAd(post, false);
  };
  root.sponsorHubShowRewarded = () => { const rew = manifest?.ads?.find(a => a.ad_format === 'rewarded'); if (rew) startLinearAd(rew, !video.paused); };
  root.sponsorHubTriggerAd = format => {
    if (!manifest?.ads) return false;
    const ad = manifest.ads.find(a => a.ad_format === format);
    if (!ad) return false;
    if (activeLinear) finishLinearAd('skip');
    closeOverlay();
    if (format === 'l_shape') { openLShape(ad); return true; }
    if (format === 'overlay_banner') { openBanner(ad); return true; }
    if (format === 'corner_logo') { q('corner-logo').innerHTML = `<img src="${ad.media_url}" alt="Sponsor Logo">`; q('corner-logo').style.display = 'block'; return true; }
    if (format === 'bottom_ticker') { q('ticker-text').textContent = ad.ticker_text || ''; q('bottom-ticker').style.display = 'flex'; return true; }
    startLinearAd(ad, !video.paused);
    return true;
  };
  root.sponsorHubReloadAds = async () => {
    if (activeLinear) finishLinearAd('skip');
    closeOverlay();
    firedSlots.clear();
    await initAds();
  };

  async function initAds() {
    if (!cfg.adsEnabled) return;
    try {
      const sRes = await fetch(`${cfg.apiBaseUrl}/api/v1/ads/session`, { method: 'POST', headers: { 'Content-Type': 'application/json', 'Accept': 'application/json', 'X-SH-Client-Id': cfg.clientId }, body: JSON.stringify({ viewer_id: cfg.viewerId, device_fingerprint: 'laravel_blade_sdk', platform: 'web' }) });
      const sJson = await sRes.json(); sessionToken = sJson?.data?.session_token; if (!sessionToken) return;
      const mRes = await fetch(`${cfg.apiBaseUrl}/api/v1/ads/manifest`, { method: 'POST', headers: { 'Content-Type': 'application/json', 'Accept': 'application/json', 'Authorization': `Bearer ${sessionToken}` }, body: JSON.stringify({ video_id: cfg.videoId, video_duration_seconds: 52, platform: 'web', engine: 'video_player', supported_codecs: ['video/webm','video/mp4'] }) });
      const mJson = await mRes.json(); manifest = mJson?.data; if (!manifest) return;
      emit('sponsorhub:manifest-loaded', { manifest });
      const p = manifest.policy || {};
      const logo = manifest.ads.find(a => a.ad_format === 'corner_logo');
      if (logo && p.logo_visible) { q('corner-logo').innerHTML = `<img src="${logo.media_url}" alt="Sponsor Logo">`; q('corner-logo').style.display = 'block'; q('corner-logo').onclick = () => { track(logo, 'click', video.currentTime); if (logo.click_url) window.open(logo.click_url, '_blank'); }; }
      const ticker = manifest.ads.find(a => a.ad_format === 'bottom_ticker');
      if (ticker) { q('ticker-text').textContent = ticker.ticker_text || ''; q('bottom-ticker').style.display = 'flex'; q('bottom-ticker').onclick = () => { track(ticker, 'click', video.currentTime); if (ticker.click_url) window.open(ticker.click_url, '_blank'); }; }
      const comp = manifest.ads.find(a => a.ad_format === 'companion');
      if (comp && cfg.companionTarget) {
        const el = document.querySelector(cfg.companionTarget);
        if (el) { el.innerHTML = `<div style="background:linear-gradient(135deg,#1e1b4b,#312e81);border:1px solid rgba(129,140,248,.4);border-radius:12px;padding:14px;cursor:pointer"><div style="font-size:10px;font-weight:800;color:#fbbf24;margin-bottom:4px">SPONSORED • ${comp.metadata?.advertiser_name || ''}</div><div style="font-weight:700;font-size:14px;color:#fff;margin-bottom:4px">${comp.metadata?.campaign_title || 'Partner Offer'}</div><div style="font-size:12px;color:#cbd5e1">${comp.metadata?.description || ''}</div></div>`; el.onclick = () => { track(comp, 'click', video.currentTime); if (comp.click_url) window.open(comp.click_url, '_blank'); }; }
      }
      const pre = manifest.ads.find(a => a.ad_format === 'pre_roll');
      if (pre) startLinearAd(pre, false);
    } catch (err) { emit('sponsorhub:error', { message: err.message }); }
  }
  initAds();
})();
</script>