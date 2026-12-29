/* ---------- drawing ---------- */
const SKY=[["#4fb3d9","#d6f0ea"],["#3f9fcb","#cfe3dc"],["#4a86ab","#e6c9a8"],["#4d6a8c","#e39a78"],["#3f4a6b","#c96a5c"],["#2c3150","#8a4a5c"],["#1b1e36","#55415c"]];
const hex=h=>[1,3,5].map(i=>parseInt(h.slice(i,i+2),16));
const mix=(a,b,t)=>{a=hex(a);b=hex(b);return"rgb("+a.map((v,i)=>Math.round(v+(b[i]-v)*t))+")"};
const clouds=Array.from({length:9},(_,i)=>({x:Math.random(),y:.05+Math.random()*.38,s:.5+Math.random()*.9,v:.5+Math.random()}));
const rain=Array.from({length:130},()=>[Math.random(),Math.random(),Math.random()]);
const streak=Array.from({length:14},()=>[Math.random(),Math.random(),.4+Math.random()]);
function drawFlag(c,px,py,w,wind,T,k=x){          // px,py: top corner on the pole
  const f=flagCanvas(c);if(!f)return;
  const n=Math.max(14,Math.round(w/2)),h=w*.7,sw=w/n,amp=w*(.03+Math.min(wind,1.4)*.045),sp=2.2+wind*5;
  for(let i=0;i<n;i++){const u=i/n,ph=u*6.5-T*sp,off=Math.sin(ph)*amp*Math.sqrt(u)+u*u*w*.22*Math.max(0,.75-wind),sh=Math.cos(ph)*u;
    k.drawImage(f,u*240,0,240/n+.6,180,px+i*sw,py+off,sw+.5,h);
    k.fillStyle=sh>0?`rgba(255,255,255,${sh*.2})`:`rgba(10,16,30,${-sh*.32})`;k.fillRect(px+i*sw,py+off,sw,h)}
}
function person(px,py,s,tn,lean,shirt,rot=0){
  x.save();x.translate(px,py);x.rotate(lean+rot);x.lineCap="round";
  x.strokeStyle="#14202b";x.lineWidth=s*.24;x.beginPath();x.moveTo(-s*.18,0);x.lineTo(-s*.06,-s*.6);x.moveTo(s*.2,0);x.lineTo(s*.06,-s*.6);x.stroke();
  x.fillStyle=shirt;x.beginPath();x.roundRect(-s*.27,-s*1.3,s*.54,s*.78,s*.18);x.fill();
  x.strokeStyle=tn;x.lineWidth=s*.17;x.beginPath();x.moveTo(0,-s*1.12);x.lineTo(-Math.sign(lean||1)*s*.62,-s*.98);x.stroke();
  x.fillStyle=tn;x.beginPath();x.arc(0,-s*1.55,s*.27,0,7);x.fill();
  x.fillStyle="#241a17";x.beginPath();x.arc(0,-s*1.6,s*.27,3.3,6.1);x.fill();x.restore();
}
function bear(px,py,s,lean){                       // pulls with the crowd
  x.save();x.translate(px,py);x.rotate(lean);x.strokeStyle="#14202b";x.lineWidth=2.5;x.lineCap="round";
  x.fillStyle="#7b4a26";for(const a of[-.34,.34]){x.beginPath();x.ellipse(a*s,-s*.12,s*.24,s*.2,0,0,7);x.fill();x.stroke()}
  x.beginPath();x.ellipse(0,-s*.75,s*.58,s*.68,0,0,7);x.fill();x.stroke();x.fillStyle="#c99360";x.beginPath();x.ellipse(0,-s*.66,s*.33,s*.42,0,0,7);x.fill();
  x.strokeStyle="#14202b";x.lineWidth=s*.34;x.beginPath();x.moveTo(0,-s*1.02);x.lineTo(-Math.sign(lean||1)*s*.86,-s*.84);x.stroke();x.strokeStyle="#7b4a26";x.lineWidth=s*.24;x.stroke();
  x.translate(0,-s*1.55);bearHead(x,s*.5);x.restore()}
