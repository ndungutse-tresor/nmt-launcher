/// The single-page web app served by NMT Connect to the PC browser.
/// Pure HTML/CSS/JS, no external resources (works offline on the LAN).
const String connectHtml = r'''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>NMT Connect</title>
<style>
  :root{--bg:#0b0d17;--card:#161a2b;--card2:#1e2336;--line:#2a3048;--fg:#e8eaf2;--mut:#9aa0b8;--acc:#7c4dff;--acc2:#2f7cf6;--ok:#22c55e;--err:#ef4444}
  *{box-sizing:border-box}
  body{margin:0;font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif;background:var(--bg);color:var(--fg)}
  a{color:var(--acc2)}
  button{font:inherit;cursor:pointer;border:none;border-radius:10px;padding:10px 14px;background:var(--acc);color:#fff}
  button.ghost{background:var(--card2);color:var(--fg);border:1px solid var(--line)}
  button:active{transform:translateY(1px)}
  input{font:inherit;padding:11px 13px;border-radius:10px;border:1px solid var(--line);background:#0e1120;color:var(--fg);width:100%}
  html,body{height:100%}
  body{overflow:hidden}
  #app{height:100vh;display:flex;flex-direction:column}
  header{flex:0 0 auto}
  nav{flex:0 0 auto}
  .wrap{flex:1 1 auto;overflow-y:auto;max-width:1000px;margin:0 auto;padding:12px;width:100%}
  /* Login */
  #login{min-height:100vh;display:flex;align-items:center;justify-content:center;padding:20px}
  .logo{width:60px;height:60px;border-radius:16px;background:linear-gradient(135deg,#7c4dff,#2f7cf6,#22c55e);display:flex;align-items:center;justify-content:center;font-size:30px;font-weight:900;color:#fff;margin:0 auto 14px}
  .loginCard{background:var(--card);border:1px solid var(--line);border-radius:18px;padding:28px;max-width:360px;width:100%;text-align:center}
  .loginCard h1{font-size:20px;margin:0 0 4px}
  .loginCard p{color:var(--mut);margin:0 0 18px;font-size:14px}
  #pin{text-align:center;font-size:26px;letter-spacing:10px}
  .msg{min-height:20px;margin-top:10px;font-size:14px}
  .msg.err{color:var(--err)} .msg.ok{color:var(--ok)}
  /* App */
  header{display:flex;align-items:center;gap:12px;padding:12px 16px;background:var(--card);border-bottom:1px solid var(--line);position:sticky;top:0;z-index:5}
  header .name{font-weight:700}
  header .sub{color:var(--mut);font-size:12px}
  header .spacer{flex:1}
  .batt{font-variant-numeric:tabular-nums;color:var(--mut);font-size:14px}
  nav{display:flex;gap:4px;padding:10px 16px 0;overflow-x:auto}
  nav button{background:transparent;color:var(--mut);border-radius:10px 10px 0 0;padding:10px 14px;white-space:nowrap}
  nav button.on{color:var(--fg);background:var(--card)}
  section{display:none}
  section.on{display:block}
  .card{background:var(--card);border:1px solid var(--line);border-radius:14px;padding:16px;margin:12px 0}
  .grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(230px,1fr));gap:10px}
  .kv{display:flex;justify-content:space-between;padding:8px 0;border-bottom:1px solid var(--line)}
  .kv:last-child{border:none}
  .kv b{color:var(--mut);font-weight:500}
  .row{display:flex;align-items:center;gap:10px;padding:10px;border-radius:10px}
  .row:hover{background:var(--card2)}
  .row .ic{width:26px;text-align:center}
  .row .nm{flex:1;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
  .row .meta{color:var(--mut);font-size:12px}
  .crumb{display:flex;flex-wrap:wrap;gap:4px;align-items:center;margin-bottom:8px;font-size:14px;color:var(--mut)}
  .crumb a{cursor:pointer}
  .appcard{position:relative;display:flex;flex-direction:column;align-items:center;gap:8px;padding:14px;background:var(--card2);border-radius:12px;text-align:center}
  .appinfo{position:absolute;top:4px;right:4px;width:24px;height:24px;padding:0;border-radius:12px;background:var(--card);color:var(--mut);font-size:13px;line-height:24px}
  .appcard img{width:50px;height:50px;border-radius:12px;background:#0e1120}
  .appcard .n{font-size:12px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;max-width:100%}
  textarea{width:100%;min-height:150px;font:inherit;padding:12px;border-radius:10px;border:1px solid var(--line);background:#0e1120;color:var(--fg)}
  .bar{display:flex;gap:8px;flex-wrap:wrap;margin-top:10px}
  .warn{background:#2a2033;border:1px solid #4a3a5a;color:#d9c9ef;border-radius:10px;padding:10px 12px;font-size:13px;margin:12px 0}
  .empty{color:var(--mut);text-align:center;padding:24px}
  .screenCenter{display:flex;justify-content:center;padding:8px 0}
  .phone{position:relative;background:#0a0a0f;border:2px solid #2a2f45;border-radius:36px;padding:18px 10px;box-shadow:0 18px 50px rgba(0,0,0,.6)}
  .phone::before{content:'';position:absolute;top:9px;left:50%;transform:translateX(-50%);width:50px;height:5px;border-radius:3px;background:#2a2f45}
  #scr,#scrCanvas{display:none;max-width:300px;max-height:56vh;width:auto;height:auto;border-radius:22px;background:#000;cursor:pointer;touch-action:none}
</style>
</head>
<body>

<div id="login">
  <div class="loginCard">
    <div class="logo">N</div>
    <h1>NMT Connect</h1>
    <p>Enter the PIN shown on your phone's launcher.</p>
    <input id="pin" inputmode="numeric" maxlength="6" placeholder="------" autocomplete="off">
    <div class="bar" style="margin-top:14px"><button style="flex:1" onclick="login()">Connect</button></div>
    <div id="loginMsg" class="msg"></div>
  </div>
</div>

<div id="app" hidden>
  <header>
    <div class="logo" style="width:34px;height:34px;font-size:18px;margin:0;border-radius:9px">N</div>
    <div>
      <div class="name" id="hName">Phone</div>
      <div class="sub" id="hSub">connected</div>
    </div>
    <div class="spacer"></div>
    <div class="batt" id="hBatt"></div>
    <button class="ghost" onclick="logout()">Disconnect</button>
  </header>
  <nav>
    <button class="on" data-tab="screen" onclick="tab('screen')">Screen</button>
    <button data-tab="device" onclick="tab('device')">Device</button>
    <button data-tab="files" onclick="tab('files')">Files</button>
    <button data-tab="apps" onclick="tab('apps')">Apps</button>
    <button data-tab="notifs" onclick="tab('notifs')">Notifs</button>
    <button data-tab="phone" onclick="tab('phone')">Phone</button>
    <button data-tab="clip" onclick="tab('clip')">Clipboard</button>
    <button data-tab="notes" onclick="tab('notes')">Notes</button>
  </nav>
  <div class="wrap">
    <section id="s-screen" class="on">
      <div class="card">
        <div class="bar" style="margin-bottom:10px">
          <button id="scrStart" onclick="startScreen()">▶ Start screen</button>
          <button class="ghost" onclick="stopScreen()">■ Stop</button>
          <label class="ghost" style="padding:10px 12px;border-radius:10px;border:1px solid var(--line);display:flex;align-items:center;gap:6px">
            <input type="checkbox" id="hqToggle" style="width:auto"> High quality (beta)</label>
          <label class="ghost" style="padding:10px 12px;border-radius:10px;border:1px solid var(--line);display:flex;align-items:center;gap:6px">
            <input type="checkbox" id="sndToggle" style="width:auto" onchange="onSndToggle(this.checked)"> Sound to PC (beta)</label>
          <label class="ghost" style="padding:10px 12px;border-radius:10px;border:1px solid var(--line);display:flex;align-items:center;gap:6px">
            <input type="checkbox" id="dimToggle" style="width:auto" onchange="toggleDim(this.checked)"> Dim phone (save battery)</label>
        </div>
        <div id="scrHint" class="warn">Tap <b>Start screen</b>, then on your phone tap <b>Start now</b> on the capture prompt. First time, also enable the <b>NMT accessibility service</b> so taps and typing work.</div>
        <div class="screenCenter">
          <div class="phone" id="scrWrap">
            <img id="scr" alt="phone screen">
            <canvas id="scrCanvas"></canvas>
          </div>
        </div>
        <div class="bar" style="justify-content:center;margin-top:10px">
          <button class="ghost" onclick="press('back')">◀ Back</button>
          <button class="ghost" onclick="press('home')">● Home</button>
          <button class="ghost" onclick="press('recents')">▦ Recents</button>
          <button class="ghost" onclick="press('notifications')">🔔</button>
        </div>
        <div class="bar" style="margin-top:10px">
          <input id="typeBox" placeholder="Type text, then Send to the focused field">
        </div>
        <div class="bar">
          <button onclick="sendText()">Send text</button>
          <button class="ghost" onclick="input({type:'backspace'})">⌫ Backspace</button>
        </div>
        <p style="color:var(--mut);font-size:12px;margin:10px 0 0">Click = tap · drag = swipe · mouse wheel = scroll. Open the dialer, WhatsApp or Instagram on the screen and use them from here.</p>
      </div>
    </section>
    <section id="s-device"><div class="card" id="deviceCard"></div>
      <div class="bar"><button class="ghost" onclick="ring()">🔔 Ring phone</button></div>
    </section>
    <section id="s-files">
      <div class="card">
        <div class="crumb" id="crumb"></div>
        <div class="bar" style="margin-bottom:8px">
          <button class="ghost" onclick="up()">⬆ Up</button>
          <label class="ghost" style="padding:10px 14px;border-radius:10px;border:1px solid var(--line)">⬆ Upload here
            <input type="file" id="upl" hidden onchange="upload(this)"></label>
          <button class="ghost" onclick="loadFiles(cwd)">↻ Refresh</button>
        </div>
        <div id="fileList"></div>
      </div>
    </section>
    <section id="s-apps"><div class="card">
      <div class="bar" style="margin-bottom:10px">
        <button class="ghost" onclick="openRecents()">▦ Recent apps (swipe to close)</button>
      </div>
      <div class="grid" id="appGrid"></div>
    </div></section>
    <section id="s-clip">
      <div class="card">
        <textarea id="clipBox" placeholder="Clipboard text..."></textarea>
        <div class="bar">
          <button onclick="clipSend()">Send to phone</button>
          <button class="ghost" onclick="clipGet()">Get from phone</button>
        </div>
        <div id="clipMsg" class="msg"></div>
      </div>
    </section>
    <section id="s-notes"><div class="card" id="notesCard"></div></section>
    <section id="s-notifs"><div class="card" id="notifCard"></div></section>
    <section id="s-phone">
      <div class="card">
        <input id="dialNum" inputmode="tel" placeholder="Enter number, e.g. +250…">
        <div class="bar">
          <button onclick="callDial()">📞 Call</button>
          <button class="ghost" onclick="callAnswer()">✅ Answer</button>
          <button class="ghost" onclick="callEnd()">🔴 Hang up</button>
          <button class="ghost" id="spkBtn" onclick="callSpeaker()">🔊 Speaker: off</button>
        </div>
        <p style="color:var(--mut);font-size:12px;margin:10px 0 0">You dial, answer and hang up from here, but the call's voice stays on the phone (Android doesn't let apps route call audio to a PC). Turn Speaker on to talk hands-free near the phone.</p>
      </div>
    </section>
  </div>
</div>

<script>
var token = sessionStorage.getItem('nmt') || '';
var cwd = '';
function $(id){return document.getElementById(id)}

async function api(path, opts){
  opts = opts || {};
  opts.headers = Object.assign({'x-nmt-token': token}, opts.headers||{});
  var r = await fetch(path, opts);
  if(r.status === 401){ logout(); throw new Error('unauthorized'); }
  return r;
}
function fmtBytes(b){ if(b==null) return ''; var u=['B','KB','MB','GB','TB'],i=0; b=Number(b); while(b>=1024&&i<u.length-1){b/=1024;i++;} return b.toFixed(b>=10||i==0?0:1)+' '+u[i]; }
function ago(ms){ if(!ms) return ''; var s=Math.floor((Date.now()-ms)/1000); if(s<60)return s+'s ago'; var m=Math.floor(s/60); if(m<60)return m+'m ago'; var h=Math.floor(m/60); if(h<24)return h+'h ago'; return Math.floor(h/24)+'d ago'; }
function esc(s){ return (s==null?'':''+s).replace(/[&<>"]/g,function(c){return {'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c];}); }

async function login(){
  var pin = $('pin').value.trim();
  var m = $('loginMsg'); m.className='msg'; m.textContent='Connecting...';
  try{
    var r = await fetch('/api/auth',{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify({pin:pin})});
    var j = await r.json();
    if(r.ok && j.token){ token=j.token; sessionStorage.setItem('nmt',token); showApp(); }
    else { m.className='msg err'; m.textContent=j.error||'Wrong PIN'; }
  }catch(e){ m.className='msg err'; m.textContent='Could not reach the phone.'; }
}
function logout(){ token=''; sessionStorage.removeItem('nmt'); $('app').hidden=true; $('login').style.display='flex'; }

function showApp(){ $('login').style.display='none'; $('app').hidden=false; loadDevice(); startBatt(); }
function tab(name){
  ['screen','device','files','apps','notifs','phone','clip','notes'].forEach(function(t){
    $('s-'+t).classList.toggle('on', t===name);
    document.querySelector('nav button[data-tab="'+t+'"]').classList.toggle('on', t===name);
  });
  if(name!=='notifs'){ clearInterval(notifTimer); notifTimer=null; }
  if(name==='device') loadDevice();
  if(name==='files' && !$('fileList').innerHTML) loadFiles('');
  if(name==='apps' && !$('appGrid').innerHTML) loadApps();
  if(name==='clip') clipGet();
  if(name==='notes') loadNotes();
  if(name==='notifs') loadNotifs();
}

// ----- Live keyboard: type on the phone with your PC keyboard -----
document.addEventListener('keydown', function(e){
  if(!scrOn) return;
  if(!$('s-screen').classList.contains('on')) return;
  var a=document.activeElement, tag=a?a.tagName:'';
  if(tag==='INPUT'||tag==='TEXTAREA') return;
  if(e.ctrlKey||e.metaKey||e.altKey) return;
  if(e.key==='Backspace'){ input({type:'backspace'}); e.preventDefault(); }
  else if(e.key==='Enter'){ input({type:'enter'}); e.preventDefault(); }
  else if(e.key.length===1){ input({type:'text',text:e.key}); e.preventDefault(); }
});

// ----- Notifications -----
var notifTimer=null;
function loadNotifs(){ clearInterval(notifTimer); pollNotifs(); notifTimer=setInterval(pollNotifs, 4000); }
async function pollNotifs(){
  try{
    var j=await (await api('/api/notifications')).json();
    if(!j.access){
      $('notifCard').innerHTML='<div class="empty">Notification access is off.<br><br><button onclick="enableNotifs()">Enable on phone</button><br><br>Then come back here.</div>';
      return;
    }
    var items=j.items||[];
    $('notifCard').innerHTML = items.length ? items.map(function(n){
      return '<div class="row"><div class="nm"><b>'+esc(n.title||n.package)+'</b><br><span class="meta">'+esc(n.text)+'</span></div><div class="meta">'+ago(n.time)+'</div></div>';
    }).join('') : '<div class="empty">No notifications right now</div>';
  }catch(e){}
}
async function enableNotifs(){ try{ await api('/api/notifAccess',{method:'POST'}); }catch(e){} }

// ----- Phone / calls -----
function callDial(){ var n=$('dialNum').value.trim(); if(n) api('/api/call/dial?number='+encodeURIComponent(n),{method:'POST'}); }
function callAnswer(){ api('/api/call/answer',{method:'POST'}); }
function callEnd(){ api('/api/call/end',{method:'POST'}); }
var spk=false;
function callSpeaker(){ spk=!spk; api('/api/call/speaker?on='+(spk?1:0),{method:'POST'}); $('spkBtn').textContent=spk?'🔊 Speaker: on':'🔊 Speaker: off'; }

// ----- Screen control -----
var scrOn=false, ws=null, dec=null, decConfigured=false;
function activeMedia(){ var c=$('scrCanvas'); return (c.style.display!=='none')? c : $('scr'); }

async function startScreen(){
  await stopScreenQuiet();
  var wantHQ=$('hqToggle').checked;
  var wantSnd=$('sndToggle').checked;
  if(wantHQ && !('VideoDecoder' in window)){
    $('scrHint').style.display='block';
    $('scrHint').innerHTML='This browser has no WebCodecs, so using standard quality. For HQ use the latest Chrome or Edge on your PC.';
    wantHQ=false; $('hqToggle').checked=false;
  }
  if(wantHQ){ startHQ(wantSnd); }
  else {
    try{ await api('/api/screen/start?audio='+(wantSnd?1:0),{method:'POST'}); }catch(e){}
    startMJPEG();
    if(wantSnd) setTimeout(startAudio, 900);
  }
}
function startMJPEG(){
  var scr=$('scr');
  scr.src='/api/screen?t='+encodeURIComponent(token)+'&_='+Date.now();
  scr.style.display='block'; $('scrCanvas').style.display='none';
  scrOn=true; $('scrHint').style.display='none';
}
async function stopScreenQuiet(){
  stopAudio();
  try{ if(ws) ws.close(); }catch(e){} ws=null;
  try{ if(dec && dec.state!=='closed') dec.close(); }catch(e){} dec=null; decConfigured=false;
  var scr=$('scr'); scr.src='';
  try{ await api('/api/screen/stop',{method:'POST'}); }catch(e){}
}
async function stopScreen(){
  await stopScreenQuiet();
  $('scr').style.display='none'; $('scrCanvas').style.display='none';
  scrOn=false; $('scrHint').style.display='block';
}
function fallbackMJPEG(){
  try{ if(ws) ws.close(); }catch(e){} ws=null;
  try{ if(dec && dec.state!=='closed') dec.close(); }catch(e){} dec=null; decConfigured=false;
  $('hqToggle').checked=false;
  api('/api/screen/start',{method:'POST'}).catch(function(){}).then(startMJPEG);
}

// ----- High quality: H.264 over WebSocket + WebCodecs -----
function startHQ(wantSnd){
  var canvas=$('scrCanvas'); var cx=canvas.getContext('2d');
  $('scr').style.display='none'; canvas.style.display='block';
  scrOn=true; $('scrHint').style.display='none'; decConfigured=false;
  dec=new VideoDecoder({
    output:function(frame){ canvas.width=frame.displayWidth; canvas.height=frame.displayHeight; cx.drawImage(frame,0,0,canvas.width,canvas.height); frame.close(); },
    error:function(e){ console.log('decoder',e); fallbackMJPEG(); }
  });
  var proto=location.protocol==='https:'?'wss://':'ws://';
  ws=new WebSocket(proto+location.host+'/ws/screen?t='+encodeURIComponent(token)+(wantSnd?'&audio=1':''));
  ws.binaryType='arraybuffer';
  ws.onmessage=function(ev){ try{ handlePacket(new Uint8Array(ev.data)); }catch(e){ console.log(e); } };
  ws.onerror=function(){ fallbackMJPEG(); };
  if(wantSnd) setTimeout(startAudio, 1200);
}

// ----- Audio: phone playback -> PC (Web Audio) -----
var audioCtx=null, audioWs=null, playTime=0;
function startAudio(){
  var AC=window.AudioContext||window.webkitAudioContext;
  if(!AC){ return; }
  try{ audioCtx=new AC({sampleRate:48000}); }catch(e){ audioCtx=new AC(); }
  if(audioCtx.state==='suspended') audioCtx.resume();
  playTime=audioCtx.currentTime+0.15;
  var proto=location.protocol==='https:'?'wss://':'ws://';
  audioWs=new WebSocket(proto+location.host+'/ws/audio?t='+encodeURIComponent(token));
  audioWs.binaryType='arraybuffer';
  audioWs.onmessage=function(ev){ try{ playPcm(new Int16Array(ev.data)); }catch(e){} };
}
function playPcm(int16){
  if(!audioCtx || !int16.length) return;
  var f32=new Float32Array(int16.length);
  for(var i=0;i<int16.length;i++){ f32[i]=int16[i]/32768; }
  var buf=audioCtx.createBuffer(1, f32.length, 48000);
  buf.getChannelData(0).set(f32);
  var src=audioCtx.createBufferSource(); src.buffer=buf; src.connect(audioCtx.destination);
  var now=audioCtx.currentTime;
  if(playTime < now) playTime=now+0.05;
  src.start(playTime); playTime+=buf.duration;
}
function stopAudio(){
  try{ if(audioWs) audioWs.close(); }catch(e){} audioWs=null;
  try{ if(audioCtx) audioCtx.close(); }catch(e){} audioCtx=null;
}

function onSndToggle(on){
  if(on){
    try{ api('/api/audio/request',{method:'POST'}); }catch(e){}
    $('scrHint').style.display='block';
    $('scrHint').innerHTML='Sound: allow the <b>microphone</b> prompt on the phone, then tap <b>Start screen</b>. (Captures media/video sound, not calls. Play something to test.)';
  }
}
async function toggleDim(on){
  try{
    var r=await (await api('/api/screen/dim?on='+(on?1:0),{method:'POST'})).json();
    if(!r.ok){
      $('dimToggle').checked=false;
      alert('To dim the phone, allow "Modify system settings" for NMT Launcher on the phone (a settings page opens), then tick Dim again.');
    }
  }catch(e){}
}
function splitNals(d){
  var starts=[],i=0;
  while(i+3<d.length){
    if(d[i]===0&&d[i+1]===0&&d[i+2]===1){ starts.push({s:i+3,sc:3}); i+=3; }
    else if(d[i]===0&&d[i+1]===0&&d[i+2]===0&&d[i+3]===1){ starts.push({s:i+4,sc:4}); i+=4; }
    else i++;
  }
  var nals=[];
  for(var k=0;k<starts.length;k++){ var st=starts[k].s; var en=(k+1<starts.length)? starts[k+1].s-starts[k+1].sc : d.length; if(en>st) nals.push(d.subarray(st,en)); }
  return nals;
}
function hx(x){ return ('0'+(x&255).toString(16)).slice(-2); }
function buildAvcc(sps,pps){
  var arr=[1,sps[1],sps[2],sps[3],0xff,0xe1,(sps.length>>>8)&255,sps.length&255];
  var i; for(i=0;i<sps.length;i++) arr.push(sps[i]);
  arr.push(1,(pps.length>>>8)&255,pps.length&255);
  for(i=0;i<pps.length;i++) arr.push(pps[i]);
  return new Uint8Array(arr);
}
function handlePacket(buf){
  var key=buf[0]===1; var data=buf.subarray(1);
  var nals=splitNals(data);
  if(!decConfigured){
    if(!key) return;
    var sps=null,pps=null;
    nals.forEach(function(n){ var ty=n[0]&0x1f; if(ty===7)sps=n; else if(ty===8)pps=n; });
    if(!sps||!pps) return;
    try{
      dec.configure({codec:'avc1.'+hx(sps[1])+hx(sps[2])+hx(sps[3]), description:buildAvcc(sps,pps), optimizeForLatency:true});
      decConfigured=true;
    }catch(e){ console.log('configure',e); fallbackMJPEG(); return; }
  }
  var parts=[],total=0;
  nals.forEach(function(n){ var ty=n[0]&0x1f; if(ty===7||ty===8) return; var b=new Uint8Array(4+n.length); b[0]=(n.length>>>24)&255;b[1]=(n.length>>>16)&255;b[2]=(n.length>>>8)&255;b[3]=n.length&255; b.set(n,4); parts.push(b); total+=b.length; });
  if(!total) return;
  var sample=new Uint8Array(total),off=0; parts.forEach(function(p){ sample.set(p,off); off+=p.length; });
  try{ dec.decode(new EncodedVideoChunk({type:key?'key':'delta', timestamp:(performance.now()*1000)|0, data:sample})); }
  catch(e){ console.log('decode',e); }
}

async function input(obj){
  try{ await api('/api/input',{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify(obj)}); }catch(e){}
}
function press(name){ input({type:'press',name:name}); }
function sendText(){ var b=$('typeBox'); if(b.value){ input({type:'text',text:b.value}); b.value=''; } }
(function(){
  var wrap=$('scrWrap'); var down=null;
  function pos(e){ var r=activeMedia().getBoundingClientRect();
    return {x:Math.min(1,Math.max(0,(e.clientX-r.left)/r.width)), y:Math.min(1,Math.max(0,(e.clientY-r.top)/r.height)), t:Date.now()}; }
  wrap.addEventListener('mousedown',function(e){ if(!scrOn) return; down=pos(e); e.preventDefault(); });
  wrap.addEventListener('mouseup',function(e){
    if(!down) return; var u=pos(e);
    var dist=Math.hypot(u.x-down.x,u.y-down.y), dt=u.t-down.t;
    if(dist<0.025 && dt<400) input({type:'tap',x:u.x,y:u.y});
    else input({type:'swipe',x1:down.x,y1:down.y,x2:u.x,y2:u.y,ms:Math.min(700,Math.max(80,dt))});
    down=null;
  });
  wrap.addEventListener('mouseleave',function(){ down=null; });
  wrap.addEventListener('wheel',function(e){ if(!scrOn) return; e.preventDefault();
    var dir=e.deltaY>0?-1:1;
    input({type:'swipe',x1:0.5,y1:0.5,x2:0.5,y2:Math.min(1,Math.max(0,0.5+dir*0.32)),ms:180});
  },{passive:false});
  $('typeBox').addEventListener('keydown',function(e){ if(e.key==='Enter'){ e.preventDefault(); sendText(); } });
})();

async function loadDevice(){
  try{
    var j = await (await api('/api/device')).json();
    var d = j.device||{}, b = j.battery||{};
    $('hName').textContent = (d.manufacturer||'')+' '+(d.model||'Phone');
    $('hSub').textContent = j.url||'connected';
    var rows = [
      ['Model', (d.manufacturer||'')+' '+(d.model||'')],
      ['Android', (d.android||'?')+' (API '+(d.sdk||'?')+')'],
      ['CPU', (d.cpu||'?')+' · '+(d.cores||'?')+' cores'],
      ['RAM', fmtBytes(d.availRam)+' free of '+fmtBytes(d.totalRam)],
      ['Storage', fmtBytes(d.freeStorage)+' free of '+fmtBytes(d.totalStorage)],
      ['Battery', (b.level!=null?b.level+'%':'?')+(b.charging?' ⚡ charging':'')],
      ['IP address', j.ip||'?']
    ];
    $('deviceCard').innerHTML = rows.map(function(r){return '<div class="kv"><b>'+esc(r[0])+'</b><span>'+esc(r[1])+'</span></div>';}).join('');
  }catch(e){}
}
var battTimer=null;
function startBatt(){ clearInterval(battTimer); refreshBatt(); battTimer=setInterval(refreshBatt, 20000); }
async function refreshBatt(){ try{ var b=(await (await api('/api/device')).json()).battery||{}; $('hBatt').textContent=(b.level!=null?b.level+'%':'')+(b.charging?' ⚡':''); }catch(e){} }

async function loadFiles(path){
  cwd = path||'';
  var el = $('fileList'); el.innerHTML='<div class="empty">Loading...</div>';
  try{
    var j = await (await api('/api/files?path='+encodeURIComponent(cwd))).json();
    if(j.error){ el.innerHTML='<div class="empty">'+esc(j.error)+'</div>'; renderCrumb(); return; }
    renderCrumb();
    var html='';
    if(cwd===''){
      (j.roots||[]).forEach(function(r){
        html+='<div class="row" onclick="loadFiles(\''+r.path.replace(/\\/g,'\\\\').replace(/'/g,"\\'")+'\')"><div class="ic">📁</div><div class="nm">'+esc(r.label)+'</div><div class="meta">'+esc(r.path)+'</div></div>';
      });
    } else {
      (j.entries||[]).forEach(function(e){
        if(e.dir){
          html+='<div class="row" onclick="loadFiles(\''+e.path.replace(/\\/g,'\\\\').replace(/'/g,"\\'")+'\')"><div class="ic">📁</div><div class="nm">'+esc(e.name)+'</div><div class="meta">'+ago(e.mtime)+'</div></div>';
        } else {
          var dl='/api/download?t='+encodeURIComponent(token)+'&path='+encodeURIComponent(e.path);
          html+='<div class="row"><div class="ic">📄</div><div class="nm">'+esc(e.name)+'</div><div class="meta">'+fmtBytes(e.size)+'</div><a href="'+dl+'" download>⬇</a></div>';
        }
      });
      if(!(j.entries||[]).length) html='<div class="empty">Empty folder</div>';
    }
    el.innerHTML=html;
  }catch(e){ el.innerHTML='<div class="empty">Could not load</div>'; }
}
function renderCrumb(){
  var c=$('crumb');
  if(cwd===''){ c.innerHTML='<b>Storage</b>'; return; }
  var parts=cwd.split('/').filter(Boolean), acc='', links='<a onclick="loadFiles(\'\')">Storage</a>';
  parts.forEach(function(p){ acc+='/'+p; var a=acc; links+=' / <a onclick="loadFiles(\''+a.replace(/'/g,"\\'")+'\')">'+esc(p)+'</a>'; });
  c.innerHTML=links;
}
function up(){ if(!cwd) return; var p=cwd.replace(/\/+$/,'').split('/'); p.pop(); var np=p.join('/'); loadFiles(np.length<=0?'':np); }
async function upload(input){
  if(!input.files.length||!cwd) return;
  var f=input.files[0]; var msg=$('crumb');
  try{
    await api('/api/upload?path='+encodeURIComponent(cwd)+'&name='+encodeURIComponent(f.name),{method:'POST',body:f});
    loadFiles(cwd);
  }catch(e){ alert('Upload failed'); }
  input.value='';
}

async function loadApps(){
  var g=$('appGrid'); g.innerHTML='<div class="empty">Loading...</div>';
  try{
    var j=await (await api('/api/apps')).json();
    g.innerHTML=(j.apps||[]).map(function(a){
      var ic='/api/icon?t='+encodeURIComponent(token)+'&pkg='+encodeURIComponent(a.package);
      return '<div class="appcard" onclick="launch(\''+a.package+'\')"><button class="appinfo" title="App info / Force stop" onclick="appInfo(\''+a.package+'\',event)">&#9432;</button><img loading="lazy" src="'+ic+'" onerror="this.style.visibility=\'hidden\'"><div class="n">'+esc(a.name)+'</div></div>';
    }).join('');
  }catch(e){ g.innerHTML='<div class="empty">Could not load</div>'; }
}
async function launch(pkg){ try{ await api('/api/launch?pkg='+encodeURIComponent(pkg),{method:'POST'}); }catch(e){} }
function appInfo(pkg,e){ if(e) e.stopPropagation(); try{ api('/api/appinfo?pkg='+encodeURIComponent(pkg),{method:'POST'}); }catch(err){} }
function openRecents(){ input({type:'press',name:'recents'}); }

async function clipGet(){ try{ var j=await (await api('/api/clipboard')).json(); $('clipBox').value=j.text||''; }catch(e){} }
async function clipSend(){
  var m=$('clipMsg'); m.className='msg';
  try{ await api('/api/clipboard',{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify({text:$('clipBox').value})}); m.className='msg ok'; m.textContent='Sent to phone'; }
  catch(e){ m.className='msg err'; m.textContent='Failed'; }
}
async function ring(){ try{ await api('/api/ring',{method:'POST'}); }catch(e){} }

async function loadNotes(){
  try{
    var j=await (await api('/api/notes')).json();
    var todos=(j.todos||[]).map(function(t){return '<div class="row"><div class="ic">'+(t.done?'✅':'⬜')+'</div><div class="nm">'+esc(t.text)+'</div></div>';}).join('');
    $('notesCard').innerHTML='<h3 style="margin:0 0 8px">To-do</h3>'+(todos||'<div class="empty">No tasks</div>')+
      '<h3 style="margin:16px 0 8px">Note</h3><div style="white-space:pre-wrap;color:var(--mut)">'+(esc(j.note)||'<span class="empty">Empty</span>')+'</div>';
  }catch(e){}
}

$('pin').addEventListener('keydown',function(e){ if(e.key==='Enter') login(); });
if(token) showApp();
</script>
</body>
</html>
''';
