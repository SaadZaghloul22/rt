/* ---------- levels and small bursts ---------- */
function burst(n){if(calm)return;for(let i=0;i<n;i++){const a=Math.random()*6.3,v=120+Math.random()*260;G.parts.push({x:G.hx,y:G.hy,vx:Math.cos(a)*v,vy:Math.sin(a)*v-160,k:1,c:["#ffc21a","#fff7e6","#d8321f"][i%3],r:3+Math.random()*4})}}
function levelUp(n){say(f("lv",n),"gold");burst(26);buzz([30,30,30,30,60]);[523,659,784,1047].forEach((v,i)=>setTimeout(()=>tone(v,.2,.2),i*90));}

/* ---------- surprises for the other hand ---------- */
const TAPS={bird:1,balloon:1,goat:3,cloud:2};
function surprise(m){if(!G.hold||G.tied||!TAPS[m.e])return;G.ev={i:m.i,e:m.e,s:m.s,t:0,left:TAPS[m.e],done:0,hit:0,side:Math.random()<.5?-1:1};
  const seen=mem.get("flag.e."+m.e);say(t("ev_"+m.e),m.e==="balloon"?"":1);if(!seen)mem.set("flag.e."+m.e,"1");
  if(m.e==="goat")tone(420,.4,.16,"sawtooth",360);else if(m.e==="bird")tone(1500,.16,.14,"sine",2100);else if(m.e==="cloud")tone(80,.9,.4,"sawtooth",45);else tone(700,.3,.14,"sine",1000);buzz(40)}
function evPos(){                                    // where it is on the screen now
  const e=G.ev,p=PL,k=e.t/e.s;
  if(e.e==="bird")return[p.px+2+p.bend,p.ty-24-(e.done?e.out*160:Math.max(0,.35-e.t)*200),30];
  if(e.e==="goat")return[p.px-Math.max(62,p.s*3.1)-(e.done?e.out*220:Math.max(0,.4-e.t)*220),p.by+p.s*.5,38];
  if(e.e==="cloud")return[p.px+p.fw*.52+(e.done?e.out*280:Math.sin(e.t*2)*8),p.ty-2-(e.done?e.out*60:0),40];
  return[W*(.5+e.side*.3)+Math.sin(e.t*2.4)*16,H*.66-H*.42*Math.min(1.15,k)-(e.done?e.out*60:0),34]}
function tapped(tx1,ty1){
  const e=G.ev;if(!e||e.done||e.t<.15)return;
  if(tx1!==undefined){const[a,b,r]=evPos();if(Math.hypot(tx1-a,ty1-b)>Math.max(58,r*1.7))return}
  e.hit=1;buzz(20);tone(500+90*(3-e.left),.09,.2,"square");if(--e.left<=0){e.done=1;e.out=0;tx({a:"ev",i:e.i});const[a,b]=evPos();if(!calm)for(let i=0;i<14;i++){const q=Math.random()*6.3,v=80+Math.random()*200;G.parts.push({x:a,y:b,vx:Math.cos(q)*v,vy:Math.sin(q)*v-90,k:1,c:i%2?"#ffc21a":"#fff7e6",r:2.5+Math.random()*3.5})}}}
function settled(m){
  if(m.heat!==undefined){G.heat=m.heat;G.warm=strength()}
  if(m.ok){if(m.e!=="balloon"&&m.n)say(f("good",m.n));tone(880,.18,.16);return}
  if(G.ev&&!G.ev.done)G.ev=null;say(t("no_"+m.e),1);if(m.e==="cloud"){G.flash=1.4;G.shake=calm?0:.7;tone(140,.8,.7,"sawtooth",28)}else if(m.e!=="balloon")tone(220,.4,.25,"sawtooth",110);buzz(m.e==="balloon"?30:120)}
function lively(dt){
  const e=G.ev;if(e){e.t+=dt;e.hit=Math.max(0,e.hit-dt*5);if(e.done){e.out+=dt*1.8;if(e.out>1)G.ev=null}else if(e.t>e.s+1.8)G.ev=null}
  for(const p of G.parts){p.k-=dt*1.25;p.vy+=520*dt;p.x+=p.vx*dt;p.y+=p.vy*dt}G.parts=G.parts.filter(p=>p.k>0);
  if(G.ghost){const g=G.ghost;g.h+=(g.gone?-g.h*Math.min(1,dt*3):(ghostH(g)-g.h)*Math.min(1,dt*2));if(g.gone&&(g.gone+=dt)>2.2)G.ghost=g.nxt||null}
  if(G.on&&!G.fall&&G.up){G.lt=(G.lt||0)+dt;if(G.lt>=.05){G.lt=0;G.log.push({t:G.t,h:G.h,vis:G.vis,hx:G.hx/W,hy:G.hy/H,ph:G.ph,hold:G.hold,n:hands(),d:need(),lv:G.lv,hh:G.hh,grip:G.grip,fx:G.fx,heat:G.heat});if(G.log.length>96)G.log.shift()}}
  if(G.hold&&G.up)days.play(dt)}
