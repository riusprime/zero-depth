"use strict";
const $ = (s) => document.querySelector(s),
  all = (s) => [...document.querySelectorAll(s)];
const names = [
  "blade_slash_1",
  "blade_hit",
  "bolt_fire",
  "void_hum",
  "laser_fire",
  "bomb_blast",
  "dash",
  "chest_open",
  "boss_telegraph",
  "boss_slam",
  "frost_nova",
  "arc_field",
  "wave_fire",
  "rune_eclipse",
  "shard_collect",
  "shop_buy",
  "fountain_heal",
  "portal_open",
];
const titles = [
  "Blade swing",
  "Blade impact",
  "Orb",
  "Void",
  "Laser",
  "Bomb blast",
  "Dash",
  "Chest opening",
  "Boss warning",
  "Boss slam",
  "Frost Nova",
  "Arc field",
  "Wave",
  "Rune burst",
  "Shard pickup",
  "Shop purchase",
  "Fountain heal",
  "Exit portal",
];
const style = ["Original", "A · Precision", "B · Weight", "C · Space"];
const choices = [
  ["Round 1", "Smoother edge|Less hiss, more body."],
  ["Round 1", "Contact|A tighter low knock beneath the slice."],
  ["Round 1", "Soft volley|Less upper bite across five shots."],
  ["Round 1", "Gravity|Extra harmonic weight under the same inward bend."],
  ["Original"],
  [
    "Round 1",
    "Punch|Quick pressure behind the crack.",
    "Deep boom|Longer rumble and falling grit.",
  ],
  ["Round 1", "Fabric|A short cloth layer under the air."],
  ["Round 1", "Latch|A small metal click before the shimmer."],
  [
    "Round 1",
    "Clarion|One bright, sustained trumpet call.",
    "Double brass|Two urgent, overlapping brass strikes.",
    "Rising call|An ascending two-note horn with a short echo.",
  ],
  [
    "Round 1",
    "Stone|Ground impact with a tight low pulse.",
    "Aftershock|Two deep hits and a longer floor vibration.",
  ],
  [
    "Shipped",
    "A · Snap|Fracture with a sharp icy front.",
    "C · Crystal|Ice shards scatter in a resonant space.",
  ],
  [
    "Shipped",
    "A · Spark|Fast discharge and metal snap.",
    "C · Conduit|A hollow arc trailing through a chamber.",
  ],
  [
    "Shipped",
    "A · Surge|A tight sheet of fast-moving water.",
    "C · Undertow|A wider rush that recedes into droplets.",
  ],
  [
    "Shipped",
    "A · Fracture|Crack and a pitched bell attack.",
    "C · Resonance|Low bronze and a lingering overtone.",
  ],
  [
    "Shipped",
    "A · Chip|Gold and glass, cut short for repeats.",
    "C · Glint|A soft, high ring on each pickup.",
  ],
  [
    "Shipped",
    "A · Exchange|Coins and a closing clasp.",
    "C · Reward|Coins settle into a musical answer.",
  ],
  [
    "Shipped",
    "A · Splash|Water with a quick ascending flourish.",
    "C · Spring|Drops and a quiet reflection.",
  ],
  [
    "Shipped",
    "A · Threshold|Rapid air pull with a bright release.",
    "C · Passage|A cloud of air opens into a longer echo.",
  ],
];
const plans = [
  {
    name: "Boss & bomb",
    title: "Can you hear the warning through the fight?",
    info: "Try the three brass calls against the same melee rush. The bomb and slam get two deeper versions each. Switch to Swarm to stress-test the warning.",
    ids: [8, 5, 9],
    duration: 9,
    lanes: ["Round 1", "Clarion + punch", "Double + deep", "Rising + deep"],
    versions: [
      [0, 0, 0],
      [1, 1, 1],
      [2, 2, 2],
      [3, 2, 2],
    ],
    events: [
      [0.13, 0],
      [0.26, 1],
      [0.5, 0],
      [0.63, 1],
      [0.94, 2],
      [1.11, 2],
      [1.28, 2],
      [1.58, 5],
      [3.16, 0],
      [3.29, 1],
      [3.55, 8],
      [3.69, 2],
      [3.86, 2],
      [4.12, 6],
      [4.47, 9],
      [6.28, 8],
      [6.91, 6],
      [7.2, 9],
    ],
    markers: [
      [0.13, "Blade"],
      [1.58, "Bomb"],
      [3.55, "Warning"],
      [4.47, "Slam"],
      [6.28, "Warning"],
      [7.2, "Slam"],
    ],
  },
  {
    name: "Magic",
    title: "What makes each spell recognizable?",
    info: "Compare precision and space across ice, electricity, water and runes. Your selected Void cast stays fixed at the start as a reference.",
    ids: [10, 11, 12, 13],
    duration: 8,
    lanes: ["Shipped", "A · Precision", "C · Space"],
    events: [
      [0.12, 3],
      [1.33, 10],
      [2.67, 11],
      [3.12, 11],
      [4.26, 12],
      [5.91, 13],
    ],
    markers: [
      [0.12, "Void"],
      [1.33, "Ice"],
      [2.67, "Arc"],
      [4.26, "Wave"],
      [5.91, "Rune"],
    ],
  },
  {
    name: "Interactions",
    title: "Which rewards can you hear without looking?",
    info: "Your A chest opens first. Listen for three pickups, a purchase, healing and the exit. Each shard steps up in pitch as it does in the game.",
    ids: [14, 15, 16, 17],
    duration: 8.5,
    lanes: ["Shipped", "A · Precision", "C · Space"],
    events: [
      [0.12, 7],
      [1.16, 14],
      [1.29, 14, 1.12246],
      [1.42, 14, 1.25992],
      [2.51, 15],
      [3.79, 16],
      [5.61, 17],
    ],
    markers: [
      [0.12, "Chest"],
      [1.16, "Shards"],
      [2.51, "Buy"],
      [3.79, "Heal"],
      [5.61, "Portal"],
    ],
  },
  {
    name: "Precision",
    title: "Keep the timing. Refine the texture.",
    info: "Your swing stays at −5 dB. The laser stays original. Listen to the rapid orb volley and the downward bend of Void, then compare the smaller changes to each cue.",
    ids: [0, 1, 2, 3, 6, 7],
    duration: 8.6,
    lanes: ["Round 1", "Polished A"],
    events: [
      [0.14, 0],
      [0.26, 1],
      [0.52, 0],
      [0.64, 1],
      [1.06, 6],
      [1.58, 2],
      [1.74, 2],
      [1.91, 2],
      [2.08, 2],
      [2.25, 2],
      [2.67, 3],
      [3.88, 4],
      [5, 0],
      [5.12, 1],
      [5.51, 6],
      [6.5, 7],
    ],
    markers: [
      [0.14, "Blade"],
      [1.06, "Dash"],
      [1.58, "Orb"],
      [2.67, "Void"],
      [3.88, "Laser"],
      [5, "Blade"],
      [6.5, "Chest"],
    ],
  },
];
const R = 44100,
  colors = ["#bcc8dd", "#f8b886", "#8bdcd4", "#e8a7cd", "#cef593"];
