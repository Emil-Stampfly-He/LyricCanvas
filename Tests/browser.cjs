const assert=require('node:assert/strict');
const vm=require('node:vm');
const fs=require('node:fs');
const crypto=require('node:crypto');
const manifest=JSON.parse(fs.readFileSync("Browser/manifest.json","utf8"));
const id=crypto.createHash("sha256").update(Buffer.from(manifest.key,"base64")).digest("hex")
  .slice(0,32).replace(/./g,c=>String.fromCharCode(97+parseInt(c,16)));
for (const file of ["Sources/Browser.swift","Windows/bridge.py"]) {
  assert.ok(fs.readFileSync(file,"utf8").includes("chrome-extension://"+id+"/"));
}
for (const youtube of [true,false]) {
  const media={duration:200,currentTime:42,paused:false,pause(){this.paused=true}};
  const hostname=youtube?"music.youtube.com":"music.163.com";
  let tick,control,state;
  const port={onDisconnect:{addListener(){}},onMessage:{addListener(f){control=f}},postMessage(msg){state=msg},disconnect(){state=null}};
  const context={location:{hostname},navigator:{mediaSession:{metadata:{album:"Sample"}}},
    setInterval(f){tick=f},chrome:{runtime:{connect:()=>port}},
    document:{querySelectorAll(s){return s==="video,audio"?[media]:[{textContent:"Artist"},{textContent:"Sample"}]},
      querySelector(s){return /\.title|\.words \.name/.test(s)?{textContent:"Test"}:s.endsWith(".by")?{textContent:"Artist"}:null}}};
  vm.runInNewContext(fs.readFileSync("Browser/player.js","utf8"),context);
  assert.equal(state.title,"Test");assert.equal(state.artist,"Artist");assert.equal(state.album,"Sample");
  const packet={title:state.title,artist:state.artist,album:state.album,at:Date.now(),action:"seek",value:81};
  control({...packet,title:"Stale"});assert.equal(media.currentTime,42);
  control(packet);assert.equal(media.currentTime,81);
  control({...packet,action:"toggle"});tick();assert.equal(state.playing,false);
  media.duration=Infinity;tick();assert.equal(state,null);
}
console.log('Chrome extension ID, YouTube Music and NetEase player fixtures OK');
