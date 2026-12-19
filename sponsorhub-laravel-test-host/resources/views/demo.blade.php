<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>SponsorHub — Laravel Package Web Video Player Demo</title>
<style>
  * { box-sizing: border-box; margin: 0; padding: 0; }
  body { background: #0b0f17; color: #f8fafc; font-family: "Segoe UI", system-ui, sans-serif; min-height: 100vh; }
  header { background: #0f1623; border-bottom: 1px solid rgba(255,255,255,.12); padding: 12px 24px; display: flex; align-items: center; justify-content: space-between; }
  .brand { display: flex; align-items: center; gap: 10px; font-weight: 800; font-size: 18px; }
  .brand-icon { width: 32px; height: 32px; border-radius: 8px; background: linear-gradient(135deg,#6366f1,#4f46e5); display: grid; place-items: center; }
  .badge { font-size: 11px; padding: 3px 9px; border-radius: 99px; background: rgba(99,102,241,.2); border: 1px solid rgba(129,140,248,.4); color: #a5b4fc; font-weight: 600; }
  .pill { font-size: 12px; padding: 5px 12px; border-radius: 99px; background: rgba(16,185,129,.15); border: 1px solid rgba(16,185,129,.4); color: #34d399; font-weight: 600; }
  main { max-width: 1320px; margin: 24px auto; padding: 0 20px; display: grid; grid-template-columns: minmax(0, 7fr) minmax(300px, 4fr); gap: 24px; }
  @media (max-width: 960px) { main { grid-template-columns: 1fr; } }
  .card { background: #131a26; border: 1px solid rgba(255,255,255,.12); border-radius: 14px; padding: 16px; margin-bottom: 16px; }
  .card h3 { font-size: 15px; margin-bottom: 8px; }
  .card p { font-size: 13px; color: #94a3b8; line-height: 1.45; }
  .policy-row { display: flex; justify-content: space-between; padding: 5px 0; font-size: 12.5px; border-bottom: 1px solid rgba(255,255,255,.06); }
  .policy-row span:first-child { color: #94a3b8; }
  .btn-primary { width: 100%; margin-top: 12px; padding: 11px; border-radius: 10px; border: none; background: #4f46e5; color: #fff; font-weight: 700; cursor: pointer; }
  .log-box { max-height: 140px; overflow-y: auto; font-family: monospace; font-size: 11px; color: #94a3b8; background: #090d16; padding: 8px; border-radius: 8px; margin-top: 8px; }
  .chip-row { display: flex; flex-wrap: wrap; gap: 6px; margin-top: 10px; }
  .chip-btn { background: #1e293b; color: #e2e8f0; border: 1px solid rgba(255,255,255,.15); padding: 6px 11px; border-radius: 8px; font-size: 12px; font-weight: 600; cursor: pointer; }
  .chip-btn:hover { background: #334155; border-color: #818cf8; }
  .ed-grid { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; margin-top: 10px; }
  .ed-input { width: 100%; background: #090d16; color: #f8fafc; border: 1px solid rgba(255,255,255,.16); border-radius: 8px; padding: 7px 10px; font-size: 12.5px; }
  .ed-label { font-size: 11px; color: #94a3b8; display: block; margin-bottom: 3px; }
</style>
</head>
<body>
<header>
  <div class="brand">
    <div class="brand-icon">▶</div>
    <span>SponsorHub</span>
    <span class="badge">Laravel Package Component</span>
  </div>
  <div id="statusPill" class="pill">Connecting...</div>
</header>

<main>
  <div>
    <x-sponsorhub-video-player
      src="/demo-main-video.mp4"
      client-id="sh_demo_app"
      video-id="demo_vid_1"
      viewer-id="web_demo_viewer_1"
      companion-target="#companionSlot"
      :subtitles-available="true"
      subtitle-text="Welcome to SponsorHub Laravel Video Player Package"
    />

    <div class="card" style="margin-top:16px">
      <h3>🎛️ Live Ad Switcher &amp; Editor (Demo)</h3>
      <p>Switch any ad format instantly or edit its Click URL, Title, Ticker text &amp; Skip timer live:</p>
      <div class="chip-row">
        <button class="chip-btn" data-trig="pre_roll">Pre-roll</button>
        <button class="chip-btn" data-trig="mid_roll">Mid-roll</button>
        <button class="chip-btn" data-trig="post_roll">Post-roll</button>
        <button class="chip-btn" data-trig="l_shape">L-Shape</button>
        <button class="chip-btn" data-trig="fullscreen">Fullscreen</button>
        <button class="chip-btn" data-trig="overlay_banner">Banner</button>
        <button class="chip-btn" data-trig="corner_logo">Corner Logo</button>
        <button class="chip-btn" data-trig="bottom_ticker">Ticker</button>
        <button class="chip-btn" data-trig="rewarded">Rewarded</button>
        <button class="chip-btn" id="btnReloadAds" style="border-color:#34d399;color:#34d399">↻ Reload Ads</button>
      </div>
      <div class="ed-grid">
        <div><label class="ed-label">Select Ad Format to Edit (e.g. corner_logo, pre_roll, l_shape)</label><select id="edAdSelect" class="ed-input"></select></div>
        <div><label class="ed-label">Click URL (opens on ad click)</label><input id="edClickUrl" class="ed-input" placeholder="https://yourcompany.com"></div>
        <div><label class="ed-label">Advertiser / Office Name</label><input id="edAdvName" class="ed-input"></div>
        <div><label class="ed-label">Campaign Title / Ticker Text</label><input id="edTitle" class="ed-input"></div>
        <div><label class="ed-label">Upload New Logo / Banner / WEBM-MP4 Video</label><input id="edMediaFile" type="file" accept="image/*,video/webm,video/mp4" class="ed-input"></div>
        <div id="edBottomWrap" style="display:none"><label class="ed-label">Upload L-Shape Bottom Image (optional)</label><input id="edBottomFile" type="file" accept="image/*" class="ed-input"></div>
        <div><label class="ed-label">Skip After (seconds)</label><input id="edSkipSec" type="number" min="1" max="30" class="ed-input" value="5"></div>
        <div style="display:flex;align-items:flex-end"><button id="btnSaveAd" class="btn-primary" style="margin-top:0;padding:8px">💾 Upload &amp; Apply Live Ad</button></div>
      </div>
    </div>

    <div class="card" style="margin-top:16px">
      <h3>Rendered via <code>&lt;x-sponsorhub-video-player /&gt;</code></h3>
      <p>Reusable Blade component shipped inside <code>sponsorhub/laravel-video-ads</code>. Keyboard shortcuts: Space/K (play/pause), ←/→ or J/L (-10s/+10s), ↑/↓ (volume), M (mute), F (fullscreen), C (captions).</p>
      <div id="eventLog" class="log-box">Waiting for SponsorHub manifest...</div>
    </div>
  </div>

  <div>
    <div id="companionSlot" style="margin-bottom:16px"></div>

    <div class="card">
      <h3>🎁 Rewarded Video Experience</h3>
      <p id="rewardStatus">Watch a rewarded ad to unlock 24h Ad-Free HD Pass.</p>
      <button id="btnRewarded" class="btn-primary">▶ Watch Rewarded Ad</button>
    </div>

    <div class="card">
      <h3>Server Ad Policy (Laravel)</h3>
      <div id="policyBox"><p>Loading policy...</p></div>
    </div>
  </div>
</main>

<script>
  const logBox = document.getElementById('eventLog');
  const log = m => { logBox.innerHTML = `[${new Date().toLocaleTimeString()}] ${m}<br>` + logBox.innerHTML; };

  document.addEventListener('sponsorhub:manifest-loaded', e => {
    const m = e.detail.manifest;
    document.getElementById('statusPill').textContent = `Live • ${m.ads.length} Ads Ready`;
    log(`Manifest loaded: ${m.ads.length} slots`);
    const p = m.policy || {};
    document.getElementById('policyBox').innerHTML = [
      ['Pre-roll / Post-roll', `${p.preroll_enabled?'On':'Off'} / ${p.postroll_enabled?'On':'Off'}`],
      ['Skip After', `${p.skip_after_seconds}s`],
      ['Max Ads / Video', p.max_ads_per_video],
      ['Min Gap', `${p.min_gap_seconds}s`],
      ['Banner / Fullscreen', `${p.banner_duration_seconds}s / ${p.fullscreen_duration_seconds}s`],
      ['Corner Logo', p.logo_visible ? 'Visible' : 'Hidden'],
    ].map(([k,v]) => `<div class="policy-row"><span>${k}</span><span>${v}</span></div>`).join('');
  });

  document.addEventListener('sponsorhub:ad-event', e => {
    log(`Tracked <b>${e.detail.eventType}</b> (${e.detail.ad.ad_format}) → accepted=${e.detail.response?.data?.accepted ?? 0}`);
    if (e.detail.ad.ad_format === 'rewarded' && e.detail.eventType === 'complete') {
      document.getElementById('rewardStatus').textContent = '✅ Rewarded ad completed and verified!';
    }
  });

  const getPlayer = () => document.querySelector('[data-sponsorhub-player="true"]');
  document.getElementById('btnRewarded').onclick = () => { const p = getPlayer(); if (p?.sponsorHubShowRewarded) p.sponsorHubShowRewarded(); };
  document.querySelectorAll('[data-trig]').forEach(b => b.onclick = () => {
    const p = getPlayer();
    const ok = p?.sponsorHubTriggerAd?.(b.dataset.trig);
    log(ok ? `Switched to <b>${b.dataset.trig}</b>` : `Format ${b.dataset.trig} not in current manifest`);
  });
  document.getElementById('btnReloadAds').onclick = async () => { await getPlayer()?.sponsorHubReloadAds?.(); log('Reloaded live ads from Laravel'); };

  let demoAds = [];
  async function loadDemoEditor() {
    const res = await fetch('/demo/ads'); const d = await res.json();
    demoAds = d.ads || [];
    const sel = document.getElementById('edAdSelect');
    sel.innerHTML = demoAds.map((a, i) => `<option value="${i}">${a.ad_format} — ${a.advertiser_name || 'Ad'}</option>`).join('');
    if (d.policy) document.getElementById('edSkipSec').value = d.policy.skip_after_seconds;
    const fill = () => {
      const a = demoAds[sel.value]; if (!a) return;
      document.getElementById('edClickUrl').value = a.click_url || '';
      document.getElementById('edAdvName').value = a.advertiser_name || '';
      document.getElementById('edTitle').value = a.ad_format === 'bottom_ticker' ? (a.ticker_text || '') : (a.campaign_title || '');
      document.getElementById('edBottomWrap').style.display = a.ad_format === 'l_shape' ? 'block' : 'none';
      document.getElementById('edMediaFile').value = '';
      document.getElementById('edBottomFile').value = '';
    };
    sel.onchange = fill; fill();
  }
  loadDemoEditor();
  document.getElementById('btnSaveAd').onclick = async () => {
    const a = demoAds[document.getElementById('edAdSelect').value]; if (!a) return;
    const fd = new FormData();
    fd.append('creative_id', a.creative_id);
    fd.append('click_url', document.getElementById('edClickUrl').value);
    fd.append('advertiser_name', document.getElementById('edAdvName').value);
    fd.append('skip_after_seconds', parseInt(document.getElementById('edSkipSec').value, 10) || 5);
    if (a.ad_format === 'bottom_ticker') fd.append('ticker_text', document.getElementById('edTitle').value);
    else fd.append('campaign_title', document.getElementById('edTitle').value);
    const mf = document.getElementById('edMediaFile').files[0];
    if (mf) fd.append('media_file', mf);
    const bf = document.getElementById('edBottomFile').files[0];
    if (bf) fd.append('bottom_media_file', bf);
    const uRes = await fetch('/demo/ads/update', { method: 'POST', body: fd });
    if (!uRes.ok) { alert('Upload failed: HTTP ' + uRes.status); return; }
    log(`✅ Uploaded &amp; applied <b>${a.ad_format}</b> → reloading live player...`);
    document.getElementById('btnSaveAd').textContent = '✅ Saved! Reloading...';
    setTimeout(() => document.getElementById('btnSaveAd').textContent = '💾 Upload & Apply Live Ad', 2000);
    await loadDemoEditor();
    await getPlayer()?.sponsorHubReloadAds?.();
    if (a.ad_format !== 'pre_roll') getPlayer()?.sponsorHubTriggerAd?.(a.ad_format);
  };
</script>
</body>
</html>