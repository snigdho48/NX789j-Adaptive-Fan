'use strict';
const DIR = '/data/adb/modules/nx789j_control_panel/';
const fanActions = {fanStart:'start',fanStop:'stop',fanCheck:'check',fanReport:'report'};
const screens = ['overview','fan','games','logs'];
const curveIds = ['curve1','curve2','curve3','curve4','curve5'];
const curveLimits = [50,60,67,75,82];
let curveLoaded=false, curvePending=false;
const mutable = ['curveSave','curveReset', 'fanAuto','gameMax','gameAuto','gameRefresh', ...Object.keys(fanActions)];
const pkgRE = /^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$/;
const el = id => document.getElementById(id);
const show = (id,value) => { const node=el(id); if(node.textContent!==value) node.textContent=value; };
const pill = (id,text,mode) => {show(id,text);if(el(id).dataset.mode!==mode)el(id).dataset.mode=mode;};
const logBadge = (text,mode='standby') => {pill('logState',text,mode);};
const assetCache=new Map(), assetQueue=new Set(), assetNodes=new Map();
let assetBusy=false, drainLoaded=false, drainBusy=false;
const assetPackage=p=>p==='android'||(pkgRE.test(p)&&p.length<=160);
let gamePrefs=null, gameRows=[], gameLoaded=false, gamesPending=false;
let serial=0, model='', fanReady=false, busy=false, polling=false, liveLogs=true, page='overview', lastLogs='', fanRunning=false, autoEnabled=false, autoKnown=false, nextPoll=0, nextFan=0, nextAuto=0, generation=0;
function bridge(command) {
  return new Promise((resolve,reject)=>{
    if (!window.ksu || typeof window.ksu.exec!=='function') { reject(Error('Open Control Deck from KernelSU Manager.')); return; }
    const name='nx_deck_' + Date.now() + '_' + serial++;
    const cleanup=()=>{clearTimeout(timer); delete window[name];};
    const timer=setTimeout(()=>{cleanup();reject(Error('KernelSU did not answer in time.'));},12000);
    window[name]=(code,out,err)=>{
      cleanup();
      if(Number(code)!==0) reject(Error(String(out||err||'Command failed.').trim().slice(0,600)));
      else resolve(String(out||'').trim());
    };
    try {window.ksu.exec(command,'{}',name);}
    catch(e){cleanup();reject(e);}
  });
}
const script = (name,args='') => bridge('/system/bin/sh '+DIR+name+'.sh'+(args?' '+args:''));
function buttons() {
  for(const id of mutable) {
    const gameStateMissing=(id==='gameMax'||id==='gameAuto')&&!gamePrefs;
    const readOnly = id==='fanReport' || id==='fanCheck';
    const allowed=readOnly || id.startsWith('game') || (id.startsWith('curve')&&curveLoaded&&!curvePending) ||
      (id==='fanStop' && fanRunning) || id==='fanAuto' ||
      (id.startsWith('fan') && fanReady);
    el(id).disabled=busy||(id.startsWith('game')&&gamesPending)||gameStateMissing||(id==='fanAuto'&&!autoKnown)||(model!=='NX789J'||!allowed)||(id==='fanStart'&&fanRunning)||(id==='fanStop'&&!fanRunning);
  }
  for(const field of curveIds) el(field).disabled=busy||!curveLoaded||curvePending||model!=='NX789J';
  for(const b of document.querySelectorAll('[data-game-button]')) b.disabled=busy||gamesPending||model!=='NX789J'||!gamePrefs;
  el('refresh').disabled=busy||model!=='NX789J';
  el('logsCopy').disabled=!lastLogs;
}
function number(v) {
  return /^-?\d+(\.\d+)?$/.test(v||'') ? Number(v) : NaN;
}
function parseSample(raw) {
  const data=Object.create(null);
  for (const line of raw.split(/\r?\n/)) {
    const m=/^(battery|thermal|level|rpm|enabled|level_access|rpm_access|triggers|min|peak|cpu|gpu|skin|ram_used|ram_total|cpu_load|charge_status|charge_pct|charge_source|battery_v|battery_a|battery_w|limit_v|limit_a|limit_w|fan_policy)=(.*)$/.exec(line.trim());
    if(m) data[m[1]]=m[2];
  }
  return data;
}
function chargingMetrics(data) {
  const status={2:'Charging',3:'On battery',4:'Not charging',5:'Fully charged'}[data.charge_status]||'Battery status unavailable';
  const source={wired:'Wired',wireless:'Wireless',dock:'Dock'}[data.charge_source];
  show('chargeState',source?status+' · '+source:status);
  const percent=number(data.charge_pct);
  show('chargePct',percent>=0&&percent<=100?percent+'%':'—');
  const specs=(v,a,w)=>[[v,'V'],[a,'A'],[w,'W']].filter(([x])=>Number.isFinite(number(x))).map(([x,u])=>x+' '+u).join(' · ');
  const pack=specs(data.battery_v,data.battery_a,data.battery_w);
  const limit=specs(data.limit_v,data.limit_a,data.limit_w);
  const discharging=data.charge_status==='3'||data.charge_status==='4';
  show('chargeBattery',data.charge_status==='2'||discharging?(pack?(discharging?'Battery output: ':'Battery input: ')+pack:'Battery measurements unavailable'):'');
  show('chargeInput',data.charge_status==='2'&&limit?'Charger limit: '+limit:'');
}

