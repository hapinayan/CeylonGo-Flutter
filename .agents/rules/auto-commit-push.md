---
trigger: always_on
---

# CeylonGo Flutter — Git Commit and Push Rules (Manual Only)

- Repository: `C:\ceylongo clone 18.11\CeylonGo-Flutter`
- Target Branch: `feature/flutter-home-community-profile-artisan`
- Repository-local Git Identity: `user.name = patihi`, `user.email = patithisharan@gmail.com` (do not change Git identity, GitHub credentials, or remote configuration).

## Mandatory Rules
1. **Automatic Git commits are DISABLED.**
2. **Automatic GitHub pushes are DISABLED.**
3. **Never execute `git add`, `git commit`, or `git push` without explicit user permission.**
4. Continue Flutter development normally and run `flutter analyze` and `flutter test` when necessary.
5. Keep all completed changes local and uncommitted until the user explicitly requests a commit.
6. Preserve all existing commits and project files.
7. Modify Flutter repository files only; FastAPI Backend (`CeylonGo-Backend`), Angular Frontend (`CeylonGo-Frontend`), and databases are strictly READ ONLY.
