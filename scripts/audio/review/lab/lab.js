"use strict";
const $ = (s) => document.querySelector(s),
  all = (s) => [...document.querySelectorAll(s)];
const cues = [
  [
    "blade_slash_1",
    "Blade swing",
    "Can you hear the blade pass before it connects?",
    "Fine steel, fast cut",
    "Broad sweep with leather movement",
    "Thin, ringing edge",
  ],
  [
    "blade_hit",
    "Blade impact",
    "Does contact read separately from the swing?",
    "Short slicing snap",
    "Heavy chop with a wooden crack",
    "Tight metallic answer",
  ],
  [
    "bolt_fire",
    "Orb",
    "Play the rapid volley. Does each shot have a clear start without wearing you out?",
    "Air flick and quick pitch drop",
    "Bow under tension with a low pulse",
    "Soft glass and a hollow pluck",
  ],
  [
    "void_hum",
    "Void",
    "Does the cast pull inward and settle into bass? The original glide anchors every version.",
    "Quick intake over the original bend",
    "Compressed air and a deep gravity swell",
    "Rounded low harmonics and a soft echo",
  ],
  [
    "laser_fire",
    "Laser",
    "Can you distinguish ignition from an orb? This is the beam start, not the held loop.",
    "Brief electrical snap",
    "Lower, thicker ignition",
    "Smooth ringing beam",
  ],
  [
    "bomb_blast",
    "Bomb",
    "Does the pressure feel explosive without covering the next attack?",
    "Fast crack and scattered grit",
    "Powder blast and rocky debris",
    "Distant glass with a short room tail",
  ],
  [
    "dash",
    "Dash",
    "Is this unmistakably movement even with your eyes closed?",
    "Fast air cut",
    "Heavy cloth and belt movement",
    "Quiet flutter with a glint of magic",
  ],
  [
    "chest_open",
    "Chest",
    "Can you follow the latch, lid and reward in order?",
    "Latch into a quick shimmer",
    "Oak, hinge and loose coins",
    "Two soft notes after the catch",
  ],
  [
    "boss_telegraph",
    "Boss warning",
    "Can you hear this before the slam even when enemies are loud?",
    "High brass and bell accent",
    "Low horn over a metal strike",
    "Two close, uneasy bell tones",
  ],
  [
    "boss_slam",
    "Boss slam",
    "Does this feel larger and heavier than the bomb?",
    "Fracture with a fast low impact",
    "Slow stone shock and falling rubble",
    "Cavern reflections and sparse debris",
  ],
];
const titles = [
  "Original",
  "A · Precision",
  "B · Weight",
  "C · Space",
  "My mix",
];
const colors = ["#c2cbd8", "#ffb47c", "#e7a9cd", "#8adbd8", "#d6fa9b"];
const blurbs = [
  "Shipped Zero Depth cues",
  "Quick attacks and crisp edges",
  "Heavy contact and real materials",
  "Fewer layers and longer echoes",
];
const blank = () => ({
  pick: 0,
  bass: 0,
  air: 0,
  gain: 0,
  redo: false,
  note: "",
});
const storeKey = "zero.depth.direction.lab.1";
let picks = cues.map(blank),
  overall = "",
  base = 0,
  mode = 0,
  sel = 3,
  proposed = 0,
  noticeTimer;
function notify(s) {
  clearTimeout(noticeTimer);
  $("#notice").textContent = s;
  $("#notice").hidden = false;
  noticeTimer = setTimeout(() => ($("#notice").hidden = true), 2800);
}
function state() {
  return {
    session: "zero-depth-lab-1",
    baseline: "0ba5a804",
    base: titles[base],
    overall,
    choices: Object.fromEntries(
      cues.map(([k], i) => [
        k,
        { ...picks[i], direction: titles[picks[i].pick] },
      ]),
    ),
  };
}
function restore(s) {
  if (
    s.session !== "zero-depth-lab-1" ||
    typeof s.overall !== "string" ||
    !titles.slice(0, 4).includes(s.base)
  )
    throw Error();
  const arr = cues.map(([k]) => {
    const p = s.choices[k];
    if (
      !p ||
      typeof p.note !== "string" ||
      typeof p.redo !== "boolean" ||
      ![0, 1, 2, 3].includes(p.pick) ||
      ["gain", "air", "bass"].some(
        (n) =>
          !Number.isInteger(p[n]) ||
          p[n] > 6 ||
          p[n] < (n === "gain" ? -9 : -6),
      )
    )
      throw Error();
    return {
      pick: p.pick,
      redo: p.redo,
      note: p.note.slice(0, 1600),
      bass: p.bass,
      air: p.air,
      gain: p.gain,
    };
  });
  picks = arr;
  overall = s.overall.slice(0, 3200);
  base = titles.indexOf(s.base);
}
try {
  const s = localStorage.getItem(storeKey);
  if (s) {
    restore(JSON.parse(s));
    mode = 4;
  }
} catch {
  notify("Use Export picks to keep this session.");
}
function save() {
  try {
    localStorage.setItem(storeKey, JSON.stringify(state()));
    $("#saved").textContent = "Saved locally · based on " + titles[base];
  } catch {
    $("#saved").textContent = "Storage unavailable · export to save";
  }
}
const rate = 44100,
  duration = 12,
  frames = duration * rate,
  db = (x) => 10 ** (x / 20);