function bearHead(c,r){
  c.strokeStyle="#14202b";c.lineWidth=Math.max(2,r*.09);c.fillStyle="#7b4a26";for(const a of[-.68,.68]){c.beginPath();c.arc(a*r,-r*.68,r*.34,0,7);c.fill();c.stroke()}
  c.beginPath();c.arc(0,0,r,0,7);c.fill();c.stroke();c.fillStyle="#e3b685";c.beginPath();c.ellipse(0,r*.36,r*.52,r*.4,0,0,7);c.fill();
  c.fillStyle="#14202b";for(const a of[-.38,.38]){c.beginPath();c.arc(a*r,-r*.14,r*.12,0,7);c.fill()}c.beginPath();c.ellipse(0,r*.2,r*.2,r*.13,0,0,7);c.fill()}
function icon(c,g,cx,cy,r){                          // one picture for every gift
  c.save();c.translate(cx,cy);c.lineCap=c.lineJoin="round";c.strokeStyle="#14202b";c.lineWidth=r*.1;
  if(g==="grip"){c.fillStyle="#ffc21a";for(let i=0;i<4;i++){c.beginPath();c.roundRect(-r*.8+i*r*.4,-r*.72,r*.38,r*.95,r*.16);c.fill();c.stroke()}c.beginPath();c.roundRect(-r*.8,-r*.05,r*1.58,r*.62,r*.2);c.fill();c.stroke();c.beginPath();c.roundRect(-r*.92,-r*.12,r*1.05,r*.36,r*.18);c.fill();c.stroke();c.fillStyle="#d8321f";c.beginPath();c.roundRect(-r*.66,r*.57,r*1.3,r*.32,r*.1);c.fill();c.stroke()}
  else if(g==="bear"){c.translate(0,r*.14);bearHead(c,r*.8)}
  else if(g==="knot"){for(const[w,k]of[[r*.44,"#14202b"],[r*.26,"#c98a45"]]){c.lineWidth=w;c.strokeStyle=k;c.beginPath();c.moveTo(-r*.8,r*.72);c.bezierCurveTo(r*.5,r*.1,r*.95,-r*.85,r*.2,-r*.78);c.bezierCurveTo(-r*.1,-r*.78,-r*.1,-r*.5,0,-r*.2);c.moveTo(r*.8,r*.72);c.bezierCurveTo(-r*.5,r*.1,-r*.95,-r*.85,-r*.2,-r*.78);c.bezierCurveTo(r*.1,-r*.78,r*.1,-r*.5,0,-r*.2);c.stroke()}}
  else if(g==="calm"){c.fillStyle="#ffc21a";for(let i=0;i<8;i++){c.save();c.rotate(i*Math.PI/4);c.beginPath();c.roundRect(-r*.08,-r*.98,r*.16,r*.32,r*.08);c.fill();c.stroke();c.restore()}c.beginPath();c.arc(0,0,r*.52,0,7);c.fill();c.stroke();c.lineWidth=r*.08;c.beginPath();c.arc(-r*.2,-r*.02,r*.1,0,Math.PI);c.moveTo(r*.3,-r*.02);c.arc(r*.2,-r*.02,r*.1,0,Math.PI);c.moveTo(r*.2,r*.16);c.arc(0,r*.14,r*.2,.1,Math.PI-.1);c.stroke()}
  else if(g==="pull"){c.fillStyle="#d8321f";for(const y of[r*.42,-r*.38]){c.beginPath();c.moveTo(0,y-r*.52);c.lineTo(r*.76,y+r*.2);c.lineTo(r*.42,y+r*.48);c.lineTo(0,y+r*.08);c.lineTo(-r*.42,y+r*.48);c.lineTo(-r*.76,y+r*.2);c.closePath();c.fill();c.stroke()}}
  else if(g==="slow"){c.fillStyle="#7fd3ef";c.beginPath();c.moveTo(-r*.55,-r*.8);c.lineTo(r*.55,-r*.8);c.quadraticCurveTo(r*.5,-r*.2,r*.1,0);c.quadraticCurveTo(r*.5,r*.2,r*.55,r*.8);c.lineTo(-r*.55,r*.8);c.quadraticCurveTo(-r*.5,r*.2,-r*.1,0);c.quadraticCurveTo(-r*.5,-r*.2,-r*.55,-r*.8);c.fill();c.stroke();c.fillStyle="#ffc21a";c.beginPath();c.moveTo(-r*.42,r*.72);c.quadraticCurveTo(0,r*.1,r*.42,r*.72);c.fill();c.beginPath();c.moveTo(-r*.3,-r*.4);c.lineTo(r*.3,-r*.4);c.lineTo(0,-r*.06);c.fill();c.fillStyle="#b5702f";for(const y of[-.95,.75]){c.beginPath();c.roundRect(-r*.72,y*r,r*1.44,r*.22,r*.08);c.fill();c.stroke()}}
  else if(g==="save"){for(const[w,k]of[[r*.62,"#14202b"],[r*.44,"#fff7e6"]]){c.lineWidth=w;c.strokeStyle=k;c.beginPath();c.arc(0,0,r*.62,0,7);c.stroke()}c.lineWidth=r*.44;c.strokeStyle="#d8321f";c.lineCap="butt";for(let i=0;i<4;i++){c.beginPath();c.arc(0,0,r*.62,i*Math.PI/2+.42,i*Math.PI/2+1.15);c.stroke()}}
  else{c.lineWidth=r*.12;c.beginPath();c.arc(r*.5,r*.2,r*.28,-1.4,1.4);c.stroke();c.fillStyle="#b5421c";c.beginPath();c.moveTo(-r*.62,-r*.22);c.lineTo(r*.56,-r*.22);c.lineTo(r*.4,r*.72);c.lineTo(-r*.46,r*.72);c.closePath();c.fill();c.stroke();c.fillStyle="#fff7e6";c.beginPath();c.roundRect(-r*.8,r*.7,r*1.54,r*.2,r*.1);c.fill();c.stroke();c.lineWidth=r*.09;for(const a of[-.28,.08]){c.beginPath();c.moveTo(a*r,-r*.42);c.quadraticCurveTo(a*r+r*.2,-r*.62,a*r,-r*.92);c.stroke()}}
  c.restore()}
