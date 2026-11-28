---
trigger: always_on
---

# CeylonGo Flutter — Automatic Git Commit and GitHub Push Rules

- Repository: `C:\ceylongo clone 18.11\CeylonGo-Flutter`
- Target Branch: `feature/flutter-home-community-profile-artisan`
- Repository-local Git Identity: `user.name = patithi`, `user.email = patithisharan@gmail.com` (never modify global Git configuration).
- Remote: `origin`

## Workflow After Each Completed Flutter Development Task
1. Finish implementing the requested changes (Flutter files only; Backend and Angular are strictly READ ONLY).
2. Run `flutter analyze` and `flutter test` — proceed only if all checks pass.
3. Run `git status` and `git diff --check`.
4. Stage only reviewed task-related files explicitly (do not use `git add .`; never stage secrets, credentials, tokens, or build files).
5. Run `git diff --cached --check`.
6. Create one descriptive local Git commit (do not commit on read-only audits, explanations, or failed checks).
7. Verify the new commit and current branch.
8. Push with a normal, non-force `git push origin feature/flutter-home-community-profile-artisan` (never `--force`, never push to `main`/`master`, never reset/rebase, never change credentials; stop and report on auth/conflict errors).
