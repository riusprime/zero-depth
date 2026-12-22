// Make the offline, searchable index. Run from anywhere with Node 22+.
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict')
const review=require('./review.json'), caps=require('./captures.json'), plates=require('./plates.json')
const evidence=require('./evidence.json')
const root=path.resolve(__dirname,'../../..'), world='src/presentation/world_view/', trials='src/app/character_trial/'
const file=f=>path.join(root,f), read=f=>fs.readFileSync(file(f),'utf8').replaceAll('\r','')
const exists=f=>fs.existsSync(file(f))
const files=dir=>fs.readdirSync(file(dir),{recursive:true,withFileTypes:true}).filter(e=>e.isFile())
  .map(e=>path.relative(root,path.join(e.parentPath,e.name)).replaceAll('\\','/')).sort()
const base=f=>path.basename(f,path.extname(f)), nice=id=>id.replaceAll('_',' ').replace(/\b[a-z]/g,t=>t.toUpperCase())
const quoted=s=>[...s.matchAll(/"([^"]+)"/g)].map(m=>m[1])
const field=(s,k)=>s.match(new RegExp('^'+k+' = (.+)$','m'))?.[1]||''
const val=(s,k)=>field(s,k).replace(/^&?"|"$/g,'')
const colors=s=>Object.fromEntries([...s.matchAll(/^"?(\w+)"? *(?:=|:) ?Color\(([^)]+)\)/gm)].map(([,k,v])=>[k,'#'+v.split(',').slice(0,3).map(n=>Math.round(Number(n)*255).toString(16).padStart(2,'0')).join('')]))
const en=Object.fromEntries(read('locale/strings.csv').split('\n').map(l=>l.split(',').slice(0,2).map(s=>s.replaceAll('"',''))))
const assets=files('assets').filter(f=>!f.includes('/audio/')&&!/\.(uid|import)$/.test(f))
const data=files('data').filter(f=>f.endsWith('.tres'))
const of=cat=>data.filter(f=>f.startsWith('data/'+cat+'/'))
const rows=[], regions={}, models=assets.filter(f=>f.endsWith('.glb')), art=assets.filter(f=>/\.(png|jpg|webp|jpeg)$/i.test(f))
const aliases={stone_sentinel:'gatekeeper',crawler_queen:'brood_mother',fortress_turret:'siege_engine',
  boss_twin_warden_amber:'twin_wardens',boss_twin_warden_violet:'twin_wardens'}
