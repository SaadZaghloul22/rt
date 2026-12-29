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
let shirts=["#d8321f","#fff7e6","#14202b"];
function pickShirts(){                              // crowd wears the flag's own colours
  const f=flagCanvas(team.id);if(!f)return false;const d=f.getContext("2d").getImageData(0,0,240,180).data,m={};
  for(let i=0;i<d.length;i+=4*37){const k=[d[i]>>5,d[i+1]>>5,d[i+2]>>5].join();(m[k]??=[0,d[i],d[i+1],d[i+2]])[0]++}
  shirts=Object.values(m).sort((a,b)=>b[0]-a[0]).slice(0,3).map(v=>`rgb(${v[1]},${v[2]},${v[3]})`);return true;
}
let dyed=null;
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
  // near hill
  const top=H*.655;x.fillStyle=mix("#e2a24a","#3a2f3f",dark);x.beginPath();x.moveTo(-20,H+20);x.lineTo(-20,H*.74);x.quadraticCurveTo(W/2,top-H*.075,W+20,H*.74);x.lineTo(W+20,H+20);x.fill();
  x.fillStyle=mix("#cf8433","#2a2333",dark);x.beginPath();x.moveTo(-20,H+20);x.lineTo(-20,H*.86);x.quadraticCurveTo(W*.4,H*.77,W+20,H*.9);x.lineTo(W+20,H+20);x.fill();
  // main pole
  const px=W/2-Math.min(W*.17,110),by=H*.705,ty=H*(G.on?.215:.33),fw=Math.min(W*.54,H*.34,360),fh=fw*.7,bend=wind*H*.012*Math.sin(T*2.2);
  x.lineCap="round";x.strokeStyle="#14202b";x.lineWidth=11;x.beginPath();x.moveTo(px,by);x.quadraticCurveTo(px,(by+ty)/2,px+bend,ty-10);x.stroke();
  x.strokeStyle=mix("#fff7e6","#c9c3cf",dark);x.lineWidth=6;x.stroke();
  x.fillStyle="#d8321f";x.strokeStyle="#14202b";x.lineWidth=3;x.beginPath();x.arc(px+bend,ty-16,8,0,7);x.fill();x.stroke();
  const shown=G.on||G.up?G.h:.28,fy=ty+(by-ty-fh*.55)*(1-shown);
  x.strokeStyle="#7a4a1e";x.lineWidth=2.5;x.beginPath();x.moveTo(px+bend+7,ty-6);x.lineTo(px+7,by-4);x.stroke();
  drawFlag(team.id,px+5+bend*shown,fy,fw,wind*(G.fall?.2:1),T);
  // ropes and crowd
  const strain=G.up?Math.min(1,.25+L*.09):.2,s=Math.max(13,Math.min(24,S*.05)),reach=Math.min(W*.46,430);
  x.strokeStyle="#7a4a1e";x.lineWidth=4;
  for(const d of[-1,1]){if(!G.people.length)break;x.beginPath();x.moveTo(px+7,by-6);x.quadraticCurveTo(px+d*reach*.5,by+H*.02,px+d*reach,by+H*.045);x.stroke()}
  const per=Math.max(5,Math.floor(reach/(s*.95)));
  const order=G.people.map((p,n)=>n).sort((a,b)=>Math.floor(G.people[a].k/per)-Math.floor(G.people[b].k/per));
  for(const n of order){const p=G.people[n],row=Math.floor(p.k/per),q=(p.k%per+.6+(row%2)*.5)/per;p.a=Math.min(1,p.a+.06);
    if(G.fall){p.vy+=14;p.dx+=p.vx/60;p.dy+=p.vy/60;p.r+=p.vr/60}
    const X=px+p.s*(s*1.2+reach*q)+p.dx,Y=by+H*.028*q+row*s*.62+s*.9+p.dy+(1-p.a)*40;
    x.globalAlpha=p.a;person(X,Y,s*(1+row*.05),p.tone,p.s*(.16+strain*.38+Math.sin(T*5+p.j*9)*.05),shirts[n%shirts.length],p.r)}
  x.globalAlpha=1;
  // your rope and handle
  if(!G.fall&&!G.over){
    const hx=G.hx,hy=G.hy,r=R(),sag=G.hold?8:46;
    x.strokeStyle="#14202b";x.lineWidth=11;x.beginPath();x.moveTo(px+7,by-6);x.quadraticCurveTo((px+hx)/2,(by+hy)/2+sag,hx,hy);x.stroke();x.strokeStyle="#c98a45";x.lineWidth=7;x.stroke();
    if(!G.hold){const pu=calm?.5:(T*.9)%1;x.strokeStyle=`rgba(255,247,230,${1-pu})`;x.lineWidth=5;x.beginPath();x.arc(hx,hy,r*(1+pu*.7),0,7);x.stroke()}
    x.fillStyle=G.hold?(G.slip>.05?"#d8321f":"#fff7e6"):"rgba(255,247,230,.92)";x.strokeStyle="#14202b";x.lineWidth=5;x.beginPath();x.arc(hx,hy,r,0,7);x.fill();x.stroke();
    x.save();x.translate(hx,hy);x.rotate(Math.sin(T*2)*.12);x.fillStyle="#b5702f";x.beginPath();x.roundRect(-r*.78,-r*.2,r*1.56,r*.4,r*.2);x.fill();x.lineWidth=4;x.stroke();
    const grip=G.hold?0:-r*.5,op=G.hold?1:.8;x.globalAlpha=op;                 // fist on the handle
    x.fillStyle="#e2ac74";for(let q=0;q<4;q++){x.beginPath();x.roundRect(-r*.44+q*r*.22,grip-r*.34,r*.21,r*.62,r*.1);x.fill();x.lineWidth=2.5;x.stroke()}
    x.beginPath();x.roundRect(-r*.5,grip+r*.1,r*.62,r*.22,r*.11);x.fill();x.stroke();x.restore();x.globalAlpha=1;
    if(!G.hold){x.font=`${Math.max(24,r*.52)}px Lalezar,Tahoma`;x.textAlign="center";x.direction=AR?"rtl":"ltr";x.lineWidth=7;x.strokeStyle="#14202b";x.fillStyle="#fff7e6";x.lineJoin="round";
      const m=TOUCH?t("holdT"):t("holdM"),ly=hy-r-16;x.strokeText(m,W/2,ly);x.fillText(m,W/2,ly)}
  }
  // weather in front
  if(L>1.5){x.strokeStyle="rgba(255,255,255,.22)";x.lineWidth=2;const v=.25+L*.08;x.beginPath();for(const a of streak){const X=((a[0]+T*v*a[2])%1.3-.15)*W,Y=a[1]*H*.7;x.moveTo(X,Y);x.lineTo(X+W*.09*a[2]*(1+L*.08),Y+4)}x.stroke()}
  if(L>4&&!calm){const c=Math.min(130,(L-4)*32);x.strokeStyle="rgba(214,230,240,.35)";x.lineWidth=1.5;x.beginPath();for(let a=0;a<c;a++){const q=rain[a],X=((q[0]+T*.5)%1.2-.1)*W,Y=((q[1]+T*(1.3+q[2]*.5))%1)*H;x.moveTo(X,Y);x.lineTo(X+9,Y+20)}x.stroke()}
  if(G.flash>0&&!calm){x.fillStyle=`rgba(255,255,255,${G.flash*.35})`;x.fillRect(-20,-20,W+40,H+40)}
}
