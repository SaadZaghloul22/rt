// The mascot: a carved wooden face. Used on the first screen, where the funny mirror bends it.
export const WOOD_POINTS = (() => { const P = (x, y) => [x / 720, y / 960]; return [P(208, 408), P(308, 408), P(412, 408), P(512, 408), P(360, 520), P(270, 648), P(450, 648), P(360, 640), P(360, 656), P(360, 800), P(360, 178), P(112, 480), P(608, 480), P(258, 390), P(462, 390)]; })();
export function woodFace(bg = '#ffcb2e') {
  const c = document.createElement('canvas'); c.width = 720; c.height = 960; const k = c.getContext('2d'), INK = '#241436'; k.fillStyle = bg; k.fillRect(0, 0, 720, 960); k.lineJoin = k.lineCap = 'round';
  const head = () => { k.beginPath(); k.moveTo(150, 250); k.bezierCurveTo(160, 150, 560, 150, 570, 250); k.bezierCurveTo(630, 420, 600, 660, 520, 780); k.quadraticCurveTo(360, 860, 200, 780); k.bezierCurveTo(120, 660, 90, 420, 150, 250); k.closePath(); };
  k.fillStyle = INK; for (const d of [-1, 1]) { k.beginPath(); k.ellipse(360 + d * 250, 480, 46, 74, 0, 0, 7); k.fill(); k.fillStyle = '#b5713a'; k.beginPath(); k.ellipse(360 + d * 248, 480, 32, 58, 0, 0, 7); k.fill(); k.fillStyle = INK; }
  head(); k.fillStyle = '#d6924f'; k.fill(); k.save(); k.clip();
  k.fillStyle = '#c47f3f'; k.fillRect(470, 100, 200, 800); k.strokeStyle = '#a9662d'; k.lineWidth = 7;
  for (let i = 0; i < 9; i++) { const x = 130 + i * 58; k.beginPath(); k.moveTo(x, 140); k.bezierCurveTo(x + 26 * Math.sin(i * 2.1), 340, x - 30 * Math.cos(i * 1.7), 620, x + 14, 900); k.stroke(); }
  k.lineWidth = 6; for (const [x, y] of [[250, 260], [505, 700]]) for (const r of [10, 22, 34]) { k.beginPath(); k.ellipse(x, y, r * .8, r * 1.3, .1, 0, 7); k.stroke(); }
  k.fillStyle = 'rgba(255,240,205,.28)'; k.beginPath(); k.ellipse(226, 330, 60, 130, .3, 0, 7); k.fill(); k.restore(); head(); k.strokeStyle = INK; k.lineWidth = 16; k.stroke();
  for (const d of [-1, 1]) { const x = 360 + d * 102; k.fillStyle = '#fff8e6'; k.beginPath(); k.ellipse(x, 412, 56, 44, 0, 0, 7); k.fill(); k.lineWidth = 11; k.stroke(); k.fillStyle = INK; k.beginPath(); k.arc(x, 424, 19, 0, 7); k.fill(); k.fillStyle = '#c47f3f'; k.beginPath(); k.ellipse(x, 412, 58, 46, 0, Math.PI, 0); k.fill(); k.lineWidth = 11; k.beginPath(); k.moveTo(x - 60, 412); k.lineTo(x + 60, 412); k.stroke(); k.lineWidth = 24; k.beginPath(); k.moveTo(x - 56, 318 + (d < 0 ? 0 : 4)); k.lineTo(x + 56, 318 + (d < 0 ? 4 : 0)); k.stroke(); }
  k.fillStyle = '#e8ab68'; k.beginPath(); k.moveTo(340, 420); k.lineTo(310, 552); k.quadraticCurveTo(360, 582, 410, 552); k.lineTo(380, 420); k.closePath(); k.fill(); k.lineWidth = 10; k.beginPath(); k.moveTo(336, 440); k.lineTo(310, 552); k.quadraticCurveTo(360, 582, 410, 552); k.stroke();
  k.lineWidth = 22; k.beginPath(); k.moveTo(272, 648); k.lineTo(448, 648); k.stroke(); k.lineWidth = 9; k.beginPath(); k.moveTo(326, 696); k.lineTo(394, 696); k.stroke();
  return c;
}
