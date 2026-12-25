// Run node check.cjs <rendered folder> [directory for raw audition mixes]
const fs = require("node:fs"),
  path = require("node:path"),
  assert = require("node:assert/strict");
const root = process.argv[2],
  read = (name) => fs.readFileSync(path.join(root, name), "utf8");
const js = read("session.js"),
  html = read("index.html");
for (const [, id] of js.matchAll(/\$\("#(\w+)"\)/g))
  assert.ok(html.includes('id="' + id + '"'), id);
const tests = `
assert.equal(names.length,18)
assert.equal(Object.keys(clips).length,52)
assert.equal(profile.blade_slash_1.gain,-5)
assert.equal(profile.laser_fire.pick,0)
assert.equal(profile.boss_telegraph.pick,3)
let maxPeak=0,renders=0
for(const [i,p] of plans.entries()){
 for(let j=0;j<p.lanes.length;j++){
  for(const k of p.ids)assert(clips[names[k]+version(k,i,j)])
  for(const crowd of [0,1,2])for(const music of [true,false]){
   const y=buildScene(i,j,crowd,music)
   assert(y.every(Number.isFinite))
   const pk=y.reduce((a,b)=>Math.max(a,Math.abs(b)),0)
   assert(pk>.1 && pk<1,pk)
   maxPeak=Math.max(maxPeak,pk);renders++
   if(crowd===1 && music && process.argv[3])fs.writeFileSync(path.join(process.argv[3],'r2_'+i+j+'.f32'),Buffer.from(y.buffer))
  }
 }
 for(const id of p.ids){
 assert.equal(version(id,i,-1),suggested[id])
 picks[id]=1
 assert.equal(version(id,i,-1),1)
 }
 assert.deepEqual(buildScene(i,-1,1,true),buildScene(i,1,1,true))
}
for(const [i,group] of choices.entries())for(let j=0;j<group.length;j++){
 const prefix=path.join(root,'Audio',names[i]+j)
 for(const ext of ['wav','mp3'])assert(fs.statSync(prefix+'.'+ext).size>500)
}
notes[1]='Test';picks[8]=-1
const original=settings()
picks[2]=0;notes[1]=''
restore(JSON.parse(JSON.stringify(original)))
assert.deepEqual(settings(),original)
assert.throws(()=>restore({...original,choices:{}}))
assert.deepEqual(settings(),original)
console.log({renders,maxPeak,files:fs.readdirSync(path.join(root,'Audio')).length})
`;
new Function(
  "assert",
  "fs",
  "path",
  "root",
  read("bank.js") + ";\n" + js.split("function save()")[0] + "\n" + tests,
)(assert, fs, path, root);