const clips = {};
for (const [id, b64] of Object.entries(pcm)) {
  let b = atob(b64),
    u = new Uint8Array(b.length);
  for (let j = 0; j < b.length; j++) u[j] = b.charCodeAt(j);
  clips[id] = Float32Array.from(new Int16Array(u.buffer), (v) => v / 32768);
}
const events = [
  [0.22, 0],
  [0.34, 1],
  [0.63, 0],
  [0.74, 1],
  [1.14, 6],
  [1.58, 2],
  [1.74, 2],
  [1.91, 2],
  [2.08, 2],
  [2.25, 2],
  [2.6, 3],
  [3.77, 4],
  [4.63, 5],
  [5.87, 0],
  [5.99, 1],
  [6.21, 8],
  [6.44, 2],
  [6.61, 2],
  [6.81, 6],
  [7.13, 9],
  [8.46, 0],
  [8.58, 1],
  [8.87, 0],
  [8.99, 1],
  [9.33, 6],
  [10.28, 7],
];
const strength = [0.79, 0.98, 0.69, 0.86, 0.81, 0.92, 0.72, 0.92, 1.12, 1.09];
const tuned = (i, j, settings) => {
  const x = clips[cues[i][0] + j];
  if (!settings || !(settings.gain || settings.air || settings.bass)) return x;
  const y = new Float32Array(x.length);
  const weight = db(settings.bass) - 1,
    brightness = db(settings.air) - 1,
    g = db(settings.gain);
  const a = 1 - Math.exp((-2 * Math.PI * 180) / rate),
    b = 1 - Math.exp((-2 * Math.PI * 3300) / rate);
  let low = 0,
    mid = 0;
  for (let k = 0; k < x.length; k++) {
    low += a * (x[k] - low);
    mid += b * (x[k] - mid);
    y[k] = (x[k] + weight * low + brightness * (x[k] - mid)) * g;
  }
  return y;
};
function mix(m) {
  const y = new Float32Array(frames);
  function add(x, t, v, speed = 1) {
    const at = Math.round(t * rate);
    for (let n = 0; n * speed < x.length && at + n < frames; n++)
      y[at + n] += v * x[Math.floor(n * speed)];
  }
  if ($("#score").checked) add(clips.score, 0, 1);
  const density = Number($("#density").value);
  if (density) {
    let j = 0;
    for (let t = 0.41; t < 9.5; t += density === 1 ? 0.49 : 0.139) {
      const duck = t > 6.04 && t < 7.7 ? 0.35 : 1;
      add(
        clips["foe" + (j % 4)],
        t,
        duck * (density === 1 ? 0.27 : 0.62),
        [0.95, 1.07, 1, 0.91][j % 4],
      );
      j++;
    }
  }
  const bank = cues.map((_, i) =>
    tuned(i, m === 4 ? picks[i].pick : m, m === 4 ? picks[i] : null),
  );
  let count = 0,
    last = -1;
  for (const [t, i] of events) {
    const repeat = i === 2 && t - last < 0.25;
    const speed = repeat ? [1.02, 0.96, 1.04, 0.98][count++ % 4] : 1;
    add(
      bank[i],
      t,
      strength[i] * (repeat ? 0.64 : 1) * (t > 6.25 && t < 7 ? 0.74 : 1),
      speed,
    );
    last = t;
  }
  return y;
}
let mixes = [],
  ctx,
  master,
  voice,
  started = 0,
  place = 0,
  isSolo = false,
  queueId = 0;
