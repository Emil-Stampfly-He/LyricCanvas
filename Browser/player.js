(() => {
  const youtube = location.hostname === 'music.youtube.com';
  const find = selector => document.querySelector(selector);
  const text = selector => find(selector)?.textContent.trim() || '';
  const seconds = value => value.split(':').reduce((a,b) => a*60 + Number(b),0);
  const media = () => [...document.querySelectorAll('video,audio')]
    .filter(m => Number.isFinite(m.duration) && m.duration > 0)
    .sort((a,b) => Number(a.paused)-Number(b.paused))[0];
  function snapshot() {
    if (youtube && find('.ad-showing')) return null;
    const m = media();
    const meta = navigator.mediaSession?.metadata;
    const root = youtube ? 'ytmusic-player-bar ' : '.m-pbar ';
    const bar = s => text(root+s);
    const links = [...document.querySelectorAll(root+'.byline a')];
    const title = bar(youtube ? '.title' : '.words .name') || meta?.title;
    const artist = (youtube ? links[0]?.textContent.trim() || bar('.byline').split('•')[0].trim()
                            : bar('.words .by')) || meta?.artist || '';
    const albumLink = links.find(a => /[?&]list=|\/browse\/MPRE/.test(a.href || ''));
    const album = meta?.album || (youtube ? (albumLink || links[1])?.textContent.trim() : '') || '';
    const cover = find(root+(youtube ? '.thumbnail-image-wrapper img, ytmusic-player-bar img' : '.head img'))?.src
      || meta?.artwork?.at(-1)?.src || '';
    const times = bar('.time').split('/').map(v => seconds(v.trim()));
    const duration = m?.duration ?? times[1], position = m?.currentTime ?? times[0];
    if (!title || !artist || !Number.isFinite(duration) || duration<=0 || !Number.isFinite(position)) return null;
    return {title,artist,album,cover,duration,position,rate:m?.playbackRate ?? 1,
      playing:m ? !m.paused && !m.ended && !m.seeking && (m.readyState ?? 4)>=3 : !!find('.m-pbar .pas')};
  }
  let port, retry=0;
  function control(c) {
    const s = snapshot();
    if (!s || c.title !== s.title || c.artist !== s.artist || c.album !== s.album || Math.abs(Date.now()-c.at)>3000) return;
    const m = media();
    if (c.action==='seek' && Number.isFinite(c.value)) {
      const time = Math.max(0,Math.min(c.value,s.duration));
      if (m) m.currentTime=time;
      else {
        const bar=find('.m-pbar .barbg');
        if (!bar) return;
        const r=bar.getBoundingClientRect();
        bar.dispatchEvent(new MouseEvent('click',{bubbles:true,clientX:r.left+r.width*time/s.duration,clientY:r.top+r.height/2}));
      }
    } else if (c.action==='toggle' && m) {
      if (m.paused) m.play().catch(()=>{}); else m.pause();
    } else {
      const buttons = youtube ? {next:'.next-button',prev:'.previous-button',toggle:'#play-pause-button'}
                              : {next:'.nxt',prev:'.prv',toggle:'.ply'};
      if (Object.hasOwn(buttons,c.action)) find((youtube?'ytmusic-player-bar ':'.m-pbar ')+buttons[c.action])?.click();
    }
  }
  function tick() {
    const state=snapshot();
    if (!state) { port?.disconnect(); port=null; return; }
    if (!port && Date.now()>=retry) {
      port=chrome.runtime.connect({name:'player'});
      const current=port;
      port.onDisconnect.addListener(()=>{
        void chrome.runtime.lastError;
        if (port===current) {port=null; retry=Date.now()+5000;}
      });
      port.onMessage.addListener(control);
    }
    port?.postMessage(state);
  }
  setInterval(tick,750);
  tick();
})();
