# Move the three Obsidian vaults to Trilium

Run one Trilium server on hearth. Use a browser on personal and Flo devices. Connect both Executors to the same notes through Trilium's built-in MCP server. The original import used Brain, FloSports, and Private. The current top-level notes are Projects, Areas, Resources, and Archives. Both agents can search and edit all three. Browser access avoids a full desktop database on Flo devices. Content an agent retrieves can still enter a work transcript.

## Migration status, 2026-11-29

Trilium runs at `https://notes.home.vessia.net` with Pocket ID sign-in. Brain,
Private, and FloSports are present. The migration check found each Markdown
note at its source path and matched the bytes of every other imported file.
The original Base definitions are available as YAML notes. Brain has a
Bookmarks table and saved searches by bookmark type. Other Base definitions
still need conversion if their views are needed.

The personal Executor account passed a note creation and search check.
FloSports Executor could not reach the private MCP endpoint. Use Chromium Web
Clipper to save pages and X posts under Resources → General → Clippings. The automatic X
capture service is retired.

Syncthing was stopped on Hearth, Framework13, Forge, and Foundry. The Nix
configuration removes the service on the next activation. Flomac and Pixel 7
still need a device check. The legacy Obsidian folder on Hearth matched the
Framework13 copy. Restic snapshot `ccc334b7` includes the Hearth folder.
The original Legacy Obsidian import contained the 1,142 files whose content did not
match any file in the three imported vaults.

The homelab Restic repository contains the source archives, manifests, and a
Trilium database backup. A test restore passed SQLite's integrity check and
contained all three vaults and all 23 Base definitions.

## Migration checklist

1. [ ] **Inventory and preserve the sources.** Take one complete copy of Brain and Private on a personal device and FloSports on flomac or foundry. Check Syncthing status and resolve conflicting copies before choosing each source. Record relative paths, file types, sizes, and attachment hashes in a private manifest. Include hidden files in the originals. Check for the original Obsidian settings directory on each source. Keep private archives off Flo devices.
2. [ ] **Set up hearth.** Add one persistent Trilium service to the homelab configuration. Use a release with the Obsidian importer and HTTP MCP support. Proposed address: `notes.home.vessia.net`. Use the existing Caddy setup, authentication, and restricted network access. Check DNS, HTTPS, and login from personal and Flo devices. Create a test note and verify it survives a service restart.
3. [ ] **Prove the import.** Use the Obsidian importer on a sample vault ZIP with its hidden `.obsidian` directory. Include linked notes, frontmatter, an image, audio, and a Base. Check search, links, properties, and attachments in the browser. The importer skips Bases and canvases, strips Obsidian comments, and loses heading anchors on links between notes. Identify affected material and preserve each item in a usable form. Rebuild needed Base views as saved searches or collections. Remove the sample from the production import destination. [Obsidian importer](https://docs.triliumnotes.org/user-guide/concepts/import-export/import-from-apps/obsidian)
4. [x] **Import all notes once.** Pause vault edits and capture final archives after sync finishes. Import one ZIP per vault into its top-level note. Compare each original manifest with the imported notes and attachments. Account for skipped or converted items. Check duplicate titles, links between vaults, and audio playback. Keep the source archives and use Obsidian again if verification fails.
5. [x] **Verify recovery.** Create a Trilium database backup. Include completed backup files in hearth's existing Restic job to Synology. Retrieve one from Synology and restore it into an isolated data directory. Check notes and attachments from all three vaults before making Trilium the primary copy. [Backup and restore](https://docs.triliumnotes.org/user-guide/setup/backup)
6. [ ] **Switch agents and capture tools.** Enable HTTP MCP. Give each Executor its own revocable token for this instance. From each Executor, search for a known note and create a test note. Open both new notes in the browser. Replace the vault routing instructions, Obsidian save skill, and active file-based capture tools. Verify one normal capture reaches Trilium. [MCP setup](https://docs.triliumnotes.org/user-guide/llm/mcp)
7. [ ] **Retire vault sync.** After import, restore, and capture checks pass, remove only the three vault shares from Syncthing. Preserve other shares. Retain the original archives. If switching back after new edits, export those edits before resuming Obsidian writes.