function drawLively(T){
  const e=G.ev;
  if(e){const[a,b,r]=evPos(),u=1-Math.min(1,e.t/e.s),z=r*(1+e.hit*.18);x.save();x.globalAlpha=e.done?1-e.out:1;
    if(!e.done){x.lineCap="round";x.strokeStyle="rgba(20,32,43,.5)";x.lineWidth=8;x.beginPath();x.arc(a,b,r*1.5,0,7);x.stroke();x.strokeStyle=e.e==="balloon"?"#ffc21a":"#ff4b3a";x.lineWidth=5.5;x.beginPath();x.arc(a,b,r*1.5,-Math.PI/2,-Math.PI/2+Math.PI*2*u);x.stroke()}
    x.translate(a,b);critter(e.e,z,T,e.done);x.restore();
    if(!e.done&&(e.left>1||!TOUCH)){const m=TOUCH?"×"+e.left:"Enter"+(e.left>1?" ×"+e.left:"");x.font="24px Lalezar,Tahoma";x.textAlign="center";x.direction="ltr";x.lineWidth=6;x.lineJoin="round";x.strokeStyle="#14202b";x.fillStyle="#fff7e6";const ly=b+r*1.5+24;x.strokeText(m,a,ly);x.fillText(m,a,ly)}}
  for(const p of G.parts){x.globalAlpha=Math.min(1,p.k*2);x.fillStyle=p.c;x.fillRect(p.x-p.r,p.y-p.r,p.r*2,p.r*1.4)}x.globalAlpha=1}
