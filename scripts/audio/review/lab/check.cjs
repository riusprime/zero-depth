// Run with Node 22+ and the path to the rendered lab.
const fs = require("node:fs"),
  path = require("node:path"),
  assert = require("node:assert/strict");
const root = process.argv[2],
  read = (name) => fs.readFileSync(path.join(root, name), "utf8");
const html = read("index.html"),
  js = read("lab.js");
for (const [, id] of js.matchAll(/\$\("#(\w+)"\)/g))
  assert.ok(html.includes('id="' + id + '"'), id);
const test = `
const baseline=state()
assert.equal(Object.keys(baseline.choices).length,10)
assert.equal(new Set(events.map(([t,i])=>i)).size,10)
assert.equal(Object.keys(clips).length,45)
for (const k of Object.keys(clips))for(const extension of ['wav','mp3'])assert(fs.statSync(path.join(root,'Audio',k+'.'+extension)).size>500)
for(let d=0;d<3;d++)for(let music of [true,false]){
 $('#score').checked=music;$('#density').value=d
 let tracks=[0,1,2,3,4].map(mix)
 assert.deepEqual(tracks[0],tracks[4])
 for(const [i,x] of tracks.entries()){
 assert.equal(x.length,529200)
 assert(x.every(Number.isFinite))
 let peak=x.reduce((s,n)=>Math.max(s,Math.abs(n)),0)
 assert(peak>.1&&peak<1.3,peak)
 if(d===1&&music&&i<4)write(i,x)
 }
}
picks[0]={pick:2,gain:2,air:-3,bass:4,note:'keep this',redo:true}
overall='test';base=2
const edited=state()
restore(baseline);assert.deepEqual(state(),baseline)
restore(JSON.parse(JSON.stringify(edited)));assert.deepEqual(state(),edited)
assert.notDeepEqual(mix(4),mix(0))
assert.throws(()=>restore({...edited,choices:{}}))
assert.deepEqual(state(),edited)
console.log("Passed 30 scene renders, audio links, session round trip and invalid import")
`;
const elements = {};
const stub = {
  querySelector: (s) => (elements[s] ??= {}),
  querySelectorAll: () => [],
};
const write = (i, x) => {
  if (process.argv[3])
    fs.writeFileSync(
      path.join(process.argv[3], "scene" + i + ".f32"),
      Buffer.from(x.buffer),
    );
};
new Function(
  "document",
  "localStorage",
  "assert",
  "fs",
  "path",
  "root",
  "write",
  read("audio.js") + ";\n" + js.split("let mixes =")[0] + "\n" + test,
)(stub, { getItem: () => null }, assert, fs, path, root, write);