const clips = {};
for (const [id, b64] of Object.entries(audioData)) {
  const bytes = Uint8Array.from(atob(b64), (c) => c.charCodeAt(0));
  clips[id] = Float32Array.from(new Int16Array(bytes.buffer), (v) => v / 32768);
}
const suggested = [1, 1, 1, 1, 0, 2, 1, 1, 2, 2, 0, 0, 0, 0, 0, 0, 0, 0];
let picks = names.map(() => null),
  notes = plans.map(() => ""),
  section = 0,
  lane = 2,
  context,
  session = null,
  position = 0,
  token = 0,
  timer,
  tracks = [];
const key = "zd-direction-round2-0ba5a804";
function settings() {
  return {
    session: key,
    baseline: profile,
    scenes: Object.fromEntries(plans.map((p, i) => [p.name, notes[i]])),
    choices: Object.fromEntries(
      names.map((k, i) => [
        k,
        {
          pick: picks[i],
          label:
            i === 4
              ? "Original"
              : picks[i] === null
                ? "Open"
                : picks[i] === -1
                  ? "Remake"
                  : choices[i][picks[i]].split("|")[0],
        },
      ]),
    ),
  };
}
function restore(s) {
  if (
    s.session !== key ||
    JSON.stringify(s.baseline) !== JSON.stringify(profile)
  )
    throw Error();
  const next = names.map((k, i) => {
    const j = s.choices[k].pick;
    if (
      j !== null &&
      (!Number.isInteger(j) || j < -1 || j >= choices[i].length || i === 4)
    )
      throw Error();
    return j;
  });
  const text = plans.map((p) => {
    const note = s.scenes[p.name];
    if (typeof note !== "string") throw Error();
    return note.slice(0, 3000);
  });
  picks = next;
  notes = text;
}
function version(i, group, side) {
  const p = plans[group],
    index = p.ids.indexOf(i);
  if (index < 0) return 0;
  if (side === -1)
    return picks[i] === null || picks[i] === -1 ? suggested[i] : picks[i];
  return p.versions ? p.versions[side][index] : side;
}
function buildScene(group, side, density, music) {
  const p = plans[group],
    y = new Float32Array(Math.round(R * p.duration));
  function add(x, t, g, s = 1) {
    const at = Math.round(t * R),
      len = Math.min(y.length - at, Math.floor((x.length - 1) / s));
    for (let a = 0; a < len; a++) {
      const pos = a * s,
        k = Math.floor(pos);
      y[a + at] += g * (x[k] + (pos - k) * (x[k + 1] - x[k]));
    }
  }
  if (music) add(clips.score, 0, 0.92);
  if (density && group !== 2) {
    let index = 0;
    for (
      let t = 0.28;
      t < p.duration - 1.26;
      t += density === 1 ? 0.54 : 0.142
    ) {
      const duck =
        group === 0 && ((t > 3.32 && t < 4.96) || (t > 6.04 && t < 7.64))
          ? 0.32
          : 1;
      add(
        clips["foe" + (index % 4)],
        t,
        (density === 1 ? 0.22 : 0.57) * duck,
        [0.94, 1.05, 1, 0.97][index % 4],
      );
      index++;
    }
  }
  let last = -2;
  for (const [t, i, speed] of p.events) {
    const x = clips[names[i] + version(i, group, side)];
    const gain = 10 ** ((profile[names[i]]?.gain || 0) / 20);
    const level = [
      0.79, 0.98, 0.69, 0.86, 0.81, 0.97, 0.72, 0.92, 1.24, 1.09, 0.92, 0.79,
      0.92, 0.92, 0.72, 0.87, 0.92, 0.9,
    ][i];
    add(
      x,
      t,
      gain * level * (i === 2 && t - last < 0.25 ? 0.64 : 1),
      speed || 1,
    );
    if (i === 2) last = t;
  }
  for (let i = 0; i < Math.round(0.28 * R); i++)
    y[y.length - 1 - i] *= i / (0.28 * R);
  return y;
}
function save() {
  try {
    localStorage.setItem(key, JSON.stringify(settings()));
    $("#saved").textContent = "Saved locally · Round 2";
  } catch {
    $("#saved").textContent = "Export to keep your choices";
  }
}
function toast(msg) {
  clearTimeout(timer);
  $("#toast").textContent = msg;
  $("#toast").hidden = false;
  timer = setTimeout(() => ($("#toast").hidden = true), 3300);
}
function current() {
  return session?.scene
    ? (context.currentTime - session.start) % plans[section].duration
    : position;
}
function silence(reset = false) {
  token++;
  position = reset ? 0 : current();
  if (session) {
    const { source, gain } = session;
    source.onended = null;
    gain.gain.setTargetAtTime(0, context.currentTime, 0.004);
    source.stop(context.currentTime + 0.028);
    session = null;
  }
  all(".listen").forEach((b) => b.classList.remove("playing"));
  $("#go").textContent = "▶ Play scene";
}
let master;
function play(x, offset, scene, after, scale = 1) {
  if (!context) {
    context = new AudioContext();
    master = context.createGain();
    const limit = context.createDynamicsCompressor();
    limit.threshold.value = -2;
    limit.knee.value = 1;
    limit.attack.value = 0.002;
    limit.ratio.value = 18;
    limit.release.value = 0.07;
    master.connect(limit).connect(context.destination);
  }
  if (context.state === "suspended") context.resume();
  master.gain.value = +$("#volume").value / 100;
  const source = context.createBufferSource(),
    gain = context.createGain();
  source.buffer = context.createBuffer(1, x.length, R);
  source.buffer.copyToChannel(x, 0);
  source.loop = scene && $("#loop").checked;
  source.connect(gain).connect(master);
  const now = context.currentTime;
  gain.gain.setValueAtTime(0, now);
  gain.gain.linearRampToValueAtTime(
    0.77 * scale,
    now + (offset ? 0.015 : 0.001),
  );
  session = { source, gain, start: now - offset, scene };
  source.onended = () => {
    if (session?.source === source) {
      session = null;
      after();
    }
  };
  source.start(now, offset);
  $("#go").textContent = scene ? "Ⅱ Pause" : "▶ Play scene";
}
function start(v = lane, t = current()) {
  silence();
  lane = v;
  position = Math.max(0, Math.min(plans[section].duration - 0.001, t));
  play(tracks[lane], position, true, () => silence(true));
  paint();
}
function solo(i, j, sequence = false) {
  silence();
  const id = token;
  function next(a) {
    if (id !== token) return;
    all(".listen").forEach((b) =>
      b.classList.toggle("playing", b.dataset.solo === i + "-" + a),
    );
    $("#status").textContent = titles[i] + " / " + choices[i][a].split("|")[0];
    play(
      clips[names[i] + a],
      0,
      false,
      () => {
        if (sequence && a + 1 < choices[i].length)
          setTimeout(() => next(a + 1), 315);
        else silence();
      },
      10 ** ((profile[names[i]]?.gain || 0) / 20),
    );
  }
  next(j);
}
function rebuild() {
  const playing = session?.scene;
  tracks = plans[section].lanes.map((_, j) =>
    buildScene(section, j, +$("#density").value, $("#music").checked),
  );
  tracks[-1] = buildScene(
    section,
    -1,
    +$("#density").value,
    $("#music").checked,
  );
  if (playing) start();
  else paint();
}
function paint() {
  const color = colors[lane === -1 ? 4 : lane];
  document.documentElement.style.setProperty("--accent", color);
  all("[data-lane]").forEach((b) =>
    b.classList.toggle("active", +b.dataset.lane === lane),
  );
  $("#all").disabled = lane === -1;
  const el = $("#scope"),
    g = el.getContext("2d"),
    d = window.devicePixelRatio || 1,
    w = (el.width = el.clientWidth * d),
    h = (el.height = el.clientHeight * d);
  const x = tracks[lane],
    bars = Math.max(90, Math.round(w / (3 * d)));
  g.fillStyle = color;
  for (let a = 0; a < bars; a++) {
    let v = 0;
    for (
      let i = Math.floor((a * x.length) / bars);
      i < ((a + 1) * x.length) / bars;
      i++
    )
      v = Math.max(v, Math.abs(x[i]));
    let high = Math.max(1, Math.min(1, v) ** 0.7 * h * 0.67);
    g.fillRect((w * a) / bars, h * 0.59 - high / 2, (w / bars) * 0.65, high);
  }
}
function tick() {
  const t = current(),
    p = plans[section];
  $("#playhead").style.left = (t / p.duration) * 100 + "%";
  $("#clock").textContent = t.toFixed(2) + " / " + p.duration + " s";
  if (!session || session.scene) {
    const event = p.events.filter(([at]) => at <= t).at(-1);
    $("#status").textContent =
      (p.lanes[lane] || "My picks") +
      (event ? " · " + titles[event[1]] : " · Ready");
  }
  requestAnimationFrame(tick);
}
function display() {
  $("#nav").innerHTML = plans
    .map(
      (p, i) =>
        `<button data-index="${i}" class="${i === section ? "on" : ""}">${p.name}<span>${p.ids.filter((j) => picks[j] !== null).length} / ${p.ids.length}</span></button>`,
    )
    .join("");
  const p = plans[section];
  $("#rows").innerHTML = p.ids
    .map(
      (
        i,
      ) => `<article class="row"><div><span class="index">${i < 10 ? style[profile[names[i]].pick] : "NEW STUDY"}${profile[names[i]]?.gain ? " · " + profile[names[i]].gain + " dB" : ""}</span><h3>${titles[i]}</h3><div class="meta"><button class="mini" data-compare="${i}">▶ Compare</button><button class="mini" style="${picks[i] === -1 ? "color:#fac69d" : ""}" data-redo="${i}">${picks[i] === -1 ? "✓ Remake" : "Remake"}</button></div></div>
 <div class="group" style="--n:${choices[i].length}">${choices[i]
   .map((s, j) => {
     const [title, desc] = s.split("|"),
       path = "Audio/" + names[i] + j;
     return `<div class="take ${picks[i] === j ? "chosen" : ""}" style="--tone:${colors[j]}"><button class="listen" data-solo="${i}-${j}">▶ &nbsp; ${title}</button><p>${desc || (i === 8 ? "Earlier C for comparison only." : i < 10 ? "Your saved choice." : "Original game sound.")}</p><div class="sample"><button class="pick" data-pick="${i}-${j}">${picks[i] === j ? "✓ Picked" : "Pick"}</button><span class="space"></span><a download href="${path}.wav">WAV</a><a download href="${path}.mp3">MP3</a></div></div>`;
   })
   .join("")}</div></article>`,
    )
    .join("");
}
function change(i) {
  silence(true);
  section = i;
  lane = i === 0 ? 2 : 1;
  const p = plans[i];
  $("#caption").textContent = "Round 02  /  " + p.name;
  $("#title").textContent = p.title;
  $("#desc").textContent = p.info;
  $("#foes").style.display = i === 2 ? "none" : "flex";
  $("#notes").value = notes[i];
  $("#lanes").innerHTML = p.lanes
    .concat("My picks")
    .map(
      (s, j) =>
        `<button style="--tone:${colors[j === p.lanes.length ? 4 : j]}" data-lane="${j === p.lanes.length ? -1 : j}">▶ &nbsp;${s}</button>`,
    )
    .join("");
  $("#marks").innerHTML = p.markers
    .map(
      ([t, l]) => `<span style="left:${(t / p.duration) * 100}%">${l}</span>`,
    )
    .join("");
  display();
  rebuild();
}
function updatePicks() {
  const playing = session?.scene;
  if (!playing) silence();
  lane = -1;
  save();
  display();
  rebuild();
}
$("#nav").onclick = (e) => {
  const b = e.target.closest("button");
  if (b) change(+b.dataset.index);
};
$("#lanes").onclick = (e) => {
  const b = e.target.closest("button");
  if (b) start(+b.dataset.lane);
};
$("#rows").onclick = (e) => {
  const b = e.target.closest("button");
  if (!b) return;
  const d = b.dataset;
  if (d.solo) return solo(...d.solo.split("-").map(Number));
  if (d.compare) return solo(+d.compare, 0, true);
  const [i, j] = d.redo ? [+d.redo, -1] : d.pick.split("-").map(Number);
  picks[i] = picks[i] === j ? null : j;
  updatePicks();
  if (!session && j !== -1 && picks[i] !== null) solo(i, j);
};
$("#all").onclick = () => {
  if (lane === -1) return;
  const p = plans[section];
  if (
    p.ids.some((i) => picks[i] !== null) &&
    !confirm("Replace only the choices in this scene?")
  )
    return;
  p.ids.forEach((i) => (picks[i] = version(i, section, lane)));
  updatePicks();
  toast("Scene choices saved");
};
$("#timeline").onclick = (e) => {
  const box = $("#timeline").getBoundingClientRect();
  start(lane, ((e.clientX - box.left) * plans[section].duration) / box.width);
};
$("#loop").onchange = () => {
  if (session?.scene) session.source.loop = $("#loop").checked;
};
$("#volume").oninput = () => {
  if (master) master.gain.value = +$("#volume").value / 100;
};
$("#music").onchange = $("#density").onchange = rebuild;
$("#go").onclick = () => (session?.scene ? silence() : start());
$("#stop").onclick = () => silence(true);
$("#notes").oninput = (e) => {
  notes[section] = e.target.value;
  save();
};
$("#summary").innerHTML =
  names
    .slice(0, 10)
    .map(
      (k, i) =>
        `<div class="line">${titles[i]}<span class="space"></span>${style[profile[k].pick]}${profile[k].gain ? " · " + profile[k].gain + " dB" : ""}</div>`,
    )
    .join("") +
  "<p>My picks plays the suggested double brass and deeper impacts for open boss decisions, the polished A for open Precision cues and shipped sounds for open magic and interactions. A remake flag leaves that preview in place.</p>";