function refresh(full = true) {
  if (full) mixes = [0, 1, 2, 3, 4].map(mix);
  else mixes[4] = mix(4);
  if (voice && !isSolo && (full || mode === 4)) start(mode, time());
  else paint();
}
function sound() {
  if (!ctx) {
    ctx = new AudioContext();
    master = ctx.createGain();
    const limit = ctx.createDynamicsCompressor();
    limit.threshold.value = -2;
    limit.knee.value = 1;
    limit.ratio.value = 16;
    limit.attack.value = 0.002;
    limit.release.value = 0.08;
    master.connect(limit).connect(ctx.destination);
    volume();
  }
  if (ctx.state === "suspended") ctx.resume();
}
function volume() {
  if (master) master.gain.value = Number($("#vol").value) / 100;
}
function time() {
  return voice && !isSolo ? (ctx.currentTime - started) % duration : place;
}
function release() {
  if (!voice) return;
  const old = voice;
  voice = null;
  old.src.onended = null;
  old.bus.gain.cancelScheduledValues(ctx.currentTime);
  old.bus.gain.setTargetAtTime(0, ctx.currentTime, 0.004);
  old.src.stop(ctx.currentTime + 0.03);
}
function stop(reset = true) {
  if (!reset) place = time();
  else place = 0;
  queueId++;
  release();
  isSolo = false;
  all(".listen").forEach((b) => b.classList.remove("active"));
  paint();
}
function playBuf(x, offset, loop, done) {
  sound();
  release();
  const buf = ctx.createBuffer(1, x.length, rate);
  buf.copyToChannel(x, 0);
  const src = ctx.createBufferSource(),
    bus = ctx.createGain();
  src.buffer = buf;
  src.loop = loop;
  src.connect(bus).connect(master);
  const now = ctx.currentTime;
  bus.gain.setValueAtTime(0, now);
  bus.gain.linearRampToValueAtTime(0.77, now + (offset ? 0.015 : 0.001));
  voice = { src, bus };
  src.onended = () => {
    if (voice?.src === src) {
      voice = null;
      done();
    }
  };
  src.start(now, offset);
  return now;
}
function start(m, at = 0) {
  stop();
  mode = m;
  place = Math.max(0, Math.min(11.999, at));
  started =
    playBuf(mixes[mode], place, $("#loop").checked, () => stop()) - place;
  paint();
}
function switchTo(m) {
  start(m, voice && !isSolo ? time() : place);
}
function toggle() {
  if (voice) stop(false);
  else start(mode, place);
}
function solo(j, sequence = false) {
  stop(false);
  const token = queueId;
  isSolo = true;
  function next(n) {
    if (token !== queueId) return;
    const p = picks[sel],
      side = n === 4 ? p.pick : n;
    all(".listen").forEach((el, i) =>
      el.classList.toggle("active", i === side),
    );
    const x = tuned(sel, side, n === 4 ? p : null);
    $("#now").textContent = cues[sel][1] + " / " + titles[n];
    playBuf(x, 0, false, () => {
      if (sequence && n < 3) setTimeout(() => next(n + 1), 270);
      else stop(false);
    });
  }
  next(j);
  paint();
}
function graphic(m) {
  let d = "";
  for (let i = 0; i < 78; i++) {
    const u = i / 77,
      x = 3 + 3 * i;
    const h = [
      (1 + 0.5 * Math.cos(u * 61)) * Math.exp(-u * 2.7) * 16,
      22 * Math.exp(-((u * 4) % 1) * 4),
      23 * Math.exp(-u * 3) * (0.5 + 0.5 * Math.sin(16 * u + 0.55)) +
        8 * Math.exp(-u * 1.6),
      16 * Math.sin(11 * u) ** 2 * Math.exp(-u * 1.9),
    ][m];
    const a = Math.max(1, h * (0.78 + 0.22 * Math.sin(86 * u + m)));
    d += "M" + x + " " + (26 - a) + "v" + 2 * a;
  }
  return (
    '<svg viewBox="0 0 238 52" preserveAspectRatio="none" fill="none" stroke="currentColor" stroke-width="1.8" aria-hidden="true"><path d="' +
    d +
    '"/></svg>'
  );
}
$("#cards").innerHTML = blurbs
  .map(
    (b, i) =>
      `<div class="card" style="--c:${colors[i]}"><button class="audition" data-mode="${i}">${graphic(i)}<div class="line"><strong>${titles[i]}</strong><span class="space"></span><kbd>${i}</kbd><span class="disc">▶</span></div><p>${b}</p></button><button class="use" data-use="${i}">Use as starting point</button></div>`,
  )
  .join("");
