---
trigger: always_on
---

# CeylonGo Flutter — Git Commit and Push Rules (Safe Auto Commit)

- Repository: `D:\CeylonGo-Workspace\CeylonGo-Flutter`
- Target Branch: `feature/flutter-home-community-profile-artisan`
- Repository-local Git Identity: `user.name = patithi`, `user.email = patithisharan@gmail.com` (do not modify global Git configuration, GitHub credentials, or remote configuration).
- Workflow Mode: **AUTO_COMMIT = ON**, **AUTO_PUSH = OFF**

## Mandatory Auto-Commit & Safety Rules
1. **Automatic Git commits are ENABLED (`AUTO_COMMIT = ON`)** after a development task is verified complete.
2. **Automatic GitHub pushes remain DISABLED (`AUTO_PUSH = OFF`)** — never run `git push` without explicit user permission.
3. Before creating any automatic commit after a completed development task:
   - Run `flutter analyze` and require **0 analyzer errors**.
   - Run `flutter test` and require **all tests passing**.
   - Review `git status` and `git diff`.
   - Confirm effective author and committer identity (`git var GIT_AUTHOR_IDENT` and `git var GIT_COMMITTER_IDENT`) is `patithi <patithisharan@gmail.com>`.
4. **Selective staging only**:
   - Stage only files belonging to the completed task.
   - Never stage `.env` files, credentials, secrets, tokens, build outputs, or unrelated changes.
5. **Single descriptive commit**:
   - Create one descriptive Git commit for the completed task.
   - Report the commit hash, commit message, and files committed.
6. **Abort auto-commit on risk**:
   - Do not commit automatically if the task is incomplete, tests fail, analyzer errors exist, Git conflicts exist, or changed files cannot be safely separated.
7. **Preserve history and environment**:
   - Do not amend existing commits, rewrite history, or run `git pull`, `git reset`, `git rebase`, `git stash`, `git clean`, or force push without explicit user instruction.
8. **Scope boundary**:
   - Modify `D:\CeylonGo-Workspace\CeylonGo-Flutter` only; FastAPI Backend (`CeylonGo-Backend`), Angular Frontend (`CeylonGo-Frontend`), `C:\ceylongo clone 18.11\CeylonGo-Flutter`, and databases are strictly READ ONLY.
