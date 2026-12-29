// Two drawn friends used as a stand-in camera: for tests and store pictures, so no real person's face is needed.
export const FRIENDS=[
 {skin:'#e0a97c',dark:'#b87a4f',lite:'#f6cda6',hair:'#2a1a14',eye:'#5a3417',lip:'#b5655a',brow:'#25160f',shirt:'#2f7d6b',beard:false,style:'curly'},
 {skin:'#eab892',dark:'#c98d66',lite:'#fbdcc0',hair:'#c0563f',eye:'#3b5a3a',lip:'#c2524f',brow:'#5a2c1e',shirt:'#e3a52c',scarf:true}];
export function friend(c,F,x,y,s,o){            // o: smile 0..1, open 0..1, blink 0..1, tilt, look
  const sm=o.smile||0,op=o.open||0,bl=o.blink||0;c.save();c.translate(x,y);c.scale(s,s);
  // shoulders and neck stay still
  c.fillStyle=F.shirt;c.beginPath();c.moveTo(-190,420);c.quadraticCurveTo(-180,215,-60,190);c.lineTo(60,190);c.quadraticCurveTo(180,215,190,420);c.fill();
  if(!F.scarf){let g=c.createLinearGradient(0,90,0,215);g.addColorStop(0,F.dark);g.addColorStop(1,F.skin);c.fillStyle=g;c.beginPath();c.moveTo(-48,80);c.lineTo(-54,198);c.quadraticCurveTo(0,232,54,198);c.lineTo(48,80);c.fill()}
  c.rotate(o.tilt||0);
  if(F.scarf){c.fillStyle=F.hair;c.beginPath();c.moveTo(0,-182);c.bezierCurveTo(150,-182,152,20,126,110);c.bezierCurveTo(160,190,120,250,0,252);c.bezierCurveTo(-120,250,-160,190,-126,110);c.bezierCurveTo(-152,20,-150,-182,0,-182);c.fill();
    c.strokeStyle='rgba(0,0,0,.14)';c.lineWidth=5;for(const k of[0,1,2]){c.beginPath();c.moveTo(-108+k*8,120+k*24);c.quadraticCurveTo(0,190+k*26,108-k*8,120+k*24);c.stroke()}}
  else{c.fillStyle=F.dark;for(const d of[-1,1]){c.beginPath();c.ellipse(d*110,2,18,30,d*.15,0,7);c.fill()}
    c.fillStyle=F.hair;c.beginPath();c.ellipse(0,-78,124,96,0,Math.PI,0);c.rect(-124,-80,248,44);c.fill()}
  // face
  const jaw=op*16+sm*2;let g=c.createRadialGradient(-26,-36,20,0,0,165);g.addColorStop(0,F.lite);g.addColorStop(.55,F.skin);g.addColorStop(1,F.dark);c.fillStyle=g;
  c.beginPath();c.moveTo(0,-142);c.bezierCurveTo(74,-142,110,-90,107,-18);c.bezierCurveTo(105,46,84,96+jaw*.5,44,122+jaw);c.quadraticCurveTo(0,144+jaw,-44,122+jaw);c.bezierCurveTo(-84,96+jaw*.5,-105,46,-107,-18);c.bezierCurveTo(-110,-90,-74,-142,0,-142);c.fill();
  if(F.beard){c.save();c.clip();c.fillStyle='rgba(42,26,20,.20)';c.beginPath();c.moveTo(-110,30);c.quadraticCurveTo(-60,52,-46,44);c.quadraticCurveTo(0,28,46,44);c.quadraticCurveTo(60,52,110,30);c.lineTo(110,170);c.lineTo(-110,170);c.fill();c.restore()}
  if(!F.scarf){c.fillStyle=F.hair;c.beginPath();c.moveTo(-112,-40);for(let i=0;i<=8;i++){const a=-112+i*28;c.quadraticCurveTo(a-14,-128-(i%2)*10,a,-104+Math.abs(i-4)*7)}c.lineTo(114,-60);c.quadraticCurveTo(120,-178,0,-182);c.quadraticCurveTo(-120,-178,-112,-40);c.fill();
    for(let i=0;i<11;i++){c.beginPath();c.arc(-104+i*21,-138-Math.sin(i/10*Math.PI)*42,21,0,7);c.fill()}}
  // cheeks
  for(const d of[-1,1]){let k=c.createRadialGradient(d*60,34-sm*8,2,d*60,34-sm*8,34);k.addColorStop(0,`rgba(214,96,80,${.16+sm*.2})`);k.addColorStop(1,'rgba(214,96,80,0)');c.fillStyle=k;c.fillRect(d*60-36,-10,72,86)}
  // eyes
  for(const d of[-1,1]){const ex=d*45,ey=-22,h=Math.max(1.5,(15-sm*5)*(1-bl));
    c.fillStyle='rgba(110,60,40,.22)';c.beginPath();c.ellipse(ex,ey-4,32,20,0,0,7);c.fill();
    c.save();c.beginPath();c.moveTo(ex-27,ey+1);c.quadraticCurveTo(ex,ey-h*1.6,ex+27,ey+1);c.quadraticCurveTo(ex,ey+h*1.25-sm*4,ex-27,ey+1);c.closePath();c.fillStyle='#fdfaf5';c.fill();c.clip();
    c.fillStyle=F.eye;c.beginPath();c.arc(ex+(o.look||0)*6,ey-1,12.5,0,7);c.fill();c.fillStyle='#120c08';c.beginPath();c.arc(ex+(o.look||0)*6,ey-1,6,0,7);c.fill();c.fillStyle='#fff';c.beginPath();c.arc(ex+4+(o.look||0)*6,ey-6,3,0,7);c.fill();c.restore();
    c.strokeStyle='#2a1711';c.lineCap='round';c.lineWidth=F.scarf?5:3.6;c.beginPath();c.moveTo(ex-28,ey+1);c.quadraticCurveTo(ex,ey-h*1.6,ex+28,ey+1);c.stroke();
    c.strokeStyle=F.brow;c.lineWidth=F.scarf?7:10;c.beginPath();c.moveTo(ex-d*24,ey-31-sm*3);c.quadraticCurveTo(ex+d*6,ey-42-sm*4,ex+d*32,ey-29-sm*2);c.stroke()}
  // nose
  c.strokeStyle='rgba(130,72,44,.55)';c.lineWidth=4;c.beginPath();c.moveTo(-12,-18);c.quadraticCurveTo(-17,16,-22,30);c.quadraticCurveTo(-22,42,-9,40);c.quadraticCurveTo(0,47,9,40);c.quadraticCurveTo(22,42,22,30);c.stroke();
  c.fillStyle='rgba(255,240,222,.5)';c.beginPath();c.ellipse(-1,14,6,22,0,0,7);c.fill();c.fillStyle='rgba(70,32,20,.7)';for(const d of[-1,1]){c.beginPath();c.ellipse(d*10,38,5,3,d*.3,0,7);c.fill()}
  // mouth
  const w=33+sm*20,cy=80,up=sm*17,o2=op*30;
  if(o2>2){c.fillStyle='#4a1518';c.beginPath();c.moveTo(-w,cy-up);c.quadraticCurveTo(0,cy-4+sm*8,w,cy-up);c.quadraticCurveTo(0,cy+o2*2+sm*20,-w,cy-up);c.fill();c.save();c.clip();c.fillStyle='#fffdf6';c.fillRect(-w,cy-up-6,w*2,16+sm*12);c.fillStyle='#d4696b';c.beginPath();c.ellipse(0,cy+o2+sm*12,w*.6,13,0,0,7);c.fill();c.restore()}
  c.fillStyle=F.lip;c.beginPath();c.moveTo(-w,cy-up);c.quadraticCurveTo(-w*.4,cy-11+sm*6,-7,cy-9+sm*8);c.quadraticCurveTo(0,cy-5+sm*8,7,cy-9+sm*8);c.quadraticCurveTo(w*.4,cy-11+sm*6,w,cy-up);c.quadraticCurveTo(0,cy+2+sm*10,-w,cy-up);c.fill();
  c.beginPath();c.moveTo(-w,cy-up);c.quadraticCurveTo(0,cy+2+sm*10+o2*1.7,w,cy-up);c.quadraticCurveTo(0,cy+25+sm*10+o2*2,-w,cy-up);c.fill();
  c.strokeStyle='rgba(120,60,40,'+(.12+sm*.5)+')';c.lineWidth=4;for(const d of[-1,1]){c.beginPath();c.moveTo(d*26,40);c.quadraticCurveTo(d*(56+sm*6),58,d*(w+12),cy-up+8);c.stroke()}
  c.restore()}
export function room(c,W,H){let g=c.createLinearGradient(0,0,0,H);g.addColorStop(0,'#f3e4cf');g.addColorStop(1,'#d9bf9d');c.fillStyle=g;c.fillRect(0,0,W,H);c.fillStyle='#bfd8d2';c.fillRect(W*.06,H*.05,W*.24,H*.24);c.strokeStyle='#fff8ea';c.lineWidth=W*.014;c.strokeRect(W*.06,H*.05,W*.24,H*.24);c.fillStyle='#a5603f';c.fillRect(W*.74,H*.08,W*.2,H*.15);c.strokeRect(W*.74,H*.08,W*.2,H*.15);c.fillStyle='#7c8f86';c.beginPath();c.roundRect(-20,H*.66,W+40,H*.5,40);c.fill()}