function explainFan(raw, hardwareLevel) {
  const status=String(raw||'').trim();
  const lower=status.toLowerCase();
  if(!status||lower.startsWith('unverified'))return 'Fan control status unavailable.';
  if(/^waiting for auto-start|^standby|^session starting/.test(lower)){
    if(/profile|performance|balanced/.test(lower))return 'Standby · ROM cooling profile not confirmed.';
    if(/bridge/.test(lower))return 'Standby · ROM fan bridge unavailable.';
    if(/slider|another controller|rom owns|rom to release|ownership/.test(lower))return 'Standby · waiting for the ROM to release the fan.';
    return 'Standby · see Cooling for the readiness check.';
  }
  if(/^stop pending/.test(lower))return 'Stop requested · keeping the fan on while the phone cools.';
  if(!/^active\b/.test(lower))return 'Control Deck is not setting fan speed.';
  const read=(pattern)=>{const match=pattern.exec(lower);return match?Number(match[1]):NaN;};
  const requested=read(/\brequested ([0-5])\b/);
  const controlled=Number.isFinite(requested)?requested:read(/\bfan level ([0-5])\b/);
  if(!Number.isFinite(controlled))return 'Adaptive cooling · checking fan speed.';
  if(Number.isFinite(requested)&&Number.isFinite(hardwareLevel)&&hardwareLevel>requested)
    return 'ROM requests more cooling · Control Deck requests Level '+requested+'.';
  if(!Number.isFinite(requested)&&Number.isFinite(hardwareLevel)&&hardwareLevel!==controlled)
    return 'Fan level changed since the last control sample.';
  const cooldown=read(/\bcooldown to level ([0-5])\b/);
  if(Number.isFinite(cooldown))return 'Cooling down · will return to '+(cooldown===0?'fan off':'Level '+cooldown)+'.';
  if(/live cpu unavailable|waiting for a fresh cpu reading/.test(lower))
    return 'CPU reading unavailable · not lowering the fan.';
  if(/rechecking cpu level/.test(lower))return 'CPU temperature spike · checking the next sample.';
  const sev=read(/\bthermal status ([0-6])\b/), game=read(/\bgame ([01])\b/);
  const boost=read(/\bgame boost ([01])\b/), charge=read(/\bfast charge ([01])\b/);
  const cpu=read(/\bcpu minimum level ([0-5])\b/);
  if(controlled===0)return 'Below the cooling threshold · fan off.';
  if(boost===1&&controlled===5&&sev<3)return 'Game boost · stock maximum.';
  const activity=game===1||charge===1;
  const thermal=sev>=3?5:sev===2?(activity?4:3):sev===1?(activity?3:2):0;
  if(thermal>0&&thermal===controlled)return 'Android thermal warning · Level '+controlled+' cooling.';
  if(charge===1&&controlled===3&&cpu<3)return 'Fast charging · Level 3 minimum.';
  if(game===1&&controlled===2&&cpu<2)return 'Game running · Level 2 minimum.';
  if(cpu===controlled){
    const measured=read(/\bsampled (\d+(?:\.\d+)?) ?°c\b/);
    return Number.isFinite(measured)?'CPU temperature curve · '+measured+' °C.':'CPU temperature curve · Level '+cpu+'.';
  }
  if(charge===1&&controlled>=3)return 'Fast charging · additional cooling.';
  if(game===1)return 'Game running · additional cooling.';
  return 'Adaptive cooling · holding Level '+controlled+'.';
}

