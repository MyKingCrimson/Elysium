(() => {
  const W = 1500, H = 1000; const c = document.createElement('canvas'); c.width = W * 2; c.height = H * 2; c.style.width = W + 'px'; c.style.height = H + 'px'; document.body.appendChild(c);
  const x = c.getContext('2d'); x.scale(2, 2); x.fillStyle = '#1b1917'; x.fillRect(0, 0, W, H);
  const tex = (kind, v, s) => { const t = document.createElement('canvas'); draw(t, { kind, v, s }); return t; };
  const tinted = (img, col) => { const t = document.createElement('canvas'); t.width = t.height = 256; const g = t.getContext('2d'); g.drawImage(img, 0, 0); g.globalCompositeOperation = 'multiply'; g.fillStyle = col; g.fillRect(0, 0, 256, 256); g.globalCompositeOperation = 'destination-in'; g.drawImage(img, 0, 0); return t; };
  const SKIN = '#e6c6a6', LINEN = '#cfc3a4', PLATE = '#8b9097';
  const ground = (gx, gy, w, h, kind) => {
    x.fillStyle = kind === 'skin' ? SKIN : kind === 'cloth' ? LINEN : PLATE; x.fillRect(gx, gy, w, h);
    if (kind === 'cloth') { x.strokeStyle = 'rgba(90,78,56,0.18)'; x.lineWidth = 1; for (let i = 0; i < w; i += 5) { x.beginPath(); x.moveTo(gx + i, gy); x.lineTo(gx + i, gy + h); x.stroke(); } for (let j = 0; j < h; j += 5) { x.beginPath(); x.moveTo(gx, gy + j); x.lineTo(gx + w, gy + j); x.stroke(); } }
    if (kind === 'plate') { const g = x.createLinearGradient(gx, gy, gx + w, gy + h); g.addColorStop(0, 'rgba(255,255,255,0.16)'); g.addColorStop(1, 'rgba(0,0,0,0.18)'); x.fillStyle = g; x.fillRect(gx, gy, w, h); }
  };
  const put = (img, cx, cy, size, rot) => { x.save(); x.translate(cx, cy); x.rotate(rot || 0); x.drawImage(img, -size / 2, -size / 2, size, size); x.restore(); };
  const label = (t, lx, ly, big) => { x.fillStyle = big ? '#e9dfc9' : '#b9ad95'; x.font = (big ? '600 19px' : '14px') + ' Georgia'; x.fillText(t, lx, ly); };
  label('Drawn injuries: fresh, closing under Mend, healed', 30, 36, true);
  const rows = [['Slash', 1, 'Cut (sword, axe)'], ['Stab', 1, 'Stab (dagger, spear)'], ['Bruise', 2, 'Bruise (mace, fists)'], ['Graze', 1, 'Scrape (battering)'], ['BlackEye', 1, 'Black eye'], ['Crack', 1, 'Broken bone (head)']];
  rows.forEach(([k, v, name], r) => {
    const y = 60 + r * 152; label(name, 30, y + 78);
    for (let s = 0; s < 3; s++) { const gx = 230 + s * 190; ground(gx, y, 170, 135, 'skin'); put(tex(k, v, s), gx + 85, y + 62, 150, k === 'Slash' ? -0.35 : 0); }
    if (r === 0) ['Fresh', 'Closing', 'Healed'].forEach((t, s) => label(t, 230 + s * 190, 54));
  });
  // worn over it
  label('Through what you wear', 840, 54, true);
  const worn = [['On underarmour: the weave tears, the cut shows through', 'cloth'], ['On plate: a rent with a bright burr, a dent for a bruise', 'plate']];
  worn.forEach(([t, kind], r) => {
    const y = 70 + r * 200; label(t, 840, y + 12);
    ground(840, y + 22, 300, 150, kind); ground(1160, y + 22, 300, 150, kind);
    if (kind === 'cloth') { put(tinted(tex('Tear', 1, 0), LINEN), 990, y + 95, 230, -0.3); put(tex('Slash', 2, 0), 990, y + 95, 200, -0.3); put(tinted(tex('Tear', 2, 0), LINEN), 1310, y + 95, 90, 0.4); put(tex('Stab', 2, 0), 1310, y + 97, 120, 0); }
    else { put(tinted(tex('Rent', 1, 0), '#c9ced6'), 990, y + 95, 230, -0.3); put(tinted(tex('Dent', 1, 0), '#d5dae0'), 1310, y + 95, 170, 0); }
  });
  // a body
  label('On a character (underarmour shirt, bare arms and head)', 840, 500, true);
  const bx = 1040, by = 530;
  const part = (px, py, w, h, kind) => ground(bx + px, by + py, w, h, kind);
  part(-45, 0, 90, 90, 'skin'); part(-90, 100, 180, 170, 'cloth'); part(-180, 100, 80, 170, 'skin'); part(100, 100, 80, 170, 'skin'); part(-90, 280, 85, 150, 'cloth'); part(5, 280, 85, 150, 'cloth');
  x.fillStyle = '#3a2a22'; x.fillRect(bx - 22, by + 34, 10, 6); x.fillRect(bx + 12, by + 34, 10, 6); x.fillRect(bx - 12, by + 62, 24, 3);
  x.save(); x.beginPath(); x.rect(bx - 90, by + 100, 180, 170); x.clip(); put(tinted(tex('Tear', 1, 0), LINEN), bx + 5, by + 170, 190, -0.5); put(tex('Slash', 1, 0), bx + 5, by + 170, 165, -0.5); x.restore();
  x.save(); x.beginPath(); x.rect(bx - 180, by + 100, 80, 170); x.clip(); put(tex('Bruise', 1, 0), bx - 140, by + 190, 95, 0); x.restore();
  x.save(); x.beginPath(); x.rect(bx + 100, by + 100, 80, 170); x.clip(); put(tex('Stab', 1, 0), bx + 140, by + 150, 80, 0); put(tex('Graze', 2, 0), bx + 140, by + 225, 78, 1.2); x.restore();
  x.save(); x.beginPath(); x.rect(bx - 45, by, 90, 90); x.clip(); put(tex('BlackEye', 1, 0), bx + 17, by + 37, 46, 0); put(tex('Slash', 3, 0), bx - 20, by + 64, 56, 0.5); x.restore();
  x.save(); x.beginPath(); x.rect(bx - 90, by + 280, 85, 150); x.clip(); put(tinted(tex('Tear', 2, 0), LINEN), bx - 48, by + 350, 100, 0.9); put(tex('Slash', 2, 1), bx - 48, by + 350, 90, 0.9); x.restore();
  label('Mock-up of the drawings only. In game each one is a flat image laid on the body part, so it follows the limb.', 840, 985);
})();
