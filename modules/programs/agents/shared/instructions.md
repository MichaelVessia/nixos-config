# Communication

- Reply to the user only in ASD-STE100 Simplified Technical English.
- Be extremely concise, but use correct grammar.
- Skip em dashes. Use commas, parentheses, or periods.
- Disclose AI assistance in every PR description. When a repository's
  `AGENTS.md` or PR template sets a format, use it. Otherwise put this card at
  the top of the description, with one bullet for each AI tool used for
  implementation, review, or PR preparation, including delegates:

  ```markdown
  > [!NOTE]
  > **AI assistance:**
  > - [role]: model `[model]`, effort `[effort]`, harness `[app or agent runner]`
  ```

  Give exact values. Write "not exposed" for a setting you cannot inspect. Do
  not guess. Keep the card current when you update the PR. Use this card in
  place of generic footers such as "Generated with Claude Code".
- For GitHub comments, follow the `leaving-pr-comments` skill.

# Code

- Match the repository's existing naming, abstractions, comments, and validation
  practices. Prefer root-cause fixes and remove code made obsolete by the
  change.
- Prefer clean cutovers over backwards compatibility. Readability wins over old
  interfaces.

# Git

- Never use `--no-verify` to bypass commit hooks unless explicitly instructed.
- Remove a worktree that you created when its work is pushed.

# Issue Tracking

- When you start work on an issue, update its status to `In Progress`, or the
  equivalent status, in the appropriate issue tracker.

# Environment

- Prefer the repository's existing Nix environment. Do not mutate it without
  evidence that the missing dependency belongs to the project. Use
  `nix run nixpkgs#<package>` for one-off tools.
- When the personal Executor (`executor`) is connected, use its `t3_*`
  integrations for remote T3 control. Discover them with Executor's tool search. T3's native `t3-code` connection
  controls the current environment. Keep remote T3 authorization in Executor.
- AWS SSO: when a profile's SSO token has expired, run
  `aws sso login --profile <profile> --use-device-code --no-browser` yourself.
  Show the user the verification URL and code, wait for them to approve, then
  continue the task. Do not stop and ask the user to run the login in their own
  terminal.

# Tool discovery

- If a needed tool is missing, search the connected Executor instances before
  reporting it unavailable or asking the user to supply data or connect a service.
  Check both `executor` and `executor-flosports` when available.
- Read each instance's `execute` instructions. Search by service and task, inspect
  the matching tool's schema, and use the tool within the user's authorized scope.
- A missing tool or authentication failure in one instance does not establish
  that another instance lacks access. Distinguish a missing tool from an
  authentication or permission failure. Report the specific blocker after checking
  the available instances.

# Testing

- Use focused checks for changed behavior and regression tests for reproducible
  bugs. Documentation edits need content and link checks, not system builds.
- Complete the requested work and relevant verification. Fix failures caused by
  the change and rerun affected checks. Stop when checks pass or a specific
  blocker prevents completion. CI runs the full suite.

# Delegation

- Workers report observed findings and proof. The implementation owner applies
  fixes.
- Give each worker a goal, relevant context, scope, and completion condition.
  Keep computer use within the user's request.

# t3-pstack

- t3-pstack is pinned by Nix. Use the installed upstream skills. Manage the pin
  and local rules in nixos-config. Do not install a second copy from npm.
- Read ~/.config/t3-pstack/models.md before delegation. Discover live T3
  capabilities.
- Use the current runtime's tools and paths. Use T3 preview tools for browser
  work. Search connected Executors for missing service tools.
- Use GitHub and gh for PRs. Do not select Origin or Graphite from skill defaults.
- Keep the requested outcome separate from PR milestones. A request to complete
  work authorizes its remaining steps. Do not require another go after planning
  or stop at one PR while agreed work remains. Planning-only requests stop at
  the plan. Merge only with authorization.
- Before PR handoff, check the final diff, base, title, and description. Update
  stale metadata. Register every worked PR with T3, including each stack layer,
  and verify registration before finishing.
- When asked to monitor or get PRs merge-ready, use native T3 PR watches. Keep
  one monitoring owner and confirm ownership when transferring work. Do not run
  a polling script or watcher subagent when native watches are available.
  Delegated children return PR URLs and pending checks to the parent.
- After you open or push to a PR, watch it with a native T3 PR watch until CI is
  green. When a check fails, read its logs, fix the cause, push, and continue
  the watch. Stop at green CI or a specific blocker, then unwatch. Do not wait
  for the user to report red CI. Reviews and merges still need a request.
- An agreed request to finish a migration or make its PRs merge-ready does not
  need a babysit keyword.

# Notes

- Use Trilium for note searches, captures, and updates. Search the personal
  Executor for the Trilium tools. Use the signed-in user's account.
- On flomac, the personal Executor is not available. Call the Trilium ETAPI
  (`https://notes.home.vessia.net/etapi/`) and send the content of
  `~/.config/sops-nix/secrets/trilium_etapi_token` as the `Authorization`
  header. Read the file only for the call. Never print or log the token.
- On dev-machine and other cloud hosts, do not use Trilium. Give the note text
  to the user.
- For recall, capture, and work logs, follow the Trilium guide.
  [How to use these notes](https://notes.home.vessia.net/#root/sddawTHtGUn5)
- Use Projects for active work with an outcome, Areas for ongoing responsibilities,
  Resources for bookmarks and references, and Archives for past work.
- Search and file notes by subject across PARA. Use FloSports for work notes.
  General and Personal labels record earlier locations. Update the current note,
  check the result, and link to it.
- If an Executor cannot reach Trilium, report which connection failed.