function critter(e,r,T,gone){
  x.strokeStyle="#14202b";x.lineWidth=Math.max(2,r*.08);x.lineJoin=x.lineCap="round";
  if(e==="bird"){const w=Math.sin(T*(gone?26:7))*(gone?.9:.25);x.fillStyle="#2f3f55";x.beginPath();x.moveTo(-r*.95,r*.1);x.quadraticCurveTo(-r*.2,-r*.55,r*.35,-r*.35);x.quadraticCurveTo(r*.8,r*.45,0,r*.62);x.quadraticCurveTo(-r*.5,r*.6,-r*.95,r*.1);x.fill();x.stroke();x.beginPath();x.arc(r*.42,-r*.38,r*.34,0,7);x.fill();x.stroke();
    x.fillStyle="#ffb02e";x.beginPath();x.moveTo(r*.7,-r*.48);x.lineTo(r*1.08,-r*.32);x.lineTo(r*.68,-r*.2);x.closePath();x.fill();x.stroke();x.fillStyle="#fff";x.beginPath();x.arc(r*.5,-r*.45,r*.12,0,7);x.fill();x.fillStyle="#14202b";x.beginPath();x.arc(r*.53,-r*.45,r*.06,0,7);x.fill();
    x.save();x.translate(-r*.1,-r*.05);x.rotate(w);x.fillStyle="#52698a";x.beginPath();x.moveTo(r*.25,0);x.quadraticCurveTo(-r*.2,-r*.75,-r*.95,-r*.5);x.quadraticCurveTo(-r*.6,r*.3,r*.25,0);x.fill();x.stroke();x.restore()}
  else if(e==="goat"){const c=Math.sin(T*14)*r*.05;x.fillStyle="#f3ead8";for(const a of[-.62,-.38,.18,.42]){x.beginPath();x.roundRect(a*r,r*.25,r*.17,r*.6,r*.06);x.fill();x.stroke()}
    x.beginPath();x.ellipse(-r*.1,0,r*.78,r*.46,0,0,7);x.fill();x.stroke();x.beginPath();x.moveTo(-r*.82,-r*.15);x.lineTo(-r*1.05,-r*.42);x.stroke();
    x.beginPath();x.ellipse(r*.78,-r*.34,r*.4,r*.3,.45,0,7);x.fill();x.stroke();x.fillStyle="#c9b28a";x.beginPath();x.moveTo(r*.62,-r*.6);x.quadraticCurveTo(r*.45,-r*1.15,r*.12,-r*1.02);x.quadraticCurveTo(r*.36,-r*.86,r*.42,-r*.56);x.closePath();x.fill();x.stroke();
    x.fillStyle="#f3ead8";x.beginPath();x.moveTo(r*.86,-r*.02+c);x.lineTo(r*.8,r*.34+c);x.lineTo(r*.7,0+c);x.fill();x.stroke();x.fillStyle="#14202b";x.beginPath();x.arc(r*.8,-r*.42,r*.07,0,7);x.fill();
    if(!gone){x.strokeStyle="#14202b";x.lineWidth=r*.26;x.beginPath();x.moveTo(r*1.08,-r*.12);x.lineTo(r*1.65,r*.02+c);x.stroke();x.strokeStyle="#c98a45";x.lineWidth=r*.15;x.stroke()}}
  else if(e==="cloud"){x.fillStyle="#3a4258";x.beginPath();x.arc(-r*.55,r*.05,r*.42,0,7);x.arc(0,-r*.25,r*.55,0,7);x.arc(r*.58,r*.02,r*.44,0,7);x.rect(-r*.55,0,r*1.15,r*.46);x.fill();if(!gone&&Math.sin(T*9)>-.2){x.fillStyle="#ffd23a";x.beginPath();x.moveTo(r*.12,r*.3);x.lineTo(-r*.28,r*.95);x.lineTo(0,r*.92);x.lineTo(-r*.16,r*1.45);x.lineTo(r*.36,r*.75);x.lineTo(r*.08,r*.76);x.closePath();x.fill();x.stroke()}}
  else{x.strokeStyle="#14202b";x.beginPath();x.moveTo(0,r*.75);x.quadraticCurveTo(r*.15,r*1.05,0,r*1.3);x.stroke();x.fillStyle="#d8321f";x.beginPath();x.moveTo(0,r*.82);x.bezierCurveTo(-r*1.05,r*.1,-r*.75,-r*.95,0,-r*.95);x.bezierCurveTo(r*.75,-r*.95,r*1.05,r*.1,0,r*.82);x.fill();x.stroke();x.fillStyle="rgba(255,255,255,.55)";x.beginPath();x.ellipse(-r*.28,-r*.45,r*.12,r*.22,.5,0,7);x.fill();
    x.fillStyle="#ffc21a";x.fillRect(-r*.3,r*1.3,r*.6,r*.5);x.strokeRect(-r*.3,r*1.3,r*.6,r*.5);x.beginPath();x.moveTo(0,r*1.3);x.lineTo(0,r*1.8);x.stroke()}}

/* ---------- a rival from a real earlier round ---------- */
const ghostH=g=>{if(g.tape){const i=G.t/3,a=Math.floor(i),v=k=>+(g.tape[Math.min(k,g.tape.length-1)]||0)/9;return G.t>=g.s?0:v(a)+(v(a+1)-v(a))*(i-a)}return G.t>=g.s?0:Math.min(1,.2+G.t*.06,(g.s-G.t)/20)};
function rival(m){
  const n=m.g?{...m.g,h:0}:null;
  if(m.beat){say(f("beatr",cname(m.beat)),"gold");burst(20);if(G.ghost){G.ghost.gone=.01;G.ghost.nxt=n;return}}
  if(n&&!G.ghost&&!m.beat)setTimeout(()=>{if(G.on&&G.up&&!G.over&&G.t<30)say(f("chase",cname(n.t),n.s))},4200);
  G.ghost=n}
function drawGhost(T,wind,hz){
  const g=G.ghost;if(!g||!G.on)return;const fw=Math.min(W*.15,92),px=W-Math.max(16,W*.045)-fw,ph=H*.17,by=hz+H*.012;
  x.globalAlpha=g.gone?Math.max(0,1-g.gone/2):.92;x.lineCap="round";x.strokeStyle="#14202b";x.lineWidth=6;x.beginPath();x.moveTo(px,by);x.lineTo(px,by-ph);x.stroke();x.strokeStyle="#fff7e6";x.lineWidth=3;x.stroke();
  drawFlag(g.t,px+2,by-ph+(ph-fw*.74)*(1-Math.max(0,Math.min(1,g.h))),fw,wind,T+4);
  x.font="15px Lalezar,Tahoma";x.textAlign="right";x.direction="ltr";x.lineWidth=4.5;x.lineJoin="round";x.strokeStyle="#14202b";x.fillStyle="#fff7e6";const s=mmss(g.s)+(g.day?" · "+g.day.slice(8)+"/"+g.day.slice(5,7):"");x.strokeText(s,px+fw+2,by+17);x.fillText(s,px+fw+2,by+17);x.globalAlpha=1}

