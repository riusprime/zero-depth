'use strict'
// A comparison remains evidence for its own revision. Flag changes to the game
// and to the captured media so a later audit can tell which views need review.
const fs = require('node:fs')
const path = require('node:path')
const { createHash } = require('node:crypto')
const assert = require('node:assert/strict')
require('./looks.js')
const study = globalThis.PASS
const review = require('../review.json')
const root = path.resolve(__dirname, '../../../..')
const manifest = path.join(__dirname, 'fingerprints.json')
const media = 'docs/art/hall/v014/media/'
const world = 'src/presentation/world_view/'
const forms = world + 'attack_forms/'
const trial = 'src/app/the_trials/'
const sources = new Set()
function use(directory, names) {
  for (const name of names.split(/\s+/)) sources.add(directory + name)
}
use('src/presentation/menus/', 'main_menu.gd title_art.gd title_crest.gdshader title_portal.gdshader title_sparks.gdshader')
use('assets/ui/menu/', 'backdrop.png logo.png')
use(forms, 'spell_crests.gd spell_facets.gd spell_facets.gdshader spell_fx.gd spell_shapes.gd')
use(forms, 'astral_fragments.gd astral_fragments.gdshader trial_spell_fx.gd')
use(world, 'boss_avatars.gd actor_views.gd world_view_root.gd shader_warmup.gd')
use(trial, 'phase_director.gd')
use(world, 'shore_banks.gd stage_ground.gdshader stage_dress_plan.gd stage_view.gd regional_stage.gd')
use('src/sim/', 'abilities/spell_roster.gd world/world_reader.gd')
use('assets/models/kit/', 'car_wreck.glb car_wreck_clay_palette.png')
use(trial, 'trial_hud.gd seal_view.gd seal.gdshader turning_seal.gd rewards/trial_reward_screen.gd')
use(trial, 'trial_session.gd trial_world.gd trial_arena.gd rewards/trial_reward_text.gd')
use('src/sim/abilities/', 'spells.gd spell_zones.gd trial_spells.gd trial_spell_forms.gd trial_spell_shots.gd trial_spell_ports.gd trial_spell_book.gd')
use('scripts/shots/', 'trial_casts.gd trials_court.gd art_direction.gd')
use(trial + 'arena/', 'court.gd court_magic.gd court_floor.gdshader intervention.gdshader')
const files = new Set()
const still = key => files.add(key + '.webp')
const clip = key => files.add(key + '.mp4')
const held = ['warlord', 'boss_graftheart', 'boss_tidecaller', 'foundry']
assert.equal(new Set(study.map(s => s.key)).size, 6)
for (const {key, source, extras, clip: video} of study) {
  assert(Object.hasOwn(review, key), key)
  sources.add(source)
  still(key)
  still(key + '-before')
  still(key + '-concept')
  if (video) clip(key)
  for (const [id, , movie] of extras) {
    still(id)
    if (movie) clip(id)
  }
}
held.forEach(k => { assert(Object.hasOwn(review, k), k); still(k) })
require('../catalog.js')
for (const row of globalThis.HALL.rows) {
  for (const frame of row.images) {
    if (frame.startsWith('v014/media/')) files.add(frame.slice('v014/media/'.length))
  }
}
assert.deepEqual(fs.readdirSync(path.join(root, media)).sort(), [...files].sort(), 'Unlisted or missing media')
const actual = {}
for (const file of [...sources, ...[...files].map(f => media + f)].sort()) {
  const data = fs.readFileSync(path.join(root, file))
  assert(data.length, file)
  if (file.endsWith('.webp')) {
    assert.equal(data.toString('ascii', 0, 4), 'RIFF', file)
    assert.equal(data.toString('ascii', 8, 12), 'WEBP', file)
  }
  if (file.endsWith('.mp4')) assert.equal(data.toString('ascii', 4, 8), 'ftyp', file)
  const input = /\.(gd|gdshader|cjs)$/.test(file) ? data.toString('utf8').replace(/\r\n/g, '\n') : data
  actual[file] = createHash('sha256').update(input).digest('hex')
}
if (process.argv.includes('--record')) {
  fs.writeFileSync(manifest, JSON.stringify(actual, null, 2) + '\n')
} else {
  const recorded = JSON.parse(fs.readFileSync(manifest, 'utf8'))
  const changes = [...new Set([...Object.keys(actual), ...Object.keys(recorded)])]
    .filter(f => actual[f] !== recorded[f])
  if (changes.length) {
    console.error('Review affected views before using them as current references.\n' + changes.join('\n'))
    process.exitCode = 1
  }
}
if (!process.exitCode) console.log(study.length + ' studies, ' + sources.size + ' source files and ' +
  files.size + ' media files ' + (process.argv.includes('--record') ? 'recorded.' : 'verified.'))