function fanMetrics(data) {
  const lab = v => v==='blocked'?'Access denied':v==='missing'?'Sensor not found':'Unavailable';
  const rpm=number(data.rpm), level=number(data.level);
  show('fanReason',explainFan(data.fan_policy,level));
  show('fanRpm',Number.isFinite(rpm)?rpm.toLocaleString('en-US')+' RPM':'—');
  show('fanLevel',data.enabled==='0'?'Fan off':Number.isFinite(level)?'Level '+level:lab(data.level_access));
  return [rpm,level,number(data.enabled)].some(v=>Number.isFinite(v));
}
function telemetry(raw) {
  const data=parseSample(raw);
  fanMetrics(data);
  chargingMetrics(data);
  const t=['Normal','Light','Moderate','Severe','Critical','Emergency','Shutdown'][number(data.thermal)];
  show('thermal',t||'Thermal unavailable');
  el('thermal').dataset.warm=String(number(data.thermal)>=2);
  const asTemp=(value,scale=1)=>Number.isFinite(number(value))?(number(value)/scale).toFixed(1)+' °C':'—';
  show('battery',asTemp(data.battery,10));
  show('cpuTemp',asTemp(data.cpu)); show('gpuTemp',asTemp(data.gpu)); show('skinTemp',asTemp(data.skin));
  const cpu=number(data.cpu_load), used=number(data.ram_used), total=number(data.ram_total);
  show('cpuLoad',Number.isFinite(cpu)?cpu+'%':'Unavailable');
  show('ram',Number.isFinite(used)&&total>0?used.toFixed(1)+' / '+total.toFixed(1)+' GiB':'Unavailable');
  const metric=(id,v)=>{el(id).hidden=!Number.isFinite(v);if(Number.isFinite(v))el(id).value=Math.min(100,Math.max(0,v));};
  metric('cpuMeter',cpu); metric('ramMeter',100*used/total);
  show('display',data.min==='null'&&data.peak==='null'?'No refresh override':('Min '+(data.min||'—')+' · Peak '+(data.peak||'—')));
  const hasReading=[data.rpm,data.cpu,data.gpu,data.battery,data.thermal].some(v=>Number.isFinite(number(v)));
  pill('monitorLive',hasReading?'Live':'Unavailable',hasReading?'active':'standby');
  show('status',hasReading?'':'No live readings from Android.');
}
function renderAuto(value) {
  autoKnown=value==='on'||value==='off';
  autoEnabled=value==='on';
  const toggle=el('fanAuto');
  toggle.setAttribute('aria-pressed',String(autoEnabled));
  toggle.setAttribute('aria-label','Auto-start: '+(autoKnown?(autoEnabled?'On':'Off'):'Unavailable'));
  show('fanAuto',autoKnown?(autoEnabled?'On':'Off'):'—');
  buttons();
}
function fanState(message) {
  show('sessionData',message||'No session details yet.');
  const mode=/^active/i.test(message)?'active':/^(standby|starting|waiting|session starting|adaptive fan has taken over)/i.test(message)?'standby':/^stop pending/i.test(message)?'standby':'idle';
  show('fanState',mode==='active'?'Adaptive cooling':mode==='standby'?'Waiting for cooling':'Adaptive cooling stopped');
  const live=/fan level (\d+)/i.exec(message||'');
  const reason=String(message||'').replace(/^(Standby:|Waiting for Auto-start:|Stopped[.:]?|Stop pending:)\s*/i,'');
  show('fanSummary',mode==='active'?(live?(live[1]==='0'?'Idle temperature · fan off':'Fan level '+live[1]):'Adjusting fan by temperature'):(reason||''));
  fanRunning=mode!=='idle'; if(mode==='active')fanReady=true; buttons();
  const badge=el('fanBadge');
  badge.dataset.mode=mode; badge.textContent={active:'Active',standby:'Waiting',idle:'Idle'}[mode];
}
async function checkFan() {
  try {
    const result=await script('fanctl','check');
    fanReady=true; show('fanMessage',result);
  } catch(e) {
    fanReady=false; show('fanMessage',e.message);
  }
  buttons();
}
async function refreshView() {
  if(polling||busy||document.hidden||model!=='NX789J')return;
  const view=page, run=generation, now=Date.now();
  const full=now>=nextPoll;
  if(!full&&(view!=='overview'||now<nextFan))return;
  const current=()=>run===generation&&!busy&&!document.hidden;
  if(view==='games'||(view==='logs'&&!liveLogs))return;
  polling=true;
  if(full)nextPoll=now+(view==='logs'?2000:3000);
  if(view==='overview')nextFan=now+1000;
  try {
    if(view==='overview'){
       const raw=await script('telemetry',full?'':'fan');
       if(current()){
         if(full)telemetry(raw);
         else {
           const available=fanMetrics(parseSample(raw));
           const state=el('monitorLive').textContent;
           if(!available&&state==='Live')pill('monitorLive','Fan unavailable','standby');
           if(available&&(state==='Fan stale'||state==='Fan unavailable'))pill('monitorLive','Live','active');
         }
       }
    } else if(view==='fan'){
       const raw=await script('fanctl','status');if(!current())return;
       fanState(raw);
       if(Date.now()>=nextAuto){
         nextAuto=Date.now()+9000;
         const opt=await script('fanctl','autostart_status');if(current())renderAuto(opt);
       }
    } else if(view==='logs'){
       const raw=await script('diag','logs');if(!current()||!liveLogs)return;
       if(raw!==lastLogs){
          const pane=el('logOutput');
          const wasAtBottom=!lastLogs || pane.scrollHeight-pane.scrollTop-pane.clientHeight<45;
          lastLogs=raw; pane.textContent=raw||'No events recorded.';
          if(wasAtBottom)pane.scrollTop=pane.scrollHeight;
          buttons();
       }
       logBadge('Live','active');
    }
  }catch(e) {
    if(!current())return;
    if(view==='overview'){
      show('fanReason','Fan control status unavailable.');
      if(full){pill('monitorLive','Stale','standby');show('status',e.message);}
      else if(el('monitorLive').textContent!=='Stale')pill('monitorLive','Fan stale','standby');
    }
    if(view==='fan'){pill('fanBadge','Stale','standby');show('fanMessage',e.message);}
    if(view==='logs'){logBadge('Unavailable');show('logOutput',lastLogs||e.message);}
  } finally {
    polling=false;
    if(run!==generation)refreshView();
  }
}
function go(next) {
  if(!screens.includes(next))return;
  page=next;
  generation++;nextPoll=0;nextFan=0;nextAuto=0;
  for(const id of screens) el('view-'+id).hidden=id!==page;
  for(const b of document.querySelectorAll('[data-view]')){
    if(b.dataset.view===page)b.setAttribute('aria-current','page');else b.removeAttribute('aria-current');
  }
  window.scrollTo(0,0);
  if(page==='games'&&model==='NX789J') loadGames(!gameLoaded);
  if(page==='fan'&&model==='NX789J'&&!curveLoaded&&el('curveSettings').open) loadCurve();
  refreshView();
}
for(const button of document.querySelectorAll('[data-view]')) button.addEventListener('click',()=>go(button.dataset.view));
function act(id,work,errorId) {
  el(id).addEventListener('click',async()=>{
    if(busy||el(id).disabled)return;
    busy=true;buttons();
    try {await work();}catch(e){show(errorId,e.message);}
    finally {busy=false;buttons();refreshView();flushAssets();}
  });
}
for(const [id,action] of Object.entries(fanActions))
 act(id,async()=>{
   if(action==='check'){await checkFan();return;}
   const result=await script('fanctl',action);
   nextPoll=0;
   if(action==='report'){el('fanReportOutput').hidden=false;show('fanReportOutput',result);}
   else show('fanMessage',result);
 },'fanMessage');
