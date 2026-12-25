# Zero Depth development handoff

The active game line here is **0.14.1 Boost**. Start with [the Boost guide](docs/boost/README.md) and [the native build instructions](native/README.md). Extend this tree or a descendant. Check the current branch and user changes first. An older folder named 090 can have a very different working tree. Never overwrite it or merge its entire contents into this version.

- Edit the sources beside project.godot. Launch F5 with the matching debug extension. A running game and a previously exported PCK do not pick up a source release automatically.
- Treat the deterministic 60 Hz simulation, actor order, damage and RNG as contracts. Keep camera, mesh and culling decisions out of simulation state. Rebuild both native targets after native changes and restart the editor.
- Preserve the Windows Boost preset, custom template, separate profile and safe launcher. Use the release guide when changing engine, shaders, rigs or scenery. Keep build products, local profiles, paid source packs and recordings out of commits.
- Match the checks to the change. Follow the user's requested scope. For performance work use existing logs first. When authorized, screen a small set of real recorded rooms including late high-density combat before expanding. Do not silently launch another campaign. Use private test profiles.
- Floor loading changes need a visible wall check after consecutive portals and death/restart. State hashes alone missed that failure. See the regression checklist in the guide.
- When releasing, update project.godot, both Windows version pairs, bilingual patch notes and generated data. State exactly which build was measured. Preserve earlier evidence separately from new measurements.
