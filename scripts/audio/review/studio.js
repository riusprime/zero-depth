"use strict";
const $ = (s) => document.querySelector(s),
  $$ = (s) => Array.from(document.querySelectorAll(s));
const STORE = "zero-depth.review.r1",
  base = "0ba5a80499af5b84ae689fce2642774d7d8d141c";
const escapeText = (s) =>
  String(s).replace(
    /[&<>"']/g,
    (c) =>
      ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[
        c
      ],
  );
const choices = ["Keep", "Replace", "Remake"];
const game = library.filter((r) => r.cat !== "Mix tests"),
  eligible = game.filter((r) => r.cat !== "Protected");
const icons = [
  "M2 12h3l3-9 5 18 4-14 3 5h2",
  "M4 5h16M4 12h16M4 19h16",
  "M3 3l5 1 11 11-4 4L4 8zM13 21l8-8M17 17l5 5",
  "M3 6l5 4 4-7 4 7 5-4-2 12H5z",
  "M12 2l2 7 8 3-8 2-2 8-2-8-8-2 8-3z",
  "M4 8l8-5 8 5v9l-8 5-8-5zM4 8l8 5 8-5M12 13v9",
  "M4 20v-3q8-7 16 0v3M16 7a4 4 0 1 1-8 0 4 4 0 1 1 8 0",
  "M4 5l4 4h8l4-4v11l-8 5-8-5zM8 13h1m6 0h1",
  "M5 16v-6a7 7 0 1 1 14 0v6l-3 1v4H8v-4zM8 12h1m6 0h1",
  "M2 17l6-10 4 6 3-5 7 10H2z",
  "M9 17V5l11-2v12M9 17a3 3 0 1 1-3-3h3M20 15a3 3 0 1 1-3-3h3",
  "M5 10h14v11H5zM8 10V7a4 4 0 1 1 8 0v3",
];
const cats = [
  "Mix tests",
  "All sounds",
  "Player attacks",
  "Bosses",
  "Impacts",
  "Interactions",
  "Player & UI",
  "Enemies",
  "Enemy deaths",
  "Ambience",
  "Music",
  "Protected",
];
let category = cats[0],
  item = library.find((r) => r.id === "scene_0"),
  take = 0,
  rows = [],
  reviews = {},
  timer;
let current = null,
  runId = 0,
  previous = "b";
function toast(s) {
  clearTimeout(timer);
  $("#toast").textContent = s;
  $("#toast").hidden = false;
  timer = setTimeout(() => ($("#toast").hidden = true), 3600);
}
function persist() {
  try {
    localStorage.setItem(STORE, JSON.stringify(reviews));
  } catch {
    toast("Storage unavailable. Use Export review to save.");
  }
}
function merge(obj) {
  if (!obj || typeof obj !== "object") throw Error();
  for (const r of eligible) {
    const value = obj[r.id];
    if (
      value &&
      typeof value.note === "string" &&
      [...choices, "Pending"].includes(value.vote)
    )
      reviews[r.id] = { vote: value.vote, note: value.note.slice(0, 4000) };
  }
}
try {
  merge(JSON.parse(localStorage.getItem(STORE) || "{}"));
} catch {
  toast("Use Export review to save your decisions.");
}
const status = (r) =>
  r.cat === "Protected" ? "Locked" : reviews[r.id]?.vote || "Pending";
const inCat = (r, c) =>
  c === "All sounds" ? r.cat !== "Mix tests" : c === r.cat;
const sectionTitles = [
  "Listen",
  "",
  "Library",
  "",
  "",
  "",
  "",
  "",
  "",
  "World",
  "",
  "Originals",
];
function nav() {
  const n = eligible.filter((r) => status(r) !== "Pending").length;
  $("#count").textContent =
    n + " of " + eligible.length + " reviewed  ·  2 protected";
  $("#done").style.width = (n / eligible.length) * 100 + "%";
  $("#cats").innerHTML = cats
    .map(
      (c, i) =>
        (sectionTitles[i]
          ? '<div class="cap">' + sectionTitles[i] + "</div>"
          : "") +
        `<button class="cat ${category === c ? "selected" : ""}" data-cat="${i}"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linejoin="round" stroke-linecap="round"><path d="${icons[i]}"/></svg>${c}<b>${library.filter((r) => inCat(r, c)).length}</b></button>`,
    )
    .join("");
}
function drawList() {
  const query = $("#q").value.trim().toLowerCase().replaceAll("_", " "),
    state = $("#status").value;
  rows = library.filter(
    (r) =>
      inCat(r, category) &&
      (!state || status(r) === state) &&
      [r.name, r.id, r.cat, r.use, ...r.layers]
        .join(" ")
        .toLowerCase()
        .replaceAll("_", " ")
        .includes(query),
  );
  $("#listhead").textContent = category + "   /   " + rows.length;
  $("#list").innerHTML =
    rows
      .map((r, i) => {
        const vote = status(r),
          desc =
            r.cat === "Mix tests"
              ? [
                  "Boss + melee · 90 defeat requests",
                  "Rapid shots · 90 defeat requests",
                  "12 attacks + impacts",
                  "Loot, shop and healing",
                ][iScene(r)]
              : r.cat +
                "  ·  " +
                (r.loop
                  ? "Loop"
                  : r.takes.length +
                    " take" +
                    (r.takes.length === 1 ? "" : "s"));
        return `<button class="row ${item === r ? "current" : ""}" data-i="${i}"><span class="dot ${vote}" title="${vote}">${r.cat === "Mix tests" ? "≋" : { Pending: "○", Locked: "◆", Keep: "A", Replace: "B", Remake: "↻" }[vote]}</span><span class="name"><b>${r.name}</b><span>${desc}</span></span><i>${(r.takes[0].b || r.takes[0].a).secs.toFixed(2)}s</i></button>`;
      })
      .join("") ||
    '<p style="padding:18px">No matches. Try another category or clear the filters.</p>';
}
const iScene = (r) => Number(r.id.slice(-1));
function deck(side, x) {
  const b = side === "b",
    scene = item.cat === "Mix tests";
  const label = b
    ? scene
      ? "Proposed mix"
      : "Redesign"
    : scene
      ? "Current mix"
      : "Original";
  const mp3 =
    b && !scene
      ? `<a download href="${x.path.replace("WAV/", "MP3/").replace(".wav", ".mp3")}">MP3 ↓</a>`
      : "";
  return `<div class="deck ${side}"><div class="line"><button data-side="${side}" aria-label="Play ${label}">▶</button><b>${side.toUpperCase()} &nbsp; ${label}</b><span class="time">${x.secs.toFixed(2)}s · ${x.peak.toFixed(1)} dBFS</span><a download href="${x.path}">${x.path.split(".").pop().toUpperCase()} ↓</a>${mp3}</div><canvas class="wave" data-side="${side}" title="Click to seek"></canvas></div>`;
}
function paint() {
  for (const el of $$(".wave")) {
    const side = el.dataset.side,
      x = item.takes[take][side];
    const scale = window.devicePixelRatio || 1,
      w = (el.width = Math.round(el.clientWidth * scale)),
      h = (el.height = Math.round(el.clientHeight * scale));
    const c = el.getContext("2d"),
      n = Math.max(1, Math.floor(w / (3.6 * scale)));
    const play = current?.side === side ? current.el.currentTime / x.secs : 0;
    c.fillStyle = getComputedStyle(el).color;
    for (let i = 0; i < n; i++) {
      const high = Math.max(
        ...x.wave.slice(
          Math.floor((i * 250) / n),
          Math.ceil(((i + 1) * 250) / n),
        ),
      );
      const height = Math.max(1.5 * scale, h * 0.92 * (high / 100) ** 0.76);
      c.globalAlpha = play > 0 && i / n > play ? 0.34 : 0.88;
      c.fillRect((i * w) / n, (h - height) / 2, (w / n) * 0.62, height);
    }
    if (play) {
      c.globalAlpha = 1;
      c.fillStyle = "#fff";
      c.fillRect(w * play, 0, 2 * scale, h);
    }
  }
}
function select(r, j = 0) {
  stop();
  item = r;
  take = j;
  previous = r.takes[j].b ? "b" : "a";
  const scene = r.cat === "Mix tests",
    locked = r.cat === "Protected",
    x = r.takes[j];
  $("#both").disabled = locked;
  $("#detail").innerHTML =
    `<div class="heading"><span class="cap">${r.cat} &nbsp; / &nbsp; ${scene ? "Scripted preview" : r.loop ? "Loop" : "One-shot"}</span>
  ${r.takes.length > 1 ? `<select id="take" aria-label="Take">${r.takes.map((_, i) => `<option value="${i}" ${i === j ? "selected" : ""}>Take ${i + 1} / ${r.takes.length}${i >= r.takes.length - r.repeats ? " · Repeat" : ""}</option>`).join("")}</select>` : ""}</div>
  <h1>${r.name}</h1><p>${escapeText(r.use)}</p><div class="pair">${deck("a", x.a)}${x.b ? deck("b", x.b) : ""}</div>`;
  if ($("#take"))
    $("#take").onchange = (e) => select(item, Number(e.target.value));
  if (scene) {
    $("#bottom").innerHTML =
      `<div class="panel"><div class="cap">What to listen for</div><p>${r.akills ? `Of 90 defeat requests, A plays ${r.akills} and B plays ${r.bkills}. Listen for the warning at 1.45s and 5.75s, then the chest at 9.56s. B limits defeats to one voice with a 320 ms gap.` : iScene(r) === 2 ? "Listen for a distinct launch and contact on each form, even when the tail of the attack is still audible." : "Listen for the difference between currency, chest, item and purchase. Each event starts one second after the previous one."}</p><p>Fixed audition, independent of review decisions. See Guide for mixer assumptions.</p></div><button id="begin">Review player attacks →</button>`;
    $("#begin").onclick = () => change("Player attacks");
  } else {
    const extra =
      r.cat === "Enemy deaths"
        ? "Short support cue · proposed single voice"
        : r.duck
          ? "Ducks world SFX"
          : r.group && r.group !== r.id
            ? "Shared group · " + r.group
            : "";
    $("#bottom").innerHTML =
      (locked
        ? '<div class="panel"><b>◆ &nbsp; Protected original</b><p>Unchanged source recording. Excluded from replacement and review votes.</p></div>'
        : `
    <div class="panel"><div class="heading"><span class="cap">Decision · all takes</span><button id="next">Next pending →</button></div><div class="line" id="votes">${choices.map((v, i) => `<button class="${v} ${status(r) === v ? "chosen" : ""}" data-vote="${v}">${["Keep A", "Replace with B", "Remake"][i]}</button>`).join("")}</div>
    <textarea id="note" aria-label="Review notes" maxlength="4000" placeholder="Notes for this cue or a specific take…"></textarea></div>`) +
      `<div class="panel"><div class="cap">${locked ? "Source" : r.cat === "Music" ? "New score" : "Sound design"}</div><p>${locked ? "Rius" : escapeText(r.layers.map((s) => s[0].toUpperCase() + s.slice(1)).join("  ·  "))}</p>
    <div class="mono">${r.bus.toUpperCase()} &nbsp; ${r.db} dB ${r.voices ? " · " + r.voices + " voice" + (r.voices > 1 ? "s" : "") + " · " + Math.round(r.gap * 1000) + " ms cooldown" : ""}</div>
    ${extra ? "<p>" + extra + "</p>" : ""}<details><summary>Game references</summary><code>${escapeText(x.a.path.replace("Original", "assets/audio"))}</code>${r.refs.map((l) => "<code>" + escapeText(l) + "</code>").join("") || "No direct event reference found."}</details></div>`;
    if (!locked) {
      $("#note").value = reviews[r.id]?.note || "";
      $("#note").oninput = (e) => {
        reviews[r.id] = { vote: status(r), note: e.target.value };
        persist();
      };
      $("#next").onclick = next;
    }
  }
  $("#desk").scrollTop = 0;
  drawList();
  paint();
}
function vote(v) {
  if (!eligible.includes(item)) return;
  reviews[item.id] = {
    vote: status(item) === v ? "Pending" : v,
    note: $("#note").value,
  };
  persist();
  nav();
  drawList();
  $$("[data-vote]").forEach((b) =>
    b.classList.toggle("chosen", b.dataset.vote === status(item)),
  );
}
function next() {
  const i = eligible.indexOf(item),
    pending = eligible
      .slice(i + 1)
      .concat(eligible.slice(0, i + 1))
      .filter((r) => status(r) === "Pending");
  const r =
    pending.find((r) => rows.includes(r) && r !== item) ||
    pending.find((r) => r !== item);
  if (!r)
    return toast(
      pending.length
        ? "Only this cue is pending."
        : "All reviewed. Export your decisions.",
    );
  if (!rows.includes(r)) {
    category = r.cat;
    $("#q").value = "";
    $("#status").value = "";
    nav();
  }
  select(r);
  $(".current")?.scrollIntoView({ block: "nearest" });
}
function change(c) {
  category = c;
  $("#q").value = "";
  $("#status").value = "";
  $("#list").scrollTop = 0;
  $("#status").disabled = c === "Mix tests";
  nav();
  select(library.find((r) => inCat(r, c)));
}
function stop() {
  runId++;
  if (current) {
    current.el.pause();
    current.el.removeAttribute("src");
    current.el.load();
    current = null;
  }
  $$(".playing").forEach((e) => e.classList.remove("playing"));
  $("#state").textContent = "Ready";
  paint();
}
function volume() {
  $("#v").textContent = Math.round($("#vol").value * 100) + "%";
  if (!current) return;
  const x = item.takes[take];
  const trim =
    $("#match").checked && x.b
      ? Math.min(x.a.level, x.b.level) - x[current.side].level
      : 0;
  current.el.volume = Number($("#vol").value) * 10 ** (trim / 20);
}
function play(side, pair = false, position = 0) {
  const x = item.takes[take][side];
  if (!x) return;
  stop();
  previous = side;
  const id = runId,
    el = new Audio(x.path);
  current = { side, el };
  volume();
  $(".deck." + side).classList.add("playing");
  const animate = () => {
    if (runId !== id || el.ended) return;
    paint();
    $("#state").textContent =
      side.toUpperCase() + "   " + el.currentTime.toFixed(2) + "s";
    requestAnimationFrame(animate);
  };
  if (position) el.currentTime = position * x.secs;
  el.onended = () => {
    if (id !== runId) return;
    const loop = $("#loop").checked;
    if (pair && (side === "a" || loop)) {
      $("#state").textContent = "Switching…";
      setTimeout(() => {
        if (id === runId) play(side === "a" ? "b" : "a", true);
      }, 320);
    } else if (loop) play(side);
    else stop();
  };
  el.loop = !pair && $("#loop").checked;
  el.play()
    .then(animate)
    .catch(() => {
      if (id === runId) {
        stop();
        toast(
          "Playback failed. Keep the audio folders beside index.html and use Edge or Chrome.",
        );
      }
    });
  current.pair = pair;
}
$("#loop").onchange = () => {
  if (current && !current.pair) current.el.loop = $("#loop").checked;
};
$("#match").onchange = volume;
$("#vol").oninput = volume;
$("#both").onclick = () => play("a", true);
$("#stop").onclick = stop;
$("#detail").onclick = (e) => {
  let b = e.target.closest("[data-side]");
  if (b)
    play(
      b.dataset.side,
      false,
      b.tagName === "CANVAS" ? e.offsetX / b.clientWidth : 0,
    );
};
$("#bottom").onclick = (e) => {
  if (e.target.dataset.vote) vote(e.target.dataset.vote);
};
$("#cats").onclick = (e) => {
  let b = e.target.closest("[data-cat]");
  if (b) change(cats[b.dataset.cat]);
};
$("#list").onclick = (e) => {
  let b = e.target.closest("[data-i]");
  if (b) select(rows[b.dataset.i]);
};
function filter() {
  if (category === "Mix tests" && $("#q").value.trim()) {
    category = "All sounds";
    $("#status").disabled = false;
    nav();
  }
  drawList();
  if (rows.length && !rows.includes(item)) select(rows[0]);
  $("#list").scrollTop = 0;
}
$("#q").oninput = filter;
$("#status").onchange = filter;
$("#info").onclick = () => $("#guide").showModal();
$("#close").onclick = () => $("#guide").close();
$("#save").onclick = () => {
  const data = {
    base,
    revision: 1,
    protected: ["boss_door_opening", "boss_door_impact"],
    reviews,
  };
  const link = document.createElement("a");
  link.download = "ZeroDepth-review.json";
  link.href = URL.createObjectURL(
    new Blob([JSON.stringify(data, null, 2)], { type: "application/json" }),
  );
  link.click();
  setTimeout(() => URL.revokeObjectURL(link.href), 3000);
};
$("#restore").onclick = () => $("#file").click();
$("#file").onchange = async (e) => {
  try {
    const x = JSON.parse(await e.target.files[0].text());
    if (x.base !== base || x.revision !== 1) throw Error();
    merge(x.reviews);
    persist();
    nav();
    select(item, take);
    toast("Review imported.");
  } catch {
    toast("Choose a Sound Room review from this revision.");
  }
  e.target.value = "";
};
window.onkeydown = (e) => {
  if (
    e.ctrlKey ||
    e.altKey ||
    e.metaKey ||
    $("#guide").open ||
    /INPUT|TEXTAREA|SELECT/.test(e.target.tagName)
  )
    return;
  const key = e.key.toLowerCase();
  if (key === " ") {
    e.preventDefault();
    current ? stop() : play(previous);
  }
  if (key === "a" || key === "b") play(key);
  if (["1", "2", "3"].includes(key)) vote(choices[Number(key) - 1]);
  if (key === "arrowup" || key === "arrowdown") {
    e.preventDefault();
    let r = rows[rows.indexOf(item) + (key === "arrowup" ? -1 : 1)];
    if (r) {
      select(r);
      $(".current")?.scrollIntoView({ block: "nearest" });
    }
  }
};
window.onresize = paint;
change("Mix tests");
volume();
