# Zero Depth development handoff

**Develop with [Godot 4.8 stable](docs/boost/GODOT_4_8.md).** The Windows Boost export uses the tuned six-patch template, the 4.8 native extension and the two matching Vulkan shader archives. The stock editor supports F5. Check scheduling and GPU uploads with the Boost export. Keep test profiles separate from normal saves.

**Start from the latest origin/main.** Boost has been part of the game since v0.14.1. The release tag, old performance branch and source overlays are historical snapshots. Never reapply the overlay to a newer checkout.

## Starting a task

1. Run `git status --short --branch` and `git remote -v`. Confirm the repository is `riusprime/zero-depth` and preserve existing work. Fetch with `git fetch origin main --tags`.
2. For new work, run `git switch -c feature/your-topic origin/main` in a clean checkout. Use a separate worktree if needed. For ongoing work, check `git log --oneline HEAD..origin/main` before integrating upstream changes. Bring older work forward selectively and review conflicts in simulation, loading and exports.
3. Check `git merge-base --is-ancestor v0.14.1 HEAD`. Exit 0 confirms Boost ancestry. If it fails, check for missing tags or shallow history before assuming the code is outdated. Check the current version in `project.godot` and the [roadmap](docs/roadmap/ROADMAP.md) for the next task.
4. Return changes through a pull request to `main`. Record the base commit, affected systems, builds and checks performed, skipped checks and remaining risks. Call out any local files the next developer must generate.

## Working on Boost

Start with [the Boost guide](docs/boost/README.md) and [the native build instructions](native/README.md). Extend this tree or a descendant. Check the current branch and user changes first. An older folder named 090 can have a very different working tree. Never overwrite it or merge its entire contents into this version.

- Edit the sources beside project.godot. Launch F5 with the matching debug extension. A running game and a previously exported PCK do not pick up a source release automatically.
- Treat the deterministic 60 Hz simulation, actor order, damage and RNG as contracts. Keep camera, mesh and culling decisions out of simulation state. Rebuild both native targets after native changes and restart the editor.
- Preserve the Windows Boost preset, custom template, separate profile and safe launcher. Use the release guide when changing engine, shaders, rigs or scenery. Keep build products, local profiles, paid source packs and recordings out of commits.
- Deliver all local playtests with [the Windows packaging workflow](docs/boost/PLAYTESTS.md) so regular and safe play share the preserved personal profile on D:. Never use this profile or old preview junctions for QA, cleanup or packaging. Keep practice saves outside public builds and back up personal progress before any future migration.
- Match the checks to the change. Follow the user's requested scope. For performance work use existing logs first. When authorized, screen a small set of real recorded rooms including late high-density combat before expanding. Do not silently launch another campaign. Use private test profiles.
- Floor loading changes need a visible wall check after consecutive portals and death/restart. State hashes alone missed that failure. See the regression checklist in the guide.
- When releasing, update project.godot, both Windows version pairs, bilingual patch notes and generated data. State exactly which build was measured. Preserve earlier evidence separately from new measurements.