/* ---------- days in a row and rope looks (kept on this phone only) ---------- */
const ROPES=[[1,["الحبل العادي","Plain rope"],["#c98a45"]],[2,["الحبل الأحمر","Red rope"],["#e2452f"]],[3,["الحبل الأزرق","Blue rope"],["#2f8fe0"]],[5,["الحبل الدهبي","Gold rope"],["#ffc21a"]],[7,["حبل قوس قزح","Rainbow rope"],["#e2452f","#ffc21a","#2fae62","#2f8fe0","#8a4fd0"]],[14,["الحبل التلجي","Ice rope"],["#e9fbff","#7fd3ef"]],[30,["حبل النار","Fire rope"],["#ffdf3a","#ff8a1f","#d8321f"]]];
const days={
  v:(()=>{try{return JSON.parse(mem.get("flag.days"))||{}}catch(e){return{}}})(),sum:0,
  key:(d=new Date())=>d.getFullYear()+"-"+(d.getMonth()+1)+"-"+d.getDate(),
  get n(){const v=this.v,y=new Date();y.setDate(y.getDate()-1);return v.d===this.key()||v.d===this.key(y)?v.n||0:0},
  get top(){return Math.max(1,this.v.best||0,this.n)},
  play(dt){if(this.v.d===this.key())return;this.sum+=dt;if(this.sum<20)return;const was=this.top,n=this.n+1;this.v={d:this.key(),n,best:Math.max(n,this.v.best||0)};mem.set("flag.days",JSON.stringify(this.v));
    const r=ROPES.find(r=>r[0]>was&&r[0]<=n);if(r){mem.set("flag.rope",ROPES.indexOf(r));setTimeout(()=>G.on&&say(f("unlock",r[1][AR?0:1]),"gold"),1500)}},
  rope(){const i=+(mem.get("flag.rope")||0);return ROPES[i]&&ROPES[i][0]<=this.top?ROPES[i][2]:ROPES[0][2]}};
function rope(k,cols,x0,y0,cx,cy,x1,y1,w){            // one rope, any look
  k.lineCap="round";k.strokeStyle="#14202b";k.lineWidth=w+4;const go=()=>{k.beginPath();k.moveTo(x0,y0);k.quadraticCurveTo(cx,cy,x1,y1);k.stroke()};go();k.lineWidth=w;k.strokeStyle=cols[0];go();
  if(cols.length>1){k.lineCap="butt";const s=11;k.setLineDash([s,s*(cols.length-1)]);cols.forEach((c,i)=>{k.strokeStyle=c;k.lineDashOffset=-i*s;go()});k.setLineDash([]);k.lineCap="round"}
  else if(cols[0]!=="#c98a45"){k.lineCap="butt";k.strokeStyle="rgba(255,255,255,.45)";k.lineWidth=w*.8;k.setLineDash([3,10]);go();k.setLineDash([]);k.lineCap="round"}}
function openDays(){
  const n=Math.max(1,days.n),nx=ROPES.find(r=>r[0]>days.top);$("h1d").textContent=f("day",n);$("dtx").textContent=nx?f("dayt",nx[0]-days.n):ROPES[6][1][AR?0:1];const on=+(mem.get("flag.rope")||0);
  $("ropes").replaceChildren(...ROPES.map((r,i)=>{const b=document.createElement("button"),c=document.createElement("canvas"),s=document.createElement("span"),ok=r[0]<=days.top;c.width=200;c.height=52;rope(c.getContext("2d"),r[2],16,20,100,48,184,20,15);s.textContent=ok?r[1][AR?0:1]:f("need2",r[0]);b.append(c,s);b.disabled=!ok;b.setAttribute("aria-pressed",ok&&i===on);b.onclick=()=>{mem.set("flag.rope",i);openDays()};return b}));$("days").hidden=false}
$("dayb").onclick=openDays;$("dayx").onclick=()=>$("days").hidden=true;