let shirts=["#d8321f","#fff7e6","#14202b"];
function pickShirts(){                              // crowd wears the flag's own colours
  const f=flagCanvas(team.id);if(!f)return false;const d=f.getContext("2d").getImageData(0,0,240,180).data,m={};
  for(let i=0;i<d.length;i+=4*37){const k=[d[i]>>5,d[i+1]>>5,d[i+2]>>5].join();(m[k]??=[0,d[i],d[i+1],d[i+2]])[0]++}
  shirts=Object.values(m).sort((a,b)=>b[0]-a[0]).slice(0,3).map(v=>`rgb(${v[1]},${v[2]},${v[3]})`);return true;
}
const INSET=parseFloat(getComputedStyle(document.documentElement).getPropertyValue("--t"))||0;
let dyed=null;
const PL={px:0,by:0,ty:0,fw:0,bend:0,s:16};         // where the pole is, for things that sit on it
function draw(T){
  if(dyed!==team.id&&pickShirts())dyed=team.id;
  const L=G.vis,wind=Math.min(1.4,.15+L*.13),k=Math.min(SKY.length-1.001,L*.62),i=Math.floor(k),f=k-i;
  x.setTransform(D,0,0,D,0,0);
  if(G.shake)x.translate((Math.random()-.5)*16*G.shake,(Math.random()-.5)*16*G.shake);
  const hz=H*.62,g=x.createLinearGradient(0,0,0,hz);g.addColorStop(0,mix(SKY[i][0],SKY[i+1][0],f));g.addColorStop(1,mix(SKY[i][1],SKY[i+1][1],f));
  x.fillStyle=g;x.fillRect(-20,-20,W+40,H+40);
  const dark=Math.min(1,k/5),S=Math.min(W,H*.62);
  // sun
  x.fillStyle=`rgba(255,247,214,${.95-dark*.85})`;x.beginPath();x.arc(W*.2,hz-H*.12+dark*H*.12,S*.085,0,7);x.fill();
  // clouds
  for(const c of clouds){c.x=(c.x+.00012*c.v*(1+L*1.6))%1.25;const s=S*.12*c.s,cx=(c.x-.12)*W,cy=c.y*H;
    x.fillStyle=`rgba(${Math.round(255-190*dark)},${Math.round(252-190*dark)},${Math.round(245-165*dark)},${.55+dark*.3})`;
    x.beginPath();x.ellipse(cx,cy,s*1.5,s*.42,0,0,7);x.ellipse(cx-s*.45,cy-s*.28,s*.6,s*.45,0,0,7);x.ellipse(cx+s*.4,cy-s*.36,s*.72,s*.55,0,0,7);x.fill()}
  // far hills with the other countries
  x.fillStyle=mix("#6fae9a","#262f45",dark);x.beginPath();x.moveTo(-20,H);x.lineTo(-20,hz);
  for(let a=0;a<=20;a++)x.lineTo(W*a/20+(a===20?20:0),hz-H*.035*Math.sin(a*.8+1)-H*.02);x.lineTo(W+20,H);x.fill();
  G.rivals.forEach((v,n)=>{const side=n<3?-1:1,q=n%3,px=W/2+side*(W*.17+q*Math.min(W*.125,120)),by=hz-H*.012,ph=H*(.12-.012*q),fw=Math.min(W*.085,64);
    x.strokeStyle=mix("#f4ead2","#8a8794",dark);x.lineWidth=2.5;x.beginPath();x.moveTo(px,by);x.lineTo(px,by-ph);x.stroke();
    x.globalAlpha=v.down?.45:1;drawFlag(v.c,px,by-Math.max(fw*.45,ph*(v.h)),fw,wind,T+n);x.globalAlpha=1});
  drawGhost(T,wind,hz);
  // near hill
  const top=H*.655;x.fillStyle=mix("#e2a24a","#3a2f3f",dark);x.beginPath();x.moveTo(-20,H+20);x.lineTo(-20,H*.74);x.quadraticCurveTo(W/2,top-H*.075,W+20,H*.74);x.lineTo(W+20,H+20);x.fill();
  x.fillStyle=mix("#cf8433","#2a2333",dark);x.beginPath();x.moveTo(-20,H+20);x.lineTo(-20,H*.86);x.quadraticCurveTo(W*.4,H*.77,W+20,H*.9);x.lineTo(W+20,H+20);x.fill();
  // main pole
  const px=W/2-Math.min(W*.17,110),by=H*.705,ty=clip.quiet?H*.25:Math.max(H*(G.on?.24:.33),Math.min(H*.36,INSET+(G.on?204:0))),fw=Math.min(W*.54,H*.34,360),fh=fw*.7,bend=wind*H*.012*Math.sin(T*2.2);
  x.lineCap="round";x.strokeStyle="#14202b";x.lineWidth=11;x.beginPath();x.moveTo(px,by);x.quadraticCurveTo(px,(by+ty)/2,px+bend,ty-10);x.stroke();
  x.strokeStyle=mix("#fff7e6","#c9c3cf",dark);x.lineWidth=6;x.stroke();
  x.fillStyle="#d8321f";x.strokeStyle="#14202b";x.lineWidth=3;x.beginPath();x.arc(px+bend,ty-16,8,0,7);x.fill();x.stroke();
  const shown=G.on||G.up?G.h:.28,fy=ty+(by-ty-fh*1.06)*(1-shown);
  x.strokeStyle="#7a4a1e";x.lineWidth=2.5;x.beginPath();x.moveTo(px+bend+7,ty-6);x.lineTo(px+7,by-4);x.stroke();
  drawFlag(team.id,px+5+bend*shown,fy,fw,wind*(G.fall?.2:1),T);
  if(G.fx.knot){const kx=px+4+bend*shown,ky=fy+fh*.12;x.lineCap="round";for(const[w,k]of[[9,"#14202b"],[5.5,"#e0a35a"]]){x.strokeStyle=k;x.lineWidth=w;x.beginPath();for(const o of[-9,0,9]){x.moveTo(kx-11,ky+o+3);x.lineTo(kx+11,ky+o-3)}x.moveTo(kx-9,ky+8);x.lineTo(kx-21,ky+25);x.moveTo(kx-9,ky+8);x.lineTo(kx-28,ky+12);x.stroke()}}
  if(G.pull){x.fillStyle=`rgba(255,247,230,${Math.min(1,G.pull*1.6)})`;for(let a=0;a<3;a++){const q=(1-G.pull)*H*.16+a*26,X=px-36,Y=fy+fh+30-q;x.beginPath();x.moveTo(X,Y-20);x.lineTo(X+24,Y+4);x.lineTo(X+11,Y+13);x.lineTo(X,Y+2);x.lineTo(X-11,Y+13);x.lineTo(X-24,Y+4);x.fill()}}
  // ropes and crowd
  const strain=G.up?Math.min(1,.25+L*.09):.2,s=Math.max(13,Math.min(24,S*.05)),reach=Math.min(W*.46,430);
  if(!clip.quiet)Object.assign(PL,{px,by,ty,fw,bend,s});
  x.strokeStyle="#7a4a1e";x.lineWidth=4;
  for(const d of[-1,1]){if(!G.people.length)break;x.beginPath();x.moveTo(px+7,by-6);x.quadraticCurveTo(px+d*reach*.5,by+H*.02,px+d*reach,by+H*.045);x.stroke()}
  const per=Math.max(5,Math.floor(reach/(s*.95)));
  const order=G.people.map((p,n)=>n).sort((a,b)=>Math.floor(G.people[a].k/per)-Math.floor(G.people[b].k/per));
  for(const n of order){const p=G.people[n],row=Math.floor(p.k/per),q=(p.k%per+.6+(row%2)*.5)/per;p.a=Math.min(1,p.a+.06);
    if(G.fall){p.vy+=14;p.dx+=p.vx/60;p.dy+=p.vy/60;p.r+=p.vr/60}
    const X=px+p.s*(s*1.2+reach*q)+p.dx,Y=by+H*.028*q+row*s*.62+s*.9+p.dy+(1-p.a)*40;
    x.globalAlpha=p.a;person(X,Y,s*(1+row*.05),p.tone,p.s*(.16+strain*.38+Math.sin(T*5+p.j*9)*.05),shirts[n%shirts.length],p.r)}
  x.globalAlpha=1;
  if(G.fx.bear&&!G.fall){const z=Math.max(24,Math.min(44,S*.095)),b=Math.min(3,G.fx.bear[0],Math.floor((px-z*.7)/(z*1.2)));for(let a=0;a<Math.max(1,b);a++)bear(px-z*(1.5+a*1.2),by+H*.03+a*4+Math.sin(T*6+a)*1.5,z,-(.2+strain*.25+Math.sin(T*5+a)*.04))}
  // your rope and handle
  if(!G.fall&&!G.over){
    const hx=G.hx,hy=G.hy,r=R(),sag=G.hold?8:46;
    rope(x,days.rope(),px+7,by-6,(px+hx)/2,(by+hy)/2+sag,hx,hy,8);
    if(!G.hold&&!clip.quiet){const pu=calm?.5:(T*.9)%1;x.strokeStyle=`rgba(255,247,230,${1-pu})`;x.lineWidth=5;x.beginPath();x.arc(hx,hy,r*(1+pu*.7),0,7);x.stroke()}
    x.fillStyle=G.hold?(G.slip>.05?"#d8321f":"#fff7e6"):"rgba(255,247,230,.92)";x.strokeStyle="#14202b";x.lineWidth=5;x.beginPath();x.arc(hx,hy,r,0,7);x.fill();x.stroke();
    if(G.grip){x.strokeStyle=`rgba(255,194,26,${.55+Math.sin(T*8)*.25})`;x.lineWidth=9;x.beginPath();x.arc(hx,hy,r+17,0,7);x.stroke()}
    if(G.up&&G.on){const w=strength(),k=w>4?1:(G.heat-WARM[w-1])/(WARM[w]-WARM[w-1]);x.lineCap="butt";x.strokeStyle="rgba(20,32,43,.55)";x.lineWidth=9;x.beginPath();x.arc(hx,hy,r+7,0,7);x.stroke();x.strokeStyle=["#ffc21a","#ff9d1f","#ff7a24","#ff5a2a","#ff3d2a"][w-1];x.lineWidth=6;x.beginPath();x.arc(hx,hy,r+7,-Math.PI/2,-Math.PI/2+Math.PI*2*k);x.stroke();x.lineCap="round";   // the hand warms up: a full ring makes it stronger
      if(w>1){const a=hx+r*.78,b=hy-r*.86;x.fillStyle=x.strokeStyle;x.strokeStyle="#14202b";x.lineWidth=3;x.beginPath();x.arc(a,b,17,0,7);x.fill();x.stroke();x.fillStyle="#fff";x.font="21px Lalezar,Tahoma";x.textAlign="center";x.direction="ltr";x.lineWidth=4;x.strokeText("×"+w,a,b+7);x.fillText("×"+w,a,b+7)}}
    x.strokeStyle="#14202b";
    x.save();x.translate(hx,hy);x.rotate(Math.sin(T*2)*.12);x.fillStyle="#b5702f";x.beginPath();x.roundRect(-r*.78,-r*.2,r*1.56,r*.4,r*.2);x.fill();x.lineWidth=4;x.stroke();
    const grip=G.hold?0:-r*.5,op=G.hold?1:.8;x.globalAlpha=op;                 // fist on the handle
    x.fillStyle=G.grip?"#ffc21a":"#e2ac74";if(G.tied&&pid===null){x.globalAlpha=1;for(const[w,k]of[[11,"#14202b"],[7,"#e0a35a"]]){x.strokeStyle=k;x.lineWidth=w;x.beginPath();for(const o of[-14,0,14]){x.moveTo(o-5,-r*.34);x.lineTo(o+5,r*.34)}x.stroke()}x.restore();x.font=`${Math.max(20,r*.42)}px Lalezar,Tahoma`;x.textAlign="center";x.direction=AR?"rtl":"ltr";x.lineWidth=6;x.lineJoin="round";x.strokeStyle="#14202b";x.fillStyle="#fff7e6";const m=FN.tied[AR?0:1](Math.ceil(G.tied));x.strokeText(m,hx,hy-r-18);x.fillText(m,hx,hy-r-18)}else{
    for(let q=0;q<4;q++){x.beginPath();x.roundRect(-r*.44+q*r*.22,grip-r*.34,r*.21,r*.62,r*.1);x.fill();x.lineWidth=2.5;x.stroke()}
    x.beginPath();x.roundRect(-r*.5,grip+r*.1,r*.62,r*.22,r*.11);x.fill();x.stroke();x.restore();x.globalAlpha=1}
    if(!G.hold&&!clip.quiet){x.font=`${Math.max(24,r*.52)}px Lalezar,Tahoma`;x.textAlign="center";x.direction=AR?"rtl":"ltr";x.lineWidth=7;x.strokeStyle="#14202b";x.fillStyle="#fff7e6";x.lineJoin="round";
      const m=TOUCH?t("holdT"):t("holdM"),ly=hy-r-16;x.strokeText(m,W/2,ly);x.fillText(m,W/2,ly)}
  }
  drawLively(T);
  // weather in front
  if(L>1.5){x.strokeStyle="rgba(255,255,255,.22)";x.lineWidth=2;const v=.25+L*.08;x.beginPath();for(const a of streak){const X=((a[0]+T*v*a[2])%1.3-.15)*W,Y=a[1]*H*.7;x.moveTo(X,Y);x.lineTo(X+W*.09*a[2]*(1+L*.08),Y+4)}x.stroke()}
  if(L>4&&!calm){const c=Math.min(130,(L-4)*32);x.strokeStyle="rgba(214,230,240,.35)";x.lineWidth=1.5;x.beginPath();for(let a=0;a<c;a++){const q=rain[a],X=((q[0]+T*.5)%1.2-.1)*W,Y=((q[1]+T*(1.3+q[2]*.5))%1)*H;x.moveTo(X,Y);x.lineTo(X+9,Y+20)}x.stroke()}
  for(const b of boxes){                             // a gift comes down by parachute, then slides to its place
    const e=b.t<.6?b.t/.6:1,m=b.t<.6?0:(b.t-.6)/.4,tx=46,sx=Math.max(60,W/2-Math.min(W*.17,110)-62),ty=H*.29+32+b.i*70,X=sx+Math.sin(b.t*7)*12*(1-m)+(tx-sx)*m*m,Y=-50+(H*.34+50)*e+(ty-H*.34)*m*m,z=20-m*3;
    x.save();x.translate(X,Y);x.strokeStyle="#14202b";x.lineWidth=2.5;x.lineJoin="round";
    if(!m){x.fillStyle="#fff7e6";x.beginPath();x.arc(0,-z*2.3,z*1.7,Math.PI,0);x.closePath();x.fill();x.stroke();x.beginPath();for(const a of[-1.6,-.5,.5,1.6]){x.moveTo(a*z,-z*2.3);x.lineTo(a*z*.4,-z)}x.stroke()}
    x.fillStyle="#d8321f";x.fillRect(-z,-z*.7,z*2,z*1.7);x.strokeRect(-z,-z*.7,z*2,z*1.7);x.fillStyle="#ffc21a";x.fillRect(-z*.22,-z*.7,z*.44,z*1.7);x.fillRect(-z*1.15,-z,z*2.3,z*.45);x.strokeRect(-z*1.15,-z,z*2.3,z*.45);x.restore()}
  if(G.flash>0&&!calm){x.fillStyle=`rgba(255,255,255,${G.flash*.35})`;x.fillRect(-20,-20,W+40,H+40)}
}