const family={shop:'Shop',hub:'Hub',arena:'Arena',doors:'Doors',devices:'Devices',kit:'Scenery',scenery:'Scenery',fx:'Attack props',bosses:'Bosses',enemies:'Enemies'}
const unique=a=>[...new Set(a.filter(Boolean))]
const frames=keys=>unique(keys.flatMap(k=>caps[k]||[]))
const loc=(s,id)=>en[val(s,'name_key')]||nice(id)
const line=(s,m)=>s.slice(0,m.index).split('\n').length
const tiles={wispwood:'moss',belfry:'abbey',hanging_market:'bazaar'}
const arena=read(world+'regional_arena.gd').split('func ')[0]
for(const f of of('biomes')){
  const id=base(f), s=read(f)
  const ids=k=>quoted(field(s,k))
  const roster=['core_ids','signature_ids','variant_id','critter_id','guardian_id'].flatMap(ids)
  const kit=unique([...quoted(s.split('pools =')[1]?.split('[resource]')[0]||''),
    ...[...arena.matchAll(new RegExp('&"'+id+'":\\s*\\[([^\\]]+)\\]','g'))].flatMap(m=>quoted(m[1]))])
  const surface=tiles[id]?'ground_'+id:id==='frozen_shore'?'ground_snow':'ground_b'
  const textures=art.filter(a=>a.includes('/textures/')&&(base(a).includes(id)||base(a)===surface||
    (tiles[id]&&[tiles[id]+'_courses','region_craft'].includes(base(a)))||
    (id==='starfall'&&base(a).startsWith('ground_star'))||(id==='hanging_market'&&base(a)==='market_carpet')))
  regions[id]={roster,kit:kit.filter(n=>models.some(m=>base(m)===n)).concat('boss_door_'+id),textures,
    palette:colors(s.split('palette = ')[1]||''),light:Object.fromEntries(['exposure','contrast','saturation','grade_strength','glow_intensity','volumetric_enabled'].map(k=>[k,val(s,k)]))}
}
const connected=id=>Object.keys(regions).filter(k=>regions[k].kit.includes(id)||regions[k].roster.includes(id)||regions[k].textures.includes(id))
const add=(cat,id,name,src,images=[],extra={})=>{
  const r={cat,id,name,src:unique(src),images:unique(images),...extra}
  rows.push(r)
  return r
}
function score(r,key){
  const v=review[key]
  assert(v,'Review missing for '+key)
  const d=Math.hypot(v.x-4,v.y-3.5)
  Object.assign(r,{key,x:v.x,y:v.y,note:v.note,tier:d>2.5?'Outside':d>2?'Rim':'Core'})
  return r
}
for(const [id,v] of Object.entries(review).filter(([,v])=>v.cat)){
  const src=[...v.src]
  if(regions[id]) src.unshift('data/biomes/'+id+'.tres')
  score(add(v.cat,id,v.name,src,frames(v.refs),{regions:regions[id]?[id]:[]}),id)
}
function geometry(f){
  const buf=fs.readFileSync(file(f)), g=JSON.parse(buf.toString('utf8',20,20+buf.readUInt32LE(12)))
  let tris=0
  for(const m of g.meshes)for(const p of m.primitives){
    assert.equal(p.mode??4,4,f)
    tris+=g.accessors[p.indices??p.attributes.POSITION].count/3
  }
  assert(Number.isInteger(tris))
  return {tris,embedded:g.images?.length||0,meshes:g.meshes.length}
}
const textureOwner=new Map()
for(const f of models.slice().sort((a,b)=>b.length-a.length)){
  for(const a of art) if(a.startsWith(f.slice(0,-4)+'_')&&!textureOwner.has(a)) textureOwner.set(a,base(f))
}
const actors={}, attacks=[]
function actor(id,type,f,key,src,imgs,details={}){
  const text=read(f),label=loc(text,id)+(id==='twin_wardens'?' · '+nice(key.split('_').at(-1)):'')
  const r=score(add(type,key,label,[f,...src],imgs,{...details,actor:id,regions:connected(id)}),key)
  if(actors[id])return
  actors[id]=r
  const blocks=[...text.matchAll(/^\[sub_resource .+\]\nscript = ExtResource\("1_atk"\)\n([\s\S]*?)(?=^\[(?:sub_resource|resource))/gm)]
  const shape=['Circle','Cone','Line','Ring','Projectile']
  for(const m of blocks){
    const t=m[1],code=val(t,'id')
    assert(code,f)
    const move=val(t,'move'),pattern=t.match(/"pattern_id": "([^"]+)"/)?.[1]
    const path=pattern?'data/bullet_patterns/'+pattern+'.tres':''
    const shotName=f=>base(f).replace(id+'-','').replace(/^\d+[_-]/,'').replace(/-/g,'_')
    const needle=code.replace(/^nemesis_/,'')
    let match=(caps[id]||[]).filter(f=>shotName(f)===needle||shotName(f).startsWith(needle+'_'))
    let context=false
    if(!match.length){
      const simple=needle.replace(/_(?:\d+|fast|long|follow|chain|cross)$/,'')
      match=(caps[id]||[]).filter(f=>shotName(f)===simple||shotName(f).startsWith(simple+'_'))
      if(!match.length&&type==='Enemies')match=imgs.filter(f=>!f.endsWith('.glb')).slice(0,3)
      context=match.length>0
    }
    attacks.push({id:id+'/'+code,name:label.split(' · ')[0]+' / '+nice(code),src:[f,path],images:match,
      owner:id,kind:type==='Enemies'?'Enemy':'Boss',line:line(text,m)+2,shape:shape[Number(val(t,'shape'))],
      context,move,pattern,windup:val(t,'telegraph_seconds')})
  }
  assert.equal(blocks.length,(text.match(/^script = ExtResource\("1_atk"\)/gm)||[]).length,f)
  if(type==='Enemies'&&!blocks.length){
    const behavior=({mender:'Heal',gravity_node:'Gravity pull',cinder_priest:'Vent'})[id]||'Contact'
    attacks.push({id:id+'/behavior',name:label+' / '+behavior,src:[f],images:[],owner:id,kind:'Behavior'})
  }
  if(type==='Elites')for(const move of ['basic','ability']){
    const pattern=move==='basic'?val(text,'basic_pattern_id'):''
    attacks.push({id:'elite_'+id+'/'+move,name:label+' / '+nice(move),src:[f,pattern?'data/bullet_patterns/'+pattern+'.tres':''],
      images:[],owner:id,kind:'Elite',windup:val(text,move+'_windup_seconds'),pattern})
  }
}
for(const f of models){
  const key=base(f),cat=f.split('/')[2],id=aliases[key]||key.replace(/^(final_boss_|boss_|elite_)/,'')
  const tex=art.filter(a=>textureOwner.get(a)===key)
  const info={...geometry(f),model:f,textures:tex}
  if(cat==='bosses'||cat==='enemies'){
    const sub=key.startsWith('elite_')?'elites':key.startsWith('final_boss_')?'final_boss':cat
    const code=[id+'_avatar',id+'_views',id+'_model'].map(n=>world+n+'.gd').filter(exists)
    if(sub==='elites')code.push(world+'elite_avatar.gd')
    else if(cat==='enemies')code.push(world+'enemy_models.gd',world+'enemy_palettes.gd')
    else code.push(world+'boss_models.gd',world+'boss_strike_views.gd')
    const special=connected(id).filter(k=>tiles[k]&&!['warden','needle','swarmer'].includes(id))
    if(special.length&&cat==='enemies')code.push(world+'biome_foes/'+special[0].replace('hanging_market','market')+'.gd')
    if(special.length&&cat==='bosses')code.push(world+'regional_guardian_avatar.gd')
    const refs=[id,...(special.length&&cat==='enemies'?['foes','astra']:[])]
    actor(id,sub==='elites'?'Elites':sub==='final_boss'?'Final bosses':family[cat],'data/'+sub+'/'+id+'.tres',key,[f,...code],[f,...frames(refs)],info)
  }else{
    score(add(family[cat],key,nice(key),[f],[f],{...info,regions:connected(key)}),key)
  }
}
for(const f of of('enemies')){
  const id=base(f)
  if(actors[id])continue
  const parent=id==='splitling'?'splitter':id.split('_').at(-1)
  const regional=['briar_charger','sling_needle','echo_warden'].includes(id)
  const src=id==='splitling'?['splitter_model']:id==='charger'?['charger_avatar']:['variant_looks','enemy_palettes']
  if(regional)src.push('biome_foes/variant_gear')
  const refs=id==='splitling'?['splitter']:regional?['foes','astra']:[id]
  actor(id,'Enemies',f,id,src.map(s=>world+s+'.gd'),frames(refs),{body:parent===id?'Procedural':parent})
}
for(const a of attacks){
  const {name,id,src,images,...extra}=a
  add('Attacks',id,name,src,images,{...extra,regions:actors[a.owner].regions})
}
for(const f of of('bullet_patterns')){
  const s=read(f)
  add('Patterns',base(f),nice(base(f)),[f],[],{look:val(s,'look'),kind:'Bullet pattern'})
}
const formRefs={void:'void',wave:'wave',orbs:'bolts',laser:'laser',lance:'lance',rune_explosion:'eclipse',glaive:'effects',seekers:'orbs',wisps:'seekers'}
const slots='data/wand/attack_slots.tres'
for(const m of read(slots).matchAll(/^\[sub_resource .+\]\nscript = ExtResource\("2_row"\)\nid = &"([^"]+)"/gm)){
  const id=m[1], source=world+'attack_forms/'+id+'_view.gd'
  const src=[slots,exists(source)?source:world+'hero_pulse_views.gd']
  if(id==='rune_explosion')src.push(world+'attack_forms/rune_nova.gd',world+'attack_forms/rune_nova_air.gdshader',world+'attack_forms/rune_nova_floor.gdshader')
  if(id==='wave')src.push(world+'attack_forms/wave_surface.gdshader')
  add('Player attacks','gun/'+id,'Keeper / '+nice(id),src,frames([formRefs[id]]),{kind:'Gun form',line:line(read(slots),m)+2})
}
for(const [f,k,hero,ref] of [['hunt','Form','Summoner','summoner'],['workshop','Form','Engineer','engineer'],
    ['hunt','Rune','Summoner','summoner'],['workshop','Part','Engineer','engineer']]){
  const src=trials+f+'.gd',text=read(src)
  const list=text.match(new RegExp('enum '+k+' \\{([^}]+)'))[1].split(',').map(s=>s.trim().toLowerCase()).filter(Boolean)
  const names=k==='Form'?quoted(text.match(/^const FORMS := (.+)$/m)?.[1]||''):
    f==='workshop'?quoted(text.match(/^const NAMES := \[([^\]]+)/m)?.[1]||''):[]
  if(f==='workshop')assert.equal(names.length,list.length,'Workshop labels')
  list.forEach((v,i)=>add('Player attacks',f+'/'+v,hero+' / '+(names[i]||nice(v)),[src,trials+(f==='hunt'?'menagerie':'machines')+'.gd'],
    frames([v==='mortar'?'mortar':ref]),{kind:hero+' '+k,context:true}))
}
for(const id of ['wolf','ram','moth','sentinel','cat','shade','fox','spider','hound']){
  add('Spirit models','spirit/'+id,nice(id),['spirit_models','spirit_host','menagerie'].map(s=>trials+s+'.gd'),
    [],{kind:'Procedural summon'})
}
for(const id of ['decoy','swap','ram','shield','recall']){
  const owner=['decoy','swap','recall'].includes(id)?'summoner':'engineer'
  add('Player attacks',owner+'/'+id,nice(owner)+' / '+nice(id),[trials+'tactics.gd',trials+'hero_world.gd'],frames([owner]),{kind:'Character skill',context:true})
}
for(const sub of ['spells','modifiers','abilities','combos','starbound','utilities','wardrobe','items','collectibles','relics','stat_cards','special_rooms','events','shop_rooms','builds','wand']){
  for(const f of of(sub)){
    const id=base(f),s=read(f)
    if(id==='spell_rules'||sub==='wand'&&id!=='blade_forms')continue
    const a=art.find(f=>base(f)==='icon_'+id)
    const cat=sub==='wardrobe'?'Wardrobe':['spells','modifiers','abilities','combos','starbound','utilities','wand'].includes(sub)?'Player attacks':'Other content'
    const refs=sub==='wand'?['blade_form_view','blade_wave_look']:sub==='spells'?['attack_forms/spell_fx','attack_forms/spell_shapes']:[]
    add(cat,sub+'/'+id,loc(s,id),[f,a,...refs.map(v=>world+v+'.gd')],a?[a]:sub==='wand'?frames(['blade']):[],{kind:nice(sub),palette:colors(s)})
  }
}
const registry={}
for(const f of of('vfx')){
  const t=read(f),ids=quoted(field(t,'ids')),scenes=quoted(field(t,'scenes'))
  assert.equal(ids.length,scenes.length,f)
  assert(ids.length,f)
  scenes.forEach((v,i)=>{
    const source=v.replace('res://','')
    assert(assets.includes(source),source)
    ;(registry[source]??=[]).push([ids[i],f])
  })
}
for(const f of assets){
  if(art.includes(f)){
    const owner=textureOwner.get(f)
    add('Textures',f,nice(base(f).split(/_Color_|_tripo_node_/)[0]),[f],[f],
      {kind:path.dirname(f).slice(7),owner,regions:owner?connected(owner):connected(f)})
  }else if(f.endsWith('.tscn')){
    const pic=caps.lab.find(c=>base(c).replaceAll('__','/')+'.tscn'===f)
    const links=registry[f]||[]
    add('VFX scenes',f,nice(base(f)),[f,...links.map(t=>t[1])],[pic],{kind:links.length?'In FX registry':'Other scene',tags:links.map(t=>t[0])})
  }else if(!models.includes(f)){
    add('Resources',f,base(f),[f],[],{kind:path.extname(f).slice(1)})
  }
}
const {cards,icons}=require('./trial-cards.cjs')(read)
const solo=require('./trial-casts.json')
assert.deepEqual(Object.keys(solo).sort(),cards.filter(c=>!c.tier).map(c=>c.id).sort())
for(const card of cards){
  const {id,title,spell,tier,school,look,image,source,ledger,view}=card
  const files=[view,ledger,source,world+'attack_forms/trial_spell_fx.gd',world+'attack_forms/spell_shapes.gd']
  if(['blood_thorns','ice_lances','sky_strike','burning_ground','static_field','fireball'].includes(spell)){
    files.push(world+'attack_forms/spell_crests.gd')
  }
  const stills=[image]
  if(!tier){
    assert(Number.isInteger(solo[id])&&solo[id]>=0,id)
    stills.push('v014/media/cast-'+id+'.webp')
    files.push('scripts/shots/trial_casts.gd')
  }
  add('Trials','trials/'+id,title,files,stills,{
    castTick:solo[id],
    kind:nice(school)+' · '+(tier?'Mutation '+tier:'Spell'),family:spell,look,textures:[source]})
}
require('./trial-court.cjs')(read,cards,add)
// Lab images show one component before in-game tinting and composition.
const spellParts={
  blizzard:['An ice field with drifting mist and a restrained outline.','zone_frost_a zone_frost_mist'],
  frost_nova:['A widening icy rim with a short burst at its center.','ring_frost burst_frost'],
  ice_lances:['Slender ice spires split into angled shards at each hit.',''],
  fireball:['A bright travelling core and burst. In the combined field, a small cut ember marks the flight and landing.','vx2_bolt_ember explosion_fire_a'],
  burning_ground:['Low, tapered flames travel along the outer ring.',''],
  meteor:['A closing fire rim and descending rock lead into a heavy impact.','p10l_meteor_head ring_fire p10l_meteor_land'],
  sky_strike:['Jagged violet forks point down at the struck targets.',''],
  ball_lightning:['A rolling orb sends thin electrical branches out to targets.','vx2_big_storm vx6_bolt'],
  static_field:['A narrow violet perimeter with a small electrical pulse.',''],
  venom_orb:['A green sphere opens into a low poison pool.','vx2_big_venom zone_venom_a'],
  toxic_cloud:['Soft green puffs collect into a moving cloud.','fumes_cloud'],
  spitter_vine:['A budding point throws small green projectiles.','status_poison_bubble vx2_small_venom vx1_hit_venom'],
  blood_thorns:['Hooked crimson thorns rise at the pulse boundary around an open center.',''],
  hemorrhage:['A suspended blood mark drips over the target before the burst.','vx7_bleed_drips burst_bleed'],
  leech:['Crimson motes return from drained enemies to the caster.','vx2_small_bleed']
}
for(const r of rows.filter(r=>r.kind==='Spells')){
  const id=r.id.split('/')[1]
  score(r,id)
  const [look,tags]=spellParts[id]
  if(!tags||id==='fireball')r.src.push(...['spell_crests.gd','spell_facets.gd','spell_facets.gdshader'].map(f=>world+'attack_forms/'+f))
  r.look=look
  r.components=tags.split(' ').filter(Boolean).map(tag=>rows.find(v=>v.tags?.includes(tag)).id)
  r.images=unique(r.components.flatMap(id=>rows.find(v=>v.id===id).images))
  r.context=true
}
for(const f of [...files('src/presentation'),...files('src/app/character_trial'),...files('src/app/the_trials')].filter(f=>/\.(gd|gdshader|tscn|gdshaderinc)$/.test(f)&&!f.includes('/audio/'))){
  add('Presentation',f,nice(base(f)),[f],[],{kind:path.dirname(f).replace('src/presentation/','')})
}
for(const [k,list] of Object.entries(caps))if(k!=='lab')for(const f of list){
  add('Captures',k+'/'+f,nice(base(f)),[],[f],{kind:nice(k),regions:connected(k).concat(regions[k]?[k]:[])})
}
// Keep the evidence for the original scores. Link to the current equipment by stable ID.
require('./heroes/catalog.js')
for(const card of globalThis.CAST.icons){
  const id=card.key.toLowerCase().split('.').pop()
  const texture=rows.find(r=>r.cat==='Textures'&&r.id===card.icon)
  assert(texture,card.icon)
  texture.card=id
  texture.kind=card.label
  const entries=/^(Form|Part)\./.test(card.key)?['workshop/'+id]:id==='barrier'?['engineer/ram','engineer/shield']:[]
  for(const key of entries){
    const r=rows.find(r=>r.cat==='Player attacks'&&r.id===key)
    assert(r,key)
    if(key.startsWith('workshop/'))assert.equal(r.name,'Engineer / '+card.label)
    r.card=id
    r.textures=[card.icon]
    r.images.unshift(card.icon)
  }
}
// Use the last pre-release study for the map. Retain the source mesh and older references.
const formKey={orbs:'bolts',rune_explosion:'sigils'}
for(const r of rows){
  const form=r.kind==='Gun form'&&r.id.split('/')[1]
  const key=r.key||formKey[form]||form
  if(evidence[key]){
    r.images=unique([...evidence[key].map(f=>'audit/'+f),...r.images])
    if(r.kind==='Spells')r.context=false
  }
  if(r.key==='menu')r.src.push(...['title_art.gd','title_portal.gdshader','title_sparks.gdshader'].map(f=>'src/presentation/menus/'+f))
  if(r.key==='overlap')r.src.push(world+'attack_forms/spell_fx.gd',world+'attack_forms/spell_crests.gd')
  if(r.key==='frozen_shore')r.src.push(world+'shore_banks.gd',world+'stage_ground.gdshader')
  if(r.key==='car_wreck')r.src.push('scripts/assets/car_wreck.cjs')
  r.src=unique(r.src)
  for(const src of r.src)assert(exists(src),src)
  for(const image of r.images){
    const court=/^v014\/media\/(?:court|cast)-[\w-]+\.webp$/.test(image)&&fs.existsSync(path.join(__dirname,image))
    assert(plates[image]||icons[image]||court,image)
  }
}
for(const [name,x,y,c,r] of Object.values(plates)){
  assert(x<c&&y<r&&fs.existsSync(path.join(__dirname,'plates',name)),name)
}
for(const id of Object.keys(evidence))assert(review[id],id)
assert.equal(rows.filter(r=>r.key).length,Object.keys(review).length)
assert.equal(rows.filter(r=>r.cat==='Enemies').length,of('enemies').length)
assert.equal(rows.filter(r=>r.model).length,models.length)
assert.equal(new Set(rows.map(r=>r.cat+'/'+r.id)).size,rows.length)
for(const [id,v] of Object.entries(regions))assert.equal(Object.keys(v.palette).length,7,id)
const output='globalThis.HALL = '+JSON.stringify({regions,plates,icons,rows})+'\n'
const dest=path.join(__dirname,'catalog.js')
if(process.argv.includes('--check')) assert(fs.readFileSync(dest,'utf8').trim()===output.trim(),'Index is stale')
else fs.writeFileSync(dest,output)
const count=fn=>Object.fromEntries(Object.entries(Object.groupBy(rows,fn)).map(([k,a])=>[k,a.length]))
console.log(count(r=>r.cat),count(r=>r.tier),count(r=>r.cat==='Attacks'?r.kind:'other'))
console.log('Registered FX names',Object.values(registry).flat().length)
