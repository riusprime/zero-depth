'use strict'
// Update only the current game views. Keep the approved sketches and original
// audit images stable so another build can be compared on the same terms.
const path = require('node:path')
const fs = require('node:fs')
const { spawnSync } = require('node:child_process')
const assert = require('node:assert/strict')
const sharp = require('sharp')
const args = process.argv.slice(2)
const write = args.includes('--write')
const base = path.resolve(args.find(a => a !== '--write') ||
  path.join(__dirname, '../../../../build/shots/v0.14.0'))
const ffmpeg = process.env.FFMPEG || 'ffmpeg'
const out = path.join(__dirname, 'media')
const stills = {
  ice_lances: 'spells/spell-ice_lances-lv1-022',
  ice_lances_14: 'spells/spell-ice_lances-lv1-032',
  ice_lances_5: 'spells/spell-ice_lances-lv5-022',
  blood_thorns: 'spells/spell-blood_thorns-lv1-022',
  blood_thorns_14: 'spells/spell-blood_thorns-lv1-032',
  blood_thorns_5: 'spells/spell-blood_thorns-lv5-054',
  overlap: 'spells/stack-lv1-020',
  overlap_6: 'spells/stack-lv1-024',
  overlap_hit: 'spells/stack-lv1-044',
  sky_strike: 'spells/spell-sky_strike-lv1-022',
  burning_ground: 'spells/spell-burning_ground-lv1-032',
  static_field: 'spells/spell-static_field-lv1-032',
  fireball: 'spells/spell-fireball-lv1-044',
  frozen_shore: 'shore/biome-frozen_shore-2-128',
  frozen_shore_0: 'shore/biome-frozen_shore-0-48',
  frozen_shore_hud: 'shore/hud-frozen_shore',
  car_wreck: 'wreck/prop-ruins-car_wreck',
  car_wreck_close: 'wreck/car-89',
  car_wreck_alt: 'wreck/car-25',
  menu: 'title/title_130',
  menu_es: 'sizes/title_177',
  menu_wide: 'sizes/title_196',
}
const films = {
  ice_lances: 'spells/spell-ice_lances-lv1',
  ice_lances_5: 'spells/spell-ice_lances-lv5',
  blood_thorns: 'spells/spell-blood_thorns-lv1',
  blood_thorns_5: 'spells/spell-blood_thorns-lv5',
  overlap: 'spells/stack-lv1',
  menu: 'title/portal',
}
function source(name) {
  const file = path.join(base, name)
  assert(fs.existsSync(file) && fs.statSync(file).size > 0, 'Missing capture ' + name)
  return file
}
function sequence(stem, first, count) {
  for (let n = first; n < first + count; n++) source(stem + '-' + String(n).padStart(3, '0') + '.jpg')
  return path.join(base, stem + '-%03d.jpg')
}
async function run() {
  const images = new Map()
  for (const [id, file] of Object.entries(stills)) {
    const input = sharp(source(file + '.png'))
    const { width, height } = await input.metadata()
    const expected = { menu: [1600, 900], menu_es: [960, 540], menu_wide: [1800, 756] }
    assert.deepEqual([width, height], expected[id] || [1280, 720], id)
    const data = await input.resize({ width: id === 'menu' ? 1600 : 1280, withoutEnlargement: true })
      .webp({ quality: 91, effort: 4, smartSubsample: true }).toBuffer()
    images.set(path.join(out, id + '.webp'), data)
  }
  const clips = []
  for (const [id, stem] of Object.entries(films)) {
    const [fps, first, count, crf] = id === 'menu' ? [30, 0, 240, 16] : [60, 6, 74, 18]
    const seq = sequence(stem, first, count)
    clips.push({ id, seq, fps, first, count, crf })
  }
  if (!write) {
    for (const [target, data] of images) assert(fs.readFileSync(target).equals(data), target)
    console.log(images.size + ' stills match. All source frames for ' + clips.length + ' films are present.')
    return
  }
  for (const { id, seq, fps, first, count, crf } of clips) {
    const result = spawnSync(ffmpeg, ['-loglevel', 'error', '-y', '-threads', '2',
      '-framerate', String(fps), '-start_number', String(first), '-i', seq, '-frames:v', String(count),
      '-an', '-vcodec', 'libx264', '-threads', '3', '-preset', 'medium', '-crf', String(crf),
      '-vf', 'scale=out_color_matrix=bt709:out_range=tv,format=yuv420p',
      '-colorspace', 'bt709', '-color_primaries', 'bt709', '-color_trc', 'bt709', '-movflags', '+faststart',
      path.join(out, id + '.mp4')], { windowsHide: true, encoding: 'utf8' })
    if (result.error) throw result.error
    if (result.status !== 0) throw new Error(id + ' ' + result.stderr)
  }
  for (const [target, data] of images) fs.writeFileSync(target, data)
  console.log(images.size + ' game stills and ' + clips.length + ' clips packed.')
}
run().catch(error => { console.error(error); process.exitCode = 1 })
