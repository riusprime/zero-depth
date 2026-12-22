globalThis.CAST = {
  "title": "Zero Depth · The playable cast",
  "engine": "Godot 4.7.2, Forward+",
  "build": "0.12.5 working tree, 21 December 2026",
  "verified": "0.14.0, 22 December 2026. Rechecked the Needle volley on Ruins seed 12151705 at frame 93 after the Trial champion warmup change.",
  "selectedEngineer": "Glyph Mason (study 03)",
  "poses": [
    [
      "idle",
      "Standing",
      "Each hero at rest with the Duelist’s portal blade. The Keeper’s arms hang under the poncho."
    ],
    [
      "cast",
      "Gestures",
      "A moment from the selection animations. The Keeper steps back in and lowers the orb hand by 1.58 seconds."
    ],
    [
      "rear",
      "Back",
      "The diagonal cape, double poncho, crescent and gold-edged split tabard keep each silhouette distinct from behind."
    ],
    [
      "selection",
      "Portal",
      "Actual character select. The Engineer keeps her class name and uses the Glyph Mason design."
    ],
    [
      "angle",
      "Game angle",
      "The four rigs from above, isolated against a plain floor."
    ],
    [
      "concept",
      "Original brief",
      "The action lineup set the shape language. Its fourth figure predates the choice of Glyph Mason. See the individual studies below."
    ],
    [
      "locked",
      "Locked",
      "The portal keeps the characters’ silhouettes visible before unlock."
    ],
    [
      "spanish",
      "Español",
      "The same screen in Spanish, with the localized equipment names."
    ]
  ],
  "heroes": [
    {
      "id": "blade",
      "name": "Duelist",
      "reference": "duelist-ref",
      "rig": "src/presentation/world_view/heroes/reed.gd",
      "description": "An asymmetric reed hat, two teal scarf tails and one bright blade. His hands meet on the grip when he swings."
    },
    {
      "id": "gun",
      "name": "Keeper",
      "reference": "keeper-ref",
      "rig": "src/presentation/world_view/heroes/keeper.gd",
      "description": "The standing turnarounds set the resting pose. The wide stance and open palm belong to a short cast. With reduced motion he stays at rest in the portal.",
      "pose": {
        "idle": "arms down",
        "select": "one gesture",
        "restSeconds": 1.58,
        "combat": "fire and recover"
      }
    },
    {
      "id": "summoner",
      "name": "Summoner",
      "reference": "summoner-ref",
      "rig": "src/presentation/world_view/heroes/crescent.gd",
      "description": "A pointed hood and a floating crescent frame a single cyan stone. Gold piping follows the plum robe through each step."
    },
    {
      "id": "engineer",
      "name": "Glyph Mason",
      "reference": "mason-ref",
      "rig": "src/presentation/world_view/heroes/pincer.gd",
      "description": "The third Engineer study. The same stepped arch marks the brow, wrist plates and machines. The gauntlets open around a hovering keystone."
    }
  ],
  "clips": [
    [
      "heroes",
      "Cast",
      "studio",
      "A studio turntable of the game rigs. The moving floor marks help you judge foot contact.",
      [
        [
          0,
          "Rest"
        ],
        [
          0.38,
          "Greeting"
        ],
        [
          2.45,
          "Turn"
        ],
        [
          4.93,
          "Back"
        ],
        [
          8.35,
          "Walk"
        ],
        [
          11.84,
          "Run"
        ],
        [
          13.56,
          "Dash"
        ],
        [
          15.51,
          "Settle"
        ]
      ]
    ],
    [
      "keeper-focus",
      "Keeper",
      "keeper-down",
      "Character select with focus held on the Keeper. The orb goes away while he is still selected.",
      [
        [
          0,
          "Select"
        ],
        [
          0.78,
          "Raise"
        ],
        [
          1.21,
          "Lower"
        ],
        [
          2.43,
          "At rest"
        ]
      ]
    ],
    [
      "blade",
      "Sword",
      "blade-new",
      "The shared blade in a real run. The third take uses the optional held-sword setting. The final take keeps the sword and removes the flash and motes.",
      [
        [
          0,
          "Combo"
        ],
        [
          2.8,
          "Lunge Cleave"
        ],
        [
          5.6,
          "Held guard"
        ],
        [
          8.4,
          "Reduced motion"
        ]
      ]
    ],
    [
      "workshop",
      "Workshop",
      "ground",
      "Seven ground devices and three flying glyphs in a studio grid. The game animates each rig through its attack cycle.",
      [
        [
          0,
          "Full loop"
        ],
        [
          1.1,
          "Charge"
        ],
        [
          3,
          "Mid-cycle"
        ],
        [
          4.9,
          "Return"
        ]
      ]
    ],
    [
      "gameplay",
      "In play",
      "shot-new",
      "Scripted inputs in the Ruins with the HUD hidden, a closer camera and durable test targets. Each take runs for 2.8 seconds.",
      [
        [
          0,
          "Duelist"
        ],
        [
          2.8,
          "Keeper"
        ],
        [
          5.6,
          "Summoner"
        ],
        [
          8.4,
          "Glyph Mason"
        ],
        [
          11.2,
          "Pulse Sigil"
        ],
        [
          14,
          "Astral Orb"
        ],
        [
          16.8,
          "Prism"
        ],
        [
          19.6,
          "Star Mortar"
        ],
        [
          22.4,
          "Rune Mine"
        ],
        [
          25.2,
          "Seeker Stone"
        ],
        [
          28,
          "Glyph Sentry"
        ],
        [
          30.8,
          "Bomb & barrier"
        ],
        [
          33.6,
          "Flying glyphs"
        ],
        [
          36.4,
          "Astral Tether"
        ]
      ]
    ]
  ],
  "pairs": [
    [
      "needle",
      "Needle",
      "shot-old",
      "shot-new",
      "Yellow streaks",
      "White plasma",
      "The blue Needle now uses the Arc Caster’s cold-white bolt. A thin rim marks the center even at full speed. Both frames show the same volley at the same tick."
    ],
    [
      "sword",
      "Sword",
      "blade-old",
      "blade-new",
      "Imported sword",
      "Rune blade",
      "One cyan blade now appears in character select, in a swing and in the held guard. The two-handed grip fits below the guard. The tip follows the same attack arc."
    ],
    [
      "keeper",
      "Keeper",
      "keeper-raise",
      "keeper-down",
      "Selection gesture",
      "Still selected",
      "Two moments from one continuous take. The orb fades as his hand lowers, his boots come back in and the mantle settles."
    ],
    [
      "roster",
      "Roster",
      "before",
      "now",
      "Earlier models",
      "Current models",
      "The same four classes, in the same order, in neutral light. The figures here are shown without menu props."
    ],
    [
      "guard",
      "Guard & cleave",
      "blade-guard",
      "blade-lunge",
      "Held stance",
      "Lunge Cleave",
      "These views show the optional held guard and a lunge during combat. The standard attack summons the sword and dismisses it after recovery."
    ],
    [
      "lighting",
      "Lighting",
      "field",
      "idle",
      "Ruins lighting",
      "Portrait lighting",
      "The lineup uses the same geometry in both frames. A closer portrait light separates the cream hoods from the ochre floor."
    ]
  ],
  "deviceOrder": [
    0,
    1,
    -1,
    2,
    3,
    4,
    5,
    17,
    18,
    19
  ],
  "palette": [
    [
      "Ivory",
      "#F3E2CF"
    ],
    [
      "Gold",
      "#E0A449"
    ],
    [
      "Pine",
      "#193E39"
    ],
    [
      "Basalt",
      "#35303A"
    ],
    [
      "Mint",
      "#6FF9CB"
    ]
  ],
  "rigSupport": [
    "src/presentation/world_view/player_avatar.gd",
    "src/presentation/world_view/heroes/rigs.gd",
    "src/presentation/world_view/heroes/stride.gd",
    "src/presentation/world_view/heroes/garment.gd",
    "src/presentation/world_view/heroes/cut.gd",
    "src/presentation/world_view/heroes/portrait.gd"
  ],
  "weaponSources": [
    "src/presentation/world_view/heroes/rune_blade.gd",
    "src/presentation/world_view/summoned_blade.gd",
    "src/presentation/world_view/hero_arms.gd"
  ],
  "enemySources": [
    "src/presentation/world_view/shot_views.gd",
    "src/presentation/world_view/fireball_views.gd",
    "src/presentation/world_view/world_view_root.gd",
    "data/vfx/pack_fx_vx4.tres"
  ],
  "workshopSources": [
    "src/app/character_trial/mason_cut.gd",
    "src/app/character_trial/machine_rig.gd",
    "src/app/character_trial/drone_view.gd",
    "src/app/character_trial/machines.gd",
    "src/app/character_trial/workshop_display.gd",
    "src/app/character_trial/workshop.gd",
    "scripts/art/mason_cards.gd",
    "scripts/art/mason_edge.gdshader"
  ],
  "needle": {
    "kind": "WorldReader.KIND_NEEDLE",
    "visualKey": "arc_plasma",
    "fx": "shot_arc_plasma",
    "scope": "Plain hostile rounds at launch. Preserve the look by projectile ID until it expires."
  },
  "sword": {
    "geometry": "src/presentation/world_view/heroes/rune_blade.gd",
    "states": [
      "portrait",
      "swing",
      "spin",
      "cleave",
      "held"
    ],
    "legacy": "assets/models/fx/hero_blade.glb",
    "description": "The old GLB is retained as source art and unused by these states."
  },
  "slots": [
    "Base",
    "Form",
    "Part",
    "Flight",
    "Tool"
  ],
  "icons": [
    {
      "i": -1,
      "type": "Base",
      "label": "Glyph Sentry",
      "key": "BASE",
      "desc": "The starting sentry aims a hovering dart from a carved plinth. Dash nearby to repair it.",
      "icon": "assets/ui/card_icons/icon_engineer.png",
      "time": 28,
      "sha256": "634007ac8b84a38d9f1db17b9699e38caf632e0c34229dc38a6f82b1b02d0f17"
    },
    {
      "i": 0,
      "type": "Form",
      "label": "Pulse Sigil",
      "key": "Form.PRESS",
      "desc": "Inscribe a sigil. Each pulse damages enemies inside the circle.",
      "icon": "assets/ui/card_icons/icon_engineer_00.png",
      "time": 11.2,
      "sha256": "9f66c33cf4fe534523e60adcbf5ca2f91ea6320eceee273a895e3cb7510a538b"
    },
    {
      "i": 1,
      "type": "Form",
      "label": "Astral Orb",
      "key": "Form.SAW",
      "desc": "Drag a path or tap to draw one from your feet. An orb follows it.",
      "icon": "assets/ui/card_icons/icon_engineer_01.png",
      "time": 14,
      "sha256": "6dd0f0c77fd9361c8addb9c15f432657df2e35267eabc992024f867a4ce1f272"
    },
    {
      "i": 2,
      "type": "Form",
      "label": "Prism",
      "key": "Form.PRISM",
      "desc": "Tap to build emitters. Hold to focus every beam on your cursor.",
      "icon": "assets/ui/card_icons/icon_engineer_02.png",
      "time": 16.8,
      "sha256": "2fea5f1947972aecdbb3f542ca18d704f0c9d505d8a041b16164d0f042c640b0"
    },
    {
      "i": 3,
      "type": "Form",
      "label": "Star Mortar",
      "key": "Form.MORTAR",
      "desc": "Summon a star mortar. A passing bomb gains smaller blasts on detonation.",
      "icon": "assets/ui/card_icons/icon_engineer_03.png",
      "time": 19.6,
      "sha256": "d03de2d60548e418de0823d1bedff1e73afe5153fc61b1e54861fe00117c838f"
    },
    {
      "i": 4,
      "type": "Form",
      "label": "Rune Mine",
      "key": "Form.MINE",
      "desc": "Lay traps that detonate on contact and set off nearby armed mines. They rearm.",
      "icon": "assets/ui/card_icons/icon_engineer_04.png",
      "time": 22.4,
      "sha256": "ebe9f7b9557d2e5535ad3b43223f85d514b95ae86f1718385fcf2b3bcb5b20b5"
    },
    {
      "i": 5,
      "type": "Form",
      "label": "Seeker Stone",
      "key": "Form.ROVER",
      "desc": "Tap to summon a seeker. Hold to steer your stones as a pack.",
      "icon": "assets/ui/card_icons/icon_engineer_05.png",
      "time": 25.2,
      "sha256": "d3bcbd76085d79744f1b4ffe35798fa3c896695926863cc3a7b8f62e2693d691"
    },
    {
      "i": 6,
      "type": "Part",
      "label": "Gravity Well",
      "key": "Part.MAGNET",
      "desc": "Briefly draw foes toward the impact, orb path or beam. Pulls cannot stack.",
      "icon": "assets/ui/card_icons/icon_engineer_06.png",
      "time": null,
      "sha256": "a3bda73ea7b183bde451d1842a4a3936cd7560c6872ea3606a6ab46a0715cd1c"
    },
    {
      "i": 7,
      "type": "Part",
      "label": "Impact Rune",
      "key": "Part.HYDRAULICS",
      "desc": "Crush the centre of each hit. Slows the attack cycle by 0.2 s.",
      "icon": "assets/ui/card_icons/icon_engineer_07.png",
      "time": null,
      "sha256": "6caf1dc313205b4ba0cd393887a1bdcf6509b63c4852e7bc8c44c72330e4b46b"
    },
    {
      "i": 8,
      "type": "Part",
      "label": "Aftershock",
      "key": "Part.ECHO",
      "desc": "Repeat the attack at its old position with earlier effects at half power.",
      "icon": "assets/ui/card_icons/icon_engineer_08.png",
      "time": null,
      "sha256": "3929240e66ea1ec09727f1230a8c53a56afb508f916450e01432cbd7f095298f"
    },
    {
      "i": 9,
      "type": "Part",
      "label": "Frost Rune",
      "key": "Part.COOLANT",
      "desc": "Chill targets for 2 s. Ordinary enemies also freeze briefly.",
      "icon": "assets/ui/card_icons/icon_engineer_09.png",
      "time": null,
      "sha256": "a66176ff99c27738f2dbaf7b02d737d4afadee58746b835d945dd84478720944"
    },
    {
      "i": 10,
      "type": "Part",
      "label": "Shatter",
      "key": "Part.SHATTER",
      "desc": "Burst chilled foes for area damage. Powered hits also trigger bursts.",
      "icon": "assets/ui/card_icons/icon_engineer_10.png",
      "time": null,
      "sha256": "3de966548f54f670ad672f77faa97da0b43d64f5cefe396c963cbed25b964c03"
    },
    {
      "i": 11,
      "type": "Part",
      "label": "Rune Link",
      "key": "Part.RELAY",
      "desc": "A powered machine zaps the line to its closest visible neighbour.",
      "icon": "assets/ui/card_icons/icon_engineer_11.png",
      "time": null,
      "sha256": "4ad7e1261cf32e3960f780c2911060300c5066b827388746cc620275caa1d947"
    },
    {
      "i": 12,
      "type": "Part",
      "label": "Surge",
      "key": "Part.DYNAMO",
      "desc": "Dash near a machine to fire it and power it for 4 s.",
      "icon": "assets/ui/card_icons/icon_engineer_12.png",
      "time": null,
      "sha256": "612c7f8b8f57cc51abb1c191fe88ebb5046d2a095afdbfce7f27434e380de966"
    },
    {
      "i": 13,
      "type": "Part",
      "label": "Third Machine",
      "key": "Part.RACK",
      "desc": "Build three machines. Each attack is 20% narrower.",
      "icon": "assets/ui/card_icons/icon_engineer_13.png",
      "time": null,
      "sha256": "6a58015afb7d94cdb80681ccbb9f699d847f90e74575a9dbbb92a0af938c102d"
    },
    {
      "i": 14,
      "type": "Part",
      "label": "Salvage",
      "key": "Part.SALVAGE",
      "desc": "Replacing a machine detonates the old one and transfers its cell.",
      "icon": "assets/ui/card_icons/icon_engineer_14.png",
      "time": null,
      "sha256": "8ae79347815096b90ba4034d2cc8d5454cf5207c123656aa7121385489a328d8"
    },
    {
      "i": 15,
      "type": "Part",
      "label": "Junction",
      "key": "Part.JUNCTION",
      "desc": "Steer orbs at crossings. Route attacks through machines or bank them off your shield.",
      "icon": "assets/ui/card_icons/icon_engineer_15.png",
      "time": null,
      "sha256": "b72d71a15fca291447d330b1070bc37d8b26a712e3264d7ad2d9168be2e69207"
    },
    {
      "i": 16,
      "type": "Part",
      "label": "Splitter",
      "key": "Part.SPLITTER",
      "desc": "Leave a second attack on the original course. Without a turn, fork on impact.",
      "icon": "assets/ui/card_icons/icon_engineer_16.png",
      "time": null,
      "sha256": "d29e2aa06eae07ba5783485e74a0ccc4c987abb1f75a053c98752f0bbfa84bea"
    },
    {
      "i": 17,
      "type": "Flight",
      "label": "Bolt Glyph",
      "key": "Part.GUN_DRONE",
      "desc": "A flying glyph fires bursts. Hold attack to focus its fire.",
      "icon": "assets/ui/card_icons/icon_engineer_17.png",
      "time": 33.6,
      "sha256": "a0b69e8ff2b135e676c6a9dc929306c23e53eade3d824f56c79f1bf7a2b01212"
    },
    {
      "i": 18,
      "type": "Flight",
      "label": "Mender Glyph",
      "key": "Part.MEDIC",
      "desc": "Dash near a foe to heal 4 HP. Recharges in 6 s.",
      "icon": "assets/ui/card_icons/icon_engineer_18.png",
      "time": 33.6,
      "sha256": "6f6843da43c379ad6792aa127c8a5d708375c4bb55b994c002a5da1bfc581242"
    },
    {
      "i": 19,
      "type": "Flight",
      "label": "Blast Glyph",
      "key": "Part.BOMBER",
      "desc": "Bomb nearby foes. Hold attack to pick a target.",
      "icon": "assets/ui/card_icons/icon_engineer_19.png",
      "time": 33.6,
      "sha256": "746c832d7b98a2627036da411ac3b45301ab7e384c1b612a3f8a0298529a3928"
    },
    {
      "i": 20,
      "type": "Tool",
      "label": "Barrier",
      "key": "barrier",
      "desc": "Block shots. Tap again to ram and power machines.",
      "icon": "assets/ui/card_icons/icon_engineer_barrier.png",
      "time": 32.1,
      "sha256": "4f463d5b585deeec89ba8d2aed37a58f8c58375aa89ddb8f6c2e5dae70359768"
    },
    {
      "i": 21,
      "type": "Tool",
      "label": "Rune Bomb",
      "key": "bomb",
      "desc": "Roll through machines. Tap again to blast foes and clear shots.",
      "icon": "assets/ui/card_icons/icon_engineer_bomb.png",
      "time": 30.8,
      "sha256": "af14c762883585598488f56b7b63f5bba5a1c698d911142bb82314195fa7557f"
    },
    {
      "i": 22,
      "type": "Tool",
      "label": "Astral Tether",
      "key": "crane",
      "desc": "Grab, aim and slam. The tether can also catch walls. Available in the alternate tool loadout.",
      "icon": "assets/ui/card_icons/icon_engineer_tether.png",
      "time": 36.4,
      "sha256": "35d01b52b7f20ca4c746839a83cc194adce79591725f114522fac97e10af7f59"
    }
  ],
  "media": [
    "before",
    "now",
    "front",
    "side",
    "back",
    "angle",
    "walk",
    "dash",
    "idle",
    "cast",
    "rear",
    "field",
    "selection",
    "keeper-raise",
    "keeper-down",
    "ground",
    "action",
    "duelist-ref",
    "keeper-ref",
    "summoner-ref",
    "mason-ref",
    "concept",
    "blade-old",
    "blade-new",
    "blade-guard",
    "blade-lunge",
    "orb",
    "sigil",
    "wings",
    "studio",
    "flourish",
    "stride",
    "run",
    "after-dash",
    "shot-old",
    "shot-new",
    "locked",
    "spanish"
  ],
  "tests": [
    "tests/unit/presentation/test_hero_rigs.gd",
    "tests/unit/presentation/test_mason_visuals.gd",
    "tests/unit/presentation/test_summoned_blade.gd",
    "tests/unit/presentation/test_hero_arms.gd",
    "tests/unit/presentation/test_enemy_fireball_views.gd",
    "tests/e2e/test_e2e_glyph_mason.gd"
  ],
  "provenance": {
    "engine": "Godot 4.7.2",
    "campaign": "Ruins",
    "seed": 12151705,
    "staged": [
      "idle",
      "cast",
      "rear",
      "field"
    ],
    "combatSecondsPerTake": 2.8,
    "renderHz": 60,
    "referenceSource": "Approved character studies. The four-character concept predates the Glyph Mason choice.",
    "notes": "Photos of the lineup use an arranged camera and portrait lights. Combat uses scripted inputs and a closer game camera. See individual clips for details."
  },
  "sources": {
    "src/presentation/world_view/heroes/reed.gd": "6b30ed92003d845d4314854f3d97d70e13aa1b68591e60c95e50fbe1c54b16a7",
    "src/presentation/world_view/heroes/keeper.gd": "68951a1dab9a6f9a9597cba3501713c83e23f1350096627d9e1061711d1f199f",
    "src/presentation/world_view/heroes/crescent.gd": "a82bebf7ea2a0b30b3d77d051a26fa9bc28f770071ef82dec0dfffa8eedcd787",
    "src/presentation/world_view/heroes/pincer.gd": "5e69e51de3b225dbf223a130464e95a7dca9547f6ac542870bbf554c12681d1a",
    "src/presentation/world_view/player_avatar.gd": "015476f08ce9b91afc97884027b1688f0463a0956384ab83f28c05784d43d2fe",
    "src/presentation/world_view/heroes/rigs.gd": "d00eff951889cfd6c5a73f0fe613156ada1d5607a92fec1b2e29b8852a6aa286",
    "src/presentation/world_view/heroes/stride.gd": "d1c4ef33f8442c18f7ee2c89786c82e03eb6d755aa0a44a8de34f0b029212cf8",
    "src/presentation/world_view/heroes/garment.gd": "5cd2e98a75565a5648c825739d0cc7b4c8fb3c791d9c12859e5d7f714af07873",
    "src/presentation/world_view/heroes/cut.gd": "ae1c3b312fbe3dc9b004dda62e8856f5d28f0782b88a13cb1bf06acdde80a9a7",
    "src/presentation/world_view/heroes/portrait.gd": "8849d02c91da29576e601a184c952c2dfad5988729f9db082af8b6f853186151",
    "src/presentation/world_view/heroes/rune_blade.gd": "c7406a39259f538c71ad25c794312727449f5ae61155bb8415c8651bcdc42a83",
    "src/presentation/world_view/summoned_blade.gd": "0759f77195b7143e395ad21b3e8a6af3a59250625a54007ebcc2bbc2b4f4b1c2",
    "src/presentation/world_view/hero_arms.gd": "05803259a7f228e7f450875294477b13a3c5f6406d6603126094033f8f7ff205",
    "src/presentation/world_view/shot_views.gd": "febeae065a58a334fab074e62e8faeef591470c804d5d9eef821eda0f620ed94",
    "src/presentation/world_view/fireball_views.gd": "0af81dec6999540d12fbda1a22c8733ed601b6dd0daf08ad55d1bce752214459",
    "src/presentation/world_view/world_view_root.gd": "1762a9ee5f0f8a32108b102f2d18fcf3ae7ae7b25af47f5739e0567a6ae7ea6d",
    "data/vfx/pack_fx_vx4.tres": "84a15c1482893173a6a4a9dea8f5cecf164ddccc34c5e9e9ab2c64935cf1b109",
    "src/app/character_trial/mason_cut.gd": "84ce53869b044960f7ba346c2ef0026064216ebf52f5448279677646cf8ad645",
    "src/app/character_trial/machine_rig.gd": "a52e14e8986548ec384b0f4f8cb27a3a2f130e91eaca3d8172ed4f744c1e6538",
    "src/app/character_trial/drone_view.gd": "2dba7e9f6e43bf1771eea041f29dc879910bb01ee3e34bc0db352749e41dd938",
    "src/app/character_trial/machines.gd": "d14d9420eb4595bb32af36836a9ba5fbe5559d930f7ecd481855ff11b9daceda",
    "src/app/character_trial/workshop_display.gd": "6e91b98205d5686060cd6a38e745a27d7040170e22bf1d53314fa3052431ef3e",
    "src/app/character_trial/workshop.gd": "575882dab51ad0724ef9c855a705a036cfb0361a2c3995e12d7fbbb1810c85a2",
    "scripts/art/mason_cards.gd": "b0c5550a7bcb46bb49e97240ad61e3b9bda720411a970379d1e05c650b2d003f",
    "scripts/art/mason_edge.gdshader": "8b85e532605b5e4ae4e3fcc621e91c221b03aaf4214fb67d9b101fe57612220d",
    "src/presentation/world_view/heroes/keeper_cloth.gd": "cb88d32f868ae6a3aaee95ab16563fae1fb4ef578e208c66c03caa88281eb919",
    "src/presentation/world_view/duelist_scarf.gd": "bedf064c89567e96ef9196fe7f11280ed403c50e970b15971800cc8e5f59888f",
    "src/presentation/world_view/duelist_avatar.gd": "c17424740eb76a8a08bb2c3fc6d1456338d1392257bc05b78f24bcefda545c5c",
    "src/presentation/world_view/tailored_avatar.gd": "21b6d2147f68b49e9a5bb4b6d5266ac88431932d1d79907478fa1665bf60b060",
    "src/presentation/menus/roster_figure.gd": "8c362e106c0e2cb6e7b7797194a957a590d2e19e1858ca7cca6da19f3c8847fa",
    "src/presentation/menus/robe_preview.gd": "878ef4e15454d26a1e599fedd5d06f9128ee551f1cd6564ce130506ee34ae359"
  }
};
