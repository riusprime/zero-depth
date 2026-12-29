# Zero Depth development handoff

**Local loading performance evaluation** · [Godot 4.8 stable](docs/boost/GODOT_4_8.md) · game content `fb3c0d06` · private Windows profile `Zero Depth 4.8 Tuned`. The index holds the verified migration and first loading pass. The working tree adds frame pacing and the sixth engine patch. Include the new build_budget.gd, its UID and godot-loading.patch when preserving this layer. Review both before integrating. A fresh checkout of production main alone does not include them.

**Production work starts from the latest origin/main.** Continue this 4.8 evaluation in the isolated checkout on `feature/godot-4-8-frame-pacing`. Preserve its local changes. Until the migration is committed, a new branch or worktree at the base commit alone will lack the port. Boost has been part of the game since v0.14.1. The release tag, old performance branch and source overlays are historical snapshots. Never reapply the overlay to a newer checkout.

## Starting a task

1. Run `git status --short --branch` and `git remote -v`. Confirm the repository is `riusprime/zero-depth` and preserve existing work. Fetch with `git fetch origin main --tags`.
2. For new production work, run `git switch -c feature/your-topic origin/main` in a clean checkout outside this comparison folder. Use a separate worktree if needed. For ongoing work, check `git log --oneline HEAD..origin/main` before integrating upstream changes. Bring older work forward selectively and review conflicts in simulation, loading and exports.
3. Check `git merge-base --is-ancestor v0.14.1 HEAD`. Exit 0 confirms Boost ancestry. If it fails, check for missing tags or shallow history before assuming the code is outdated. Check the current version in `project.godot` and the [roadmap](docs/roadmap/ROADMAP.md) for the next task.
4. Use a pull request to `main` for approved production changes. Keep this evaluation separate until the owner chooses a cutover. Record the base commit, affected systems, builds and checks performed, skipped checks and remaining risks. Call out any local files the next developer must generate.

## Working on Boost

Start with [the Boost guide](docs/boost/README.md) and [the native build instructions](native/README.md). Extend this tree or a descendant. Check the current branch and user changes first. An older folder named 090 can have a very different working tree. Never overwrite it or merge its entire contents into this version.

- Edit the sources beside project.godot. Launch F5 with the matching debug extension. A running game and a previously exported PCK do not pick up a source release automatically.
- Treat the deterministic 60 Hz simulation, actor order, damage and RNG as contracts. Keep camera, mesh and culling decisions out of simulation state. Rebuild both native targets after native changes and restart the editor.
- Preserve the Windows Boost preset, custom template, separate profile and safe launcher. Use the release guide when changing engine, shaders, rigs or scenery. Keep build products, local profiles, paid source packs and recordings out of commits.
- Match the checks to the change. Follow the user's requested scope. For performance work use existing logs first. When authorized, screen a small set of real recorded rooms including late high-density combat before expanding. Do not silently launch another campaign. Use private test profiles.
- Floor loading changes need a visible wall check after consecutive portals and death/restart. State hashes alone missed that failure. See the regression checklist in the guide.
- When releasing, update project.godot, both Windows version pairs, bilingual patch notes and generated data. State exactly which build was measured. Preserve earlier evidence separately from new measurements.
