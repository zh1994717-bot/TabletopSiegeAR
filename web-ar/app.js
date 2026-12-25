(function loadThreeWithFallback() {
  const urls = [
    'https://cdnjs.cloudflare.com/ajax/libs/three.js/r128/three.min.js',
    'https://cdn.bootcdn.net/ajax/libs/three.js/r128/three.min.js',
    'https://cdn.jsdelivr.net/npm/three@0.128.0/build/three.min.js',
    'https://unpkg.com/three@0.128.0/build/three.min.js'
  ];
  let idx = 0;
  function tryNext() {
    if (idx >= urls.length) {
      document.getElementById('loadingText').textContent = '3D ENGINE LOAD FAILED // 请检查网络后刷新';
      return;
    }
    const s = document.createElement('script');
    s.src = urls[idx++];
    s.onload = () => {
      if (window.THREE) {
        document.getElementById('loadingBanner').style.display = 'none';
        bootModernSiegeV3();
      } else {
        tryNext();
      }
    };
    s.onerror = tryNext;
    document.head.appendChild(s);
  }
  tryNext();
})();

function bootModernSiegeV3() {
  const THREE = window.THREE;
  const G_STD = 9.81;
  const ARENA_R = 1.05;
  const MAX_R = 1.25;
  const AR_EYE_H = 0.72;

  // ===========================================================================
  // 1. 未来科幻程序化 PBR 表面纹理（黑曜钛甲电路缝、赛博幕墙、六角护盾、爆坑灼痕）
  // ===========================================================================
  function makeTex(w, h, drawFn) {
    const c = document.createElement('canvas');
    c.width = w; c.height = h;
    drawFn(c.getContext('2d'), w, h);
    const t = new THREE.CanvasTexture(c);
    t.wrapS = t.wrapT = THREE.RepeatWrapping;
    t.anisotropy = 4;
    return t;
  }

  const TEX = {
    armor: makeTex(256, 256, (g, w, h) => {
      const gr = g.createLinearGradient(0, 0, w, h);
      gr.addColorStop(0, '#1e293b');
      gr.addColorStop(0.5, '#334155');
      gr.addColorStop(1, '#0f172a');
      g.fillStyle = gr;
      g.fillRect(0, 0, w, h);
      // 隐身几何折面缝线
      g.strokeStyle = '#090e1a';
      g.lineWidth = 5;
      g.strokeRect(8, 8, w - 16, h - 16);
      g.beginPath();
      g.moveTo(8, h * 0.5); g.lineTo(w - 8, h * 0.5);
      g.moveTo(w * 0.5, 8); g.lineTo(w * 0.5, h - 8);
      g.moveTo(8, 8); g.lineTo(64, 64);
      g.moveTo(w - 8, h - 8); g.lineTo(w - 64, h - 64);
      g.stroke();
      // 未来科技青色能量电路微缝
      g.strokeStyle = 'rgba(34, 211, 238, 0.55)';
      g.lineWidth = 2;
      g.beginPath();
      g.moveTo(24, h * 0.5); g.lineTo(w * 0.35, h * 0.5); g.lineTo(w * 0.42, h * 0.35);
      g.moveTo(w - 24, h * 0.5); g.lineTo(w * 0.65, h * 0.5); g.lineTo(w * 0.58, h * 0.65);
      g.stroke();
      g.fillStyle = '#38bdf8';
      g.fillRect(w * 0.42 - 3, h * 0.35 - 3, 6, 6);
      g.fillRect(w * 0.58 - 3, h * 0.65 - 3, 6, 6);
    }),

    glass: makeTex(256, 256, (g, w, h) => {
      const gr = g.createLinearGradient(0, 0, 0, h);
      gr.addColorStop(0, '#071c33');
      gr.addColorStop(0.5, '#0f2d4d');
      gr.addColorStop(1, '#08172a');
      g.fillStyle = gr;
      g.fillRect(0, 0, w, h);
      const cols = 6, rows = 8, cw = w / cols, ch = h / rows;
      for (let r = 0; r < rows; r++) {
        for (let c = 0; c < cols; c++) {
          const lit = ((r * 7 + c * 3) % 4 === 0) || (r === 2 && c > 0 && c < 5);
          g.fillStyle = lit ? (r % 2 === 0 ? '#22d3ee' : '#fde047') : 'rgba(56,189,248,0.12)';
          g.fillRect(c * cw + 4, r * ch + 5, cw - 8, ch - 10);
        }
      }
      // 科技感水平全息扫描亮带
      g.fillStyle = 'rgba(34, 211, 238, 0.35)';
      g.fillRect(0, h * 0.38, w, 5);
      g.strokeStyle = '#060c17';
      g.lineWidth = 4;
      for (let r = 0; r <= rows; r++) { g.beginPath(); g.moveTo(0, r * ch); g.lineTo(w, r * ch); g.stroke(); }
      for (let c = 0; c <= cols; c++) { g.beginPath(); g.moveTo(c * cw, 0); g.lineTo(c * cw, h); g.stroke(); }
    }),

    hazard: makeTex(256, 256, (g, w, h) => {
      g.fillStyle = '#2d3748';
      g.fillRect(0, 0, w, h);
      g.strokeStyle = '#1a202c';
      g.lineWidth = 4;
      g.strokeRect(4, 4, w - 8, h - 52);
      g.fillStyle = '#f59e0b';
      g.fillRect(0, h - 40, w, 40);
      g.fillStyle = '#0b1120';
      for (let x = -64; x < w + 64; x += 34) {
        g.beginPath();
        g.moveTo(x, h - 40); g.lineTo(x + 17, h - 40);
        g.lineTo(x - 6, h); g.lineTo(x - 23, h);
        g.closePath(); g.fill();
      }
    }),

    shieldHex: makeTex(256, 128, (g, w, h) => {
      g.clearRect(0, 0, w, h);
      const gr = g.createLinearGradient(0, 0, 0, h);
      gr.addColorStop(0, 'rgba(34, 211, 238, 0.55)');
      gr.addColorStop(1, 'rgba(14, 165, 233, 0.14)');
      g.fillStyle = gr;
      g.fillRect(0, 0, w, h);
      g.strokeStyle = 'rgba(165, 243, 252, 0.72)';
      g.lineWidth = 2;
      const r = 18;
      for (let y = 12; y < h + 20; y += r * 1.5) {
        for (let x = 0; x < w + 24; x += r * 1.732) {
          const ox = (Math.round(y / (r * 1.5)) % 2) * (r * 0.866);
          g.beginPath();
          for (let k = 0; k < 6; k++) {
            const a = (Math.PI / 3) * k + Math.PI / 6;
            const px = x + ox + Math.cos(a) * (r * 0.92);
            const py = y + Math.sin(a) * (r * 0.92);
            if (k === 0) g.moveTo(px, py); else g.lineTo(px, py);
          }
          g.closePath(); g.stroke();
        }
      }
    }),

    helipad: makeTex(256, 256, (g, w, h) => {
      g.fillStyle = '#0f172a';
      g.fillRect(0, 0, w, h);
      g.strokeStyle = '#22d3ee';
      g.lineWidth = 8;
      g.beginPath(); g.arc(w / 2, h / 2, 94, 0, Math.PI * 2); g.stroke();
      g.strokeStyle = '#f59e0b';
      g.lineWidth = 4;
      g.setLineDash([14, 10]);
      g.beginPath(); g.arc(w / 2, h / 2, 76, 0, Math.PI * 2); g.stroke();
      g.setLineDash([]);
      g.fillStyle = '#e0f2fe';
      g.fillRect(90, 76, 16, 104);
      g.fillRect(150, 76, 16, 104);
      g.fillRect(90, 120, 76, 16);
    }),

    scorch: makeTex(256, 256, (g, w, h) => {
      g.clearRect(0, 0, w, h);
      const gr = g.createRadialGradient(w / 2, h / 2, 6, w / 2, h / 2, w * 0.48);
      gr.addColorStop(0, 'rgba(251, 146, 60, 0.72)');
      gr.addColorStop(0.22, 'rgba(15, 10, 8, 0.88)');
      gr.addColorStop(0.62, 'rgba(10, 12, 16, 0.45)');
      gr.addColorStop(1, 'rgba(0, 0, 0, 0)');
      g.fillStyle = gr;
      g.fillRect(0, 0, w, h);
    }),

    radar: makeTex(512, 512, (g, w, h) => {
      g.clearRect(0, 0, w, h);
      const cx = w / 2, cy = h / 2;
      g.strokeStyle = 'rgba(34, 211, 238, 0.65)';
      g.lineWidth = 3;
      [238, 178, 114].forEach((r, idx) => {
        g.setLineDash(idx === 1 ? [14, 10] : []);
        g.beginPath(); g.arc(cx, cy, r, 0, Math.PI * 2); g.stroke();
      });
      g.setLineDash([]);
      for (let d = 0; d < 360; d += 10) {
        const rad = d * Math.PI / 180;
        const inn = d % 30 === 0 ? 214 : 228;
        g.strokeStyle = d % 90 === 0 ? 'rgba(34,211,238,0.95)' : 'rgba(148,163,184,0.4)';
        g.lineWidth = d % 90 === 0 ? 3.5 : 1.5;
        g.beginPath();
        g.moveTo(cx + Math.cos(rad) * inn, cy + Math.sin(rad) * inn);
        g.lineTo(cx + Math.cos(rad) * 238, cy + Math.sin(rad) * 238);
        g.stroke();
      }
      g.strokeStyle = 'rgba(34, 211, 238, 0.22)';
      g.lineWidth = 1.5;
      g.beginPath();
      g.moveTo(cx - 224, cy); g.lineTo(cx + 224, cy);
      g.moveTo(cx, cy - 224); g.lineTo(cx, cy + 224);
      g.stroke();
    })
  };

  // ===========================================================================
  // 2. 拟真多层次 Web Audio 科幻军事音效引擎（攻击武器 / 防御炮塔 / 抛壳叮当 / 特斯拉电弧 / 攻击点电磁冲击）
  // ===========================================================================
  const SFX = {
    enabled: true, ctx: null, noiseBuf: null,
    ensure() {
      if (!this.enabled) return null;
      if (!this.ctx) {
        const AC = window.AudioContext || window.webkitAudioContext;
        if (AC) this.ctx = new AC();
      }
      if (this.ctx && this.ctx.state === 'suspended') this.ctx.resume().catch(() => {});
      if (this.ctx && !this.noiseBuf) {
        const len = Math.floor(this.ctx.sampleRate * 0.65);
        const buf = this.ctx.createBuffer(1, len, this.ctx.sampleRate);
        const data = buf.getChannelData(0);
        for (let i = 0; i < len; i++) data[i] = (Math.random() * 2 - 1) * Math.exp(-i / (len * 0.38));
        this.noiseBuf = buf;
      }
      return this.ctx;
    },
    vib(ms) { if (navigator.vibrate) try { navigator.vibrate(ms); } catch (_) {} },
    tone(f1, f2, dur, type = 'sine', g = 0.12, delay = 0) {
      const c = this.ensure(); if (!c) return;
      const t = c.currentTime + delay, o = c.createOscillator(), gn = c.createGain();
      o.type = type; o.frequency.setValueAtTime(Math.max(20, f1), t);
      o.frequency.exponentialRampToValueAtTime(Math.max(20, f2), t + dur);
      gn.gain.setValueAtTime(Math.max(0.0008, g), t);
      gn.gain.exponentialRampToValueAtTime(0.0008, t + dur);
      o.connect(gn); gn.connect(c.destination); o.start(t); o.stop(t + dur + 0.025);
    },
    noiseBurst(dur = 0.38, freq = 620, g = 0.24, delay = 0, filterType = 'lowpass', freqEnd = 85, q = 1.0) {
      const c = this.ensure(); if (!c || !this.noiseBuf) return;
      const t = c.currentTime + delay;
      const src = c.createBufferSource(); src.buffer = this.noiseBuf;
      const flt = c.createBiquadFilter(); flt.type = filterType; flt.Q.setValueAtTime(q, t);
      flt.frequency.setValueAtTime(Math.max(40, freq), t);
      flt.frequency.exponentialRampToValueAtTime(Math.max(40, freqEnd), t + dur);
      const gn = c.createGain(); gn.gain.setValueAtTime(Math.max(0.0008, g), t);
      gn.gain.exponentialRampToValueAtTime(0.0008, t + dur);
      src.connect(flt); flt.connect(gn); gn.connect(c.destination);
      src.start(t); src.stop(t + dur + 0.025);
    },
    place() {
      this.tone(180, 95, 0.06, 'sine', 0.14);
      this.tone(480, 920, 0.09, 'triangle', 0.11, 0.015);
      this.vib(15);
    },
    // MBT-X9 电磁轨道炮：磁轨蓄能啸叫 + 超音速电磁裂空 + 低频气浪
    rail() {
      this.tone(680, 2150, 0.028, 'triangle', 0.065, 0);
      this.tone(2450, 175, 0.14, 'sawtooth', 0.095, 0.024);
      this.tone(135, 34, 0.16, 'sine', 0.14, 0.024);
      this.noiseBurst(0.11, 3400, 0.085, 0.024, 'bandpass', 680, 2.2);
    },
    // 重装电磁突击兵：清脆高频电磁脉冲步枪连射
    emRifle() {
      this.tone(1580, 440, 0.068, 'square', 0.048, 0);
      this.tone(2750, 960, 0.055, 'sine', 0.052, 0.008);
      this.noiseBurst(0.055, 2900, 0.055, 0, 'bandpass', 950, 2.8);
    },
    // VTOL-07 猎犬机头六管旋转加特林
    gun() {
      this.tone(360, 92, 0.05, 'square', 0.046, 0);
      this.tone(280, 82, 0.045, 'sawtooth', 0.036, 0.036);
      this.noiseBurst(0.065, 2100, 0.068, 0, 'lowpass', 320, 1.0);
    },
    // VTOL-07 挂架 AGM 导弹发射：推进点火嘶鸣 + 火箭尾焰轰鸣
    missile() {
      this.tone(210, 72, 0.24, 'sawtooth', 0.12, 0);
      this.noiseBurst(0.30, 3200, 0.16, 0, 'bandpass', 520, 1.8);
      this.vib(20);
    },
    // DEF-01 双联重机炮塔：双管交替厚重重机炮轰击 + 炮口空气压力波
    defTurret() {
      this.tone(255, 64, 0.085, 'sawtooth', 0.095, 0);
      this.noiseBurst(0.075, 1650, 0.11, 0, 'lowpass', 220, 1.0);
      this.tone(238, 58, 0.085, 'sawtooth', 0.088, 0.044);
      this.noiseBurst(0.075, 1520, 0.095, 0.044, 'lowpass', 210, 1.0);
    },
    // 金属黄铜弹壳弹出落桌叮当弹跳声
    casingClink(delay = 0.16) {
      const pitch = 0.92 + Math.random() * 0.18;
      this.tone(4150 * pitch, 3820 * pitch, 0.048, 'sine', 0.028, delay);
      this.tone(6280 * pitch, 5900 * pitch, 0.035, 'triangle', 0.022, delay);
      this.tone(4480 * pitch, 4120 * pitch, 0.032, 'sine', 0.016, delay + 0.092);
    },
    cannon() {
      this.tone(155, 36, 0.26, 'sawtooth', 0.17);
      this.noiseBurst(0.20, 920, 0.17);
      this.vib(32);
    },
    // 攻击点电磁声音：能量护盾/装甲命中瞬间的电磁高频震颤、电弧噼啪与 EMP 脉冲塌缩
    emImpact(heavy = false) {
      const p = 0.94 + Math.random() * 0.14;
      this.tone(2850 * p, 560 * p, heavy ? 0.18 : 0.11, 'sine', heavy ? 0.095 : 0.062, 0);
      this.tone(1740 * p, 330 * p, heavy ? 0.16 : 0.095, 'triangle', heavy ? 0.078 : 0.050, 0.006);
      this.noiseBurst(heavy ? 0.17 : 0.095, 4200, heavy ? 0.13 : 0.078, 0, 'highpass', 1400, 1.8);
      if (heavy) {
        this.tone(220, 46, 0.20, 'sine', 0.14, 0.01);
        this.vib(24);
      }
    },
    explode(heavy = false) {
      this.tone(heavy ? 95 : 125, 22, heavy ? 0.55 : 0.38, 'sawtooth', heavy ? 0.26 : 0.2);
      this.noiseBurst(heavy ? 0.58 : 0.42, heavy ? 780 : 950, heavy ? 0.30 : 0.22);
      this.vib(heavy ? [45, 25, 70] : [30, 18, 40]);
    },
    ricochet() { this.tone(1950, 760, 0.065, 'sine', 0.036); },
    // 特斯拉高压电弧塔：120Hz 高压交流嗡鸣 + 锯齿闪电劈击 + 高频拉弧电花噪声
    zap() {
      this.tone(120, 92, 0.22, 'sawtooth', 0.085, 0);
      this.tone(2150, 185, 0.17, 'sawtooth', 0.105, 0);
      this.tone(3480, 620, 0.12, 'square', 0.055, 0.012);
      this.noiseBurst(0.20, 4800, 0.16, 0, 'bandpass', 1250, 2.4);
      this.vib(18);
    },
    win() { this.tone(523, 523, 0.12, 'triangle', 0.14); this.tone(659, 659, 0.12, 'triangle', 0.14, 0.11); this.tone(784, 1046, 0.28, 'triangle', 0.16, 0.22); this.vib([40, 40, 80]); },
    lose() { this.tone(310, 210, 0.18, 'sawtooth', 0.12); this.tone(210, 125, 0.3, 'sawtooth', 0.12, 0.17); this.vib(85); }
  };

  // ===========================================================================
  // 3. 配置与全局状态
  // ===========================================================================
  const BUILDING_SPECS = {
    turret: { name: 'DEF-01 重机炮塔', hp: 145, mass: 0.52, base: [0.072, 0.036, 0.072], totalH: 0.138 },
    wall:   { name: '03号 双层堡垒城墙', hp: 220, mass: 0.68, base: [0.156, 0.062, 0.066], totalH: 0.104 },
    tower:  { name: '特斯拉高压电弧塔', hp: 175, mass: 0.56, base: [0.076, 0.030, 0.076], totalH: 0.196 },
    core:   { name: '聚变指挥核心', hp: 280, mass: 0.92, base: [0.108, 0.052, 0.108], totalH: 0.165 }
  };

  const UNIT_SPECS = {
    mech:  { name: '重装电磁突击兵', hp: 74,  speed: 0.145, range: 0.28, dmg: 14, cd: 0.72, alt: 0.0,   cost: 1 },
    tank:  { name: 'MBT-X9 电磁坦克', hp: 150, speed: 0.115, range: 0.44, dmg: 30, cd: 1.45, alt: 0.002, cost: 2 },
    drone: { name: 'VTOL-07 猎犬炮艇', hp: 68,  speed: 0.210, range: 0.34, dmg: 16, cd: 0.68, alt: 0.165, cost: 1 }
  };

  const PRESET_FORTRESS = [
    { kind: 'core',   x:  0.00, z: -0.08 },
    { kind: 'tower',  x: -0.32, z: -0.26 },
    { kind: 'tower',  x:  0.32, z: -0.26 },
    { kind: 'turret', x: -0.44, z:  0.10 },
    { kind: 'turret', x:  0.44, z:  0.10 },
    { kind: 'wall',   x:  0.00, z:  0.34 },
    { kind: 'wall',   x: -0.36, z:  0.32 },
    { kind: 'wall',   x:  0.36, z:  0.32 }
  ];

  const state = {
    mode: 'scan', selectedBuilding: 'turret', hasLockedDesk: false, showGrid: true, cameraAR: false, gyroReady: false, battlefieldScale: 1.0,
    matchPhase: 'preparing', remainingShells: 18, remainingReserves: 14, defenderEmergencyBuilds: 5, roundTimeRemaining: 90, aimAssist: true, infiniteAmmo: false,
    initialBuildingCount: 0, startedWithCores: false, destroyedBuildings: 0, eliminatedUnits: 0, shotsFired: 0, roundElapsed: 0, timerAccum: 0, savedBlueprint: [],
    ag: { enabled: true, comp: 0.68, hoverAltitude: 0.014, ballisticLift: 0.55, debrisDamping: 6.5, kp: 32, ki: 7, kd: 6.0, simTiltDeg: 0 }
  };

  const mp = {
    ws: null, connected: false, roomCode: '', myId: '', myRole: 'solo', isHost: false,
    players: [], preferredCreateRole: 'attacker', pingTimer: null, syncAccum: 0, agThrottle: null,
    hasHydratedRoom: false
  };
  function canDefend() { return !mp.connected || mp.myRole === 'defender'; }
  function canAttack() { return !mp.connected || mp.myRole === 'attacker'; }
  function mpSend(obj) {
    if (mp.ws && mp.ws.readyState === WebSocket.OPEN) {
      try { mp.ws.send(JSON.stringify(obj)); } catch (_) {}
    }
  }
  function makeRoomCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    let out = '';
    for (let i = 0; i < 4; i++) out += chars[Math.floor(Math.random() * chars.length)];
    return out;
  }
  function currentShareUrl() {
    const u = new URL(window.location.href);
    u.search = mp.roomCode ? `?room=${mp.roomCode}` : '';
    return u.toString();
  }

  // ===========================================================================
  // 4. Three.js 高对比科幻光照、动态爆炸点光源与 1:1 实景空间锚定
  // ===========================================================================
  const canvas = document.getElementById('arCanvas');
  const renderer = new THREE.WebGLRenderer({ canvas, alpha: true, antialias: true, powerPreference: 'high-performance' });
  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
  renderer.setSize(window.innerWidth, window.innerHeight);
  renderer.setClearColor(0x000000, 0);
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFSoftShadowMap;
  renderer.outputEncoding = THREE.sRGBEncoding;
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.12;

  const scene = new THREE.Scene();
  const camera = new THREE.PerspectiveCamera(54, window.innerWidth / window.innerHeight, 0.04, 40);
  const studioCam = { yaw: 0.46, pitch: 0.50, distance: 1.56, target: new THREE.Vector3(0, 0.05, 0) };

  // 程序化摄影棚 HDRI 环境反射贴图（赋予高精度 PBR 金属装甲概念图级冷冽边缘高光）
  (function setupStudioEnv() {
    try {
      const pmrem = new THREE.PMREMGenerator(renderer);
      const es = new THREE.Scene();
      es.background = new THREE.Color(0x162032);
      const addPanel = (w, h, col, px, py, pz, rx, ry) => {
        const m = new THREE.Mesh(new THREE.PlaneGeometry(w, h), new THREE.MeshBasicMaterial({ color: col, side: THREE.DoubleSide }));
        m.position.set(px, py, pz); m.rotation.set(rx, ry, 0); es.add(m);
      };
      // 柔和的摄影棚 HDRI 环境反射（给金属装甲清晰冷光高光，同时避免桌面底盘过曝泛白）
      addPanel(10, 10, 0xd8e8f8, 0, 8.5, 0, Math.PI / 2, 0);
      addPanel(8, 5, 0x93c5fd, -7.5, 3.2, 4, 0, Math.PI / 2.4);
      addPanel(8, 5, 0xfde68a, 7.5, 3.8, 3, 0, -Math.PI / 2.4);
      addPanel(10, 4, 0x38bdf8, 0, 2.5, -8.0, 0, 0);
      addPanel(16, 16, 0x0b1220, 0, -6, 0, -Math.PI / 2, 0);
      scene.environment = pmrem.fromScene(es, 0.04).texture;
      pmrem.dispose();
    } catch (_) {}
  })();

  // ===========================================================================
  // 4.5 零外链原生 GLB 2.0 多节点可动 PBR 模型加载器 + 电影级透明通道 Bloom 辉光 + 体积烟火粒子
  // ===========================================================================
  const VFX_TEX = (function makeVfxTextures() {
    const mk = (sz, fn) => {
      const c = document.createElement('canvas'); c.width = sz; c.height = sz;
      fn(c.getContext('2d'), sz);
      const t = new THREE.CanvasTexture(c); t.needsUpdate = true; return t;
    };
    const fire = mk(128, (g, s) => {
      const gr = g.createRadialGradient(s * 0.5, s * 0.5, 2, s * 0.5, s * 0.5, s * 0.48);
      gr.addColorStop(0.0, 'rgba(255,255,255,1)');
      gr.addColorStop(0.28, 'rgba(255,230,150,0.92)');
      gr.addColorStop(0.62, 'rgba(255,120,30,0.45)');
      gr.addColorStop(1.0, 'rgba(255,40,0,0)');
      g.fillStyle = gr; g.fillRect(0, 0, s, s);
    });
    const smoke = mk(128, (g, s) => {
      g.clearRect(0, 0, s, s);
      const blobs = [[0.5,0.5,0.42,0.55],[0.38,0.44,0.32,0.38],[0.62,0.48,0.30,0.38],[0.48,0.62,0.28,0.34],[0.54,0.36,0.26,0.32]];
      blobs.forEach(([cx,cy,r,a]) => {
        const gr = g.createRadialGradient(s*cx, s*cy, 2, s*cx, s*cy, s*r);
        gr.addColorStop(0, `rgba(220,230,245,${a})`);
        gr.addColorStop(0.55, `rgba(140,155,175,${a*0.5})`);
        gr.addColorStop(1, 'rgba(80,90,105,0)');
        g.fillStyle = gr; g.fillRect(0, 0, s, s);
      });
    });
    const ao = mk(128, (g, s) => {
      const gr = g.createRadialGradient(s * 0.5, s * 0.5, 4, s * 0.5, s * 0.5, s * 0.48);
      gr.addColorStop(0.0, 'rgba(0,0,0,0.62)');
      gr.addColorStop(0.55, 'rgba(0,0,0,0.28)');
      gr.addColorStop(1.0, 'rgba(0,0,0,0)');
      g.fillStyle = gr; g.fillRect(0, 0, s, s);
    });
    return { fire, smoke, ao };
  })();

  // 零外链 Alpha 保真电影级选择性辉光后期管线（同时完美支持 3D 指挥台与透明实景相机 AR！）
  const BLOOM = (function createBloomPipeline() {
    try {
      const dpr = Math.min(window.devicePixelRatio || 1, 2);
      const w = Math.max(2, Math.floor(window.innerWidth * dpr));
      const h = Math.max(2, Math.floor(window.innerHeight * dpr));
      const bw = Math.max(2, Math.floor(w * 0.5)), bh = Math.max(2, Math.floor(h * 0.5));
      const opts = { minFilter: THREE.LinearFilter, magFilter: THREE.LinearFilter, format: THREE.RGBAFormat, type: THREE.UnsignedByteType };
      const rtScene = new THREE.WebGLRenderTarget(w, h, opts);
      const rtA = new THREE.WebGLRenderTarget(bw, bh, opts);
      const rtB = new THREE.WebGLRenderTarget(bw, bh, opts);
      const quadGeo = new THREE.PlaneGeometry(2, 2);
      const orthoCam = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1);
      const vs = 'varying vec2 vUv;void main(){vUv=uv;gl_Position=vec4(position.xy,0.0,1.0);}';

      const matExtract = new THREE.ShaderMaterial({
        uniforms: { tDiffuse: { value: null }, uThreshold: { value: 0.70 } },
        vertexShader: vs,
        fragmentShader: `uniform sampler2D tDiffuse;uniform float uThreshold;varying vec2 vUv;
          void main(){
            vec4 c=texture2D(tDiffuse,vUv);
            float luma=dot(c.rgb,vec3(0.2126,0.7152,0.0722));
            float peak=max(c.r,max(c.g,c.b));
            float sat=peak-min(c.r,min(c.g,c.b));
            float glow=max(smoothstep(uThreshold,uThreshold+0.32,luma), smoothstep(0.55,0.92,peak)*smoothstep(0.28,0.68,sat));
            gl_FragColor=vec4(c.rgb*glow*c.a,1.0);
          }`,
        depthTest: false, depthWrite: false
      });
      const matBlur = new THREE.ShaderMaterial({
        uniforms: { tDiffuse: { value: null }, uDir: { value: new THREE.Vector2(1 / bw, 0) } },
        vertexShader: vs,
        fragmentShader: `uniform sampler2D tDiffuse;uniform vec2 uDir;varying vec2 vUv;
          void main(){
            vec3 s=texture2D(tDiffuse,vUv).rgb*0.227027;
            s+=texture2D(tDiffuse,vUv+uDir*1.3846).rgb*0.316216;
            s+=texture2D(tDiffuse,vUv-uDir*1.3846).rgb*0.316216;
            s+=texture2D(tDiffuse,vUv+uDir*3.2308).rgb*0.070270;
            s+=texture2D(tDiffuse,vUv-uDir*3.2308).rgb*0.070270;
            gl_FragColor=vec4(s,1.0);
          }`,
        depthTest: false, depthWrite: false
      });
      const matComp = new THREE.ShaderMaterial({
        uniforms: { tScene: { value: null }, tBloom: { value: null }, uStrength: { value: 1.05 } },
        vertexShader: vs,
        fragmentShader: `uniform sampler2D tScene;uniform sampler2D tBloom;uniform float uStrength;varying vec2 vUv;
          void main(){
            vec4 base=texture2D(tScene,vUv);
            vec3 bl=texture2D(tBloom,vUv).rgb*uStrength;
            vec3 col=base.rgb+bl;
            float a=clamp(base.a+max(bl.r,max(bl.g,bl.b))*0.95,0.0,1.0);
            gl_FragColor=vec4(col,a);
          }`,
        depthTest: false, depthWrite: false, transparent: false
      });
      const fsMesh = new THREE.Mesh(quadGeo, matExtract);
      const fsScene = new THREE.Scene(); fsScene.add(fsMesh);
      return {
        ok: true, rtScene, rtA, rtB, bw, bh,
        resize(nw, nh) {
          const p = Math.min(window.devicePixelRatio || 1, 2);
          const rw = Math.max(2, Math.floor(nw * p)), rh = Math.max(2, Math.floor(nh * p));
          this.bw = Math.max(2, Math.floor(rw * 0.5)); this.bh = Math.max(2, Math.floor(rh * 0.5));
          rtScene.setSize(rw, rh); rtA.setSize(this.bw, this.bh); rtB.setSize(this.bw, this.bh);
        },
        render() {
          renderer.setRenderTarget(rtScene); renderer.clear(); renderer.render(scene, camera);
          fsMesh.material = matExtract; matExtract.uniforms.tDiffuse.value = rtScene.texture;
          renderer.setRenderTarget(rtA); renderer.render(fsScene, orthoCam);
          fsMesh.material = matBlur;
          for (let i = 0; i < 2; i++) {
            const rad = i === 0 ? 1.0 : 2.1;
            matBlur.uniforms.tDiffuse.value = rtA.texture; matBlur.uniforms.uDir.value.set(rad / this.bw, 0);
            renderer.setRenderTarget(rtB); renderer.render(fsScene, orthoCam);
            matBlur.uniforms.tDiffuse.value = rtB.texture; matBlur.uniforms.uDir.value.set(0, rad / this.bh);
            renderer.setRenderTarget(rtA); renderer.render(fsScene, orthoCam);
          }
          fsMesh.material = matComp; matComp.uniforms.tScene.value = rtScene.texture; matComp.uniforms.tBloom.value = rtA.texture;
          renderer.setRenderTarget(null); renderer.clear(); renderer.render(fsScene, orthoCam);
        }
      };
    } catch (_) { return { ok: false, resize() {}, render() { renderer.render(scene, camera); } }; }
  })();

  const HD_MODEL_CFG = {
    turret: { key: 'def_twr_01',   targetH: 0.146, yaw: 0 },
    wall:   { key: 'wall_03',      targetH: 0.112, yaw: 0 },
    tower:  { key: 'tesla_tower',  targetH: 0.198, yaw: 0 },
    core:   { key: 'fusion_core',  targetH: 0.188, yaw: 0 },
    tank:   { key: 'mbt_x9',       targetH: 0.056, yaw: 0 },
    mech:   { key: 'trooper',      targetH: 0.064, yaw: 0 },
    drone:  { key: 'vtol_hound',   targetH: 0.044, yaw: 0 },
    beacon: { key: 'lunar_beacon', targetH: 0.112, yaw: 0 }
  };
  const HD_CACHE = {};
  const lunarBeaconSlots = [];
  let hdLoadedCount = 0;

  function decodeGlbTexture(binBytes, bv, mime, isSRGB) {
    return new Promise((resolve) => {
      try {
        const slice = binBytes.subarray(bv.byteOffset || 0, (bv.byteOffset || 0) + bv.byteLength);
        const blob = new Blob([slice], { type: mime || 'image/jpeg' });
        const url = URL.createObjectURL(blob);
        const img = new Image();
        img.onload = () => {
          URL.revokeObjectURL(url);
          const tex = new THREE.Texture(img);
          tex.flipY = false;
          tex.encoding = isSRGB ? THREE.sRGBEncoding : THREE.LinearEncoding;
          tex.anisotropy = Math.min(4, renderer.capabilities.getMaxAnisotropy() || 1);
          tex.needsUpdate = true;
          resolve(tex);
        };
        img.onerror = () => { URL.revokeObjectURL(url); resolve(null); };
        img.src = url;
      } catch (_) { resolve(null); }
    });
  }

  async function parseGLBToTemplate(arrayBuf, cfg) {
    let ab = arrayBuf;
    let dv = new DataView(ab);
    if (dv.getUint16(0, false) === 0x1f8b && typeof DecompressionStream !== 'undefined') {
      ab = await new Response(new Response(ab).body.pipeThrough(new DecompressionStream('gzip'))).arrayBuffer();
      dv = new DataView(ab);
    }
    if (dv.getUint32(0, true) !== 0x46546C67) throw new Error('Invalid GLB magic: 0x' + dv.getUint32(0, true).toString(16));
    const jsonLen = dv.getUint32(12, true);
    const jsonStr = new TextDecoder('utf-8').decode(new Uint8Array(ab, 20, jsonLen));
    const gltf = JSON.parse(jsonStr);
    const binStart = 20 + jsonLen;
    const binLen = dv.getUint32(binStart, true);
    const binOffset = binStart + 8;
    const binBytes = new Uint8Array(ab, binOffset, binLen);

    const accs = gltf.accessors || [], bvs = gltf.bufferViews || [];
    const readAcc = (idx) => {
      const a = accs[idx], bv = bvs[a.bufferView];
      const off = binOffset + (bv.byteOffset || 0) + (a.byteOffset || 0);
      const itemSize = a.type === 'VEC3' ? 3 : (a.type === 'VEC2' ? 2 : (a.type === 'VEC4' ? 4 : 1));
      const count = a.count * itemSize;
      if (a.componentType === 5126) return { arr: new Float32Array(ab, off, count), itemSize };
      if (a.componentType === 5125) return { arr: new Uint32Array(ab, off, count), itemSize };
      if (a.componentType === 5123) return { arr: new Uint16Array(ab, off, count), itemSize };
      throw new Error('Unsupported accessor type ' + a.componentType);
    };

    // 支持 Blender 导出的多节点可动层级（如 Base + TurretHead、Hull + Turret）
    const parts = [];
    const fullBox = new THREE.Box3();
    const nodes = gltf.nodes || [{ mesh: 0, name: 'Root' }];
    let matIdx = 0;
    for (const nd of nodes) {
      if (nd.mesh === undefined) continue;
      const prim = gltf.meshes[nd.mesh].primitives[0];
      if (prim.material !== undefined) matIdx = prim.material;
      const geo = new THREE.BufferGeometry();
      geo.setAttribute('position', new THREE.BufferAttribute(readAcc(prim.attributes.POSITION).arr, 3));
      if (prim.attributes.NORMAL !== undefined) geo.setAttribute('normal', new THREE.BufferAttribute(readAcc(prim.attributes.NORMAL).arr, 3));
      else geo.computeVertexNormals();
      if (prim.attributes.TEXCOORD_0 !== undefined) geo.setAttribute('uv', new THREE.BufferAttribute(readAcc(prim.attributes.TEXCOORD_0).arr, 2));
      if (prim.indices !== undefined) geo.setIndex(new THREE.BufferAttribute(readAcc(prim.indices).arr, 1));
      geo.computeBoundingBox();
      const tr = nd.translation ? new THREE.Vector3(nd.translation[0], nd.translation[1], nd.translation[2]) : new THREE.Vector3();
      const bShift = geo.boundingBox.clone().translate(tr);
      fullBox.union(bShift);
      parts.push({ name: nd.name || 'Part', geo, tr });
    }
    const h = Math.max(0.001, fullBox.max.y - fullBox.min.y);
    const scale = cfg.targetH / h;
    const centerX = (fullBox.min.x + fullBox.max.x) * 0.5;
    const centerZ = (fullBox.min.z + fullBox.max.z) * 0.5;
    const minY = fullBox.min.y;

    const gMat = (gltf.materials && gltf.materials[matIdx]) || {};
    const pbr = gMat.pbrMetallicRoughness || {};
    const texs = gltf.textures || [], imgs = gltf.images || [];
    const loadTex = async (ref, isSRGB) => {
      if (!ref || ref.index === undefined) return null;
      const img = imgs[texs[ref.index].source];
      if (!img || img.bufferView === undefined) return null;
      return decodeGlbTexture(binBytes, bvs[img.bufferView], img.mimeType, isSRGB);
    };
    const [baseTex, mrTex, normTex, emTex] = await Promise.all([
      loadTex(pbr.baseColorTexture, true),
      loadTex(pbr.metallicRoughnessTexture, false),
      loadTex(gMat.normalTexture, false),
      loadTex(gMat.emissiveTexture, true)
    ]);
    const emStr = (gMat.extensions && gMat.extensions.KHR_materials_emissive_strength && gMat.extensions.KHR_materials_emissive_strength.emissiveStrength) || 3.2;
    const mat = new THREE.MeshStandardMaterial({
      color: 0xa4b0be,
      map: baseTex || null,
      metalnessMap: mrTex || null,
      roughnessMap: mrTex || null,
      normalMap: normTex || null,
      normalScale: new THREE.Vector2(1.35, 1.35),
      emissive: emTex ? new THREE.Color(0xffffff) : new THREE.Color(0x000000),
      emissiveMap: emTex || null,
      emissiveIntensity: emTex ? Math.max(4.4, emStr * 1.45) : 0,
      metalness: typeof pbr.metallicFactor === 'number' ? pbr.metallicFactor : 0.82,
      roughness: typeof pbr.roughnessFactor === 'number' ? pbr.roughnessFactor : 0.58,
      envMapIntensity: 1.05
    });
    return { parts, mat, hasEmissive: Boolean(emTex), emBase: emTex ? Math.max(4.4, emStr * 1.45) : 0, scale, centerX, minY, centerZ, yaw: cfg.yaw, targetH: cfg.targetH };
  }

  function buildHDMeshGroup(tpl, matClone) {
    const wrap = new THREE.Group();
    const inner = new THREE.Group();
    inner.rotation.y = tpl.yaw;
    const partsByName = {};
    for (const pt of tpl.parts) {
      const piv = new THREE.Group();
      piv.name = pt.name;
      piv.position.set((pt.tr.x - tpl.centerX) * tpl.scale, (pt.tr.y - tpl.minY) * tpl.scale, (pt.tr.z - tpl.centerZ) * tpl.scale);
      const mesh = new THREE.Mesh(pt.geo, matClone);
      mesh.scale.setScalar(tpl.scale);
      mesh.castShadow = true;
      mesh.receiveShadow = true;
      piv.add(mesh);
      inner.add(piv);
      partsByName[pt.name] = piv;
    }
    wrap.add(inner);
    return { root: wrap, partsByName };
  }

  function addContactAO(parent, radius, yOffset) {
    const aoM = new THREE.Mesh(
      new THREE.PlaneGeometry(radius * 2.2, radius * 2.2),
      new THREE.MeshBasicMaterial({ map: VFX_TEX.ao, transparent: true, opacity: 0.72, depthWrite: false })
    );
    aoM.rotation.x = -Math.PI / 2;
    aoM.position.y = yOffset;
    parent.add(aoM);
  }

  function mountHDBuilding(rec, tpl) {
    if (!rec || rec.destroyed || rec.isHD) return;
    rec.root.children.forEach(ch => {
      if (ch !== rec.hoverHalo && ch !== rec.healthBar.pivot) ch.visible = false;
    });
    const hdMat = tpl.mat.clone();
    const built = buildHDMeshGroup(tpl, hdMat);
    const bh = rec.baseSize.y;
    built.root.position.set(0, -bh * 0.5, 0);
    rec.root.add(built.root);
    addContactAO(rec.root, Math.max(rec.baseSize.x, rec.baseSize.z) * 0.68, -bh * 0.49);

    if (rec.kind === 'turret') {
      const mf = new THREE.Group();
      const cyHi = new THREE.MeshBasicMaterial({ color: 0xa5f3fc });
      [-0.013, 0.013].forEach(xo => {
        const fo = new THREE.Mesh(new THREE.ConeGeometry(0.009, 0.028, 7), new THREE.MeshBasicMaterial({ color: 0xfb923c, transparent: true, opacity: 0.92 }));
        fo.rotation.x = Math.PI / 2; fo.position.set(xo, 0, 0.010); mf.add(fo);
        const fc = new THREE.Mesh(new THREE.SphereGeometry(0.006, 6, 6), cyHi); fc.position.set(xo, 0, 0); mf.add(fc);
      });
      mf.visible = false;
      const splitHead = built.partsByName['TurretHead'];
      if (splitHead) {
        // Blender 精准拆件：八角底座焊死桌面，仅上部双联炮头 360° 俯仰追瞄与后坐！
        mf.position.set(0, 0.016, 0.072);
        splitHead.add(mf);
        rec.turretHead = splitHead;
        rec.turretBasePos = splitHead.position.clone();
        rec.isArticulated = true;
      } else {
        mf.position.set(0, tpl.targetH * 0.74, 0.072);
        built.root.add(mf);
        rec.turretHead = built.root;
        rec.turretBasePos = built.root.position.clone();
        rec.isArticulated = false;
      }
      rec.muzzleFlash = mf;
      rec.radarDish = null;
    } else if (rec.kind === 'tower') {
      // 为特斯拉高压电弧塔顶部球极叠加动态旋转蓝紫高压电离光环（呼应概念图6！）
      const h1 = new THREE.Mesh(
        new THREE.TorusGeometry(0.036, 0.0024, 8, 32),
        new THREE.MeshBasicMaterial({ color: 0x7dd3fc, transparent: true, opacity: 0.88 })
      );
      h1.rotation.x = Math.PI / 2;
      h1.position.set(0, tpl.targetH * 0.78 - bh * 0.5, 0);
      rec.root.add(h1);
      const h2 = new THREE.Mesh(
        new THREE.TorusGeometry(0.026, 0.0018, 8, 28),
        new THREE.MeshBasicMaterial({ color: 0xa78bfa, transparent: true, opacity: 0.78 })
      );
      h2.rotation.x = Math.PI / 2.6;
      h2.position.set(0, tpl.targetH * 0.78 - bh * 0.5, 0);
      rec.root.add(h2);
      rec.holoHalo = h1;
      rec.coreRingB = h2;
    } else if (rec.kind === 'core') {
      // 为聚变指挥核心保留垂直冲天微光能束与核心辉光粒子，增强星际要塞中枢视觉焦点
      const bm = new THREE.Mesh(
        new THREE.CylinderGeometry(0.006, 0.022, 0.24, 14, 1, true),
        new THREE.MeshBasicMaterial({ color: 0x38bdf8, transparent: true, opacity: 0.22, side: THREE.DoubleSide, depthWrite: false })
      );
      bm.position.set(0, tpl.targetH * 0.92 - bh * 0.5, 0);
      rec.root.add(bm);
    }
    rec.baseMat = hdMat;
    rec.baseColor = new THREE.Color(0xa4b0be);
    rec.hasEmissive = tpl.hasEmissive;
    rec.emBase = tpl.emBase;
    rec.tiers = [];
    rec.initialTierCount = 0;
    rec.isHD = true;
  }

  function mountHDUnit(u, tpl) {
    if (!u || u.dead || u.isHD) return;
    u.bodyPivot.children.forEach(ch => { ch.visible = false; });
    const hdMat = tpl.mat.clone();
    const built = buildHDMeshGroup(tpl, hdMat);
    u.bodyPivot.add(built.root);
    if (u.kind !== 'drone') addContactAO(u.bodyPivot, u.kind === 'tank' ? 0.048 : 0.024, 0.0015);

    const flashCol = u.kind === 'tank' ? 0x67e8f9 : (u.kind === 'drone' ? 0xfef08a : 0x7dd3fc);
    const mf = new THREE.Mesh(new THREE.SphereGeometry(u.kind === 'tank' ? 0.011 : 0.008, 8, 8), new THREE.MeshBasicMaterial({ color: flashCol }));
    mf.visible = false;
    const splitTurret = u.kind === 'tank' ? built.partsByName['Turret'] : null;
    if (splitTurret) {
      // Blender 精准拆件：MBT-X9 履带车体行驶，上部电磁轨道炮塔独立锁敌旋转！
      mf.position.set(0, 0.008, 0.072);
      splitTurret.add(mf);
      u.turretPivot = splitTurret;
    } else {
      mf.position.set(0, u.kind === 'drone' ? 0.006 : (u.kind === 'tank' ? 0.036 : 0.038), u.kind === 'tank' ? 0.068 : (u.kind === 'drone' ? 0.056 : 0.034));
      u.bodyPivot.add(mf);
    }
    if (u.kind === 'drone') {
      [[-0.044, 0.014], [0.044, 0.014], [-0.036, -0.018], [0.036, -0.018]].forEach(([px, pz]) => {
        const pl = new THREE.Mesh(new THREE.ConeGeometry(0.006, 0.022, 8), new THREE.MeshBasicMaterial({ color: 0x7dd3fc, transparent: true, opacity: 0.78 }));
        pl.rotation.x = Math.PI; pl.position.set(px, -0.008, pz); u.bodyPivot.add(pl);
      });
    }
    u.armorMat = hdMat;
    u.hasEmissive = tpl.hasEmissive;
    u.emBase = tpl.emBase;
    u.muzzleFlash = mf;
    u.legL = null; u.legR = null; u.rotors = [];
    u.isHD = true;
  }

  function preloadHDModels() {
    const entries = Object.entries(HD_MODEL_CFG);
    entries.forEach(async ([kind, cfg]) => {
      try {
        const resp = await fetch(`/models/${cfg.key}.glb?v=7`);
        if (!resp.ok) return;
        const buf = await resp.arrayBuffer();
        const tpl = await parseGLBToTemplate(buf, cfg);
        HD_CACHE[kind] = tpl;
        hdLoadedCount++;
        if (kind === 'beacon') {
          lunarBeaconSlots.forEach(py => {
            py.children.forEach(ch => { ch.visible = false; });
            const bg = buildHDMeshGroup(tpl, tpl.mat);
            py.add(bg.root);
          });
        } else {
          buildings.forEach(b => { if (!b.destroyed && b.kind === kind) mountHDBuilding(b, tpl); });
          units.forEach(u => { if (!u.dead && u.kind === kind) mountHDUnit(u, tpl); });
        }
        if (hdLoadedCount === entries.length) {
          setStatus('v7.0 全场 8/8 真 3D 高精军模与月球基地已就绪（Nano Banana + 混元 3D + Blender 精修 + Bloom 辉光）！');
        } else {
          setStatus(`正在加载 Blender 精修 PBR 3D 军模（${hdLoadedCount}/${entries.length}）...`);
        }
      } catch (err) { console.error('[HDModel]', cfg.key, err); }
    });
  }

  const devQuat = new THREE.Quaternion();
  const _zee = new THREE.Vector3(0, 0, 1), _eul = new THREE.Euler(), _q0 = new THREE.Quaternion(), _q1 = new THREE.Quaternion(-Math.sqrt(0.5), 0, 0, Math.sqrt(0.5));
  let camShake = 0;

  function setDevQuat(aD, bD, gD) {
    const so = (window.screen && window.screen.orientation && typeof window.screen.orientation.angle === 'number')
      ? window.screen.orientation.angle : (typeof window.orientation === 'number' ? window.orientation : 0);
    _eul.set(THREE.MathUtils.degToRad(bD || 0), THREE.MathUtils.degToRad(aD || 0), -THREE.MathUtils.degToRad(gD || 0), 'YXZ');
    devQuat.setFromEuler(_eul); devQuat.multiply(_q1); devQuat.multiply(_q0.setFromAxisAngle(_zee, -THREE.MathUtils.degToRad(so)));
  }

  scene.add(new THREE.HemisphereLight(0xdbeafe, 0x0b1120, 0.55));
  const sun = new THREE.DirectionalLight(0xfff7ed, 1.42);
  sun.position.set(2.2, 3.0, 1.8); sun.castShadow = true; sun.shadow.mapSize.set(2048, 2048);
  sun.shadow.camera.near = 0.2; sun.shadow.camera.far = 9;
  sun.shadow.camera.left = -1.68; sun.shadow.camera.right = 1.68; sun.shadow.camera.top = 1.68; sun.shadow.camera.bottom = -1.68;
  sun.shadow.bias = -0.0004;
  scene.add(sun);

  const rimCyan = new THREE.DirectionalLight(0x22d3ee, 0.85); rimCyan.position.set(-1.3, 0.95, -1.0); scene.add(rimCyan);
  const rimViolet = new THREE.DirectionalLight(0xa855f7, 0.45); rimViolet.position.set(1.0, 0.5, -1.2); scene.add(rimViolet);

  const worldAnchor = new THREE.Group(); scene.add(worldAnchor);
  const tableAnchor = new THREE.Group(); worldAnchor.add(tableAnchor);

  // 动态爆炸照亮光源池（复用 2 盏 PointLight 避免着色器重编译，实现零卡顿真实火光照射！）
  const blastLights = [
    { light: new THREE.PointLight(0xff8c24, 0, 1.1, 2), age: 99, dur: 0.3 },
    { light: new THREE.PointLight(0x22d3ee, 0, 0.9, 2), age: 99, dur: 0.25 }
  ];
  blastLights.forEach(bl => tableAnchor.add(bl.light));
  let blastLightCursor = 0;
  function triggerDynamicLight(localPos, colorHex, intensity = 5.5, dur = 0.28) {
    const slot = blastLights[blastLightCursor++ % blastLights.length];
    slot.light.color.setHex(colorHex);
    slot.light.position.copy(localPos).add(new THREE.Vector3(0, 0.04, 0));
    slot.light.intensity = intensity;
    slot.maxIntensity = intensity;
    slot.age = 0;
    slot.dur = dur;
  }

  const deskHitPlane = new THREE.Mesh(new THREE.PlaneGeometry(8, 8), new THREE.MeshBasicMaterial({ visible: false }));
  deskHitPlane.rotation.x = -Math.PI / 2; tableAnchor.add(deskHitPlane);

  const shadowPlane = new THREE.Mesh(new THREE.CircleGeometry(MAX_R * 1.25, 64), new THREE.ShadowMaterial({ opacity: 0.42 }));
  shadowPlane.rotation.x = -Math.PI / 2; shadowPlane.position.y = 0.0008; shadowPlane.receiveShadow = true; tableAnchor.add(shadowPlane);

  // ===========================================================================
  // 4.8 未来科技感太空月球表面大型战场（3D 环形山起伏地形 + 月壤凹凸 PBR + 科幻能量地网 + 陨石巨岩 + 信标塔 + 深空星空）
  // ===========================================================================
  const studioBase = (function buildLunarBattlefield() {
    const grp = new THREE.Group();
    const R_OUT = MAX_R * 1.18;
    // 确定性伪随机生成 34 座月球环形山陨石坑（中心基地停机坪 r<0.50 保持平整，外圈起伏壮阔）
    let sVal = 20261221;
    const rnd = () => { sVal = (sVal * 1664525 + 1013904223) >>> 0; return sVal / 4294967296; };
    const craters = [];
    for (let i = 0; i < 34; i++) {
      const a = rnd() * Math.PI * 2;
      const dist = (i < 10 ? 0.54 + rnd() * 0.36 : 0.72 + rnd() * 0.68);
      const rad = i < 8 ? (0.13 + rnd() * 0.11) : (0.045 + rnd() * 0.085);
      craters.push({ x: Math.cos(a) * dist, z: Math.sin(a) * dist, r: rad, depth: i < 8 ? 0.015 : 0.009 });
    }

    // 1024x1024 三通道程序化月球科幻地面 PBR 贴图（月壤颜色 + 凹凸高度 + 科幻青蓝能量回路自发光）
    const sz = 1024;
    const cCol = document.createElement('canvas'); cCol.width = sz; cCol.height = sz;
    const gCol = cCol.getContext('2d');
    const cBmp = document.createElement('canvas'); cBmp.width = sz; cBmp.height = sz;
    const gBmp = cBmp.getContext('2d');
    const cEm  = document.createElement('canvas'); cEm.width = sz; cEm.height = sz;
    const gEm  = cEm.getContext('2d');

    const toPx = v => (v / (R_OUT * 2) + 0.5) * sz;
    // 月壤基底（深银灰玄武岩渐变）
    const bg = gCol.createRadialGradient(sz * 0.5, sz * 0.5, sz * 0.04, sz * 0.5, sz * 0.5, sz * 0.52);
    bg.addColorStop(0.0, '#2e3542');
    bg.addColorStop(0.45, '#252c37');
    bg.addColorStop(0.82, '#1b2029');
    bg.addColorStop(1.0, '#11151d');
    gCol.fillStyle = bg; gCol.fillRect(0, 0, sz, sz);
    gBmp.fillStyle = '#808080'; gBmp.fillRect(0, 0, sz, sz);
    gEm.fillStyle = '#000000'; gEm.fillRect(0, 0, sz, sz);

    // 细腻月尘微颗粒与碎石肌理
    for (let i = 0; i < 6500; i++) {
      const px = rnd() * sz, py = rnd() * sz, d = 1 + rnd() * 2.6;
      const shade = Math.floor(24 + rnd() * 54);
      gCol.fillStyle = `rgba(${shade + 12},${shade + 16},${shade + 24},${0.16 + rnd() * 0.22})`;
      gCol.fillRect(px, py, d, d);
      const bSh = Math.floor(85 + rnd() * 90);
      gBmp.fillStyle = `rgba(${bSh},${bSh},${bSh},0.34)`;
      gBmp.fillRect(px, py, d, d);
    }

    // 绘制 34 座环形山陨石坑（阴影坑底 + 亮银岩壁外环 + 辐射溅射纹）
    for (const cr of craters) {
      const cx = toPx(cr.x), cy = toPx(cr.z), pr = (cr.r / (R_OUT * 2)) * sz;
      const cg = gCol.createRadialGradient(cx - pr * 0.14, cy - pr * 0.14, pr * 0.05, cx, cy, pr * 1.18);
      cg.addColorStop(0.0, 'rgba(10,13,20,0.68)');
      cg.addColorStop(0.62, 'rgba(24,29,38,0.48)');
      cg.addColorStop(0.84, 'rgba(148,163,184,0.34)');
      cg.addColorStop(1.0, 'rgba(30,36,46,0)');
      gCol.fillStyle = cg; gCol.beginPath(); gCol.arc(cx, cy, pr * 1.18, 0, Math.PI * 2); gCol.fill();

      const bgC = gBmp.createRadialGradient(cx, cy, pr * 0.05, cx, cy, pr * 1.18);
      bgC.addColorStop(0.0, 'rgba(20,20,20,0.92)');
      bgC.addColorStop(0.66, 'rgba(70,70,70,0.72)');
      bgC.addColorStop(0.86, 'rgba(248,248,248,0.90)');
      bgC.addColorStop(1.0, 'rgba(128,128,128,0)');
      gBmp.fillStyle = bgC; gBmp.beginPath(); gBmp.arc(cx, cy, pr * 1.18, 0, Math.PI * 2); gBmp.fill();
    }

    // 未来太空基地六角蜂窝装甲铺装 + 发光青蓝战术轨道回路与能量总线
    const hexR = 34;
    gCol.strokeStyle = 'rgba(148,163,184,0.14)'; gCol.lineWidth = 1.4;
    gBmp.strokeStyle = 'rgba(42,42,42,0.55)'; gBmp.lineWidth = 2.0;
    for (let y = 0; y < sz + hexR; y += hexR * 1.5) {
      const rowI = Math.round(y / (hexR * 1.5));
      for (let x = 0; x < sz + hexR; x += hexR * 1.732) {
        const hx = x + (rowI % 2) * (hexR * 0.866);
        const dNorm = Math.hypot(hx - sz * 0.5, y - sz * 0.5) / (sz * 0.5);
        if (dNorm > 0.72) continue;
        gCol.beginPath(); gBmp.beginPath();
        for (let k = 0; k < 6; k++) {
          const a = (Math.PI / 3) * k + Math.PI / 6;
          const vx = hx + Math.cos(a) * (hexR * 0.96), vy = y + Math.sin(a) * (hexR * 0.96);
          if (k === 0) { gCol.moveTo(vx, vy); gBmp.moveTo(vx, vy); }
          else { gCol.lineTo(vx, vy); gBmp.lineTo(vx, vy); }
        }
        gCol.closePath(); gBmp.closePath(); gCol.stroke(); gBmp.stroke();
      }
    }

    // 同心轨道战区环 + 8 向主供能光轨（写入 Emissive 自发光通道触发 Bloom！）
    [0.16, 0.27, 0.36, 0.44].forEach((rf, idx) => {
      gEm.strokeStyle = idx === 3 ? 'rgba(34,211,238,0.85)' : (idx === 1 ? 'rgba(56,189,248,0.55)' : 'rgba(56,189,248,0.34)');
      gEm.lineWidth = idx === 3 ? 3.5 : 2.0;
      gEm.setLineDash(idx === 2 ? [16, 12] : []);
      gEm.beginPath(); gEm.arc(sz * 0.5, sz * 0.5, sz * rf, 0, Math.PI * 2); gEm.stroke();
      gCol.strokeStyle = 'rgba(56,189,248,0.38)'; gCol.lineWidth = idx === 3 ? 3.0 : 1.5;
      gCol.setLineDash(idx === 2 ? [16, 12] : []);
      gCol.beginPath(); gCol.arc(sz * 0.5, sz * 0.5, sz * rf, 0, Math.PI * 2); gCol.stroke();
    });
    gEm.setLineDash([]); gCol.setLineDash([]);
    for (let k = 0; k < 8; k++) {
      const a = (k / 8) * Math.PI * 2;
      gEm.strokeStyle = k % 2 === 0 ? 'rgba(56,189,248,0.68)' : 'rgba(56,189,248,0.32)';
      gEm.lineWidth = k % 2 === 0 ? 3.2 : 1.8;
      gEm.beginPath();
      gEm.moveTo(sz * 0.5 + Math.cos(a) * sz * 0.08, sz * 0.5 + Math.sin(a) * sz * 0.08);
      gEm.lineTo(sz * 0.5 + Math.cos(a) * sz * 0.44, sz * 0.5 + Math.sin(a) * sz * 0.44);
      gEm.stroke();
    }

    const mkCanvasTex = (cnv, isSRGB) => {
      const t = new THREE.CanvasTexture(cnv);
      t.encoding = isSRGB ? THREE.sRGBEncoding : THREE.LinearEncoding;
      t.anisotropy = Math.min(4, renderer.capabilities.getMaxAnisotropy() || 1);
      t.needsUpdate = true; return t;
    };
    const lunarColTex = mkCanvasTex(cCol, true);
    const lunarBmpTex = mkCanvasTex(cBmp, false);
    const lunarEmTex  = mkCanvasTex(cEm, true);

    // 3D 起伏月球环形山地表网格（中心要塞平整，外圈真实 3D 陨石坑凹陷与外缘岩脊！）
    const geo = new THREE.RingGeometry(0.002, R_OUT, 96, 30);
    const posAttr = geo.attributes.position;
    const uvAttr = geo.attributes.uv;
    for (let i = 0; i < posAttr.count; i++) {
      const vx = posAttr.getX(i), vy = posAttr.getY(i); // Ring 在 XY 平面，稍后绕 X 转 -PI/2 -> (x, z=-vy)
      const wx = vx, wz = -vy, r = Math.hypot(wx, wz);
      uvAttr.setXY(i, wx / (R_OUT * 2) + 0.5, 1.0 - (wz / (R_OUT * 2) + 0.5));
      let h = 0;
      if (r > 0.52) {
        const blend = Math.min(1, (r - 0.52) / 0.22);
        for (const cr of craters) {
          const d = Math.hypot(wx - cr.x, wz - cr.z) / cr.r;
          if (d < 1.25) {
            if (d < 0.78) h -= cr.depth * (1 - (d / 0.78) * (d / 0.78)) * blend;
            else h += cr.depth * 0.65 * Math.sin(((d - 0.78) / 0.47) * Math.PI) * blend;
          }
        }
        // 外环环形山岩脊自然抬升
        if (r > 1.06) h += Math.pow((r - 1.06) / (R_OUT - 1.06), 1.6) * 0.036 * (0.65 + 0.35 * Math.sin(Math.atan2(wz, wx) * 7));
      }
      posAttr.setZ(i, h);
    }
    geo.computeVertexNormals();
    const lunarMat = new THREE.MeshStandardMaterial({
      map: lunarColTex, bumpMap: lunarBmpTex, bumpScale: 0.022,
      emissive: new THREE.Color(0x38bdf8), emissiveMap: lunarEmTex, emissiveIntensity: 1.45,
      color: 0xd0d8e4, roughness: 0.88, metalness: 0.16, envMapIntensity: 0.35
    });
    const lunarMesh = new THREE.Mesh(geo, lunarMat);
    lunarMesh.rotation.x = -Math.PI / 2;
    lunarMesh.position.y = -0.0015;
    lunarMesh.receiveShadow = true;
    grp.add(lunarMesh);

    // 月球台地外缘玄武岩环形侧壁（openEnded=true 去除顶盖，避免穿插 3D 下凹环形山坑底）
    const skirt = new THREE.Mesh(
      new THREE.CylinderGeometry(R_OUT, R_OUT * 1.05, 0.072, 96, 1, true),
      new THREE.MeshStandardMaterial({ color: 0x0d121b, roughness: 0.85, metalness: 0.35, envMapIntensity: 0.25, side: THREE.DoubleSide })
    );
    skirt.position.y = -0.037; grp.add(skirt);
    const rimT = new THREE.Mesh(
      new THREE.TorusGeometry(R_OUT * 1.005, 0.0065, 10, 96),
      new THREE.MeshBasicMaterial({ color: 0x22d3ee, transparent: true, opacity: 0.85 })
    );
    rimT.rotation.x = Math.PI / 2; rimT.position.y = -0.002; grp.add(rimT);

    // 28 块外圈散落 3D 月球陨石巨岩（勾勒震撼月球荒原边界）
    const rockMat = new THREE.MeshStandardMaterial({ color: 0x3b4352, roughness: 0.92, metalness: 0.12, envMapIntensity: 0.3 });
    for (let i = 0; i < 28; i++) {
      const a = i * 2.39996 + rnd() * 0.22;
      const rr = 1.08 + rnd() * (R_OUT - 1.12);
      const rs = 0.022 + rnd() * 0.044;
      const rk = new THREE.Mesh(new THREE.DodecahedronGeometry(rs, 0), rockMat);
      rk.scale.set(0.8 + rnd() * 0.7, 0.45 + rnd() * 0.45, 0.8 + rnd() * 0.7);
      rk.position.set(Math.cos(a) * rr, rs * 0.32, Math.sin(a) * rr);
      rk.rotation.set(rnd() * 3, rnd() * 3, rnd() * 3);
      rk.castShadow = true; rk.receiveShadow = true;
      grp.add(rk);
    }

    // 8 座外围未来月球基地能量信标塔（带青光立柱与琥珀警示灯）
    const pyMat = new THREE.MeshStandardMaterial({ color: 0x1e293b, roughness: 0.38, metalness: 0.82 });
    const pyGlow = new THREE.MeshBasicMaterial({ color: 0x38bdf8 });
    const pyTip = new THREE.MeshBasicMaterial({ color: 0xf59e0b });
    for (let i = 0; i < 8; i++) {
      const a = (i / 8) * Math.PI * 2 + Math.PI / 8;
      const py = new THREE.Group();
      py.position.set(Math.cos(a) * (ARENA_R * 1.06), 0, Math.sin(a) * (ARENA_R * 1.06));
      py.rotation.y = -a;
      const body = new THREE.Mesh(new THREE.BoxGeometry(0.022, 0.088, 0.028), pyMat);
      body.position.y = 0.042; body.castShadow = true; py.add(body);
      const strip = new THREE.Mesh(new THREE.BoxGeometry(0.008, 0.056, 0.032), pyGlow);
      strip.position.y = 0.046; py.add(strip);
      const tip = new THREE.Mesh(new THREE.SphereGeometry(0.008, 8, 8), pyTip);
      tip.position.y = 0.092; py.add(tip);
      grp.add(py);
      lunarBeaconSlots.push(py);
    }

    // 深空宇宙星空穹顶（仅 3D 指挥台可见，切入实景相机 AR 时随 studioBase 自动隐藏）
    const starCount = 650;
    const starPos = new Float32Array(starCount * 3);
    const starCol = new Float32Array(starCount * 3);
    for (let i = 0; i < starCount; i++) {
      const u = rnd() * Math.PI * 2, v = Math.acos(2 * rnd() - 1), sr = 9 + rnd() * 7;
      starPos[i * 3] = sr * Math.sin(v) * Math.cos(u);
      starPos[i * 3 + 1] = Math.abs(sr * Math.cos(v)) - 1.2;
      starPos[i * 3 + 2] = sr * Math.sin(v) * Math.sin(u);
      const tint = rnd();
      starCol[i * 3] = tint < 0.2 ? 0.65 : 0.95;
      starCol[i * 3 + 1] = tint < 0.2 ? 0.85 : (tint > 0.85 ? 0.82 : 0.96);
      starCol[i * 3 + 2] = tint > 0.85 ? 0.65 : 1.0;
    }
    const sGeo = new THREE.BufferGeometry();
    sGeo.setAttribute('position', new THREE.BufferAttribute(starPos, 3));
    sGeo.setAttribute('color', new THREE.BufferAttribute(starCol, 3));
    const stars = new THREE.Points(sGeo, new THREE.PointsMaterial({ size: 0.085, vertexColors: true, transparent: true, opacity: 0.88, depthWrite: false }));
    grp.add(stars);

    tableAnchor.add(grp);
    return grp;
  })();

  const gridGroup = new THREE.Group();
  const radarMesh = new THREE.Mesh(new THREE.PlaneGeometry(ARENA_R * 2.15, ARENA_R * 2.15), new THREE.MeshBasicMaterial({ map: TEX.radar, transparent: true, opacity: 0.92, depthWrite: false }));
  radarMesh.rotation.x = -Math.PI / 2; radarMesh.position.y = 0.0018; gridGroup.add(radarMesh);
  const scanWaveMat = new THREE.MeshBasicMaterial({ color: 0x10b981, side: THREE.DoubleSide, transparent: true, opacity: 0.6 });
  const scanWave = new THREE.Mesh(new THREE.RingGeometry(0.06, 0.075, 48), scanWaveMat);
  scanWave.rotation.x = -Math.PI / 2; scanWave.position.y = 0.003; gridGroup.add(scanWave);
  tableAnchor.add(gridGroup);

  const trajGroup = new THREE.Group(); scene.add(trajGroup);
  const trajDots = [];
  for (let i = 0; i < 12; i++) {
    const dot = new THREE.Mesh(
      new THREE.SphereGeometry(i === 11 ? 0.007 : 0.0045, 10, 8),
      new THREE.MeshBasicMaterial({ color: i === 11 ? 0xef4444 : 0xf59e0b, transparent: true, opacity: 0.88 })
    );
    dot.visible = false; trajGroup.add(dot); trajDots.push(dot);
  }
  const blastRing = new THREE.Mesh(new THREE.RingGeometry(0.11, 0.128, 36), new THREE.MeshBasicMaterial({ color: 0xef4444, side: THREE.DoubleSide, transparent: true, opacity: 0.72 }));
  blastRing.rotation.x = -Math.PI / 2; blastRing.visible = false; tableAnchor.add(blastRing);

  // ===========================================================================
  // 5. v3.0 未来科幻高精 3D 设施与机甲/悬浮坦克/无人机工厂
  // ===========================================================================
  function mkBar(w, y) {
    const p = new THREE.Group(); p.position.set(0, y, 0);
    p.add(new THREE.Mesh(new THREE.PlaneGeometry(w + 0.006, 0.010), new THREE.MeshBasicMaterial({ color: 0x050912, side: THREE.DoubleSide, transparent: true, opacity: 0.82 })));
    const fm = new THREE.MeshBasicMaterial({ color: 0x10b981, side: THREE.DoubleSide });
    const f = new THREE.Mesh(new THREE.PlaneGeometry(w, 0.0065), fm); f.position.z = 0.001; p.add(f);
    return { pivot: p, fill: f, fillMat: fm, width: w };
  }
  function updBar(bar, ratio, hostile = false) {
    const r = Math.max(0.001, Math.min(1, ratio));
    bar.fill.scale.x = r; bar.fill.position.x = -bar.width * 0.5 * (1 - r);
    bar.fillMat.color.setHex(hostile ? (r > 0.5 ? 0xf59e0b : 0xef4444) : (r > 0.6 ? 0x10b981 : (r > 0.3 ? 0xf59e0b : 0xef4444)));
  }

  function createBuilding(kind, lx, lz, customId = null) {
    const sp = BUILDING_SPECS[kind], [bw, bh, bd] = sp.base;
    const root = new THREE.Group();
    const restY = bh * 0.5 + 0.002;
    root.position.set(lx, restY, lz);

    const gunM = new THREE.MeshStandardMaterial({ map: TEX.armor, color: 0x6b747d, roughness: 0.38, metalness: 0.72 });
    const oliveSteel = new THREE.MeshStandardMaterial({ map: TEX.armor, color: 0x5c6458, roughness: 0.42, metalness: 0.68 });
    const copperM = new THREE.MeshStandardMaterial({ color: 0xb45309, roughness: 0.28, metalness: 0.88 });
    const dkM = new THREE.MeshStandardMaterial({ color: 0x161b24, roughness: 0.34, metalness: 0.85 });
    const hazM = new THREE.MeshStandardMaterial({ map: TEX.hazard, color: 0x6a727a, roughness: 0.58, metalness: 0.42 });
    const cyM = new THREE.MeshBasicMaterial({ color: 0x38bdf8 });
    const cyHi = new THREE.MeshBasicMaterial({ color: 0xa5f3fc });
    const viM = new THREE.MeshBasicMaterial({ color: 0x818cf8 });
    const amM = new THREE.MeshBasicMaterial({ color: 0xf59e0b });

    const baseMat = kind === 'wall' ? hazM.clone() : (kind === 'turret' ? oliveSteel.clone() : gunM.clone());
    const baseMesh = new THREE.Mesh(
      (kind === 'turret' || kind === 'core' || kind === 'tower') ? new THREE.CylinderGeometry(bw * 0.54, bw * 0.72, bh, 8) : new THREE.BoxGeometry(bw, bh, bd),
      baseMat
    );
    baseMesh.castShadow = true; baseMesh.receiveShadow = true; root.add(baseMesh);

    // 底部未来悬浮能量环（反重力开启时泛出科技光）
    const hoverHalo = new THREE.Mesh(
      new THREE.RingGeometry(Math.max(bw, bd) * 0.48, Math.max(bw, bd) * 0.56, 24),
      new THREE.MeshBasicMaterial({ color: 0x38bdf8, side: THREE.DoubleSide, transparent: true, opacity: 0.42 })
    );
    hoverHalo.rotation.x = -Math.PI / 2; hoverHalo.position.y = -bh * 0.48;
    root.add(hoverHalo);

    const tiers = [];
    let turretHead = null, radarDish = null, muzzleFlash = null;
    let coreRingA = null, coreRingB = null, coreRingC = null, coreOrb = null, beaconMat = null, holoHalo = null;

    if (kind === 'turret') {
      // === DEF-TWR 01 双联重型机炮防御塔（严格参照概念图2 & 5：八角液压锚脚基座 + 弹链柱身 + 双联长管重机炮 + 侧挂导弹/弹箱 + 双青光观瞄）===
      for (let i = 0; i < 6; i++) {
        const ang = (i / 6) * Math.PI * 2;
        const strut = new THREE.Mesh(new THREE.BoxGeometry(0.008, 0.022, 0.016), dkM);
        strut.position.set(Math.cos(ang) * bw * 0.56, -bh * 0.14, Math.sin(ang) * bw * 0.56);
        strut.rotation.y = -ang; strut.rotation.z = 0.45;
        root.add(strut);
      }
      const shaft = new THREE.Mesh(new THREE.CylinderGeometry(0.025, 0.029, 0.044, 8), oliveSteel);
      shaft.position.y = bh * 0.5 + 0.022; shaft.castShadow = true; root.add(shaft); tiers.push(shaft);
      // 柱身外挂弯曲金属供弹链 + 顶部装甲环台
      [-0.026, 0.026].forEach(xo => {
        const belt = new THREE.Mesh(new THREE.BoxGeometry(0.007, 0.028, 0.012), dkM);
        belt.position.set(xo, 0.004, 0.004); belt.rotation.z = xo > 0 ? -0.22 : 0.22; shaft.add(belt);
      });
      const collar = new THREE.Mesh(new THREE.CylinderGeometry(0.032, 0.030, 0.014, 8), oliveSteel);
      collar.position.y = 0.024; shaft.add(collar);
      const collarLight = new THREE.Mesh(new THREE.BoxGeometry(0.008, 0.004, 0.005), cyHi);
      collarLight.position.set(-0.028, 0.025, 0.014); shaft.add(collarLight);

      // 旋转炮塔本体 + 双联重管穿甲机炮 + 侧挂装甲弹药荚舱 + 通讯双天线
      turretHead = new THREE.Group(); turretHead.position.y = bh * 0.5 + 0.064;
      const sh = new THREE.Mesh(new THREE.BoxGeometry(0.048, 0.024, 0.056), oliveSteel); sh.castShadow = true; turretHead.add(sh);
      [-0.031, 0.031].forEach(xo => {
        const pod = new THREE.Mesh(new THREE.BoxGeometry(0.016, 0.020, 0.034), oliveSteel); pod.position.set(xo, 0.002, -0.004); pod.castShadow = true; turretHead.add(pod);
        const drum = new THREE.Mesh(new THREE.CylinderGeometry(0.0075, 0.0075, 0.014, 10), dkM); drum.rotation.z = Math.PI / 2; drum.position.set(xo, -0.010, -0.006); turretHead.add(drum);
      });
      // 中央双青色光电火控镜头
      [-0.004, 0.004].forEach(yo => {
        const lens = new THREE.Mesh(new THREE.BoxGeometry(0.007, 0.0042, 0.005), cyHi); lens.position.set(0, yo + 0.001, 0.029); turretHead.add(lens);
      });
      // 双联长管重型穿甲炮管 + 镂空炮口制退器 + 内部充能青光
      [-0.013, 0.013].forEach(xo => {
        const brl = new THREE.Mesh(new THREE.CylinderGeometry(0.0036, 0.0048, 0.058, 8), dkM);
        brl.rotation.x = Math.PI / 2; brl.position.set(xo, 0.001, 0.048); brl.castShadow = true; turretHead.add(brl);
        const brake = new THREE.Mesh(new THREE.BoxGeometry(0.0082, 0.0082, 0.014), oliveSteel);
        brake.position.set(xo, 0.001, 0.072); turretHead.add(brake);
        const glow = new THREE.Mesh(new THREE.BoxGeometry(0.0042, 0.003, 0.014), cyM);
        glow.position.set(xo, 0.013, -0.012); turretHead.add(glow);
      });
      // 双联橙蓝混合炮口烈焰
      muzzleFlash = new THREE.Group(); muzzleFlash.position.set(0, 0.001, 0.084);
      [-0.013, 0.013].forEach(xo => {
        const fOuter = new THREE.Mesh(new THREE.ConeGeometry(0.009, 0.028, 7), new THREE.MeshBasicMaterial({ color: 0xfb923c, transparent: true, opacity: 0.9 }));
        fOuter.rotation.x = Math.PI / 2; fOuter.position.set(xo, 0, 0.010); muzzleFlash.add(fOuter);
        const fCore = new THREE.Mesh(new THREE.SphereGeometry(0.006, 6, 6), cyHi); fCore.position.set(xo, 0, 0); muzzleFlash.add(fCore);
      });
      muzzleFlash.visible = false; turretHead.add(muzzleFlash);
      // 后置双通讯天线（作为轻量自转雷达节点）
      radarDish = new THREE.Group(); radarDish.position.set(0.018, 0.022, -0.020);
      const ant1 = new THREE.Mesh(new THREE.CylinderGeometry(0.0007, 0.001, 0.028, 5), dkM); radarDish.add(ant1);
      turretHead.add(radarDish);
      root.add(turretHead);
    } else if (kind === 'wall') {
      // === 03号 双层重装堡垒城墙（严格参照概念图1：前斜厚装甲墩 + 5根重型肋柱 + 顶层栈道 + 冰蓝发光能量胸墙 + 4挺自动哨戒机枪/探照灯）===
      // 5 根前坡重型装甲扶壁肋柱
      [-0.064, -0.032, 0, 0.032, 0.064].forEach(xo => {
        const buttress = new THREE.Mesh(new THREE.BoxGeometry(0.012, bh * 1.15, bd * 0.42), gunM);
        buttress.position.set(xo, 0.002, bd * 0.48); buttress.rotation.x = -0.18; buttress.castShadow = true; root.add(buttress);
      });
      // 前后两排顶层重甲女墙 + 冰蓝透明能量玻璃护盾栏（可逐层被炸飞！）
      [-bd * 0.36, bd * 0.36].forEach((zo, idx) => {
        const parapet = new THREE.Mesh(new THREE.BoxGeometry(bw * 0.98, 0.022, 0.016), gunM.clone());
        parapet.position.set(0, bh * 0.5 + 0.011, zo); parapet.castShadow = true;
        const glassShield = new THREE.Mesh(
          new THREE.BoxGeometry(bw * 0.94, 0.012, 0.004),
          new THREE.MeshBasicMaterial({ map: TEX.shieldHex, color: 0x7dd3fc, transparent: true, opacity: 0.78, side: THREE.DoubleSide })
        );
        glassShield.position.y = 0.017; parapet.add(glassShield);
        // 墙顶微型遥控机枪 / 光电探照灯
        [-0.048, 0.048].forEach(gx => {
          const mg = new THREE.Mesh(new THREE.BoxGeometry(0.007, 0.007, 0.014), dkM);
          mg.position.set(gx, 0.016, idx === 1 ? 0.004 : -0.004); parapet.add(mg);
          const opt = new THREE.Mesh(new THREE.SphereGeometry(0.0028, 6, 6), cyHi);
          opt.position.set(gx * 0.4, 0.016, idx === 1 ? 0.006 : -0.006); parapet.add(opt);
        });
        root.add(parapet); tiers.push(parapet);
      });
    } else if (kind === 'tower') {
      // === 特斯拉高压电弧塔 TESLA（严格参照概念图3 & 4：4根斜撑钢架腿 + 铜绕感应线圈塔身 + 发光青色电容环 + 顶球发射极 + 外圈放电环与6根电弧针）===
      for (let i = 0; i < 4; i++) {
        const ang = (i / 4) * Math.PI * 2 + Math.PI * 0.25;
        const leg = new THREE.Mesh(new THREE.BoxGeometry(0.010, 0.068, 0.012), gunM);
        leg.position.set(Math.cos(ang) * 0.032, bh * 0.5 + 0.022, Math.sin(ang) * 0.032);
        leg.rotation.y = -ang; leg.rotation.z = 0.42; leg.castShadow = true; root.add(leg);
      }
      // 中央铜绕感应线圈柱 + 钢桁架框
      const coilCore = new THREE.Mesh(new THREE.CylinderGeometry(0.014, 0.019, 0.098, 12), copperM);
      coilCore.position.y = bh * 0.5 + 0.050; coilCore.castShadow = true; root.add(coilCore); tiers.push(coilCore);
      // 3 层发光青色高压蓄能环
      [0.022, 0.056, 0.088].forEach((ry, idx) => {
        const ring = new THREE.Mesh(new THREE.TorusGeometry(0.024 - idx * 0.002, 0.0024, 8, 20), cyHi);
        ring.rotation.x = Math.PI / 2; ring.position.y = ry - 0.048; coilCore.add(ring);
      });
      // 顶部高压放电球 + 轨道放电金属环 + 6 根高能电弧发射针
      const emitterTop = new THREE.Group();
      emitterTop.position.y = bh * 0.5 + 0.122;
      const orb = new THREE.Mesh(new THREE.SphereGeometry(0.020, 14, 12), new THREE.MeshStandardMaterial({ color: 0x64748b, emissive: 0x38bdf8, emissiveIntensity: 0.75, roughness: 0.18, metalness: 0.92 }));
      emitterTop.add(orb);
      const eqRing = new THREE.Mesh(new THREE.TorusGeometry(0.031, 0.0032, 8, 24), gunM);
      eqRing.rotation.x = Math.PI / 2; emitterTop.add(eqRing);
      holoHalo = new THREE.Mesh(new THREE.TorusGeometry(0.035, 0.0018, 6, 24), new THREE.MeshBasicMaterial({ color: 0x93c5fd, transparent: true, opacity: 0.85 }));
      holoHalo.rotation.x = Math.PI / 2; emitterTop.add(holoHalo);
      for (let i = 0; i < 6; i++) {
        const ang = (i / 6) * Math.PI * 2;
        const rod = new THREE.Mesh(new THREE.CylinderGeometry(0.0014, 0.0028, 0.022, 6), copperM);
        rod.position.set(Math.cos(ang) * 0.022, 0.014, Math.sin(ang) * 0.022);
        rod.rotation.y = -ang; rod.rotation.z = -0.58;
        emitterTop.add(rod);
        const tip = new THREE.Mesh(new THREE.SphereGeometry(0.0032, 6, 6), cyHi);
        tip.position.set(Math.cos(ang) * 0.030, 0.024, Math.sin(ang) * 0.030);
        emitterTop.add(tip);
      }
      root.add(emitterTop); tiers.push(emitterTop);
      coreOrb = orb;
    } else if (kind === 'core') {
      const ro = bw * 0.44;
      [0, Math.PI * 0.5, Math.PI, Math.PI * 1.5].forEach(ang => {
        const py = new THREE.Mesh(new THREE.BoxGeometry(0.017, 0.072, 0.022), dkM.clone());
        py.position.set(Math.cos(ang) * ro, bh * 0.5 + 0.032, Math.sin(ang) * ro);
        py.rotation.y = -ang; py.rotation.z = 0.24; py.castShadow = true;
        const cd = new THREE.Mesh(new THREE.BoxGeometry(0.006, 0.060, 0.006), cyM); cd.position.x = -0.008; py.add(cd);
        root.add(py); tiers.push(py);
      });
      coreRingA = new THREE.Mesh(new THREE.TorusGeometry(0.040, 0.0045, 10, 32), new THREE.MeshStandardMaterial({ color: 0x94a3b8, metalness: 0.92, roughness: 0.14 }));
      coreRingA.position.y = bh * 0.5 + 0.056; root.add(coreRingA);
      coreRingB = new THREE.Mesh(new THREE.TorusGeometry(0.031, 0.0035, 10, 28), cyM);
      coreRingB.position.y = bh * 0.5 + 0.056; root.add(coreRingB);
      coreRingC = new THREE.Mesh(new THREE.TorusGeometry(0.023, 0.0028, 8, 24), viM);
      coreRingC.position.y = bh * 0.5 + 0.056; root.add(coreRingC);
      coreOrb = new THREE.Mesh(new THREE.IcosahedronGeometry(0.018, 1), new THREE.MeshBasicMaterial({ color: 0xfde047 }));
      coreOrb.position.y = bh * 0.5 + 0.056; root.add(coreOrb);
      const bm = new THREE.Mesh(
        new THREE.CylinderGeometry(0.005, 0.020, 0.19, 14, 1, true),
        new THREE.MeshBasicMaterial({ color: 0x22d3ee, transparent: true, opacity: 0.22, side: THREE.DoubleSide, depthWrite: false })
      );
      bm.position.y = bh * 0.5 + 0.135; root.add(bm);
    }

    const bar = mkBar(Math.max(0.064, bw * 0.88), sp.totalH - bh * 0.5 + 0.032);
    root.add(bar.pivot);

    const rec = {
      id: customId || Math.random().toString(36).slice(2, 10), kind, root, isHD: false, baseMat, baseColor: baseMat.color.clone(), hoverHalo,
      baseSize: new THREE.Vector3(bw, bh, bd), totalH: sp.totalH, mass: sp.mass, maxHp: sp.hp, hp: sp.hp, destroyed: false,
      restPos: new THREE.Vector3(lx, restY, lz), vel: new THREE.Vector3(), tiltX: 0, tiltZ: 0, angVelX: 0, angVelZ: 0,
      intTiltX: 0, intTiltZ: 0, intHeight: 0, hoverPhase: Math.random() * Math.PI * 2,
      tiers, initialTierCount: tiers.length, turretHead, radarDish, muzzleFlash, muzzleTimer: 0, turretCooldown: 0.28, turretRecoil: 0,
      coreRingA, coreRingB, coreRingC, coreOrb, beaconMat, holoHalo, smokeAccum: 0, healthBar: bar, flashTimer: 0
    };
    if (HD_CACHE[kind]) mountHDBuilding(rec, HD_CACHE[kind]);
    return rec;
  }

  function createUnit(kind, lx, lz) {
    const sp = UNIT_SPECS[kind], root = new THREE.Group();
    root.position.set(lx, sp.alt, lz);
    const bp = new THREE.Group(); root.add(bp);
    const slateArmor = new THREE.MeshStandardMaterial({ map: TEX.armor, color: 0x525b66, roughness: 0.36, metalness: 0.72 });
    const oliveHull = new THREE.MeshStandardMaterial({ map: TEX.armor, color: 0x5a6554, roughness: 0.40, metalness: 0.62 });
    const dkM = new THREE.MeshStandardMaterial({ color: 0x181d26, roughness: 0.34, metalness: 0.84 });
    const suitM = new THREE.MeshStandardMaterial({ color: 0x222730, roughness: 0.65, metalness: 0.25 });
    const cyM = new THREE.MeshBasicMaterial({ color: 0x38bdf8 });
    const cyHi = new THREE.MeshBasicMaterial({ color: 0x7dd3fc });
    const visorM = new THREE.MeshStandardMaterial({ color: 0xf59e0b, emissive: 0xd97706, emissiveIntensity: 0.85, roughness: 0.12, metalness: 0.9 });
    const jetM = new THREE.MeshBasicMaterial({ color: 0xfb923c });
    const whM = new THREE.MeshBasicMaterial({ color: 0xf8fafc });
    const ylM = new THREE.MeshBasicMaterial({ color: 0xfacc15 });
    let legL = null, legR = null, rotors = [], muzzleFlash = null, armorMat = slateArmor;

    if (kind === 'mech') {
      // === 未来重装电磁突击兵（严格参照概念图2：琥珀金面罩头盔 + 炭灰外骨骼护甲 + 胸挂青色电池 + 发光电磁突击步枪）===
      armorMat = slateArmor;
      // 双腿：大腿战术绑带 + 护膝 + 装甲胫甲 + 重型战靴
      const buildLeg = (sx) => {
        const g = new THREE.Group(); g.position.set(sx * 0.0068, 0.022, 0);
        const thigh = new THREE.Mesh(new THREE.BoxGeometry(0.0068, 0.011, 0.0072), suitM); thigh.position.y = -0.005; g.add(thigh);
        const thighPlate = new THREE.Mesh(new THREE.BoxGeometry(0.0074, 0.007, 0.0045), slateArmor); thighPlate.position.set(sx * 0.001, -0.005, 0.002); g.add(thighPlate);
        const knee = new THREE.Mesh(new THREE.BoxGeometry(0.0064, 0.0045, 0.005), slateArmor); knee.position.set(0, -0.011, 0.003); g.add(knee);
        const greave = new THREE.Mesh(new THREE.BoxGeometry(0.0068, 0.010, 0.0076), slateArmor); greave.position.y = -0.0165; g.add(greave);
        const boot = new THREE.Mesh(new THREE.BoxGeometry(0.0072, 0.0042, 0.0125), dkM); boot.position.set(0, -0.0205, 0.0025); g.add(boot);
        return g;
      };
      legL = buildLeg(-1); bp.add(legL);
      legR = buildLeg(1); bp.add(legR);

      // 腰封、弹药包与腹甲
      const pelvis = new THREE.Mesh(new THREE.BoxGeometry(0.018, 0.007, 0.011), suitM); pelvis.position.y = 0.0245; bp.add(pelvis);
      [-0.010, 0.010].forEach(xo => {
        const pouch = new THREE.Mesh(new THREE.BoxGeometry(0.0035, 0.0055, 0.0065), dkM); pouch.position.set(xo, 0.0255, 0.001); bp.add(pouch);
      });

      // 战术防弹胸甲 + 胸前双发光青色能量槽 + 肩后天线
      const torso = new THREE.Mesh(new THREE.BoxGeometry(0.019, 0.0165, 0.0125), slateArmor); torso.position.y = 0.035; torso.castShadow = true; bp.add(torso);
      [-0.003, 0.001].forEach(xo => {
        const cell = new THREE.Mesh(new THREE.BoxGeometry(0.0022, 0.0055, 0.0022), cyM); cell.position.set(xo, 0.0365, 0.0068); bp.add(cell);
      });
      const backPack = new THREE.Mesh(new THREE.BoxGeometry(0.013, 0.013, 0.0055), dkM); backPack.position.set(0, 0.036, -0.0082); bp.add(backPack);
      const backAnt = new THREE.Mesh(new THREE.CylinderGeometry(0.0006, 0.0008, 0.011, 5), dkM); backAnt.position.set(-0.0075, 0.045, -0.007); bp.add(backAnt);

      // 战术全盔 + 琥珀金反光护目镜 + 呼吸面罩青光 + 通讯天线 + 侧置光电目镜
      const helm = new THREE.Mesh(new THREE.SphereGeometry(0.0078, 12, 10), slateArmor); helm.position.set(0, 0.0495, 0.0005); helm.castShadow = true; bp.add(helm);
      const visor = new THREE.Mesh(new THREE.BoxGeometry(0.0112, 0.0046, 0.0055), visorM); visor.position.set(0, 0.0498, 0.0055); bp.add(visor);
      const jaw = new THREE.Mesh(new THREE.BoxGeometry(0.0075, 0.0038, 0.0058), dkM); jaw.position.set(0, 0.0455, 0.005); bp.add(jaw);
      const jawGlow = new THREE.Mesh(new THREE.BoxGeometry(0.0038, 0.0018, 0.002), cyM); jawGlow.position.set(0, 0.0462, 0.0078); bp.add(jawGlow);
      const helmAnt = new THREE.Mesh(new THREE.CylinderGeometry(0.0005, 0.0007, 0.010, 5), dkM); helmAnt.position.set(0.0078, 0.055, -0.001); bp.add(helmAnt);
      const helmOpt = new THREE.Mesh(new THREE.SphereGeometry(0.0018, 6, 6), cyHi); helmOpt.position.set(-0.0075, 0.0525, 0.0035); bp.add(helmOpt);

      // 双肩护甲 + 双臂持枪姿势
      [-0.013, 0.013].forEach(xo => {
        const paul = new THREE.Mesh(new THREE.BoxGeometry(0.0072, 0.0085, 0.0095), slateArmor); paul.position.set(xo, 0.0395, 0); paul.castShadow = true; bp.add(paul);
        const arm = new THREE.Mesh(new THREE.BoxGeometry(0.0052, 0.0052, 0.013), suitM); arm.position.set(xo * 0.88, 0.033, 0.0075); arm.rotation.x = 0.2; bp.add(arm);
      });

      // 手持发光电磁步枪（长导轨 + 顶部瞄具 + 青色分段电磁线圈 + 青光弹匣 + 枪口青焰）
      const rifle = new THREE.Group();
      rifle.position.set(0.005, 0.0325, 0.016);
      const rBody = new THREE.Mesh(new THREE.BoxGeometry(0.0046, 0.0068, 0.030), dkM); rifle.add(rBody);
      const rBarrel = new THREE.Mesh(new THREE.CylinderGeometry(0.0014, 0.0016, 0.010, 6), dkM); rBarrel.rotation.x = Math.PI / 2; rBarrel.position.set(0, 0.0005, 0.018); rifle.add(rBarrel);
      const rRailGlow = new THREE.Mesh(new THREE.BoxGeometry(0.0050, 0.0024, 0.012), cyHi); rRailGlow.position.set(0, 0.0018, 0.007); rifle.add(rRailGlow);
      const rScope = new THREE.Mesh(new THREE.BoxGeometry(0.0034, 0.0034, 0.009), slateArmor); rScope.position.set(0, 0.0052, -0.001); rifle.add(rScope);
      const rMag = new THREE.Mesh(new THREE.BoxGeometry(0.0032, 0.0085, 0.0052), dkM); rMag.position.set(0, -0.0065, -0.001); rMag.rotation.x = 0.16; rifle.add(rMag);
      const rMagGlow = new THREE.Mesh(new THREE.BoxGeometry(0.0036, 0.0045, 0.0018), cyM); rMagGlow.position.set(0, -0.0065, -0.001); rifle.add(rMagGlow);
      bp.add(rifle);

      muzzleFlash = new THREE.Mesh(new THREE.SphereGeometry(0.0075, 6, 6), new THREE.MeshBasicMaterial({ color: 0x7dd3fc }));
      muzzleFlash.position.set(0.005, 0.033, 0.041); muzzleFlash.visible = false; bp.add(muzzleFlash);
    } else if (kind === 'tank') {
      // === MBT-X9 重型电磁主战坦克（严格参照概念图1：暗灰折面重甲 + 发光青圈负重轮与青光履带 + 分叉电磁轨道主炮 + 炮塔双侧机炮 + 尾部橙焰喷口）===
      armorMat = slateArmor;
      // 主车体 + 倾斜前装甲 + 双白光大灯 + 尾翼引擎排烟口
      const hull = new THREE.Mesh(new THREE.BoxGeometry(0.040, 0.0145, 0.064), slateArmor); hull.position.set(0, 0.0145, 0); hull.castShadow = true; bp.add(hull);
      const glacis = new THREE.Mesh(new THREE.BoxGeometry(0.034, 0.008, 0.018), dkM); glacis.position.set(0, 0.015, 0.030); glacis.rotation.x = 0.42; bp.add(glacis);
      [-0.014, 0.014].forEach(xo => {
        const hl = new THREE.Mesh(new THREE.BoxGeometry(0.0045, 0.0025, 0.002), whM); hl.position.set(xo, 0.0175, 0.0345); bp.add(hl);
        const exh = new THREE.Mesh(new THREE.CylinderGeometry(0.0028, 0.0034, 0.006, 8), jetM); exh.rotation.x = Math.PI / 2; exh.position.set(xo * 0.72, 0.017, -0.034); bp.add(exh);
      });

      // 左右重型侧裙装甲板 + 发光青色电路履带 + 每侧 5 个青光发光负重轮！
      [-1, 1].forEach(sx => {
        const trackBox = new THREE.Mesh(new THREE.BoxGeometry(0.0095, 0.0125, 0.068), dkM);
        trackBox.position.set(sx * 0.0225, 0.0075, 0); bp.add(trackBox);
        // 侧裙反应装甲分块
        const skirt = new THREE.Mesh(new THREE.BoxGeometry(0.0045, 0.011, 0.056), slateArmor);
        skirt.position.set(sx * 0.0268, 0.0135, 0); skirt.castShadow = true; bp.add(skirt);
        // 前后履带青色发光电弧纹路
        const frontTreadGlow = new THREE.Mesh(new THREE.BoxGeometry(0.0102, 0.0085, 0.008), cyM);
        frontTreadGlow.position.set(sx * 0.0225, 0.0085, 0.0325); bp.add(frontTreadGlow);
        const bottomTrackGlow = new THREE.Mesh(new THREE.BoxGeometry(0.0102, 0.002, 0.062), cyM);
        bottomTrackGlow.position.set(sx * 0.0225, 0.0018, 0); bp.add(bottomTrackGlow);
        // 5 对青色发光轮毂负重轮
        for (let w = 0; w < 5; w++) {
          const wz = -0.022 + w * 0.011;
          const wheel = new THREE.Mesh(new THREE.CylinderGeometry(0.0048, 0.0048, 0.0098, 10), dkM);
          wheel.rotation.z = Math.PI / 2; wheel.position.set(sx * 0.0225, 0.0055, wz); bp.add(wheel);
          const rim = new THREE.Mesh(new THREE.TorusGeometry(0.0036, 0.0011, 6, 12), cyHi);
          rim.rotation.y = Math.PI / 2; rim.position.set(sx * 0.0276, 0.0055, wz); bp.add(rim);
        }
      });

      // 多面隐身重甲炮塔 + 顶部三光电传感器 + 双天线 + 炮塔双侧联装副机炮
      const turret = new THREE.Group();
      turret.position.set(0, 0.0265, -0.003);
      const tMain = new THREE.Mesh(new THREE.BoxGeometry(0.036, 0.0135, 0.036), slateArmor); tMain.castShadow = true; turret.add(tMain);
      const tCheekL = new THREE.Mesh(new THREE.BoxGeometry(0.008, 0.011, 0.024), slateArmor); tCheekL.position.set(-0.019, -0.001, 0.003); tCheekL.rotation.y = 0.25; turret.add(tCheekL);
      const tCheekR = new THREE.Mesh(new THREE.BoxGeometry(0.008, 0.011, 0.024), slateArmor); tCheekR.position.set(0.019, -0.001, 0.003); tCheekR.rotation.y = -0.25; turret.add(tCheekR);
      const cupola = new THREE.Mesh(new THREE.CylinderGeometry(0.0075, 0.0085, 0.0045, 10), dkM); cupola.position.set(0, 0.0085, -0.002); turret.add(cupola);
      const cupolaGlow = new THREE.Mesh(new THREE.TorusGeometry(0.0068, 0.001, 6, 12), cyM); cupolaGlow.rotation.x = Math.PI / 2; cupolaGlow.position.set(0, 0.0088, -0.002); turret.add(cupolaGlow);

      // 顶部光电观瞄仪与双通信天线
      [[-0.010, 0.010, 0.008], [0.010, 0.010, 0.006], [0, 0.0135, -0.010]].forEach(([ox, oy, oz]) => {
        const pod = new THREE.Mesh(new THREE.BoxGeometry(0.0055, 0.0055, 0.0055), dkM); pod.position.set(ox, oy, oz); turret.add(pod);
        const lens = new THREE.Mesh(new THREE.BoxGeometry(0.003, 0.0024, 0.0015), cyHi); lens.position.set(ox, oy, oz + 0.003); turret.add(lens);
      });
      [-0.013, 0.013].forEach(xo => {
        const ant = new THREE.Mesh(new THREE.CylinderGeometry(0.0005, 0.0007, 0.022, 5), dkM); ant.position.set(xo, 0.017, -0.014); turret.add(ant);
        // 炮塔两侧双联装防步兵/防空副机炮
        const mgBase = new THREE.Mesh(new THREE.BoxGeometry(0.006, 0.006, 0.008), dkM); mgBase.position.set(xo * 1.75, 0.001, 0.002); turret.add(mgBase);
        const mgB = new THREE.Mesh(new THREE.CylinderGeometry(0.001, 0.0012, 0.016, 6), dkM); mgB.rotation.x = Math.PI / 2; mgB.position.set(xo * 1.85, 0.001, 0.012); turret.add(mgB);
      });

      // 分叉式双轨道电磁主炮 + 中央炫目青色加速线圈！
      [-0.0032, 0.0032].forEach(xo => {
        const rail = new THREE.Mesh(new THREE.BoxGeometry(0.0032, 0.0064, 0.048), dkM);
        rail.position.set(xo, 0.0005, 0.036); rail.castShadow = true; turret.add(rail);
      });
      const railCore = new THREE.Mesh(new THREE.BoxGeometry(0.0028, 0.0036, 0.044), cyHi);
      railCore.position.set(0, 0.0005, 0.035); turret.add(railCore);
      bp.add(turret);

      muzzleFlash = new THREE.Mesh(new THREE.SphereGeometry(0.012, 8, 8), new THREE.MeshBasicMaterial({ color: 0x67e8f9 }));
      muzzleFlash.position.set(0, 0.027, 0.062); muzzleFlash.visible = false; bp.add(muzzleFlash);
    } else {
      // === VTOL-07 HOUND 四发倾转涵道重装炮艇（严格参照概念图3：橄榄灰隐身机身 + 纵列座舱 + 四翼尖蓝光涵道涡扇 + 翼下火箭巢/6枚导弹 + 机头六管加特林 + V型双垂尾）===
      armorMat = oliveHull;
      // 主隐身机身 + 纵列玻璃装甲座舱 + 双进气道 + 尾部双喷口
      const fuse = new THREE.Mesh(new THREE.BoxGeometry(0.024, 0.015, 0.072), oliveHull); fuse.castShadow = true; bp.add(fuse);
      const nose = new THREE.Mesh(new THREE.BoxGeometry(0.018, 0.011, 0.020), oliveHull); nose.position.set(0, -0.002, 0.042); nose.rotation.x = 0.14; bp.add(nose);
      const canopy = new THREE.Mesh(
        new THREE.BoxGeometry(0.015, 0.0085, 0.026),
        new THREE.MeshStandardMaterial({ color: 0x0f2940, emissive: 0x0ea5e9, emissiveIntensity: 0.22, roughness: 0.12, metalness: 0.92 })
      );
      canopy.position.set(0, 0.0082, 0.026); canopy.rotation.x = 0.22; bp.add(canopy);
      [-0.006, 0.006].forEach(xo => {
        const intake = new THREE.Mesh(new THREE.BoxGeometry(0.0065, 0.007, 0.014), dkM); intake.position.set(xo * 1.9, 0.004, 0.010); bp.add(intake);
        const exhaust = new THREE.Mesh(new THREE.CylinderGeometry(0.0032, 0.004, 0.010, 8), dkM); exhaust.rotation.x = Math.PI / 2; exhaust.position.set(xo, 0.001, -0.040); bp.add(exhaust);
      });

      // V 型双垂尾翼
      [-1, 1].forEach(sx => {
        const vtail = new THREE.Mesh(new THREE.BoxGeometry(0.0028, 0.020, 0.016), oliveHull);
        vtail.position.set(sx * 0.016, 0.011, -0.032);
        vtail.rotation.z = -sx * 0.35;
        bp.add(vtail);
        const hstab = new THREE.Mesh(new THREE.BoxGeometry(0.022, 0.0025, 0.010), oliveHull);
        hstab.position.set(sx * 0.018, 0.002, -0.032);
        bp.add(hstab);
      });

      // 前主翼 + 后副翼 + 四角倾转涵道涡扇引擎（蓝光进气环 + 高速旋转金属扇叶！）
      const fanConfigs = [
        [-1, 1, 0.040, 0.014, 0.030], [1, 1, 0.040, 0.014, 0.030],
        [-1, -1, 0.034, -0.018, 0.022], [1, -1, 0.034, -0.018, 0.022]
      ];
      fanConfigs.forEach(([sx, isFront, spanX, posZ, wingChord]) => {
        const wing = new THREE.Mesh(new THREE.BoxGeometry(spanX, 0.0036, isFront > 0 ? 0.018 : 0.012), oliveHull);
        wing.position.set(sx * (spanX * 0.5 + 0.006), 0.004, posZ);
        wing.rotation.y = sx * (isFront > 0 ? -0.14 : 0.16);
        wing.castShadow = true; bp.add(wing);

        const nac = new THREE.Group();
        nac.position.set(sx * (spanX + 0.010), 0.003, posZ);
        const shroud = new THREE.Mesh(new THREE.CylinderGeometry(0.011, 0.0095, 0.019, 14, 1, true), dkM);
        nac.add(shroud);
        const rimGlow = new THREE.Mesh(new THREE.TorusGeometry(0.0102, 0.0014, 6, 16), cyHi);
        rimGlow.rotation.x = Math.PI / 2; rimGlow.position.y = 0.009; nac.add(rimGlow);
        const exhaustGlow = new THREE.Mesh(new THREE.TorusGeometry(0.0082, 0.0012, 6, 14), cyM);
        exhaustGlow.rotation.x = Math.PI / 2; exhaustGlow.position.y = -0.009; nac.add(exhaustGlow);
        // 倾转涵道底部蓝白喷射尾焰（概念图6特征！）
        const plume = new THREE.Mesh(
          new THREE.ConeGeometry(0.0068, 0.022, 8),
          new THREE.MeshBasicMaterial({ color: 0x7dd3fc, transparent: true, opacity: 0.72 })
        );
        plume.rotation.x = Math.PI; plume.position.y = -0.020; nac.add(plume);

        const fanHub = new THREE.Group(); fanHub.position.y = 0.004;
        const b1 = new THREE.Mesh(new THREE.BoxGeometry(0.017, 0.0012, 0.0032), slateArmor);
        const b2 = new THREE.Mesh(new THREE.BoxGeometry(0.0032, 0.0012, 0.017), slateArmor);
        fanHub.add(b1); fanHub.add(b2);
        nac.add(fanHub);
        rotors.push(fanHub);
        bp.add(nac);

        // 前主翼下方挂载：19联火箭弹发射巢 + 3枚带黄环涂装 AGM 反装甲导弹！
        if (isFront > 0) {
          const rPod = new THREE.Mesh(new THREE.CylinderGeometry(0.0048, 0.0048, 0.015, 8), dkM);
          rPod.rotation.x = Math.PI / 2; rPod.position.set(sx * 0.022, -0.004, posZ + 0.002); bp.add(rPod);
          for (let m = 0; m < 3; m++) {
            const mx = sx * (0.030 + m * 0.0042);
            const msl = new THREE.Mesh(new THREE.CylinderGeometry(0.0015, 0.0015, 0.022, 6), dkM);
            msl.rotation.x = Math.PI / 2; msl.position.set(mx, -0.0045 - (m === 1 ? 0.0025 : 0), posZ + 0.004); bp.add(msl);
            const band = new THREE.Mesh(new THREE.CylinderGeometry(0.0017, 0.0017, 0.0028, 6), ylM);
            band.rotation.x = Math.PI / 2; band.position.set(mx, -0.0045 - (m === 1 ? 0.0025 : 0), posZ + 0.010); bp.add(band);
          }
        }
      });

      // 机头下颌 FLIR 光电球 + 六管旋转加特林机炮 + 炮口闪焰
      const flir = new THREE.Mesh(new THREE.SphereGeometry(0.0045, 8, 8), dkM); flir.position.set(0, -0.008, 0.044); bp.add(flir);
      const flirLens = new THREE.Mesh(new THREE.SphereGeometry(0.002, 6, 6), cyHi); flirLens.position.set(0, -0.008, 0.048); bp.add(flirLens);
      const gatling = new THREE.Mesh(new THREE.CylinderGeometry(0.0024, 0.0028, 0.024, 8), dkM);
      gatling.rotation.x = Math.PI / 2; gatling.position.set(0, -0.011, 0.036); bp.add(gatling);

      muzzleFlash = new THREE.Mesh(new THREE.SphereGeometry(0.009, 6, 6), new THREE.MeshBasicMaterial({ color: 0xfef08a }));
      muzzleFlash.position.set(0, -0.011, 0.052); muzzleFlash.visible = false; bp.add(muzzleFlash);
    }

    const bar = mkBar(kind === 'tank' ? 0.056 : (kind === 'drone' ? 0.056 : 0.038), kind === 'tank' ? 0.068 : (kind === 'drone' ? 0.052 : 0.072));
    root.add(bar.pivot);
    const uRec = {
      id: Math.random().toString(36).slice(2), kind, root, bodyPivot: bp, isHD: false, armorMat,
      hp: sp.hp, maxHp: sp.hp, dead: false, speed: sp.speed, range: sp.range, dmg: sp.dmg, cdMax: sp.cd, alt: sp.alt,
      walkPhase: Math.random() * Math.PI * 2, attackCooldown: 0.3, flashTimer: 0, muzzleFlash, muzzleTimer: 0,
      legL, legR, rotors, healthBar: bar, shotIndex: 0
    };
    if (HD_CACHE[kind]) mountHDUnit(uRec, HD_CACHE[kind]);
    return uRec;
  }

  // ===========================================================================
  // 6. 实体池、拟真多阶段爆炸系统与刚体碎片碰撞物理
  // ===========================================================================
  let buildings = [], units = [], projectiles = [], debrisList = [], firePuffs = [], shockRings = [], scorches = [], muzzleRings = [], lightningArcs = [];

  const BRASS_MAT = new THREE.MeshStandardMaterial({ color: 0xeab308, metalness: 0.92, roughness: 0.22 });
  const CASING_GEO = new THREE.CylinderGeometry(0.0014, 0.0015, 0.0068, 6);

  /// 抛壳物理特效：金黄黄铜弹壳从抛壳窗/机腹侧抛旋飞，撞击真实桌面多次弹跳（概念图5 & 6）
  function spawnShellCasing(pos, ejectDir, count = 2) {
    if (debrisList.length > 95) return;
    for (let i = 0; i < count; i++) {
      const m = new THREE.Mesh(CASING_GEO, BRASS_MAT);
      m.position.copy(pos).add(new THREE.Vector3((Math.random() - 0.5) * 0.008, (Math.random() - 0.5) * 0.006, (Math.random() - 0.5) * 0.008));
      tableAnchor.add(m);
      const d = ejectDir.clone().normalize();
      const vel = new THREE.Vector3(
        d.x * (0.28 + Math.random() * 0.22) + (Math.random() - 0.5) * 0.14,
        0.22 + Math.random() * 0.20,
        d.z * (0.28 + Math.random() * 0.22) + (Math.random() - 0.5) * 0.14
      );
      debrisList.push({
        mesh: m, vel,
        angVel: new THREE.Vector3((Math.random() - 0.5) * 28, (Math.random() - 0.5) * 24, (Math.random() - 0.5) * 28),
        age: 0, maxLife: 3.4, radius: 0.0032, halfY: 0.0022, restitution: 0.48, floating: false, isSpark: true
      });
    }
  }

  /// 炮口空气压力冲击环（概念图5特征：开炮瞬间垂直炮口向外急速扩张消散）
  function spawnMuzzleRing(pos, dir, hex = 0xe2e8f0) {
    const mat = new THREE.MeshBasicMaterial({ color: hex, side: THREE.DoubleSide, transparent: true, opacity: 0.72 });
    const m = new THREE.Mesh(new THREE.RingGeometry(0.007, 0.0115, 18), mat);
    m.position.copy(pos);
    const q = new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 0, 1), dir.clone().normalize());
    m.quaternion.copy(q);
    tableAnchor.add(m);
    muzzleRings.push({ mesh: m, mat, dir: dir.clone().normalize(), age: 0, duration: 0.19, maxScale: 3.4 });
  }

  /// 特斯拉高压电弧塔立体分支闪电链（概念图3特征：主锯齿电弧 + 双分支副电弧 + 蓝紫闪光 + 地面电浆环 + 焊花四溅）
  function spawnTeslaArc(fromPos, toPos) {
    const buildBolt = (a, b, segs, jitter, col) => {
      const pts = [];
      for (let i = 0; i <= segs; i++) {
        const t = i / segs;
        const p = new THREE.Vector3().lerpVectors(a, b, t);
        if (i > 0 && i < segs) {
          const env = Math.sin(t * Math.PI);
          p.x += (Math.random() - 0.5) * jitter * env;
          p.y += (Math.random() - 0.5) * jitter * 0.7 * env;
          p.z += (Math.random() - 0.5) * jitter * env;
        }
        pts.push(p);
      }
      const geo = new THREE.BufferGeometry().setFromPoints(pts);
      const mat = new THREE.LineBasicMaterial({ color: col, transparent: true, opacity: 0.96 });
      const line = new THREE.Line(geo, mat);
      tableAnchor.add(line);
      return { line, mat, pts };
    };
    const grp = [];
    const mainBolt = buildBolt(fromPos, toPos, 9, 0.042, 0xe0f2fe);
    grp.push(mainBolt);
    grp.push(buildBolt(fromPos, toPos, 8, 0.056, 0x818cf8));
    // 2 条中段电弧分支叉
    for (let k = 0; k < 2; k++) {
      const mid = mainBolt.pts[2 + k * 3];
      const forkEnd = mid.clone().add(new THREE.Vector3((Math.random() - 0.5) * 0.09, -0.04 - Math.random() * 0.05, (Math.random() - 0.5) * 0.09));
      grp.push(buildBolt(mid, forkEnd, 4, 0.026, 0x93c5fd));
    }
    lightningArcs.push({ bolts: grp, age: 0, duration: 0.24 });
    triggerDynamicLight(toPos, 0x818cf8, 7.2, 0.22);
    spawnGroundRing(new THREE.Vector3(toPos.x, 0.005, toPos.z), 0x60a5fa, 5.2, 0.28);
    spawnSparks(toPos, 0xfb923c, 8, true);
    SFX.zap();
  }

  function spawnGroundRing(pos, hex, maxScale = 7.5, dur = 0.40) {
    const mat = new THREE.MeshBasicMaterial({ color: hex, side: THREE.DoubleSide, transparent: true, opacity: 0.85 });
    const m = new THREE.Mesh(new THREE.RingGeometry(0.012, 0.022, 32), mat);
    m.rotation.x = -Math.PI / 2;
    m.position.set(pos.x, 0.005, pos.z);
    tableAnchor.add(m);
    shockRings.push({ mesh: m, mat, age: 0, duration: dur, maxScale });
  }

  function spawnScorchMark(pos, scale = 1.0) {
    const mat = new THREE.MeshBasicMaterial({ map: TEX.scorch, transparent: true, opacity: 0.88, depthWrite: false });
    const m = new THREE.Mesh(new THREE.PlaneGeometry(0.11 * scale, 0.11 * scale), mat);
    m.rotation.x = -Math.PI / 2;
    m.rotation.z = Math.random() * Math.PI * 2;
    m.position.set(pos.x, 0.0022, pos.z);
    tableAnchor.add(m);
    scorches.push({ mesh: m, mat, age: 0, maxLife: 18.0 });
    if (scorches.length > 18) {
      const old = scorches.shift();
      tableAnchor.remove(old.mesh);
    }
  }

  function spawnFireOrSmokePuff(pos, hex, startR, endScale, vel, dur, opacity = 0.85) {
    const isSmoke = (hex === 0x1e293b || hex === 0x334155 || hex === 0x475569 || hex === 0x64748b);
    const mat = new THREE.SpriteMaterial({
      map: isSmoke ? VFX_TEX.smoke : VFX_TEX.fire,
      color: hex,
      transparent: true,
      opacity: isSmoke ? opacity * 0.85 : Math.min(1, opacity * 1.05),
      blending: isSmoke ? THREE.NormalBlending : THREE.AdditiveBlending,
      depthWrite: false
    });
    const m = new THREE.Sprite(mat);
    const baseS = startR * (isSmoke ? 4.4 : 3.8);
    m.scale.set(baseS, baseS, 1);
    m.position.copy(pos);
    tableAnchor.add(m);
    firePuffs.push({ mesh: m, mat, vel, age: 0, duration: dur, baseScale: baseS, endScale, initOpacity: opacity });
  }

  /// 拟真多阶段爆炸特效：动态火光照亮 + 多团火球翻涌 + 滚滚黑烟上升 + 地面冲击波环 + 焦黑弹坑 + 高速弹跳火花
  function spawnCinematicExplosion(localPos, heavy = false, accentHex = 0xf97316) {
    // 1. 真实动态点光源闪光照亮周围大厦与装甲
    triggerDynamicLight(localPos, heavy ? 0xffaa33 : accentHex, heavy ? 7.5 : 5.0, heavy ? 0.38 : 0.25);

    // 2. 地面冲击波气浪环 + 焦黑爆坑
    spawnGroundRing(localPos, heavy ? 0xfde047 : accentHex, heavy ? 11.0 : 7.2, heavy ? 0.46 : 0.36);
    spawnScorchMark(localPos, heavy ? 1.45 : 1.0);

    // 3. 高亮白热闪核
    spawnFireOrSmokePuff(localPos.clone(), 0xffffff, heavy ? 0.024 : 0.017, 2.4, new THREE.Vector3(0, 0.05, 0), 0.14, 0.95);

    // 4. 多团翻涌火球（金黄 -> 炽橙 -> 深红）
    const fireCount = heavy ? 8 : 5;
    const fireColors = [0xfef08a, 0xfb923c, accentHex, 0xdc2626];
    for (let i = 0; i < fireCount; i++) {
      const off = new THREE.Vector3((Math.random() - 0.5) * 0.036, Math.random() * 0.025, (Math.random() - 0.5) * 0.036);
      const vel = new THREE.Vector3((Math.random() - 0.5) * 0.22, 0.14 + Math.random() * 0.24, (Math.random() - 0.5) * 0.22);
      spawnFireOrSmokePuff(localPos.clone().add(off), fireColors[i % fireColors.length], (heavy ? 0.016 : 0.012) + Math.random() * 0.008, 2.8 + Math.random() * 1.4, vel, 0.32 + Math.random() * 0.22, 0.88);
    }

    // 5. 上升翻滚的黑烟云柱
    const smokeCount = heavy ? 9 : 5;
    for (let i = 0; i < smokeCount; i++) {
      const off = new THREE.Vector3((Math.random() - 0.5) * 0.04, 0.015 + Math.random() * 0.03, (Math.random() - 0.5) * 0.04);
      const vel = new THREE.Vector3((Math.random() - 0.5) * 0.09, 0.16 + Math.random() * 0.16, (Math.random() - 0.5) * 0.09);
      spawnFireOrSmokePuff(localPos.clone().add(off), i % 2 === 0 ? 0x1e293b : 0x334155, 0.014 + Math.random() * 0.010, 3.4 + Math.random() * 1.6, vel, 0.95 + Math.random() * 0.55, 0.58);
    }

    // 6. 高速飞溅并可在桌面与墙面弹跳的火星碎粒
    spawnSparks(localPos, heavy ? 0xfde047 : 0xfb923c, heavy ? 16 : 10, true);

    // 7. 爆炸气浪二次物理掀飞周围已有残骸碎块！
    const blastR = heavy ? 0.24 : 0.17;
    for (const d of debrisList) {
      const dist = d.mesh.position.distanceTo(localPos);
      if (dist < blastR) {
        const push = d.mesh.position.clone().sub(localPos);
        if (push.lengthSq() < 1e-5) push.set(Math.random() - 0.5, 0.5, Math.random() - 0.5);
        push.normalize();
        const factor = (1 - dist / blastR) * (heavy ? 0.95 : 0.65);
        d.vel.addScaledVector(push, factor);
        d.vel.y += factor * 0.85;
        d.angVel.add(new THREE.Vector3((Math.random() - 0.5) * 14, (Math.random() - 0.5) * 14, (Math.random() - 0.5) * 14));
      }
    }
  }

  function spawnSparks(pos, hex, count = 6, bounce = false) {
    for (let i = 0; i < count; i++) {
      const m = new THREE.Mesh(new THREE.BoxGeometry(0.004, 0.004, 0.014), new THREE.MeshBasicMaterial({ color: hex }));
      m.position.copy(pos).add(new THREE.Vector3((Math.random() - 0.5) * 0.02, Math.random() * 0.02, (Math.random() - 0.5) * 0.02));
      tableAnchor.add(m);
      const vel = new THREE.Vector3((Math.random() - 0.5) * 1.15, 0.42 + Math.random() * 0.78, (Math.random() - 0.5) * 1.15);
      debrisList.push({
        mesh: m, vel, angVel: new THREE.Vector3(8, 8, 8),
        age: 0, maxLife: bounce ? 1.1 : 0.48, radius: 0.005, halfY: 0.003, restitution: 0.55, floating: false, isSpark: true
      });
    }
  }

  function detachTier(tierMesh, b, impact) {
    const wp = new THREE.Vector3(); tierMesh.getWorldPosition(wp);
    const lp = tableAnchor.worldToLocal(wp.clone());
    b.root.remove(tierMesh); tierMesh.position.copy(lp); tableAnchor.add(tierMesh);
    const push = lp.clone().sub(impact); push.y = 0;
    if (push.lengthSq() < 1e-5) push.set(Math.random() - 0.5, 0, Math.random() - 0.5);
    push.normalize();
    spawnFireOrSmokePuff(lp.clone(), 0x475569, 0.014, 2.4, new THREE.Vector3(0, 0.14, 0), 0.7, 0.5);
    debrisList.push({
      mesh: tierMesh,
      vel: new THREE.Vector3(push.x * 0.42, 0.46 + Math.random() * 0.28, push.z * 0.42),
      angVel: new THREE.Vector3((Math.random() - 0.5) * 8, (Math.random() - 0.5) * 6, (Math.random() - 0.5) * 8),
      age: 0, maxLife: 6.5, radius: 0.026, halfY: 0.016, restitution: 0.32, floating: true, isSpark: false
    });
  }

  function collapseBuilding(b, impact) {
    while (b.tiers.length > 0) detachTier(b.tiers.pop(), b, impact);
    const o = b.root.position.clone();
    const cnt = b.kind === 'core' ? 16 : 12;
    const pal = b.kind === 'core' ? [0xfde047, 0x22d3ee, 0x4f46e5, 0x1e293b] : [0x475569, 0x1e293b, 0xf97316, 0x64748b];
    for (let i = 0; i < cnt; i++) {
      const sx = 0.015 + Math.random() * 0.020, sy = 0.011 + Math.random() * 0.015, sz = 0.015 + Math.random() * 0.020;
      const m = new THREE.Mesh(
        new THREE.BoxGeometry(sx, sy, sz),
        new THREE.MeshStandardMaterial({ map: i % 2 === 0 ? TEX.armor : null, color: pal[i % pal.length], roughness: 0.58, metalness: 0.52 })
      );
      m.castShadow = true;
      m.position.copy(o).add(new THREE.Vector3((Math.random() - 0.5) * 0.06, Math.random() * 0.06, (Math.random() - 0.5) * 0.06));
      tableAnchor.add(m);
      debrisList.push({
        mesh: m,
        vel: new THREE.Vector3((Math.random() - 0.5) * 0.88, 0.44 + Math.random() * 0.72, (Math.random() - 0.5) * 0.88),
        angVel: new THREE.Vector3((Math.random() - 0.5) * 11, (Math.random() - 0.5) * 9, (Math.random() - 0.5) * 11),
        age: 0, maxLife: 6.5, radius: Math.max(sx, sz) * 0.55, halfY: sy * 0.5, restitution: 0.34, floating: true, isSpark: false
      });
    }
  }

  function placeBuilding(kind, lx, lz, skipCheck = false, fromRemote = false, customId = null) {
    if (!fromRemote && !skipCheck && !canDefend()) {
      setStatus('联机中你当前是「进攻方」，无法建造防线（点顶部「⇄ 换边」可自由切为防守方）'); SFX.vib(25); return false;
    }
    if (!fromRemote && !skipCheck && mp.connected && state.matchPhase === 'fighting' && !state.infiniteAmmo) {
      if (state.defenderEmergencyBuilds <= 0) {
        setStatus('本局战时应急布防配额已用尽！等待战局结束或开启无限模式'); SFX.vib(30); return false;
      }
      state.defenderEmergencyBuilds--;
    }
    if (!skipCheck && !fromRemote && buildings.some(b => !b.destroyed && Math.hypot(b.root.position.x - lx, b.root.position.z - lz) < 0.072)) {
      setStatus('该点位距已有建筑过近，请稍微拉开间距再放置'); SFX.vib(25); return false;
    }
    const rec = createBuilding(kind, lx, lz, customId);
    tableAnchor.add(rec.root); buildings.push(rec);
    spawnGroundRing(new THREE.Vector3(lx, 0.005, lz), 0x22d3ee, 4.5, 0.30);
    if (state.matchPhase === 'fighting') { state.initialBuildingCount++; if (kind === 'core') state.startedWithCores = true; }
    if (!skipCheck) {
      SFX.place();
      if (fromRemote) {
        setStatus(`同伴防守方部署了「${BUILDING_SPECS[kind].name}」（防线共 ${buildings.filter(b => !b.destroyed).length} 座）`);
      } else if (mp.connected && state.matchPhase === 'fighting') {
        setStatus(`战时应急增援「${BUILDING_SPECS[kind].name}」（剩余应急配额 ${state.infiniteAmmo ? '∞' : state.defenderEmergencyBuilds}）`);
      } else {
        setStatus(`已部署「${BUILDING_SPECS[kind].name}」（阵地共 ${buildings.filter(b => !b.destroyed).length} 座设施）`);
      }
    }
    if (!fromRemote && !skipCheck && mp.connected) {
      mpSend({ type: 'place_building', id: rec.id, kind, x: lx, z: lz, emergency: state.matchPhase === 'fighting' });
    }
    syncHUD(); return true;
  }

  function clearEntities() {
    buildings.forEach(b => tableAnchor.remove(b.root)); buildings = [];
    units.forEach(u => tableAnchor.remove(u.root)); units = [];
    projectiles.forEach(p => tableAnchor.remove(p.mesh)); projectiles = [];
    debrisList.forEach(d => tableAnchor.remove(d.mesh)); debrisList = [];
    firePuffs.forEach(f => tableAnchor.remove(f.mesh)); firePuffs = [];
    shockRings.forEach(w => tableAnchor.remove(w.mesh)); shockRings = [];
    scorches.forEach(s => tableAnchor.remove(s.mesh)); scorches = [];
    muzzleRings.forEach(r => tableAnchor.remove(r.mesh)); muzzleRings = [];
    lightningArcs.forEach(a => a.bolts.forEach(b => tableAnchor.remove(b.line))); lightningArcs = [];
  }

  function deployPresetFortress(fromRemote = false, remoteLayout = null) {
    if (!fromRemote && mp.connected && !canDefend()) {
      setStatus('当前你为进攻方，由防守方部署堡垒（可点顶部「⇄ 换边」切换）'); return;
    }
    clearEntities();
    const layout = (remoteLayout && remoteLayout.length)
      ? remoteLayout.map(s => ({ id: s.id || Math.random().toString(36).slice(2, 10), kind: s.kind, x: Number(s.x) || 0, z: Number(s.z) || 0 }))
      : PRESET_FORTRESS.map((s, i) => ({ id: `pf_${i}_${Math.random().toString(36).slice(2, 6)}`, ...s }));
    layout.forEach(s => placeBuilding(s.kind, s.x, s.z, true, true, s.id));
    state.savedBlueprint = layout.map(s => ({ ...s }));
    state.matchPhase = 'preparing'; state.destroyedBuildings = 0; state.eliminatedUnits = 0;
    SFX.place();
    setStatus(fromRemote ? '同伴已部署未来装甲堡垒，准备开战！' : '已部署未来装甲堡垒（聚变核心 + 双轨道炮塔 + 双指挥大厦 + 六角护盾防线）');
    if (!fromRemote && mp.connected) mpSend({ type: 'preset_fortress', layout });
    syncHUD();
  }

  function beginBattle(fromRemote = false, remoteLayout = null, remoteInfinite = null) {
    if (fromRemote && remoteLayout && remoteLayout.length) {
      clearEntities();
      remoteLayout.forEach(s => placeBuilding(s.kind, Number(s.x) || 0, Number(s.z) || 0, true, true, s.id));
    }
    const intact = buildings.filter(b => !b.destroyed); if (!intact.length) return false;
    if (state.matchPhase === 'fighting' && !fromRemote) return true;
    if (typeof remoteInfinite === 'boolean') state.infiniteAmmo = remoteInfinite;
    state.savedBlueprint = intact.map(b => ({ id: b.id, kind: b.kind, x: b.restPos.x, z: b.restPos.z }));
    state.initialBuildingCount = intact.length; state.startedWithCores = intact.some(b => b.kind === 'core');
    state.destroyedBuildings = 0; state.eliminatedUnits = 0; state.shotsFired = 0; state.roundElapsed = 0; state.timerAccum = 0;
    state.remainingShells = 18; state.remainingReserves = 14; state.defenderEmergencyBuilds = 5; state.roundTimeRemaining = 90; state.matchPhase = 'fighting';
    document.getElementById('resultOverlay').classList.remove('show');
    if (!fromRemote && mp.connected) {
      mpSend({ type: 'start_battle', layout: state.savedBlueprint, infinite: state.infiniteAmmo });
    }
    syncHUD(); return true;
  }

  function rematch(swapRoles = false, fromRemote = false, remoteLayout = null) {
    const bpSrc = (remoteLayout && remoteLayout.length) ? remoteLayout : (state.savedBlueprint.length ? state.savedBlueprint : PRESET_FORTRESS);
    const layout = bpSrc.map((s, i) => ({ id: s.id || `rm_${i}_${Math.random().toString(36).slice(2, 6)}`, kind: s.kind, x: Number(s.x) || 0, z: Number(s.z) || 0 }));
    clearEntities(); layout.forEach(s => placeBuilding(s.kind, s.x, s.z, true, true, s.id));
    state.savedBlueprint = layout.map(s => ({ ...s })); state.matchPhase = 'preparing';
    if (!fromRemote && mp.connected) {
      mpSend({ type: 'rematch', swapRoles, layout });
    }
    beginBattle(true);
    if (mp.connected) {
      const nextRole = swapRoles ? (mp.myRole === 'attacker' ? 'defender' : (mp.myRole === 'defender' ? 'attacker' : mp.myRole)) : mp.myRole;
      setMode(nextRole === 'defender' ? 'defend' : 'attack', true);
    } else {
      setMode('attack', true);
    }
    setStatus(swapRoles ? '攻防阵营已互换！原未来防线重构，新一轮对战打响！' : '原未来防线已重构，新一轮装甲攻防打响！');
  }

  function deployUnits(kind, count, fromRemote = false, remoteSpawns = null) {
    if (!fromRemote && !canAttack()) {
      setStatus('联机中你当前是「防守方」，无法派兵进攻（点顶部「⇄ 换边」可自由切换）'); SFX.vib(25); return;
    }
    if (state.matchPhase === 'attackerVictory' || state.matchPhase === 'defenderVictory') { setStatus('本局已结算，请点击「原阵地再战」或「清空重建」'); return; }
    if (state.matchPhase === 'preparing') beginBattle(fromRemote);
    const sp = UNIT_SPECS[kind];
    let spawns = [];
    if (fromRemote && Array.isArray(remoteSpawns)) {
      spawns = remoteSpawns;
      if (!state.infiniteAmmo) state.remainingReserves = Math.max(0, state.remainingReserves - spawns.length * sp.cost);
    } else {
      let sc = count;
      if (!state.infiniteAmmo) {
        if (state.remainingReserves < sp.cost) { setStatus('装甲兵力不足！可开启「无限」畅玩'); SFX.vib(30); return; }
        sc = Math.min(count, Math.floor(state.remainingReserves / sp.cost));
        state.remainingReserves -= sc * sp.cost;
      }
      const ba = Math.random() * Math.PI * 2, rad = ARENA_R * 0.90;
      for (let i = 0; i < sc; i++) {
        const a = ba + (i - (sc - 1) * 0.5) * 0.28, r = rad + (Math.random() - 0.5) * 0.03;
        spawns.push({ x: Math.cos(a) * r, z: Math.sin(a) * r });
      }
      if (mp.connected) mpSend({ type: 'deploy_units', kind, spawns });
    }
    for (const pt of spawns) {
      const u = createUnit(kind, Number(pt.x) || 0, Number(pt.z) || 0);
      tableAnchor.add(u.root); units.push(u);
      spawnGroundRing(new THREE.Vector3(u.root.position.x, 0.005, u.root.position.z), 0xf59e0b, 3.2, 0.25);
    }
    SFX.tone(260, 460, 0.1, 'triangle', 0.1);
    setStatus(fromRemote ? `敌方进攻者投放了 ${spawns.length} 台「${sp.name}」，防线告警！` : `已投放 ${spawns.length} 台「${sp.name}」向防御战区突进！`);
    syncHUD();
  }

  function getCannonStartLocal() {
    const f = new THREE.Vector3(); camera.getWorldDirection(f);
    const u = new THREE.Vector3(0, 1, 0).applyQuaternion(camera.quaternion);
    return tableAnchor.worldToLocal(camera.position.clone().addScaledVector(f, 0.18).addScaledVector(u, -0.05));
  }
  function gEffBallistic() { return state.ag.enabled ? G_STD * (1 - state.ag.ballisticLift) : G_STD; }
  function solveBallistic(s, t) {
    const hd = Math.hypot(t.x - s.x, t.z - s.z), fb = state.ag.enabled ? 0.22 * state.ag.ballisticLift : 0;
    const ft = Math.max(0.42, Math.min(1.25, 0.42 + hd * 0.52 + fb)), g = gEffBallistic();
    return { vel: new THREE.Vector3((t.x - s.x) / ft, (t.y - s.y + 0.5 * g * ft * ft) / ft, (t.z - s.z) / ft), ft };
  }
  function nearestB(pos) {
    let best = null, bd = Infinity;
    for (const b of buildings) { if (b.destroyed) continue; const d = b.root.position.distanceToSquared(pos); if (d < bd) { bd = d; best = b; } }
    return best;
  }
  function resolveAim(exp = null) {
    if (exp) { if (state.aimAssist) { const n = nearestB(exp); if (n && n.root.position.distanceTo(exp) <= 0.12) return n.root.position.clone().add(new THREE.Vector3(0, 0.025, 0)); } return exp; }
    const ch = hitDeskNDC(0, 0);
    if (ch && Math.hypot(ch.x, ch.z) <= MAX_R * 1.15) { if (state.aimAssist) { const n = nearestB(ch); if (n && n.root.position.distanceTo(ch) <= 0.13) return n.root.position.clone().add(new THREE.Vector3(0, 0.025, 0)); } return ch; }
    if (state.aimAssist) { const n = nearestB(new THREE.Vector3(0, 0, 0)); if (n) return n.root.position.clone().add(new THREE.Vector3(0, 0.025, 0)); }
    return new THREE.Vector3(0, 0.02, 0);
  }

  function fireCannon(exp = null, fromRemote = false, remoteShot = null) {
    if (!fromRemote && !canAttack()) {
      setStatus('联机中你当前是「防守方」，无法发射进攻炮弹（点顶部「⇄ 换边」可自由切换）'); SFX.vib(25); return;
    }
    if (state.matchPhase === 'attackerVictory' || state.matchPhase === 'defenderVictory') { setStatus('本局已结算，请点击「原阵地再战」或「清空重建」'); return; }
    if (state.matchPhase === 'preparing') beginBattle(fromRemote);
    if (!state.infiniteAmmo) {
      if (!fromRemote && state.remainingShells <= 0) { setStatus('高爆炮弹已用尽！可开启「无限」模式'); SFX.vib(30); return; }
      state.remainingShells = Math.max(0, state.remainingShells - 1);
    }
    let s, vel;
    if (fromRemote && remoteShot && Array.isArray(remoteShot.start) && Array.isArray(remoteShot.vel)) {
      s = new THREE.Vector3(remoteShot.start[0], remoteShot.start[1], remoteShot.start[2]);
      vel = new THREE.Vector3(remoteShot.vel[0], remoteShot.vel[1], remoteShot.vel[2]);
    } else {
      s = getCannonStartLocal();
      const t = resolveAim(exp);
      vel = solveBallistic(s, t).vel;
      if (mp.connected) {
        mpSend({ type: 'fire_cannon', start: [s.x, s.y, s.z], vel: [vel.x, vel.y, vel.z], target: [t.x, t.y, t.z] });
      }
    }
    const sh = new THREE.Mesh(new THREE.CylinderGeometry(0.008, 0.011, 0.032, 8), new THREE.MeshBasicMaterial({ color: 0xff7b29 }));
    sh.position.copy(s);
    tableAnchor.add(sh);
    projectiles.push({ kind: 'cannon', mesh: sh, vel, age: 0, maxLife: 4, done: false, trailAccum: 0 });
    state.shotsFired++; SFX.cannon(); syncHUD();
  }

  /// 真实偏心冲击伤害：击中楼体越高，产生的倾覆力矩越强烈！
  function dmgBuilding(b, amt, impactPos, impulse) {
    if (b.destroyed) return;
    b.hp = Math.max(0, b.hp - amt);
    b.flashTimer = 0.09;
    b.baseMat.emissive.setHex(0xffedd5); b.baseMat.emissiveIntensity = 0.9;

    const pd = b.root.position.clone().sub(impactPos); pd.y = 0;
    if (pd.lengthSq() < 1e-5) pd.set(0, 0, -1);
    pd.normalize();
    // 杠杆臂比例：击中顶层比击中底座产生 2.4 倍倾覆力矩！
    const leverArm = Math.max(0.4, Math.min(2.4, 0.6 + (impactPos.y / Math.max(0.04, b.totalH)) * 1.8));
    b.vel.addScaledVector(pd, impulse / Math.max(0.28, b.mass));
    b.vel.y += impulse * 0.36;
    b.angVelZ -= pd.x * impulse * 9.5 * leverArm;
    b.angVelX += pd.z * impulse * 9.5 * leverArm;

    const ratio = b.hp / b.maxHp;
    updBar(b.healthBar, ratio, false);

    if (b.hp <= 0) {
      b.destroyed = true; state.destroyedBuildings++;
      collapseBuilding(b, impactPos);
      spawnCinematicExplosion(b.root.position.clone(), true, b.kind === 'core' ? 0xfde047 : 0xef4444);
      camShake = Math.max(camShake, b.kind === 'core' ? 0.022 : 0.013);
      tableAnchor.remove(b.root);
      setStatus(b.kind === 'core' ? '聚变核心发生链式殉爆！敌方防线彻底瓦解！' : `「${BUILDING_SPECS[b.kind].name}」已结构断裂坍塌！`);
      SFX.explode(true); syncHUD(); return;
    }

    if (b.initialTierCount > 0 && b.tiers.length > 0) {
      const expected = Math.ceil(ratio * b.initialTierCount);
      if (b.tiers.length > Math.max(1, expected)) detachTier(b.tiers.pop(), b, impactPos);
    }
  }

  function detonateCannon(p, directB) {
    p.done = true;
    const pos = p.mesh.position.clone();
    tableAnchor.remove(p.mesh);
    spawnCinematicExplosion(pos, false, 0xf97316);
    camShake = Math.max(camShake, 0.010);
    SFX.explode(false);

    if (directB && !directB.destroyed) {
      SFX.emImpact(true);
      dmgBuilding(directB, 68, pos, 0.25);
    }
    for (const b of buildings) {
      if (b.destroyed || (directB && b.id === directB.id)) continue;
      const d = b.root.position.distanceTo(pos);
      if (d < 0.20) { const f = 1 - d / 0.20; dmgBuilding(b, 35 * f, pos, 0.17 * f); }
    }
    syncHUD();
  }

  // ===========================================================================
  // 7. 主模拟循环：真实碎片碰撞 + 动态爆炸光照 + 冒烟战损 + 1:1 AR 锁定
  // ===========================================================================
  let lastT = performance.now(), elap = 0;

  function updateCamAndLock(dt) {
    if (state.cameraAR && state.gyroReady) {
      camera.position.set(0, AR_EYE_H, 0);
      camera.quaternion.copy(devQuat);
      if (state.mode === 'scan' && !state.hasLockedDesk) {
        const f = new THREE.Vector3(0, 0, -1).applyQuaternion(camera.quaternion);
        const pd = Math.min(-0.22, f.y), t = Math.max(0.55, Math.min(1.55, -AR_EYE_H / pd));
        const tp = new THREE.Vector3(f.x * t, 0, f.z * t);
        worldAnchor.position.lerp(tp, Math.min(1, dt * 10));
        worldAnchor.rotation.y = Math.atan2(-tp.x, -tp.z);
      }
    } else {
      const p = Math.max(0.18, Math.min(1.38, studioCam.pitch)), y = studioCam.yaw, r = studioCam.distance;
      worldAnchor.position.set(0, 0, 0); worldAnchor.rotation.y = 0;
      camera.position.set(studioCam.target.x + r * Math.sin(y) * Math.cos(p), studioCam.target.y + r * Math.sin(p), studioCam.target.z + r * Math.cos(y) * Math.cos(p));
      camera.lookAt(studioCam.target);
    }
    if (camShake > 0.0005) {
      camera.position.x += (Math.random() - 0.5) * camShake;
      camera.position.y += (Math.random() - 0.5) * camShake;
      camShake *= Math.max(0, 1 - dt * 14);
    } else camShake = 0;
  }

  function stepSimulation(dt) {
    elap += dt;
    const tRad = (state.ag.simTiltDeg * Math.PI) / 180;
    tableAnchor.rotation.z += (-tRad - tableAnchor.rotation.z) * Math.min(1, dt * 8);
    tableAnchor.scale.setScalar(state.battlefieldScale);

    // 动态爆炸点光源衰减
    for (const bl of blastLights) {
      if (bl.age < bl.dur) {
        bl.age += dt;
        const k = Math.max(0, 1 - bl.age / bl.dur);
        bl.light.intensity = (bl.maxIntensity || 5) * k * k;
      } else bl.light.intensity = 0;
    }

    if (state.mode === 'scan') {
      const w = (elap * 0.72) % 1;
      scanWave.visible = state.showGrid; scanWave.scale.setScalar(0.8 + w * 5.2); scanWaveMat.opacity = (1 - w) * 0.6;
    } else scanWave.visible = false;

    const ag = state.ag, sx = G_STD * Math.sin(tRad);

    // 1. 建筑物理 + PID + 重伤冒烟火花
    for (const b of buildings) {
      if (b.destroyed) continue;
      if (b.flashTimer > 0) {
        b.flashTimer = Math.max(0, b.flashTimer - dt);
        if (b.flashTimer === 0) {
          b.baseMat.color.setHex(0x3a1414).lerp(b.baseColor, b.hp / b.maxHp);
          if (b.hasEmissive) { b.baseMat.emissive.setHex(0xffffff); b.baseMat.emissiveIntensity = b.emBase; }
          else { b.baseMat.emissive.setHex(0); b.baseMat.emissiveIntensity = 0; }
        }
      }
      if (b.muzzleTimer > 0) { b.muzzleTimer = Math.max(0, b.muzzleTimer - dt); if (b.muzzleTimer === 0 && b.muzzleFlash) b.muzzleFlash.visible = false; }
      if (b.hoverHalo) b.hoverHalo.visible = ag.enabled && ag.comp > 0.25;
      if (b.radarDish) b.radarDish.rotation.y += dt * 4.2;
      if (b.holoHalo) b.holoHalo.rotation.z += dt * 1.4;
      if (b.beaconMat) b.beaconMat.color.setHex(Math.sin(elap * 6.5) > 0 ? 0xef4444 : 0x450a0a);
      if (b.coreRingA) { b.coreRingA.rotation.x = elap * 1.3; b.coreRingA.rotation.y = elap * 1.1; }
      if (b.coreRingB) { b.coreRingB.rotation.y = -elap * 2.1; b.coreRingB.rotation.z = elap * 1.5; }
      if (b.coreRingC) { b.coreRingC.rotation.x = -elap * 2.6; b.coreRingC.rotation.z = -elap * 1.8; }
      if (b.coreOrb) b.coreOrb.scale.setScalar(1 + Math.sin(elap * 4.8) * 0.14);

      // 重伤建筑（<50% HP）持续冒起黑烟与电弧火花
      if (b.hp < b.maxHp * 0.52) {
        b.smokeAccum += dt;
        if (b.smokeAccum > 0.24) {
          b.smokeAccum = 0;
          const smokeOrigin = b.root.position.clone().add(new THREE.Vector3((Math.random() - 0.5) * 0.03, b.totalH * 0.55, (Math.random() - 0.5) * 0.03));
          spawnFireOrSmokePuff(smokeOrigin, 0x1e293b, 0.008, 2.5, new THREE.Vector3((Math.random() - 0.5) * 0.03, 0.12, (Math.random() - 0.5) * 0.03), 0.85, 0.48);
          if (Math.random() < 0.35) spawnSparks(smokeOrigin, 0x38bdf8, 2, false);
        }
      }

      b.healthBar.pivot.lookAt(camera.position);
      const integ = 0.45 + 0.55 * (b.hp / b.maxHp), tZ = -tableAnchor.rotation.z;

      if (ag.enabled) {
        const comp = ag.comp, hov = (ag.hoverAltitude > 0.001 && comp >= 0.42) || comp >= 0.85;
        if (hov) {
          const bob = Math.sin(elap * 2.3 + b.hoverPhase) * (0.0024 * comp), ty = b.restPos.y + ag.hoverAltitude * comp + bob, ey = ty - b.root.position.y;
          b.intHeight = Math.max(-0.04, Math.min(0.04, b.intHeight + ey * dt));
          b.vel.y += Math.max(-18, Math.min(18, 28 * ey + 5 * b.intHeight - 7.5 * b.vel.y)) * dt;
        } else { b.vel.y -= G_STD * (1 - comp) * dt; b.intHeight = 0; }
        b.vel.x += (sx * (1 - comp) - b.vel.x * (3.6 * comp + 1.4)) * dt;
        b.vel.z += (-b.vel.z * (3.6 * comp + 1.4)) * dt;
        const ex = -b.tiltX, ez = tZ - b.tiltZ;
        if (Math.hypot(ex, ez) < 0.92) {
          b.intTiltX = Math.max(-0.45, Math.min(0.45, b.intTiltX + ex * dt));
          b.intTiltZ = Math.max(-0.45, Math.min(0.45, b.intTiltZ + ez * dt));
          b.angVelX += Math.max(-85, Math.min(85, (ag.kp * ex + ag.ki * b.intTiltX - ag.kd * b.angVelX) * integ)) * dt;
          b.angVelZ += Math.max(-85, Math.min(85, (ag.kp * ez + ag.ki * b.intTiltZ - ag.kd * b.angVelZ) * integ)) * dt;
        }
      } else {
        b.intTiltX = 0; b.intTiltZ = 0; b.intHeight = 0;
        b.vel.y -= G_STD * dt; b.vel.x += (sx * 0.78 - b.vel.x * 2.6) * dt; b.vel.z -= b.vel.z * 2.6 * dt;
        b.angVelX += (-b.tiltX * 9 - b.angVelX * 4.5) * dt;
        b.angVelZ += (-tRad * 9.5 - b.tiltZ * 9 - b.angVelZ * 4.5) * dt;
      }

      b.root.position.addScaledVector(b.vel, dt);
      if (b.root.position.y < b.restPos.y) { b.root.position.y = b.restPos.y; if (b.vel.y < 0) b.vel.y *= -0.15; }
      const hr = Math.hypot(b.root.position.x, b.root.position.z);
      if (hr > MAX_R) { const sc = MAX_R / hr; b.root.position.x *= sc; b.root.position.z *= sc; b.vel.x *= -0.2; b.vel.z *= -0.2; }
      b.tiltX = Math.max(-0.85, Math.min(0.85, b.tiltX + b.angVelX * dt));
      b.tiltZ = Math.max(-0.85, Math.min(0.85, b.tiltZ + b.angVelZ * dt));
      b.root.rotation.set(b.tiltX, 0, b.tiltZ);
    }

    // 2. DEF-TWR 01 双联重机炮塔 AI（带双炮口空气压力环 + 侧抛黄铜弹壳弹跳 + 后坐力）& 特斯拉电弧塔链式闪电 AI
    const liveU = units.filter(u => !u.dead);
    for (const b of buildings) {
      if (b.destroyed) continue;

      // A. 特斯拉高压电弧塔（tower）：周期释放立体分支高压闪电劈击 1~2 台敌方单位！
      if (b.kind === 'tower') {
        b.turretCooldown = Math.max(0, b.turretCooldown - dt);
        if (!liveU.length || b.turretCooldown > 0) continue;
        const inRange = liveU
          .map(u => ({ u, d: u.root.position.distanceTo(b.root.position) }))
          .filter(x => x.d <= 0.78)
          .sort((a, c) => a.d - c.d);
        if (!inRange.length) continue;

        b.turretCooldown = 1.48;
        const topPos = b.root.position.clone().add(new THREE.Vector3(0, b.totalH - b.baseSize.y * 0.5 - 0.012, 0));
        const primary = inRange[0].u;
        const pPos = primary.root.position.clone().add(new THREE.Vector3(0, 0.02, 0));
        spawnTeslaArc(topPos, pPos);
        const applyZapDmg = (targetU, amt) => {
          targetU.hp = Math.max(0, targetU.hp - amt);
          targetU.flashTimer = 0.10; targetU.armorMat.emissive.setHex(0x60a5fa);
          updBar(targetU.healthBar, targetU.hp / targetU.maxHp, true);
          // 高压电击物理击退微震
          const push = targetU.root.position.clone().sub(b.root.position); push.y = 0;
          if (push.lengthSq() > 1e-4) targetU.root.position.addScaledVector(push.normalize(), 0.012);
          if (targetU.hp <= 0 && !targetU.dead) {
            targetU.dead = true; state.eliminatedUnits++;
            spawnCinematicExplosion(targetU.root.position.clone(), false, 0x60a5fa);
            tableAnchor.remove(targetU.root); SFX.explode(false); syncHUD();
          }
        };
        applyZapDmg(primary, 32);
        // 链式电弧传导至第二台邻近敌军！
        if (inRange.length > 1 && inRange[1].u.root.position.distanceTo(primary.root.position) < 0.36) {
          const sec = inRange[1].u;
          spawnTeslaArc(pPos, sec.root.position.clone().add(new THREE.Vector3(0, 0.02, 0)));
          applyZapDmg(sec, 18);
        }
        continue;
      }

      // B. DEF-TWR 01 双联重机炮塔
      if (b.kind !== 'turret' || !b.turretHead) continue;
      b.turretCooldown = Math.max(0, b.turretCooldown - dt);
      if (b.turretRecoil > 0) {
        b.turretRecoil = Math.max(0, b.turretRecoil - dt * 8);
        const bz = b.turretBasePos ? b.turretBasePos.z : 0;
        const bx = b.turretBasePos ? b.turretBasePos.x : 0;
        const yaw = b.turretHead.rotation.y;
        b.turretHead.position.x = bx - Math.sin(yaw) * b.turretRecoil * 0.008;
        b.turretHead.position.z = bz - Math.cos(yaw) * b.turretRecoil * 0.008;
      }
      if (!liveU.length) continue;

      let nr = null, md = 0.96;
      for (const u of liveU) { const d = u.root.position.distanceTo(b.root.position); if (d < md) { md = d; nr = u; } }
      if (!nr) continue;

      const dx = nr.root.position.x - b.root.position.x, dz = nr.root.position.z - b.root.position.z;
      const dy = (nr.root.position.y + 0.015) - (b.root.position.y + 0.064);
      b.turretHead.rotation.y = Math.atan2(dx, dz);
      if (!b.isHD || b.isArticulated) b.turretHead.rotation.x = Math.max(-0.42, Math.min(0.22, -Math.atan2(dy, Math.hypot(dx, dz))));

      if (b.turretCooldown <= 0) {
        b.turretCooldown = 0.78; b.turretRecoil = 1.0;
        if (b.muzzleFlash) { b.muzzleFlash.visible = true; b.muzzleTimer = 0.075; }
        const st = b.root.position.clone().add(new THREE.Vector3(0, b.baseSize.y * 0.5 + 0.064, 0));
        const dir = nr.root.position.clone().add(new THREE.Vector3(0, 0.018, 0)).sub(st).normalize();
        const rightV = new THREE.Vector3().crossVectors(new THREE.Vector3(0, 1, 0), dir).normalize();
        // 炮口空气压力冲击环 + 抛壳窗弹出 2 枚旋转金黄弹壳！
        spawnMuzzleRing(st.clone().addScaledVector(dir, 0.076), dir, 0xfde68a);
        spawnShellCasing(st.clone().addScaledVector(rightV, 0.032), rightV, 2);
        const bt = new THREE.Mesh(new THREE.CylinderGeometry(0.0028, 0.0028, 0.044, 6), new THREE.MeshBasicMaterial({ color: 0xfdba74 }));
        bt.position.copy(st).addScaledVector(dir, 0.075);
        bt.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), dir);
        tableAnchor.add(bt);
        projectiles.push({ kind: 'rail', mesh: bt, vel: dir.multiplyScalar(1.42), age: 0, maxLife: 1.2, done: false, trailAccum: 0 });
        SFX.defTurret();
        SFX.casingClink(0.18);
      }
    }

    // 3. 现代装甲三兵种推进与射击（带枪口火光 + 拉长曳光弹）
    for (const u of units) {
      if (u.dead) continue;
      u.attackCooldown = Math.max(0, u.attackCooldown - dt);
      u.healthBar.pivot.lookAt(camera.position);
      if (u.flashTimer > 0) {
        u.flashTimer = Math.max(0, u.flashTimer - dt);
        if (u.flashTimer === 0) {
          if (u.hasEmissive) { u.armorMat.emissive.setHex(0xffffff); u.armorMat.emissiveIntensity = u.emBase; }
          else { u.armorMat.emissive.setHex(0); }
        }
      }
      if (u.muzzleTimer > 0) { u.muzzleTimer = Math.max(0, u.muzzleTimer - dt); if (u.muzzleTimer === 0 && u.muzzleFlash) u.muzzleFlash.visible = false; }
      if (u.rotors.length) u.rotors.forEach(r => { r.rotation.y += dt * 34; });

      const tgt = u.kind === 'drone' ? (buildings.find(b => !b.destroyed && b.kind === 'core') || nearestB(u.root.position)) : nearestB(u.root.position);
      if (!tgt) continue;
      const dx = tgt.root.position.x - u.root.position.x, dz = tgt.root.position.z - u.root.position.z, dist = Math.hypot(dx, dz);
      const aimYaw = Math.atan2(dx, dz);
      if (u.turretPivot) {
        // MBT-X9 独立可动炮塔：车体平滑转向移动方向，上部电磁轨道炮塔独立锁死敌方建筑！
        const diffA = Math.atan2(Math.sin(aimYaw - u.root.rotation.y), Math.cos(aimYaw - u.root.rotation.y));
        u.turretPivot.rotation.y += (diffA - u.turretPivot.rotation.y) * Math.min(1, dt * 10);
      } else {
        u.root.rotation.y = aimYaw;
      }

      if (dist > u.range) {
        let mx = dx / Math.max(0.0001, dist), mz = dz / Math.max(0.0001, dist);
        for (const o of liveU) {
          if (o.id === u.id || o.kind !== u.kind) continue;
          const ox = u.root.position.x - o.root.position.x, oz = u.root.position.z - o.root.position.z, od = Math.hypot(ox, oz);
          if (od > 0.0005 && od < 0.048) { const ps = (0.048 - od) / 0.048; mx += (ox / od) * ps; mz += (oz / od) * ps; }
        }
        const l = Math.hypot(mx, mz) || 1;
        if (u.turretPivot) {
          const moveYaw = Math.atan2(mx, mz);
          const dHull = Math.atan2(Math.sin(moveYaw - u.root.rotation.y), Math.cos(moveYaw - u.root.rotation.y));
          u.root.rotation.y += dHull * Math.min(1, dt * 4.5);
        }
        u.walkPhase += dt * (u.kind === 'mech' ? 10.5 : 5);
        u.root.position.x += (mx / l) * u.speed * dt;
        u.root.position.z += (mz / l) * u.speed * dt;
        if (u.kind === 'mech') {
          if (u.legL) u.legL.rotation.x = Math.sin(u.walkPhase) * 0.55;
          if (u.legR) u.legR.rotation.x = -Math.sin(u.walkPhase) * 0.55;
          u.bodyPivot.position.y = Math.abs(Math.sin(u.walkPhase)) * 0.0035;
          if (u.isHD) u.bodyPivot.rotation.z = Math.sin(u.walkPhase) * 0.055;
        }
        else if (u.kind === 'tank') u.root.position.y = u.alt + Math.sin(u.walkPhase) * 0.0025;
        else { u.root.position.y = u.alt + Math.sin(u.walkPhase * 1.4) * 0.006; u.bodyPivot.rotation.x = 0.22; }
      } else {
        if (u.kind === 'drone') u.bodyPivot.rotation.x = 0.06;
        if (u.attackCooldown <= 0) {
          u.attackCooldown = u.cdMax;
          u.shotIndex = (u.shotIndex || 0) + 1;
          if (u.muzzleFlash) { u.muzzleFlash.visible = true; u.muzzleTimer = 0.07; }
          const isMissile = (u.kind === 'drone' && u.shotIndex % 3 === 0);
          const isRailTank = (u.kind === 'tank');
          const st = u.root.position.clone().add(new THREE.Vector3(
            isMissile ? ((u.shotIndex % 2 === 0 ? 1 : -1) * 0.032) : 0,
            u.kind === 'drone' ? -0.010 : (isRailTank ? 0.028 : 0.033),
            0
          ));
          const aimY = tgt.totalH * (0.35 + Math.random() * 0.45);
          const dir = tgt.root.position.clone().add(new THREE.Vector3((Math.random() - 0.5) * 0.02, aimY - tgt.baseSize.y * 0.5, (Math.random() - 0.5) * 0.02)).sub(st).normalize();
          const boltColor = isRailTank ? 0x67e8f9 : (isMissile ? 0xf97316 : (u.kind === 'mech' ? 0x38bdf8 : 0xfef08a));
          const boltR = isRailTank ? 0.0044 : (isMissile ? 0.0036 : 0.0022);
          const boltL = isRailTank ? 0.044 : (isMissile ? 0.028 : 0.026);
          const bolt = new THREE.Mesh(
            new THREE.CylinderGeometry(boltR, boltR, boltL, 6),
            new THREE.MeshBasicMaterial({ color: boltColor })
          );
          bolt.position.copy(st).addScaledVector(dir, isRailTank ? 0.052 : 0.032);
          bolt.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), dir);
          tableAnchor.add(bolt);
          projectiles.push({
            kind: 'unitShot', mesh: bolt,
            vel: dir.multiplyScalar(isRailTank ? 1.25 : (isMissile ? 0.92 : 1.18)),
            dmg: isMissile ? u.dmg * 1.45 : u.dmg,
            isTank: isRailTank || isMissile,
            age: 0, maxLife: 1.2, done: false, trailAccum: 0
          });
          if (isRailTank) {
            spawnMuzzleRing(st.clone().addScaledVector(dir, 0.055), dir, 0x7dd3fc);
            SFX.rail();
          } else if (u.kind === 'drone' && !isMissile) {
            // VTOL 机头加特林开火时从机腹抛落旋转黄铜弹壳雨（概念图6特征！）
            const sideDir = new THREE.Vector3().crossVectors(new THREE.Vector3(0, 1, 0), dir);
            spawnShellCasing(st.clone().add(new THREE.Vector3(0, -0.006, 0)), sideDir, 2);
            SFX.gun();
            SFX.casingClink(0.15);
          } else {
            isMissile ? SFX.missile() : SFX.emRifle();
          }
        }
      }
    }

    // 4. 抛射物物理飞行、烟雾尾迹与偏心物理撞击
    const gB = gEffBallistic();
    for (const p of projectiles) {
      if (p.done) continue;
      p.age += dt;
      if (p.age >= p.maxLife) { p.done = true; tableAnchor.remove(p.mesh); continue; }

      if (p.kind === 'cannon') {
        p.vel.y -= gB * dt;
        p.mesh.position.addScaledVector(p.vel, dt);
        if (p.vel.lengthSq() > 0.001) p.mesh.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), p.vel.clone().normalize());
        p.trailAccum += dt;
        if (p.trailAccum > 0.018) {
          p.trailAccum = 0;
          spawnFireOrSmokePuff(p.mesh.position.clone(), 0xfb923c, 0.007, 1.5, new THREE.Vector3(0, 0.03, 0), 0.18, 0.72);
          spawnFireOrSmokePuff(p.mesh.position.clone(), 0x475569, 0.006, 2.2, new THREE.Vector3(0, 0.05, 0), 0.36, 0.42);
        }
        let hb = null;
        for (const b of buildings) {
          if (b.destroyed) continue;
          const dx = Math.abs(p.mesh.position.x - b.root.position.x), dz = Math.abs(p.mesh.position.z - b.root.position.z);
          const dy = p.mesh.position.y - (b.root.position.y - b.baseSize.y * 0.5);
          if (dx < b.baseSize.x * 0.65 + 0.018 && dz < b.baseSize.z * 0.65 + 0.018 && dy >= -0.02 && dy <= b.totalH + 0.028) { hb = b; break; }
        }
        if (hb || p.mesh.position.y <= 0.012) detonateCannon(p, hb);
      } else if (p.kind === 'rail') {
        p.mesh.position.addScaledVector(p.vel, dt);
        for (const u of units) {
          if (u.dead) continue;
          const ct = u.root.position.clone().add(new THREE.Vector3(0, u.kind === 'drone' ? 0 : 0.02, 0));
          if (p.mesh.position.distanceTo(ct) < 0.038) {
            p.done = true; tableAnchor.remove(p.mesh);
            u.hp = Math.max(0, u.hp - 25); u.flashTimer = 0.09; u.armorMat.emissive.setHex(0xffffff);
            updBar(u.healthBar, u.hp / u.maxHp, true);
            spawnSparks(ct, 0x22d3ee, 5, true); SFX.emImpact(false);
            if (u.hp <= 0) {
              u.dead = true; state.eliminatedUnits++;
              spawnCinematicExplosion(ct, false, 0xf59e0b);
              SFX.explode(false); tableAnchor.remove(u.root); syncHUD();
            }
            break;
          }
        }
      } else if (p.kind === 'unitShot') {
        p.mesh.position.addScaledVector(p.vel, dt);
        if (p.isTank) {
          p.trailAccum += dt;
          if (p.trailAccum > 0.025) { p.trailAccum = 0; spawnFireOrSmokePuff(p.mesh.position.clone(), 0x64748b, 0.005, 1.8, new THREE.Vector3(0, 0.03, 0), 0.24, 0.4); }
        }
        for (const b of buildings) {
          if (b.destroyed) continue;
          const dx = Math.abs(p.mesh.position.x - b.root.position.x), dz = Math.abs(p.mesh.position.z - b.root.position.z);
          const dy = p.mesh.position.y - (b.root.position.y - b.baseSize.y * 0.5);
          if (dx < b.baseSize.x * 0.62 + 0.012 && dz < b.baseSize.z * 0.62 + 0.012 && dy >= -0.01 && dy <= b.totalH + 0.015) {
            p.done = true; tableAnchor.remove(p.mesh);
            const hitPt = p.mesh.position.clone();
            if (p.isTank) {
              spawnFireOrSmokePuff(hitPt, 0xf97316, 0.012, 2.6, new THREE.Vector3(0, 0.08, 0), 0.25, 0.88);
              spawnSparks(hitPt, 0x38bdf8, 7, true);
              triggerDynamicLight(hitPt, 0x38bdf8, 3.2, 0.16);
              SFX.emImpact(true);
            } else {
              spawnSparks(hitPt, 0x38bdf8, 5, true);
              SFX.emImpact(false);
            }
            dmgBuilding(b, p.dmg, hitPt, p.isTank ? 0.12 : 0.055);
            break;
          }
        }
      }
    }
    projectiles = projectiles.filter(p => !p.done);
    units = units.filter(u => !u.dead);

    // 5. 真实刚体碎片碰撞系统（碎片↔桌面弹跳摩擦 + 碎片↔存活建筑撞击反弹 + 碎片↔碎片互撞！）
    for (let i = 0; i < debrisList.length; i++) {
      const d = debrisList[i];
      d.age += dt;
      if (d.floating && ag.enabled) {
        const eb = Math.min(0.95, Math.max(0.78 * Math.min(1, ag.comp + 0.24), ag.comp * 0.92));
        d.vel.y -= G_STD * (1 - eb) * dt;
        if (d.vel.y < 0) d.vel.y += Math.min(-d.vel.y * ag.debrisDamping, 14) * dt;
        d.vel.x *= Math.max(0, 1 - 1.15 * dt);
        d.vel.z *= Math.max(0, 1 - 1.15 * dt);
        d.angVel.multiplyScalar(Math.max(0, 1 - 1.45 * dt));
      } else {
        d.vel.y -= G_STD * dt;
      }

      d.mesh.position.addScaledVector(d.vel, dt);
      if (d.isSpark && d.vel.lengthSq() > 0.01) {
        d.mesh.quaternion.setFromUnitVectors(new THREE.Vector3(0, 0, 1), d.vel.clone().normalize());
      } else {
        d.mesh.rotation.x += d.angVel.x * dt;
        d.mesh.rotation.y += d.angVel.y * dt;
        d.mesh.rotation.z += d.angVel.z * dt;
      }

      // A. 桌面真实弹跳与滑动摩擦
      if (d.mesh.position.y < d.halfY) {
        d.mesh.position.y = d.halfY;
        if (d.vel.y < -0.05) {
          d.vel.y = -d.vel.y * d.restitution;
          d.angVel.multiplyScalar(0.75);
        } else {
          d.vel.y = 0;
        }
        d.vel.x *= 0.84;
        d.vel.z *= 0.84;
      }

      // B. 碎块与邻近存活建筑真实碰撞反弹并传递微小震动！
      if (!d.isSpark) {
        for (const b of buildings) {
          if (b.destroyed) continue;
          const bx = b.baseSize.x * 0.5 + d.radius;
          const bz = b.baseSize.z * 0.5 + d.radius;
          const rx = d.mesh.position.x - b.root.position.x;
          const rz = d.mesh.position.z - b.root.position.z;
          const ry = d.mesh.position.y - (b.root.position.y - b.baseSize.y * 0.5);
          if (Math.abs(rx) < bx && Math.abs(rz) < bz && ry >= 0 && ry <= b.totalH) {
            const penX = bx - Math.abs(rx), penZ = bz - Math.abs(rz);
            if (penX < penZ) {
              const sgn = rx >= 0 ? 1 : -1;
              d.mesh.position.x = b.root.position.x + sgn * bx;
              b.vel.x -= sgn * Math.abs(d.vel.x) * 0.06;
              d.vel.x = sgn * Math.abs(d.vel.x) * d.restitution;
            } else {
              const sgn = rz >= 0 ? 1 : -1;
              d.mesh.position.z = b.root.position.z + sgn * bz;
              b.vel.z -= sgn * Math.abs(d.vel.z) * 0.06;
              d.vel.z = sgn * Math.abs(d.vel.z) * d.restitution;
            }
          }
        }

        // C. 碎块与碎块之间弹性碰撞推离
        for (let j = i + 1; j < debrisList.length; j++) {
          const o = debrisList[j];
          if (o.isSpark) continue;
          const minD = d.radius + o.radius;
          const diff = d.mesh.position.clone().sub(o.mesh.position);
          const dSq = diff.lengthSq();
          if (dSq > 1e-6 && dSq < minD * minD) {
            const dist = Math.sqrt(dSq);
            const n = diff.divideScalar(dist);
            const overlap = (minD - dist) * 0.5;
            d.mesh.position.addScaledVector(n, overlap);
            o.mesh.position.addScaledVector(n, -overlap);
            const relV = d.vel.clone().sub(o.vel).dot(n);
            if (relV < 0) {
              const imp = -relV * 0.65;
              d.vel.addScaledVector(n, imp);
              o.vel.addScaledVector(n, -imp);
            }
          }
        }
      }

      if (d.age >= d.maxLife) tableAnchor.remove(d.mesh);
    }
    debrisList = debrisList.filter(d => d.age < d.maxLife);

    // 6. 火球烟云、地面冲击波与焦黑弹坑衰减
    for (const f of firePuffs) {
      f.age += dt;
      const pr = Math.min(1, f.age / f.duration);
      f.mesh.position.addScaledVector(f.vel, dt);
      f.vel.multiplyScalar(Math.max(0, 1 - 1.8 * dt));
      f.mesh.scale.setScalar((f.baseScale || 1) * (1 + (f.endScale - 1) * (1 - Math.pow(1 - pr, 2))));
      f.mat.opacity = (1 - pr) * f.initOpacity;
      if (f.age >= f.duration) tableAnchor.remove(f.mesh);
    }
    firePuffs = firePuffs.filter(f => f.age < f.duration);

    for (const w of shockRings) {
      w.age += dt;
      const pr = Math.min(1, w.age / w.duration);
      w.mesh.scale.setScalar(0.5 + (w.maxScale - 0.5) * (1 - Math.pow(1 - pr, 2)));
      w.mat.opacity = (1 - pr) * 0.82;
      if (w.age >= w.duration) tableAnchor.remove(w.mesh);
    }
    shockRings = shockRings.filter(w => w.age < w.duration);

    for (const s of scorches) {
      s.age += dt;
      if (s.age > s.maxLife * 0.7) s.mat.opacity = Math.max(0, (1 - (s.age - s.maxLife * 0.7) / (s.maxLife * 0.3)) * 0.88);
      if (s.age >= s.maxLife) tableAnchor.remove(s.mesh);
    }
    scorches = scorches.filter(s => s.age < s.maxLife);

    for (const mr of muzzleRings) {
      mr.age += dt;
      const pr = Math.min(1, mr.age / mr.duration);
      mr.mesh.position.addScaledVector(mr.dir, dt * 0.14);
      mr.mesh.scale.setScalar(0.6 + (mr.maxScale - 0.6) * (1 - Math.pow(1 - pr, 2)));
      mr.mat.opacity = (1 - pr) * 0.72;
      if (mr.age >= mr.duration) tableAnchor.remove(mr.mesh);
    }
    muzzleRings = muzzleRings.filter(mr => mr.age < mr.duration);

    for (const arc of lightningArcs) {
      arc.age += dt;
      const pr = Math.min(1, arc.age / arc.duration);
      const flick = pr < 0.7 ? (0.75 + Math.random() * 0.25) : Math.max(0, (1 - pr) / 0.3);
      arc.bolts.forEach(b => { b.mat.opacity = flick; });
      if (arc.age >= arc.duration) arc.bolts.forEach(b => tableAnchor.remove(b.line));
    }
    lightningArcs = lightningArcs.filter(a => a.age < a.duration);

    // 7. 实时弹道预览（仅进攻方在进攻模式下显示）
    const showT = state.mode === 'attack' && canAttack() && state.matchPhase !== 'attackerVictory' && state.matchPhase !== 'defenderVictory' && (state.remainingShells > 0 || state.infiniteAmmo);
    if (showT) {
      const s = getCannonStartLocal(), tgt = resolveAim(null), { vel, ft } = solveBallistic(s, tgt);
      for (let i = 0; i < trajDots.length; i++) {
        const tm = ft * ((i + 1) / trajDots.length);
        const pl = new THREE.Vector3(s.x + vel.x * tm, s.y + vel.y * tm - 0.5 * gB * tm * tm, s.z + vel.z * tm);
        trajDots[i].position.copy(tableAnchor.localToWorld(pl));
        trajDots[i].visible = true;
      }
      blastRing.position.set(tgt.x, 0.004, tgt.z); blastRing.visible = true;
    } else {
      trajDots.forEach(d => { d.visible = false; }); blastRing.visible = false;
    }

    // 8. 倒计时、权威建筑血量同步与胜负判定（联机防守方切在防御页时也持续推进战局！）
    if (state.matchPhase === 'fighting') {
      state.roundElapsed += dt; state.timerAccum += dt;
      if (state.timerAccum >= 1.0) {
        const sc = Math.floor(state.timerAccum); state.timerAccum -= sc;
        if (!state.infiniteAmmo) state.roundTimeRemaining = Math.max(0, state.roundTimeRemaining - sc);
        syncHUD();
      }
      if (mp.connected && (mp.myRole === 'defender' || mp.isHost)) {
        mp.syncAccum += dt;
        if (mp.syncAccum >= 1.0) {
          mp.syncAccum = 0;
          mpSend({
            type: 'building_sync',
            items: buildings.map(b => ({ id: b.id, hp: Math.round(b.hp), destroyed: b.destroyed }))
          });
        }
      }
      const intact = buildings.filter(b => !b.destroyed), cores = intact.filter(b => b.kind === 'core'), actC = projectiles.filter(p => p.kind === 'cannon').length;
      const shouldJudge = !mp.connected || mp.isHost || mp.myRole === 'defender';
      if (shouldJudge) {
        if (state.startedWithCores && !cores.length) finishMatch('attackerVictory', '防守方聚变指挥核心已殉爆瓦解，攻防战大获全胜！');
        else if (!intact.length) finishMatch('attackerVictory', '防守方所有桌面军事设施已全数摧毁！');
        else if (!state.infiniteAmmo && state.roundTimeRemaining <= 0) finishMatch('defenderVictory', '倒计时结束，未来装甲防线成功守住指挥核心！');
        else if (!state.infiniteAmmo && state.remainingShells <= 0 && state.remainingReserves <= 0 && !units.length && !actC) finishMatch('defenderVictory', '进攻方兵力与高爆炮弹耗尽，防守方获胜！');
      }
    }

    document.getElementById('pillTilt').textContent = `${state.ag.simTiltDeg.toFixed(1)}°`;
    if (state.mode === 'scan') {
      document.getElementById('reticleLabel').textContent = state.cameraAR
        ? (state.hasLockedDesk ? 'AR WORLD LOCKED // 转动手机环视战场' : 'AIM AT DESK // 移动镜头对准桌面并锁定')
        : `3D COMMAND TABLE // 倾角 ${state.ag.simTiltDeg.toFixed(1)}°`;
    }
  }

  function finishMatch(phase, reason, fromRemote = false) {
    if (state.matchPhase === 'attackerVictory' || state.matchPhase === 'defenderVictory') return;
    state.matchPhase = phase;
    const atkWon = phase === 'attackerVictory';
    const iWon = !mp.connected
      ? atkWon
      : (mp.myRole === 'attacker' ? atkWon : (mp.myRole === 'defender' ? !atkWon : atkWon));
    document.getElementById('resTag').textContent = atkWon ? 'OFFENSE VICTORY' : 'DEFENSE HELD';
    document.getElementById('resTitle').textContent = mp.connected
      ? (atkWon ? '进攻方胜利' : '防守方胜利') + (mp.myRole === 'spectator' ? '' : (iWon ? ' · 你赢了!' : ' · 惜败'))
      : (atkWon ? '进攻方胜利' : '防守方胜利');
    document.getElementById('resReason').textContent = reason;
    document.getElementById('resDestroyed').textContent = `${state.destroyedBuildings} / ${Math.max(state.initialBuildingCount, state.destroyedBuildings)}`;
    document.getElementById('resKilled').textContent = `${state.eliminatedUnits} 台`;
    document.getElementById('resShots').textContent = `${state.shotsFired} 发`;
    document.getElementById('resTime').textContent = fmtTime(Math.max(1, Math.round(state.roundElapsed)));
    document.getElementById('btnSwapRematch').style.display = mp.connected ? 'inline-flex' : 'none';
    document.getElementById('resultOverlay').classList.add('show');
    setStatus(`${atkWon ? '进攻方胜利' : '防守方胜利'}：${reason}`);
    iWon ? SFX.win() : SFX.lose();
    if (!fromRemote && mp.connected) mpSend({ type: 'match_end', phase, reason });
    syncHUD();
  }

  function animate(now) {
    requestAnimationFrame(animate);
    const dt = Math.min(0.05, Math.max(0.004, (now - lastT) / 1000)); lastT = now;
    updateCamAndLock(dt); stepSimulation(dt); BLOOM.render();
  }
  requestAnimationFrame(animate);

  // ===========================================================================
  // 8. 射线交互与实景 AR 开关
  // ===========================================================================
  const rc = new THREE.Raycaster(), ndc = new THREE.Vector2(), ptrs = new Map();
  let dPt = null, drg = false, pinch = 0;

  function hitDeskNDC(nx, ny) {
    ndc.set(nx, ny); rc.setFromCamera(ndc, camera);
    if (state.mode === 'attack') {
      const bh = rc.intersectObjects(buildings.filter(b => !b.destroyed).map(b => b.root), true);
      if (bh.length) return tableAnchor.worldToLocal(bh[0].point.clone());
    }
    const h = rc.intersectObject(deskHitPlane, false);
    return h.length ? tableAnchor.worldToLocal(h[0].point.clone()) : null;
  }
  function hitDeskClient(cx, cy) {
    const r = canvas.getBoundingClientRect();
    return hitDeskNDC(((cx - r.left) / r.width) * 2 - 1, -((cy - r.top) / r.height) * 2 + 1);
  }

  canvas.addEventListener('pointerdown', e => {
    canvas.setPointerCapture(e.pointerId); ptrs.set(e.pointerId, { x: e.clientX, y: e.clientY });
    if (ptrs.size === 1) { dPt = { x: e.clientX, y: e.clientY }; drg = false; }
    else if (ptrs.size === 2) { const a = [...ptrs.values()]; pinch = Math.hypot(a[0].x - a[1].x, a[0].y - a[1].y); drg = true; }
  });
  canvas.addEventListener('pointermove', e => {
    if (!ptrs.has(e.pointerId)) return;
    const prev = ptrs.get(e.pointerId); ptrs.set(e.pointerId, { x: e.clientX, y: e.clientY });
    if (ptrs.size === 1) {
      if (dPt && Math.hypot(e.clientX - dPt.x, e.clientY - dPt.y) > 10) drg = true;
      if (drg && !(state.cameraAR && state.gyroReady)) {
        studioCam.yaw -= (e.clientX - prev.x) * 0.007;
        studioCam.pitch = Math.max(0.20, Math.min(1.34, studioCam.pitch + (e.clientY - prev.y) * 0.006));
      }
    } else if (ptrs.size === 2) {
      const a = [...ptrs.values()], d = Math.hypot(a[0].x - a[1].x, a[0].y - a[1].y);
      if (pinch > 0) {
        if (state.cameraAR && state.gyroReady) {
          state.battlefieldScale = Math.max(0.55, Math.min(1.65, state.battlefieldScale * (d / Math.max(10, pinch)))); syncSliders();
        } else studioCam.distance = Math.max(0.45, Math.min(3.4, studioCam.distance * (pinch / Math.max(10, d))));
      }
      pinch = d;
    }
  });
  canvas.addEventListener('pointerup', e => { ptrs.delete(e.pointerId); if (ptrs.size < 2) pinch = 0; if (!drg && ptrs.size === 0) onTap(e.clientX, e.clientY); });
  canvas.addEventListener('pointercancel', e => ptrs.delete(e.pointerId));
  canvas.addEventListener('wheel', e => { if (!(state.cameraAR && state.gyroReady)) studioCam.distance = Math.max(0.45, Math.min(3.4, studioCam.distance + e.deltaY * 0.0015)); }, { passive: true });

  function onTap(cx, cy) {
    const agP = document.getElementById('agPanel');
    if (agP.classList.contains('open')) { agP.classList.remove('open'); document.getElementById('btnAgPanel').classList.remove('active-violet'); return; }
    if (state.matchPhase === 'attackerVictory' || state.matchPhase === 'defenderVictory') return;
    if (state.mode === 'scan') { lockCurrentDesk(); return; }
    const lp = hitDeskClient(cx, cy);
    if (state.mode === 'defend') {
      if (!lp || Math.hypot(lp.x, lp.z) > MAX_R) { setStatus('请点击雷达战术圆盘内的桌面区域部署设施'); return; }
      placeBuilding(state.selectedBuilding, lp.x, lp.z);
    } else if (state.mode === 'attack') fireCannon(lp);
  }

  let stream = null; const vid = document.getElementById('cameraVideo');
  window.addEventListener('deviceorientation', e => { if (e.alpha === null || e.beta === null || e.gamma === null) return; setDevQuat(e.alpha, e.beta, e.gamma); if (!state.gyroReady) state.gyroReady = true; });

  async function toggleCameraAR() {
    const btn = document.getElementById('btnCamera');
    if (state.cameraAR) {
      if (stream) stream.getTracks().forEach(t => t.stop()); stream = null; vid.srcObject = null; vid.style.display = 'none';
      studioBase.visible = true; state.cameraAR = false;
      btn.classList.remove('active-cyan'); document.getElementById('btnCameraTxt').textContent = '实景AR'; document.getElementById('pillAR').textContent = '3D 指挥台';
      setStatus('已切回 3D 指挥台模式'); return;
    }
    if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) { setStatus('当前浏览器不支持相机，请使用 iPhone Safari 打开'); return; }
    try {
      if (typeof DeviceOrientationEvent !== 'undefined' && typeof DeviceOrientationEvent.requestPermission === 'function') {
        try { const perm = await DeviceOrientationEvent.requestPermission(); if (perm === 'granted') state.gyroReady = true; } catch (_) {}
      }
      stream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: { ideal: 'environment' }, width: { ideal: 1280 }, height: { ideal: 720 } }, audio: false });
      vid.srcObject = stream; await vid.play(); vid.style.display = 'block'; studioBase.visible = false;
      state.cameraAR = true; state.hasLockedDesk = false; worldAnchor.position.set(0, 0, -0.75);
      btn.classList.add('active-cyan'); document.getElementById('btnCameraTxt').textContent = '退出AR'; document.getElementById('pillAR').textContent = 'AR 空间锁定';
      setMode('scan'); document.getElementById('btnLockTxt').textContent = '锁定当前桌面';
      setStatus('实景 AR 已启动！斜向下对准真实桌面，点「锁定当前桌面」即可固定战场并转动手机环视'); SFX.place();
    } catch (err) { setStatus(`摄像头打开失败：${err.message || '请允许 Safari 相机权限'}`); }
  }

  function fmtTime(s) { const c = Math.max(0, s | 0); return `${String(Math.floor(c / 60)).padStart(2, '0')}:${String(c % 60).padStart(2, '0')}`; }
  function setStatus(m) { document.getElementById('statusText').textContent = m; }

  function lockCurrentDesk() {
    state.hasLockedDesk = true; document.getElementById('btnLockTxt').textContent = '已锁定 · 重新校准'; SFX.place();
    setStatus(state.cameraAR ? '战场已牢牢锁定在当前桌面！转动手机上下左右即可从不同方位环视战场' : '桌面锚点已锁定！可布置设施或点击「开战」');
    if (mp.connected && mp.myRole === 'attacker') setMode('attack', state.matchPhase !== 'fighting');
    else setMode('defend');
  }

  function setMode(m, skipAutoBattle = false) {
    if (m === 'attack' && buildings.filter(b => !b.destroyed).length === 0) { setStatus('桌面上暂无防御设施，请先放置或点击「一键部署现代堡垒」'); m = 'defend'; }
    state.mode = m;
    document.querySelectorAll('.tab-btn').forEach(b => b.classList.toggle('active', b.dataset.mode === m));
    document.querySelectorAll('.mode-pane').forEach(p => p.classList.remove('active'));
    document.getElementById(m === 'scan' ? 'paneScan' : (m === 'defend' ? 'paneDefend' : 'paneAttack')).classList.add('active');
    const ret = document.getElementById('centerReticle'), box = document.getElementById('reticleBox'), lbl = document.getElementById('reticleLabel');
    if (m === 'scan') { ret.style.opacity = '1'; box.className = 'tac-reticle ready'; gridGroup.visible = state.showGrid; }
    else if (m === 'defend') {
      ret.style.opacity = '0'; gridGroup.visible = state.showGrid;
      if (state.matchPhase === 'attackerVictory' || state.matchPhase === 'defenderVictory') {
        state.matchPhase = 'preparing'; document.getElementById('resultOverlay').classList.remove('show');
      }
    } else {
      ret.style.opacity = canAttack() ? '0.9' : '0';
      box.className = 'tac-reticle attack';
      lbl.textContent = 'TAP TARGET // 轻点任意建筑炮击';
      gridGroup.visible = false;
      if (!skipAutoBattle && (!mp.connected || state.matchPhase === 'preparing')) {
        beginBattle();
        setStatus(mp.connected ? '双人攻防战打响！进攻方投放机甲/炮击，防守方可战时应急补防' : '装甲攻防战打响！投放机甲/悬浮坦克/无人机，或轻点建筑发射高爆炮弹');
      }
    }
    syncHUD();
  }

  function syncHUD() {
    const intact = buildings.filter(b => !b.destroyed), cores = intact.filter(b => b.kind === 'core').length;
    document.getElementById('pillBuild').textContent = `${intact.length}`;
    document.getElementById('pillTroop').textContent = `${units.length}`;
    document.getElementById('pillCoreWrap').style.display = cores > 0 ? 'inline-flex' : 'none';
    document.getElementById('pillCore').textContent = `核心 ${cores}`;
    const ft = state.matchPhase === 'fighting';
    document.getElementById('pillTimerWrap').style.display = ft ? 'inline-flex' : 'none';
    document.getElementById('pillTimer').textContent = state.infiniteAmmo ? '∞' : fmtTime(state.roundTimeRemaining);
    document.getElementById('btnGoAttack').style.display = (intact.length > 0 && state.matchPhase !== 'fighting') ? 'inline-flex' : 'none';
    document.getElementById('btnGoAttack').textContent = mp.connected ? '阵地就绪·开战' : '开战';
    document.getElementById('btnFireTxt').textContent = state.infiniteAmmo ? '发射高爆炮弹 (∞)' : `发射高爆炮弹 (余${state.remainingShells})`;
    if (mp.connected && mp.myRole === 'defender') {
      document.getElementById('btnReserves').textContent = state.infiniteAmmo ? '应急建 ∞' : `应急建 ${state.defenderEmergencyBuilds}`;
    } else {
      document.getElementById('btnReserves').textContent = state.infiniteAmmo ? '兵力 ∞' : `余兵 ${state.remainingReserves}`;
    }
    const ab = document.getElementById('btnAgToggle');
    ab.textContent = state.ag.enabled ? `反重力 PID ${Math.round(state.ag.comp * 100)}%` : '标准 1G 重力';
    ab.classList.toggle('active-violet', state.ag.enabled);

    // 联机角色权限视图切换
    const allowDef = canDefend(), allowAtk = canAttack();
    document.getElementById('defendRoleHint').classList.toggle('show', mp.connected && !allowDef);
    document.getElementById('defendControlsWrap').style.display = allowDef ? 'flex' : 'none';
    document.getElementById('attackRoleHint').classList.toggle('show', mp.connected && !allowAtk);
    document.getElementById('attackControlsWrap').style.display = allowAtk ? 'flex' : 'none';
  }

  function syncMpUI() {
    const btn = document.getElementById('btnMp'), txt = document.getElementById('btnMpTxt'), bar = document.getElementById('mpBar');
    btn.classList.toggle('active-emerald', mp.connected);
    if (!mp.connected) {
      txt.textContent = '双人联机';
      bar.classList.remove('show');
      document.getElementById('mpConnStatus').textContent = '单人模式';
      document.getElementById('mpDisconnectedView').style.display = 'flex';
      document.getElementById('mpConnectedView').style.display = 'none';
      syncHUD();
      return;
    }

    const roleZh = mp.myRole === 'attacker' ? '进攻方' : (mp.myRole === 'defender' ? '防守方' : '观战');
    txt.textContent = `联机 ${mp.roomCode}`;
    bar.classList.add('show');
    const badge = document.getElementById('mpRoleBadge');
    badge.textContent = mp.myRole === 'attacker' ? '🔴 我是进攻方' : (mp.myRole === 'defender' ? '🔵 我是防守方' : '👁 观战中');
    badge.className = 'role-pill ' + (mp.myRole === 'attacker' ? 'atk' : (mp.myRole === 'defender' ? 'def' : 'spec'));
    document.getElementById('mpRoomTag').textContent = `房间 ${mp.roomCode} · ${mp.players.length} 人在线`;
    document.getElementById('mpConnStatus').textContent = `已连接房间 ${mp.roomCode}（${roleZh}）`;
    document.getElementById('mpDisconnectedView').style.display = 'none';
    document.getElementById('mpConnectedView').style.display = 'flex';
    document.getElementById('mpCodeDisplay').textContent = mp.roomCode;
    document.getElementById('mpShareUrlText').textContent = currentShareUrl();

    const atkP = mp.players.find(p => p.role === 'attacker');
    const defP = mp.players.find(p => p.role === 'defender');
    document.getElementById('slotAtkName').textContent = atkP ? (atkP.id === mp.myId ? `${atkP.name} (我)` : atkP.name) : '空位 · 等待加入';
    document.getElementById('slotDefName').textContent = defP ? (defP.id === mp.myId ? `${defP.name} (我)` : defP.name) : '空位 · 等待加入';
    document.getElementById('slotAtkCard').className = 'role-slot' + (mp.myRole === 'attacker' ? ' mine-atk' : '');
    document.getElementById('slotDefCard').className = 'role-slot' + (mp.myRole === 'defender' ? ' mine-def' : '');
    document.getElementById('btnTakeAtk').textContent = mp.myRole === 'attacker' ? '当前已选' : (atkP ? '与同伴互换为进攻' : '选为进攻方');
    document.getElementById('btnTakeDef').textContent = mp.myRole === 'defender' ? '当前已选' : (defP ? '与同伴互换为防守' : '选为防守方');
    syncHUD();
  }

  function broadcastAgConfig() {
    if (!mp.connected) return;
    if (mp.agThrottle) clearTimeout(mp.agThrottle);
    mp.agThrottle = setTimeout(() => {
      mpSend({ type: 'ag_config', ag: { ...state.ag } });
    }, 90);
  }

  function connectRoom(rawCode, desiredRole = 'auto') {
    const code = String(rawCode || '').toUpperCase().replace(/[^A-Z0-9]/g, '').slice(0, 8);
    if (code.length < 4) { setStatus('请输入 4~8 位字母/数字房间号'); return; }
    disconnectRoom(true);
    const nick = (document.getElementById('mpNickInput').value || '').trim().slice(0, 14);
    try { if (nick) localStorage.setItem('ts_nick', nick); } catch (_) {}

    const proto = window.location.protocol === 'https:' ? 'wss:' : 'ws:';
    const wsUrl = `${proto}//${window.location.host}/ws/room/${code}?role=${encodeURIComponent(desiredRole)}&name=${encodeURIComponent(nick)}`;
    document.getElementById('mpConnStatus').textContent = `正在连接房间 ${code}...`;
    setStatus(`正在连接双人联机房间 ${code}...`);

    const ws = new WebSocket(wsUrl);
    mp.ws = ws;
    mp.roomCode = code;
    mp.hasHydratedRoom = false;

    ws.onopen = () => {
      mp.connected = true;
      try {
        const u = new URL(window.location.href);
        u.searchParams.set('room', code);
        window.history.replaceState({}, '', u.toString());
      } catch (_) {}
      if (mp.pingTimer) clearInterval(mp.pingTimer);
      mp.pingTimer = setInterval(() => mpSend({ type: 'ping' }), 15000);
      SFX.place();
      syncMpUI();
    };

    ws.onmessage = ev => {
      let msg;
      try { msg = JSON.parse(ev.data); } catch (_) { return; }
      handleMpMessage(msg);
    };

    ws.onclose = () => {
      if (mp.ws === ws) {
        const wasConnected = mp.connected;
        disconnectRoom(true);
        if (wasConnected) setStatus('联机连接已断开，已切回单人模式');
      }
    };

    ws.onerror = () => {
      setStatus('联机房间连接失败，请确认网络畅通后重试');
    };
  }

  function disconnectRoom(silent = false) {
    if (mp.pingTimer) { clearInterval(mp.pingTimer); mp.pingTimer = null; }
    const oldWs = mp.ws;
    mp.ws = null;
    mp.connected = false;
    mp.roomCode = '';
    mp.myId = '';
    mp.myRole = 'solo';
    mp.isHost = false;
    mp.players = [];
    mp.hasHydratedRoom = false;
    if (oldWs) { try { oldWs.close(1000, 'leave'); } catch (_) {} }
    try {
      const u = new URL(window.location.href);
      u.searchParams.delete('room');
      window.history.replaceState({}, '', u.toString());
    } catch (_) {}
    syncMpUI();
    if (!silent) setStatus('已退出联机房间，回到单人自由模式');
  }

  function handleMpMessage(msg) {
    if (!msg || !msg.type) return;
    switch (msg.type) {
      case 'room_state': {
        const prevRole = mp.myRole;
        mp.myId = msg.you || mp.myId;
        mp.myRole = msg.yourRole || 'spectator';
        mp.isHost = Boolean(msg.isHost);
        mp.players = Array.isArray(msg.players) ? msg.players : [];
        mp.roomCode = msg.roomCode || mp.roomCode;

        if (!mp.hasHydratedRoom) {
          mp.hasHydratedRoom = true;
          if (Array.isArray(msg.buildings) && msg.buildings.length > 0) {
            clearEntities();
            msg.buildings.forEach(s => placeBuilding(s.kind, Number(s.x) || 0, Number(s.z) || 0, true, true, s.id));
            state.savedBlueprint = msg.buildings.map(s => ({ ...s }));
          } else if (mp.isHost && buildings.length > 0) {
            // 房主建房时同步当前默认未来堡垒到云端房间
            const layout = buildings.filter(b => !b.destroyed).map(b => ({ id: b.id, kind: b.kind, x: b.restPos.x, z: b.restPos.z }));
            mpSend({ type: 'preset_fortress', layout });
          }
          if (msg.ag) {
            Object.assign(state.ag, msg.ag);
            syncSliders();
          }
          if (msg.phase === 'fighting') beginBattle(true);
        }

        if (prevRole !== mp.myRole && state.mode !== 'scan') {
          if (mp.myRole === 'defender') setMode('defend', true);
          else if (mp.myRole === 'attacker') setMode('attack', state.matchPhase !== 'fighting');
        }
        syncMpUI();
        if (msg.notice) setStatus(`【联机】${msg.notice}`);
        break;
      }

      case 'place_building':
        placeBuilding(msg.kind, Number(msg.x) || 0, Number(msg.z) || 0, false, true, msg.id);
        break;

      case 'undo_building': {
        const last = buildings.pop();
        if (last) {
          tableAnchor.remove(last.root);
          setStatus(`同伴防守方撤销了「${BUILDING_SPECS[last.kind].name}」`);
          syncHUD();
        }
        break;
      }

      case 'preset_fortress':
        deployPresetFortress(true, msg.layout);
        break;

      case 'clear_field':
        clearEntities();
        state.savedBlueprint = [];
        state.matchPhase = 'preparing';
        document.getElementById('resultOverlay').classList.remove('show');
        setStatus('同伴清空了战场，准备重新布防');
        syncHUD();
        break;

      case 'start_battle':
        beginBattle(true, msg.layout, msg.infinite);
        if (mp.myRole === 'attacker') setMode('attack', true);
        else if (mp.myRole === 'defender') setMode('defend', true);
        setStatus('【联机开战】攻防战正式打响！');
        SFX.win();
        break;

      case 'deploy_units':
        deployUnits(msg.kind, (msg.spawns || []).length || 1, true, msg.spawns || []);
        break;

      case 'fire_cannon':
        fireCannon(null, true, msg);
        break;

      case 'ag_config':
        if (msg.ag) {
          Object.assign(state.ag, msg.ag);
          syncSliders();
          setStatus(`同伴调整了反重力系统（${state.ag.enabled ? Math.round(state.ag.comp * 100) + '%' : '标准 1G'}）`);
        }
        break;

      case 'building_sync':
        if (Array.isArray(msg.items)) {
          for (const item of msg.items) {
            const b = buildings.find(x => x.id === item.id);
            if (!b || b.destroyed) continue;
            if (item.destroyed) {
              dmgBuilding(b, b.hp + 10, b.root.position.clone(), 0.14);
            } else if (Math.abs(b.hp - item.hp) > 10) {
              b.hp = Math.max(1, Math.min(b.maxHp, item.hp));
              updBar(b.healthBar, b.hp / b.maxHp, false);
            }
          }
        }
        break;

      case 'match_end':
        finishMatch(msg.phase, msg.reason || '本局攻防已分出胜负！', true);
        break;

      case 'rematch':
        rematch(Boolean(msg.swapRoles), true, msg.layout);
        break;

      default:
        break;
    }
  }

  function buildInviteText() {
    const myZh = mp.myRole === 'attacker' ? '进攻方' : (mp.myRole === 'defender' ? '防守方' : '指挥官');
    const oppZh = mp.myRole === 'attacker' ? '防守方' : '进攻方';
    return `【桌面AR科幻攻防战】我建好了双人联机房间「${mp.roomCode}」（我选了${myZh}，邀你来当${oppZh}，进房可随时互换！）\n点击直达开战：${currentShareUrl()}`;
  }

  async function copyInviteText() {
    const text = buildInviteText();
    try {
      if (navigator.clipboard && navigator.clipboard.writeText) {
        await navigator.clipboard.writeText(text);
      } else {
        const ta = document.createElement('textarea');
        ta.value = text; ta.style.position = 'fixed'; ta.style.opacity = '0';
        document.body.appendChild(ta); ta.select(); document.execCommand('copy'); document.body.removeChild(ta);
      }
      SFX.place();
      setStatus(`已复制房间「${mp.roomCode}」邀请链接，直接粘贴发给微信/好友即可开玩！`);
    } catch (_) {
      setStatus(`请直接发给同伴房间号：${mp.roomCode}`);
    }
  }

  async function shareInviteNative() {
    const text = buildInviteText();
    const url = currentShareUrl();
    if (navigator.share) {
      try {
        await navigator.share({ title: `桌面AR攻防战 · 房间 ${mp.roomCode}`, text, url });
        setStatus('已调起系统分享！同伴点开链接即可直接进入房间');
        return;
      } catch (_) {}
    }
    await copyInviteText();
  }

  function syncSliders() {
    document.getElementById('slComp').value = Math.round(state.ag.comp * 100); document.getElementById('valComp').textContent = `${Math.round(state.ag.comp * 100)}%`;
    document.getElementById('slHover').value = (state.ag.hoverAltitude * 100).toFixed(1); document.getElementById('valHover').textContent = `${(state.ag.hoverAltitude * 100).toFixed(1)} cm`;
    document.getElementById('slLift').value = Math.round(state.ag.ballisticLift * 100); document.getElementById('valLift').textContent = `${Math.round(state.ag.ballisticLift * 100)}%`;
    document.getElementById('slDamp').value = state.ag.debrisDamping; document.getElementById('valDamp').textContent = state.ag.debrisDamping.toFixed(1);
    document.getElementById('slKp').value = state.ag.kp; document.getElementById('slKi').value = state.ag.ki; document.getElementById('slKd').value = state.ag.kd;
    document.getElementById('valPid').textContent = `${state.ag.kp} / ${state.ag.ki} / ${state.ag.kd}`;
    document.getElementById('slScale').value = state.battlefieldScale.toFixed(2); document.getElementById('valScale').textContent = `${state.battlefieldScale.toFixed(2)}x`;
    document.getElementById('slSimTilt').value = state.ag.simTiltDeg; document.getElementById('valSimTilt').textContent = `${state.ag.simTiltDeg}°`;
    syncHUD();
  }

  document.querySelectorAll('.tab-btn').forEach(b => b.addEventListener('click', () => setMode(b.dataset.mode)));
  document.querySelectorAll('.unit-card').forEach(c => c.addEventListener('click', () => { state.selectedBuilding = c.dataset.kind; document.querySelectorAll('.unit-card').forEach(x => x.classList.toggle('selected', x === c)); setStatus(`已选「${BUILDING_SPECS[state.selectedBuilding].name}」，轻点桌面放置`); }));
  document.getElementById('btnCamera').addEventListener('click', toggleCameraAR);
  document.getElementById('btnSound').addEventListener('click', e => { SFX.enabled = !SFX.enabled; e.currentTarget.classList.toggle('active-cyan', SFX.enabled); });
  document.getElementById('btnLockDesk').addEventListener('click', lockCurrentDesk);
  document.getElementById('btnToggleGrid').addEventListener('click', e => { state.showGrid = !state.showGrid; gridGroup.visible = state.showGrid && state.mode !== 'attack'; e.currentTarget.classList.toggle('active-cyan', state.showGrid); });
  document.getElementById('btnRecalibrate').addEventListener('click', () => {
    if (state.cameraAR) { state.hasLockedDesk = false; document.getElementById('btnLockTxt').textContent = '锁定当前桌面'; setStatus('已解除锁定，请重新对准桌面并锁定'); }
    else { studioCam.yaw = 0.46; studioCam.pitch = 0.50; studioCam.distance = 1.56; setStatus('月球指挥台视角已重置'); }
  });
  document.getElementById('btnPreset').addEventListener('click', () => deployPresetFortress(false));
  document.getElementById('btnUndo').addEventListener('click', () => {
    if (!canDefend()) { setStatus('联机中仅防守方可撤销建筑'); return; }
    const l = buildings.pop();
    if (l) {
      tableAnchor.remove(l.root);
      setStatus(`已撤销「${BUILDING_SPECS[l.kind].name}」`);
      if (mp.connected) mpSend({ type: 'undo_building' });
      syncHUD();
    }
  });
  document.getElementById('btnGoAttack').addEventListener('click', () => {
    if (mp.connected) {
      beginBattle(false);
      if (mp.myRole === 'attacker') setMode('attack', true);
      else setStatus('【联机开战】防线已锁定，等待敌方进攻！战时仍可应急补防');
    } else {
      setMode('attack');
    }
  });
  document.getElementById('btnDeployMech').addEventListener('click', () => deployUnits('mech', 2));
  document.getElementById('btnDeployTank').addEventListener('click', () => deployUnits('tank', 1));
  document.getElementById('btnDeployDrone').addEventListener('click', () => deployUnits('drone', 2));
  document.getElementById('btnFireCannon').addEventListener('click', () => fireCannon(null));
  document.getElementById('btnAimAssist').addEventListener('click', e => { state.aimAssist = !state.aimAssist; e.currentTarget.classList.toggle('active-cyan', state.aimAssist); });
  document.getElementById('btnInfinite').addEventListener('click', e => { state.infiniteAmmo = !state.infiniteAmmo; e.currentTarget.classList.toggle('active-cyan', state.infiniteAmmo); syncHUD(); });
  document.getElementById('btnAgToggle').addEventListener('click', () => { state.ag.enabled = !state.ag.enabled; setStatus(state.ag.enabled ? '反重力 PID 稳态已启用' : '反重力已关闭：恢复 1G 地球重力'); syncHUD(); broadcastAgConfig(); });
  document.getElementById('btnAgPanel').addEventListener('click', e => { const o = document.getElementById('agPanel').classList.toggle('open'); e.currentTarget.classList.toggle('active-violet', o); });
  document.getElementById('btnCloseAg').addEventListener('click', () => { document.getElementById('agPanel').classList.remove('open'); document.getElementById('btnAgPanel').classList.remove('active-violet'); });
  document.getElementById('btnClear').addEventListener('click', () => {
    if (mp.connected && !canDefend()) { setStatus('联机中仅防守方可清空重建阵地'); return; }
    clearEntities(); state.savedBlueprint = []; state.matchPhase = 'preparing';
    document.getElementById('resultOverlay').classList.remove('show');
    if (mp.connected) mpSend({ type: 'clear_field' });
    setMode('defend'); setStatus('战场已清空');
  });
  document.getElementById('btnRematch').addEventListener('click', () => rematch(false, false));
  document.getElementById('btnSwapRematch').addEventListener('click', () => rematch(true, false));
  document.getElementById('btnRebuild').addEventListener('click', () => {
    clearEntities(); state.savedBlueprint = []; state.matchPhase = 'preparing';
    document.getElementById('resultOverlay').classList.remove('show');
    if (mp.connected) mpSend({ type: 'clear_field' });
    setMode('defend');
  });

  // 双人联机大厅交互绑定
  document.getElementById('btnMp').addEventListener('click', () => { document.getElementById('mpOverlay').classList.add('show'); syncMpUI(); });
  document.getElementById('btnCloseMp').addEventListener('click', () => document.getElementById('mpOverlay').classList.remove('show'));
  document.getElementById('mpNickInput').addEventListener('change', e => {
    const v = e.target.value.trim().slice(0, 14);
    try { if (v) localStorage.setItem('ts_nick', v); } catch (_) {}
    if (mp.connected && v) mpSend({ type: 'set_name', name: v });
  });
  document.getElementById('pickCreateAtk').addEventListener('click', () => {
    mp.preferredCreateRole = 'attacker';
    document.getElementById('pickCreateAtk').classList.add('active-cyan');
    document.getElementById('pickCreateDef').classList.remove('active-cyan');
  });
  document.getElementById('pickCreateDef').addEventListener('click', () => {
    mp.preferredCreateRole = 'defender';
    document.getElementById('pickCreateDef').classList.add('active-cyan');
    document.getElementById('pickCreateAtk').classList.remove('active-cyan');
  });
  document.getElementById('btnCreateRoom').addEventListener('click', () => connectRoom(makeRoomCode(), mp.preferredCreateRole));
  document.getElementById('btnJoinRoom').addEventListener('click', () => connectRoom(document.getElementById('mpCodeInput').value, 'auto'));
  document.getElementById('btnCopyInvite').addEventListener('click', copyInviteText);
  document.getElementById('btnNativeShare').addEventListener('click', shareInviteNative);
  document.getElementById('btnQuickShare').addEventListener('click', shareInviteNative);
  document.getElementById('btnTakeAtk').addEventListener('click', () => mpSend({ type: 'set_role', role: 'attacker' }));
  document.getElementById('btnTakeDef').addEventListener('click', () => mpSend({ type: 'set_role', role: 'defender' }));
  document.getElementById('btnSwapRoles').addEventListener('click', () => mpSend({ type: 'swap_roles' }));
  document.getElementById('btnQuickSwap').addEventListener('click', () => mpSend({ type: 'swap_roles' }));
  document.getElementById('btnLeaveRoom').addEventListener('click', () => { disconnectRoom(false); document.getElementById('mpOverlay').classList.remove('show'); });

  document.querySelectorAll('.preset-btn').forEach(b => b.addEventListener('click', () => {
    const p = b.dataset.preset;
    if (p === 'earth') { state.ag.enabled = false; state.ag.comp = 0; state.ag.hoverAltitude = 0; state.ag.ballisticLift = 0; state.ag.debrisDamping = 0.5; }
    else if (p === 'lowGravity') { state.ag.enabled = true; state.ag.comp = 0.68; state.ag.hoverAltitude = 0.014; state.ag.ballisticLift = 0.55; state.ag.debrisDamping = 6.5; state.ag.kp = 32; state.ag.ki = 7; state.ag.kd = 6; }
    else { state.ag.enabled = true; state.ag.comp = 0.92; state.ag.hoverAltitude = 0.028; state.ag.ballisticLift = 0.80; state.ag.debrisDamping = 10.5; state.ag.kp = 40; state.ag.ki = 9; state.ag.kd = 7.5; }
    syncSliders(); broadcastAgConfig();
  }));
  document.getElementById('slComp').addEventListener('input', e => { state.ag.comp = Number(e.target.value) / 100; if (state.ag.comp > 0) state.ag.enabled = true; syncSliders(); broadcastAgConfig(); });
  document.getElementById('slHover').addEventListener('input', e => { state.ag.hoverAltitude = Number(e.target.value) / 100; syncSliders(); broadcastAgConfig(); });
  document.getElementById('slLift').addEventListener('input', e => { state.ag.ballisticLift = Number(e.target.value) / 100; syncSliders(); broadcastAgConfig(); });
  document.getElementById('slDamp').addEventListener('input', e => { state.ag.debrisDamping = Number(e.target.value); syncSliders(); broadcastAgConfig(); });
  ['slKp', 'slKi', 'slKd'].forEach(id => document.getElementById(id).addEventListener('input', () => { state.ag.kp = Number(document.getElementById('slKp').value); state.ag.ki = Number(document.getElementById('slKi').value); state.ag.kd = Number(document.getElementById('slKd').value); syncSliders(); broadcastAgConfig(); }));
  document.getElementById('slScale').addEventListener('input', e => { state.battlefieldScale = Number(e.target.value); syncSliders(); });
  document.getElementById('slSimTilt').addEventListener('input', e => { state.ag.simTiltDeg = Number(e.target.value); syncSliders(); broadcastAgConfig(); });
  window.addEventListener('resize', () => { camera.aspect = window.innerWidth / window.innerHeight; camera.updateProjectionMatrix(); renderer.setSize(window.innerWidth, window.innerHeight); BLOOM.resize(window.innerWidth, window.innerHeight); });

  try {
    const savedNick = localStorage.getItem('ts_nick');
    if (savedNick) document.getElementById('mpNickInput').value = savedNick;
  } catch (_) {}

  deployPresetFortress(true);
  setMode('scan');
  setStatus('v5.0 正在热加载高精度 PBR 3D 军模，同时支持双人联机攻防...');
  syncSliders();
  syncMpUI();
  preloadHDModels();

  // 若通过同伴分享的 ?room=XXXX 链接打开，自动加入房间并弹出联机面板确认阵营
  try {
    const urlRoom = new URLSearchParams(window.location.search).get('room');
    if (urlRoom && /^[a-zA-Z0-9]{4,8}$/.test(urlRoom.trim())) {
      const code = urlRoom.trim().toUpperCase();
      document.getElementById('mpCodeInput').value = code;
      document.getElementById('mpOverlay').classList.add('show');
      connectRoom(code, 'auto');
    }
  } catch (_) {}
}