act('fanAuto',async()=>{
  const value=await script('fanctl',autoEnabled?'autostart_off':'autostart_on');
  renderAuto(value);
  show('fanMessage',autoEnabled?'Auto-start enabled. It will retry when the fan is available.':'Auto-start disabled. This does not stop the current session.');
},'fanMessage');
el('curveSettings').addEventListener('toggle',()=>{if(el('curveSettings').open&&!curveLoaded&&model==='NX789J')loadCurve();});
function validCurve(values) {
  return values.length===5 && values.every((v,i)=>/^[0-9]{2}$/.test(v) &&
    Number(v)>=35 && Number(v)<=curveLimits[i] && (!i||Number(v)>Number(values[i-1])));
}
function paintCurve(raw) {
  const v=raw.trim().split(/\s+/);
  if(!validCurve(v)) throw Error('Could not read a valid CPU curve.');
  v.forEach((x,i)=>{el(curveIds[i]).value=x;});
  curveLoaded=true;
}
async function loadCurve() {
  if(curvePending)return;
  curvePending=true; buttons();
  try {paintCurve(await script('fanctl','curve_get'));show('curveMessage','');}
  catch(e){show('curveMessage',e.message);}
  finally {curvePending=false;buttons();}
}
act('curveSave',async()=>{
  const values=curveIds.map(id=>el(id).value.trim());
  if(!validCurve(values))throw Error('Use rising whole temperatures, starting at 35 °C or higher and no later than the defaults.');
  paintCurve(await script('fanctl','curve_set '+values.join(' ')));
  show('curveMessage','Saved. Applies on the next temperature sample when adaptive cooling owns the fan.');
},'curveMessage');
act('curveReset',async()=>{
  paintCurve(await script('fanctl','curve_reset')); show('curveMessage','Default CPU thresholds restored.');
},'curveMessage');
function gameState(out) {
  const [max,auto]=out.split(/\s+/);
  if(!['max','adaptive'].includes(max)||!['auto','manual'].includes(auto)) throw Error('Game cooling settings are unavailable.');
  gamePrefs={max:max==='max',auto:auto==='auto'};
  for(const [id,key,label] of [['gameMax','max','Full speed in games'],['gameAuto','auto','Auto-add games']]){
     const v=gamePrefs[key];
     el(id).setAttribute('aria-pressed',String(v)); el(id).setAttribute('aria-label',label+': '+(v?'On':'Off'));show(id,v?'On':'Off');
  }
  renderGames();
}
function renderAsset(entry,asset) {
  if(asset?.image){
    const img=entry.node.querySelector('img');
    img.src='data:image/png;base64,'+asset.image;
    img.hidden=false;
  }
  if(entry.label&&asset?.label)entry.label.textContent=asset.label+entry.suffix;
}
function flushAssets() {
  if(assetBusy||busy||!assetQueue.size||document.hidden)return;
  assetBusy=true;
  const packages=[...assetQueue].slice(0,12);
  for(const p of packages)assetQueue.delete(p);
  script('gamectl','assets '+packages.join(' ')).then(raw=>{
    for(const row of raw.split(/\r?\n/)){
      const [pkg,label,value]=row.split('\t');
      if(!packages.includes(pkg))continue;
      const image=value?.length<=10924&&/^iVBORw0KGgo[A-Za-z0-9+/=]+$/.test(value)?value:null;
      if(label&&label.length<=120)assetCache.set(pkg,{label,image});
    }
    for(const p of packages) {
      const asset=assetCache.get(p)||null;
      if(!assetCache.has(p))assetCache.set(p,null);
      for(const entry of assetNodes.get(p)||[])if(entry.node.isConnected)renderAsset(entry,asset);
      assetNodes.delete(p);
    }
  }).catch(()=>{for(const p of packages){assetCache.set(p,null);assetNodes.delete(p);}})
    .finally(()=>{assetBusy=false;flushAssets();});
}
const iconObserver=typeof IntersectionObserver==='function'?new IntersectionObserver(items=>{
  for(const i of items)if(i.isIntersecting){
    iconObserver.unobserve(i.target);
    const entry=i.target.deckAsset;
    const p=entry.pkg;
    if(assetCache.has(p))renderAsset(entry,assetCache.get(p));
    else{
      const list=assetNodes.get(p)||[];
      list.push(entry);assetNodes.set(p,list);assetQueue.add(p);
    }
  }
  if(assetQueue.size)setTimeout(flushAssets,60);
},{rootMargin:'100px'}):null;
function appIcon(pkg,name,label=null,suffix='',eager=false) {
  const node=document.createElement('span'), letter=document.createElement('span'), img=document.createElement('img');
  node.className='app-icon';node.setAttribute('aria-hidden','true');
  letter.textContent=name.slice(0,1).toUpperCase()||'•';img.alt='';img.hidden=true;
  node.append(letter,img);
  if(assetPackage(pkg)){
    const entry={pkg,node,label,suffix};node.deckAsset=entry;
    if(assetCache.has(pkg))renderAsset(entry,assetCache.get(pkg));
    else if(eager){
      const list=assetNodes.get(pkg)||[];
      list.push(entry);assetNodes.set(pkg,list);assetQueue.add(pkg);setTimeout(flushAssets,60);
    }else if(iconObserver)iconObserver.observe(node);
  }
  return node;
}
function clearAssetList(list){
  for(const n of list.querySelectorAll('.app-icon'))iconObserver?.unobserve(n);
  list.replaceChildren();
}
async function loadDrain() {
  if(drainBusy||drainLoaded||model!=='NX789J'||!el('drainDetails').open)return;
  drainBusy=true;show('drainMsg','Reading battery history…');
  try {
    const raw=await script('battery-usage'), list=el('drainRows');
    clearAssetList(list);
    for(const line of raw.split(/\r?\n/)){
      const [uid,pkg,mah,count]=line.split('\t');
      if(!/^\d{1,6}$/.test(uid)||!(number(mah)>0))continue;
      const row=document.createElement('li'), group=document.createElement('div'), label=document.createElement('strong');
      const value=document.createElement('span');group.className='app-id';value.className='drain-mAh';
      const suffix=number(count)>1?' · shared ('+count+')':'';
      const name=uid==='1000'?'Android system':assetPackage(pkg)?pkg:(Number(uid)<10000?'System UID ':'App UID ')+uid;
      label.textContent=name+suffix;
      group.append(appIcon(pkg,name,uid==='1000'?null:label,suffix,true),label);
      value.textContent=mah+' mAh';row.append(group,value);list.append(row);
    }
    drainLoaded=true;show('drainMsg',list.children.length?'':'No battery history reported yet.');
  }catch(e){show('drainMsg',e.message);}
  finally{drainBusy=false;}
}
el('drainDetails').addEventListener('toggle',()=>{
  if(el('drainDetails').open){drainLoaded=false;loadDrain();}
});
function renderGames() {
  const list=el('gameRows'), search=el('gameSearch').value.trim().toLocaleLowerCase();
  const selected=g=>g.choice==='add'||(g.choice==='auto'&&gamePrefs?.auto&&g.detected==='1');
  const rows=gameRows.filter(g=>search?g.name.toLocaleLowerCase().includes(search)||g.pkg.toLowerCase().includes(search):selected(g)||g.detected==='1'||g.choice==='exclude');
  rows.sort((a,b)=>Number(selected(b))-Number(selected(a))||a.name.localeCompare(b.name));
  clearAssetList(list);
  const visible=rows.slice(0,80);
  show('gameCount',!gameLoaded?'Loading installed apps…':rows.length ? rows.length+' '+(search?'matches':'games')+(rows.length>80?' · narrow your search to see more':'') :
      search?'No matching apps.':'No games found yet. Search installed apps to add one.');
  for(const g of visible) {
    const row=document.createElement('li'), text=document.createElement('div');
    const title=document.createElement('strong'), pkg=document.createElement('small');
    title.textContent=g.name; pkg.textContent=g.name===g.pkg?'':g.pkg;
    text.append(title,pkg);
    const b=document.createElement('button'); b.type='button';b.dataset.gameButton='';
    const chosen=selected(g); b.textContent=chosen?'Remove':'Add';
    b.setAttribute('aria-label',(chosen?'Remove ':'Add ')+g.name);
    b.addEventListener('click',async()=>{
      if(busy||b.disabled)return;
      busy=true;buttons();
      try{
        g.choice=await script('gamectl',(chosen?'exclude ':'add ')+g.pkg);
        show('gamesMessage',chosen?'Removed from game boost.':'Added to game cooling.');
        renderGames();
      }catch(e){show('gamesMessage',e.message);}
      finally{busy=false;buttons();}
    });
    const group=document.createElement('div');group.className='app-id';group.append(appIcon(g.pkg,g.name,null,'',list.children.length<8),text);
    row.append(group,b);list.append(row);
  }
  buttons();
}
async function loadGames(scan=true) {
  if(gamesPending)return;
  gamesPending=true;buttons();
  try {
    gameState(await script('gamectl','state'));
    if(!scan)return;
    if(!gameLoaded) show('gamesMessage','Scanning installed apps…');
    const out=await script('gamectl','catalog'), seen=new Set();
    gameRows=out.split(/\r?\n/).flatMap(line=>{
      const [pkg,detected,choice,name]=line.split('\t');
      if(!pkgRE.test(pkg)||pkg.length>160||seen.has(pkg)||!['0','1','?'].includes(detected)||!['auto','add','exclude'].includes(choice))return [];
      seen.add(pkg);return [{pkg,detected,choice,name:name||pkg}];
    });
    gameLoaded=true;
    show('gamesMessage',out.startsWith('@package-fallback')?'App labels are unavailable. Search by package ID. Android-tagged games can still be recognized when opened.':'');
    renderGames();
  }catch(e){
    show('gamesMessage',e.message);
    if(!scan||!gamePrefs){
      gamePrefs=null;
      for(const id of ['gameMax','gameAuto']){el(id).removeAttribute('aria-pressed');show(id,'—');}
    }
  }
  finally{gamesPending=false;buttons();}
}
el('gameSearch').addEventListener('input',renderGames);
act('gameRefresh',loadGames,'gamesMessage');
for(const [id,key] of [['gameMax','max'],['gameAuto','auto']])
  act(id,async()=>{
    const want=!gamePrefs[key];
    try {
      await script('gamectl',key+(want?'_on':'_off'));
      gameState(await script('gamectl','state'));
      if(gamePrefs[key]!==want)throw Error('The phone did not confirm that change.');
      show('gamesMessage','Saved');
    }catch(e){
      try{gameState(await script('gamectl','state'));}catch {
        gamePrefs=null;
        for(const key of ['gameMax','gameAuto']){el(key).removeAttribute('aria-pressed');show(key,'—');}
      }
      throw e;
    }
  },'gamesMessage');