$("#markers").innerHTML = [
  [0.22, "Melee"],
  [1.58, "Orb"],
  [2.6, "Void"],
  [3.77, "Laser"],
  [4.63, "Bomb"],
  [6.21, "Warning"],
  [7.13, "Slam"],
  [8.46, "Melee"],
  [10.28, "Chest"],
]
  .map(([t, k]) => `<span style="left:${(t / duration) * 100}%">${k}</span>`)
  .join("");
function paint() {
  document.documentElement.style.setProperty("--active", colors[mode]);
  all(".card").forEach((c, i) => c.classList.toggle("on", i === mode));
  $("#mine").classList.toggle("on", mode === 4);
  $("#playing").textContent = titles[mode];
  $("#play").textContent = voice ? "Ⅱ" : "▶";
  const c = $("#wave"),
    scale = devicePixelRatio || 1,
    w = (c.width = c.clientWidth * scale),
    h = (c.height = c.clientHeight * scale);
  const g = c.getContext("2d"),
    x = mixes[mode];
  if (!x) return;
  const bars = Math.max(100, Math.floor(w / scale / 3));
  g.fillStyle = colors[mode];
  for (let j = 0; j < bars; j++) {
    let hi = 0;
    for (
      let k = Math.floor((j * frames) / bars);
      k < ((j + 1) * frames) / bars;
      k++
    )
      hi = Math.max(hi, Math.abs(x[k]));
    const v = Math.max(1, Math.min(1, hi) ** 0.7 * h * 0.68);
    g.fillRect((j * w) / bars, h * 0.6 - v / 2, (w / bars) * 0.65, v);
  }
}
function tick() {
  const t = time();
  $("#cursor").style.left = (t / duration) * 100 + "%";
  $("#clock").textContent = t.toFixed(2) + " / 12 s";
  if (!isSolo) {
    const event = events.filter((e) => e[0] <= t).at(-1);
    $("#now").textContent =
      (voice ? "Playing" : t ? "Paused" : "Ready") +
      (event ? " · " + cues[event[1]][1] : "");
  }
  requestAnimationFrame(tick);
}
function show() {
  const p = picks[sel],
    cue = cues[sel];
  $("#list").innerHTML = cues
    .map(
      (c, i) =>
        `<button data-index="${i}" class="row ${i === sel ? "on" : ""}"><span>${String(i + 1).padStart(2, "0")}</span>${c[1]}${picks[i].redo ? "<em>Rethink</em>" : ""}<b style="color:${colors[picks[i].pick]}">${["Original", "A", "B", "C"][picks[i].pick]}</b></button>`,
    )
    .join("");
  $("#name").textContent = cue[1];
  $("#question").textContent = cue[2];
  $("#options").innerHTML = titles
    .slice(0, 4)
    .map(
      (t, j) =>
        `<div class="option" style="--c:${colors[j]}"><button class="listen" data-listen="${j}">▶ &nbsp;${t}</button><p>${j ? cue[2 + j] : "Original cue at matched level"}</p><a download href="Audio/${cue[0] + j}.wav">WAV</a><a download href="Audio/${cue[0] + j}.mp3">MP3</a><button class="pick ${j === p.pick ? "picked" : ""}" data-pick="${j}">${j === p.pick ? "✓ Picked" : "Pick"}</button></div>`,
    )
    .join("");
  for (const n of ["bass", "air", "gain"]) {
    const el = $("#" + n);
    el.value = p[n];
    el.nextElementSibling.textContent = p[n] + " dB";
  }
  $("#notes").value = p.note;
  $("#redo").checked = p.redo;
  $("#overall").value = overall;
}
function edit() {
  save();
  show();
  refresh(false);
}
function use() {
  picks.forEach((p, i) => {
    picks[i] = { ...blank(), pick: proposed, note: p.note, redo: p.redo };
  });
  base = proposed;
  edit();
  switchTo(4);
}
$("#cards").onclick = (e) => {
  const b = e.target.closest("button");
  if (!b) return;
  if (b.dataset.mode !== undefined) return switchTo(+b.dataset.mode);
  proposed = +b.dataset.use;
  if (picks.some((p) => p.pick !== base || p.bass || p.air || p.gain))
    $("#confirm").showModal();
  else use();
};
$("#cancel").onclick = () => $("#confirm").close();
$("#apply").onclick = () => {
  $("#confirm").close();
  use();
};
$("#play").onclick = toggle;
$("#stop").onclick = () => stop();
$("#mine").onclick = () => switchTo(4);
$("#map").onclick = (e) => {
  const box = $("#map").getBoundingClientRect();
  start(mode, ((e.clientX - box.left) / box.width) * duration);
};
$("#vol").oninput = volume;
$("#loop").onchange = () => {
  if (voice && !isSolo) voice.src.loop = $("#loop").checked;
};
for (const id of ["score", "density"]) $("#" + id).onchange = () => refresh();
$("#list").onclick = (e) => {
  const b = e.target.closest("button");
  if (b) {
    if (isSolo) stop(false);
    sel = +b.dataset.index;
    show();
    $(".row.on").scrollIntoView({ block: "nearest", inline: "nearest" });
  }
};
$("#options").onclick = (e) => {
  const b = e.target.closest("button");
  if (!b) return;
  if (b.dataset.listen !== undefined) solo(+b.dataset.listen);
  else {
    picks[sel].pick = +b.dataset.pick;
    edit();
    if (voice && !isSolo) {
      if (mode !== 4) switchTo(4);
    } else solo(4);
  }
};
$("#sequence").onclick = () => solo(0, true);
$("#solo").onclick = () => solo(4);
$("#context").onclick = () =>
  start(4, Math.max(0, events.find((v) => v[1] === sel)[0] - 0.42));