/* ---------- flag hour: the time of day nearest to 8 pm here, out of three ---------- */
const HOUR={
  at(){const now=new Date();let best=null;for(const u of[1,12,18]){const d=new Date(now);d.setUTCHours(u,0,0,0);const off=Math.abs((d.getHours()+d.getMinutes()/60-20.5+36)%24-12);if(!best||off<best.off)best={off,u}}const d=new Date(now);d.setUTCHours(best.u,0,0,0);if(d.getTime()+36e5<=now)d.setUTCDate(d.getUTCDate()+1);return d},
  on:()=>[1,12,18].includes(new Date().getUTCHours()),
  text(d){return d.toLocaleTimeString(AR?"ar-EG-u-nu-latn":"en-US",{hour:"numeric",minute:"2-digit"})}};
function chips(){
  $("dayb").textContent=f("day",Math.max(1,days.n));const on=HOUR.on();$("hourb").textContent=on?t("hourOn"):t("hour")+" "+HOUR.text(HOUR.at());$("hourb").className=on?"hot":""}
function openHour(){const d=HOUR.at();$("htx").textContent=f("hourt",HOUR.text(d));$("rem").hidden=!APP;$("rem").textContent=mem.get("flag.rem")==="1"?t("remOn"):t("rem");$("hour").hidden=false}
function remind(ask){if(!APP||(!ask&&mem.get("flag.rem")!=="1"))return;const d=HOUR.at();native({remind:{on:1,ask:ask?1:0,h:d.getHours(),m:d.getMinutes(),title:AR?"ساعة العلم بدأت":"It's flag hour",body:AR?"الناس بتتجمع دلوقتي والهدايا مضاعفة. امسك الحبل":"Everyone is gathering and gifts are doubled. Grab the rope"}})}
window.flagRemind=ok=>{mem.set("flag.rem",ok?"1":"0");if(!ok)say(t("remNo"),1);if(!$("hour").hidden)openHour()};
$("hourb").onclick=openHour;$("hourx").onclick=()=>$("hour").hidden=true;
$("rem").onclick=()=>{if(mem.get("flag.rem")==="1"){mem.set("flag.rem","0");native({remind:{on:0}});openHour()}else remind(1)};