el('refresh').addEventListener('click',()=>{nextPoll=0;refreshView();});
document.addEventListener('visibilitychange',()=>{generation++;nextPoll=0;nextFan=0;if(!document.hidden){nextAuto=0;flushAssets();if(page==='games'&&!busy&&model==='NX789J')loadGames(!gameLoaded);refreshView();}});
el('logsToggle').addEventListener('click',()=>{
 liveLogs=!liveLogs;show('logsToggle',liveLogs?'Pause':'Resume');
 generation++;nextPoll=0;logBadge(liveLogs?'Waiting':'Paused');refreshView();
});
el('logsCopy').addEventListener('click',async()=>{
 try {
  await navigator.clipboard.writeText(lastLogs);logBadge('Copied');
 }catch(e){
  if(document.createRange&&window.getSelection){
    const range=document.createRange();range.selectNodeContents(el('logOutput'));
    const selection=window.getSelection();selection.removeAllRanges();selection.addRange(range);
    logBadge('Selected');
  }else logBadge('Cannot copy');
 }
});
(async()=>{
  try {
    model=await bridge('/system/bin/getprop ro.product.device');
    if(model!=='NX789J'){pill('monitorLive','Unsupported','idle');show('status','Unsupported phone model.');return;}
    buttons();
    if(page==='games')loadGames();
    if(page==='fan'&&el('curveSettings').open)loadCurve();
    refreshView();
    checkFan();
  }catch(e){pill('monitorLive','Offline','standby');show('status',e.message);}
  setInterval(refreshView,250);
})();