$("#reset").onclick = () => {
  const p = picks[sel];
  picks[sel] = { ...blank(), pick: base, note: p.note, redo: p.redo };
  edit();
};
for (const id of ["bass", "air", "gain"]) {
  const input = $("#" + id);
  input.oninput = () => {
    picks[sel][id] = +input.value;
    input.nextElementSibling.textContent = input.value + " dB";
  };
  input.onchange = () => {
    edit();
    if (voice && !isSolo) {
      if (mode !== 4) switchTo(4);
    } else solo(4);
  };
}
$("#notes").oninput = (e) => {
  picks[sel].note = e.target.value;
  save();
};
$("#overall").oninput = (e) => {
  overall = e.target.value;
  save();
};
$("#redo").onchange = (e) => {
  picks[sel].redo = e.target.checked;
  save();
  show();
};
$("#references").onclick = () => {
  stop(false);
  $("#refs").showModal();
};
$("#dismiss").onclick = () => $("#refs").close();
all("article a").forEach((a) => {
  a.target = "_blank";
  a.rel = "noopener noreferrer";
});
$("#save").onclick = () => {
  const link = document.createElement("a");
  link.download = "ZeroDepth-direction.json";
  link.href = URL.createObjectURL(
    new Blob([JSON.stringify(state(), null, 2)], { type: "application/json" }),
  );
  link.click();
  setTimeout(() => URL.revokeObjectURL(link.href), 4000);
};
$("#load").onclick = () => $("#file").click();
$("#file").onchange = async (e) => {
  try {
    const x = JSON.parse(await e.target.files[0].text());
    if (!confirm("Replace only your lab choices and notes with this session?"))
      return;
    restore(x);
    stop();
    mode = 4;
    edit();
    notify("Picks restored.");
  } catch {
    notify("Choose a Sound Direction Lab JSON file.");
  } finally {
    e.target.value = "";
  }
};
window.onkeydown = (e) => {
  if (
    e.ctrlKey ||
    e.altKey ||
    e.metaKey ||
    e.repeat ||
    $("dialog[open]") ||
    /INPUT|TEXTAREA|SELECT/.test(e.target.tagName)
  )
    return;
  if (e.key === " ") {
    e.preventDefault();
    toggle();
  }
  if (/^[0-3]$/.test(e.key)) switchTo(+e.key);
};
window.onresize = paint;
show();
refresh();
save();
tick();