$("#guide").onclick = () => {
  silence();
  $("#history").showModal();
};
$("#close").onclick = () => $("#history").close();
$("#export").onclick = () => {
  const link = document.createElement("a");
  link.download = "ZeroDepth-round-2.json";
  link.href = URL.createObjectURL(
    new Blob([JSON.stringify(settings(), null, 2)], {
      type: "application/json",
    }),
  );
  link.click();
  setTimeout(() => URL.revokeObjectURL(link.href), 3000);
};
$("#import").onclick = () => $("#file").click();
$("#file").onchange = async (e) => {
  try {
    const obj = JSON.parse(await e.target.files[0].text());
    if (!confirm("Replace Round 2 choices and notes with this export?")) return;
    restore(obj);
    change(section);
    lane = -1;
    paint();
    save();
    toast("Round 2 restored");
  } catch {
    toast("Select a matching Round 2 JSON export.");
  } finally {
    e.target.value = "";
  }
};
window.onkeydown = (e) => {
  if (
    e.key === " " &&
    !e.repeat &&
    !$("dialog[open]") &&
    !/INPUT|TEXTAREA|SELECT/.test(e.target.tagName)
  ) {
    e.preventDefault();
    $("#go").click();
  }
};
window.onresize = paint;
try {
  const data = localStorage.getItem(key);
  if (data) restore(JSON.parse(data));
} catch {
  toast("Use Export feedback to keep your choices.");
}
change(0);
tick();