/* ---------- the last seconds as a short video ---------- */
const clip={
  busy:false,blob:null,
  start(m){
    const b=$("vid"),type=["video/mp4;codecs=avc1.42E01E,mp4a.40.2","video/mp4;codecs=avc1.42E01F,opus","video/mp4","video/webm;codecs=vp8,opus","video/webm"].find(k=>window.MediaRecorder&&MediaRecorder.isTypeSupported(k)),log=G.log;
    this.blob=null;b.hidden=true;if(!type||log.length<20||!HTMLCanvasElement.prototype.captureStream||false)return rest();
    try{
      const c=this.c??=document.createElement("canvas");c.width=540;c.height=960;this.k=c.getContext("2d",{alpha:false});const st=c.captureStream(30);
      if(A){this.out=A.createMediaStreamDestination();st.addTrack(this.out.stream.getAudioTracks()[0])}
      const parts=[],r=this.r=new MediaRecorder(st,{mimeType:type,videoBitsPerSecond:2400000});r.ondataavailable=e=>e.data.size&&parts.push(e.data);
      r.onstop=()=>{this.busy=false;st.getTracks().forEach(k=>k.stop());this.wind?.stop?.();this.wind=null;rest();if(this.cut||!parts.length){b.hidden=true;return}this.blob=new Blob(parts,{type:type.split(";")[0]});b.disabled=false;b.textContent=t("vid")};
      this.m=m;this.log=log;this.len=log.length*.05;this.total=this.len+1.9+2;this.t0=0;this.cut=false;this.people=null;this.busy=true;b.hidden=false;b.disabled=true;b.textContent=t("vidW");
      this.snd();r.start(500)}catch(e){this.busy=false;b.hidden=true;rest()}},
  stop(){this.cut=true;try{if(this.r?.state==="recording")this.r.stop()}catch(e){}$("vid").hidden=true},
  snd(){                                              // wind, the fall and two notes, only into the video
    if(!A||!this.out)return;const n=A.currentTime,s=A.createBufferSource(),g=A.createGain(),q=A.createBiquadFilter();s.buffer=windBuf;s.loop=true;q.type="bandpass";q.frequency.value=420;q.Q.value=.6;g.gain.setValueAtTime(.35,n);g.gain.setValueAtTime(.35,n+this.len+.1);g.gain.linearRampToValueAtTime(.06,n+this.len+1);s.connect(q).connect(g).connect(this.out);s.start();this.wind=s;
    const o=(at,a,b,d,v,ty)=>{const w=A.createOscillator(),k=A.createGain();w.type=ty;w.frequency.setValueAtTime(a,n+at);w.frequency.exponentialRampToValueAtTime(b,n+at+d);k.gain.setValueAtTime(.0001,n+at-.01);k.gain.setValueAtTime(v,n+at);k.gain.exponentialRampToValueAtTime(.001,n+at+d);w.connect(k).connect(this.out);w.start(n+at);w.stop(n+at+d+.05)};
    for(let i=3;i>0;i--)o(Math.max(.05,this.len-i*.8),880,880,.12,.18,"square");o(this.len+.05,150,28,1.3,.45,"sawtooth");o(this.len+2,392,392,.25,.3,"triangle");o(this.len+2.2,523,523,.5,.3,"triangle")},
  frame(T){
    if(!this.busy)return;if(!this.t0)this.t0=T;const p=T-this.t0;if(p>=this.total){this.busy=true;try{if(this.r.state==="recording")this.r.stop()}catch(e){}return}
    const L=this.log,i=Math.min(L.length-1,Math.floor(p/.05)),a=L[i],fall=p>this.len?p-this.len:0,keep=[G,W,H,x,D,pid,boxes];
    if(!this.people)this.people=G.people.map(q=>({...q,dx:0,dy:0,r:0,vx:(Math.random()-.5)*260,vy:-120-Math.random()*240,vr:(Math.random()-.5)*9,a:1}));
    const S={...fresh(),on:true,up:!fall,h:fall?Math.max(0,a.h-fall*1.6):a.h,vis:a.vis,ph:a.ph,hold:a.hold,hx:a.hx*540,hy:a.hy*960,grip:a.grip,fx:fall?{}:a.fx,heat:a.heat,t:a.t,lv:a.lv,fall:fall||0,shake:Math.max(0,fall?1-fall*2:0),people:this.people,rivals:G.rivals};
    try{G=S;W=540;H=960;D=1;x=this.k;pid=1;boxes=[];this.quiet=true;x.textBaseline="alphabetic";draw(T);this.over(p,a,fall)}catch(e){this.cut=true;console.error("clip: "+e.message);try{this.r.stop()}catch(_){}}
    finally{[G,W,H,x,D,pid,boxes]=keep;this.quiet=false}},
  over(p,a,fall){
    const k=x,dir=AR?"rtl":"ltr",put=(s,X,Y,z,c,al="center",d=dir,mw=500)=>{k.direction=d;k.textAlign=al;do{k.font=z+"px Lalezar,Tahoma";z-=2}while(k.measureText(s).width>mw&&z>14);k.lineWidth=z*.16;k.lineJoin="round";k.strokeStyle="#14202b";k.strokeText(s,X,Y);k.fillStyle=c;k.fillText(s,X,Y)};
    k.setTransform(1,0,0,1,0,0);const m=this.m,end=fall-1.9;
    if(end<=0){put(mmss(fall?m.s:a.t),270,92,84,"#fff7e6","center","ltr");put(f("lv",fall?m.lv||a.lv:a.lv),270,136,36,"#ffc21a");if(fall)put(t("fell"),270,835,92,"#ff5a45");return}
    k.globalAlpha=Math.min(1,end*4);k.fillStyle="rgba(20,32,43,.82)";k.fillRect(0,0,540,960);drawFlag(team.id,130,170,280,.9,p,k);k.globalAlpha=1;
    put(f("held",nameOf(team.id)),270,500,64,"#fff7e6");put(mmss(m.s),270,620,120,"#ffc21a","center","ltr");put(f("lv",m.lv||a.lv),270,690,52,"#fff7e6");put(FN.beat[AR?0:1],270,780,46,"#fff7e6");put("ماتسيبش العلم · Don't Drop It",270,868,38,"#ffc21a")}};
function rest(){if(!clip.busy&&G.over)try{A&&A.suspend()}catch(e){}}
$("vid").onclick=async()=>{
  const b=clip.blob;if(!b)return;const name="dont-drop-it."+(b.type.includes("webm")?"webm":"mp4"),text=result+"\n"+linkOf();
  if(APP){const r=new FileReader();r.onload=()=>native({share:text,file:String(r.result).split(",")[1],name,mime:b.type});r.readAsDataURL(b);return}
  const file=new File([b],name,{type:b.type});try{if(navigator.canShare?.({files:[file]})){await navigator.share({files:[file],text});return}}catch(e){if(e.name==="AbortError")return}
  const a=document.createElement("a");a.href=URL.createObjectURL(b);a.download=name;a.click();setTimeout(()=>URL.revokeObjectURL(a.href),4000)};
