// Keys refer to the audit ledger. Only captured game frames carry the v0.14 label.
globalThis.PASS = [
  {
    key:'menu',title:'Title screen',group:'Main menu',clip:true,
    story:'The red shaft draws a line through the portal to the path. On black, the steps, the hood and the blade each have a clear edge.',
    check:'The crystals float, embers rise and light runs along the blade. Reduced motion holds the composition still. The painted sword belongs to this title illustration.',
    extras:[['menu_es','Spanish · 960 × 540'],['menu_wide','Ultrawide · 1800 × 756']],
    source:'src/presentation/menus/title_art.gd'
  },
  {
    key:'ice_lances',title:'Ice Lances',group:'Frost spell',clip:true,
    story:'A narrow blue line reaches each target. Broken ice opens beyond the impact, so each hit has a direction and the space between enemies stays clear.',
    check:'Both main frames show tick 4. At tick 14 the old burst filled the space between targets. The new shards have already faded. Watch the level-five cast for six separate contacts.',
    extras:[['ice_lances_5','Level five · six contacts',true],['ice_lances_14','Tick 14 · after impact'],['ice_lances_old14','Audit · tick 14']],
    source:'src/presentation/world_view/attack_forms/spell_crests.gd'
  },
  {
    key:'blood_thorns',title:'Blood Thorns',group:'Blood spell',clip:true,
    story:'Eight groups of inward hooks grow out of the outer ring. Two fine red lines show the inner and outer limits, leaving space around the caster.',
    check:'The main pair shows tick 4 of a pulse. At level five the wall persists after the first pulse. The training blocks make it easier to follow the damage numbers.',
    extras:[['blood_thorns_5','Level five · lasting wall',true],['blood_thorns_14','Tick 14 · receding hooks']],
    source:'src/presentation/world_view/attack_forms/spell_facets.gd'
  },
  {
    key:'overlap',title:'Sky Strike & fire',group:'Five attacks at once',clip:true,
    story:'The original Laser cuts across the frame. Sky Strike forks down in violet. Burning Ground and Static Field trace separate rims. The Fireball shrinks to a bright ember in the overlap.',
    check:'A staged Red Canyon fight brings all five attacks together. Tick 2 shows the flash near its peak. At tick 26, both fields still reach the Fireball. Its sparks and ground flames remain visible without the second cloud.',
    extras:[['sky_strike','Sky Strike'],['burning_ground','Burning Ground'],['static_field','Static Field'],['overlap_6','All five · tick 6'],['fireball','Solo Fireball · tick 26'],['overlap_hit','Fireball in both fields · tick 26']],
    source:'src/presentation/world_view/attack_forms/spell_fx.gd'
  },
  {
    key:'frozen_shore',title:'Frozen Shore',group:'Walking surface',
    story:'Wide slate planes show through the ice. Thin cracks break up the surface, and snow collects at the walls and the feet of rocks. The pale hood stands clear of the floor.',
    check:'In twelve matched frames, the median share of high-contrast pixels in the center fell from 53.5% to 20.2%. This describes visual texture. Ice sliding, room layout and obstacles keep their existing rules.',
    extras:[['frozen_shore_0','Opening steps and movement lesson'],['frozen_shore_hud','Normal gameplay camera']],
    source:'src/presentation/world_view/stage_ground.gdshader'
  },
  {
    key:'car_wreck',title:'Car wreck',group:'Ruins scenery',
    story:'A crushed roof, dark window and lifted hood carry the silhouette. Flat rust and clay facets connect the wreck to the broken masonry beside it.',
    check:'The source model went from 12,050 to 1,122 triangles. Its footprint and placement stay the same. The two alternate angles show the windshield and the buckled roof.',
    extras:[['car_wreck_close','Profile and roof damage'],['car_wreck_alt','From the approach']],
    source:'scripts/assets/car_wreck.cjs'
  }
]
