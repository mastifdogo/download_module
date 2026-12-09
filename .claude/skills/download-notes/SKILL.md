---
name: download-notes
description: Notes specific to this Ledger module (Import, id downloads: since 0.22.0 only the hand-over of its data to Auto sort). Use together with claudeskills:ledger-module for any change to this repository's module code, manifest, migrations, UI or releases.
---

# Import (`id: downloads`): notes for this module

Use the general `claudeskills:ledger-module` skill for Ledger-module work in
general (Ledger checkout, module API, rules, checks, pushing, releasing); this
file adds only what is specific to this module.

## What this module is now: the last version

Import (schema `mod_downloads`) is now part of Auto sort (`id: categorizer`,
mastifdogo/auto-sort_module). Since 0.22.0 this repository only hands
Import's data over; **new features go in Auto sort, not here.** Any change
here is a fix to the hand-over, so it raises only the last version number.

- Needs Ledger `>=0.27.0` (one file store: no `ctx.storage.put`, no `bytea`
  columns).
- The settings were taken out of the manifest; their values stay stored in
  Ledger.
- The browser extension (Send to Ledger) and the Android app are released
  from the Auto sort repository. They, the scan bridge and the feature code
  (`lib/mail.mjs`, `lib/escl.mjs`, …) were removed here; their last copies
  are in this repository's history before 0.22.0 (up to v0.21.1). Older
  notes about account pickers, `accountChoices`, the extension's
  `lastAccount`, root-mode deletes of files/training/extractions and
  `removeOrphans` belong to those removed features and no longer apply.

## Files and routes

- `server.mjs`:
  - `GET /status`: the hand-over's state in the request's organization, for
    the page (`handoverState` plus counts of `extractions`, `mail_seen`,
    `mail_training`, and whether Auto sort is among `ctx.files.targets()`;
    it needs Auto sort `0.17.0`, the first that brings Import's data over).
    When files are left to move (a file that failed earlier, or a restore
    brought stored files back) and no pass is running, it starts one.
  - 410 answers (`HttpError(410, …, "gone")`, a text the old clients show as
    it is) on the routes the old extension and phone app send files to:
    `POST /files`, `PUT /files/:id/chunks/:index`,
    `POST /files/:id/complete`, `POST /files/:id/file-as`. Keep them, so old
    clients get a clear message instead of "not found".
  - One dashboard notice per organization (`ctx.orgs.forEach`), with fixed
    key `moved-to-auto-sort` and fixed text, so a dismissed one stays
    dismissed; the old `inbox`/`review` dashboard items are removed.
  - The move is started in the background at startup (not awaited:
    `register` must return quickly).
- `lib/move.mjs`: per organization, a few files per pass (`BATCH = 20`),
  every file in the module's old `ctx.storage` is filed in Documents with
  `ctx.documents.ensure(…, null, { announce: false })` (quietly: other
  modules aren't told a new file arrived), the row gets `document_id` (and
  `document_added_here`), `storage_path` is cleared, then the stored copy is
  removed. The update is guarded (`WHERE storage_path = $old AND
  document_id IS NULL`), so a stored file is only removed once its row
  points at the document. Empty files are removed and the row reads as
  missing (Documents takes no empty file). Stray stored files no row points
  to are filed too, as `other`. `kindOf` picks the Documents kind from
  `sent_to` / `origin` (statement, invoice, receipt, other). Safe to run
  again; `startMoving` never runs two passes at once, and repeats on an
  unref'd timer while files are left (soon after a pass that moved files,
  10 minutes after one that only failed).
- `ui/index.html`: the page, showing `GET /status` and what to do.
- This module still *reads* and *removes* from `ctx.storage` (`stat`, `get`,
  `list`, `remove`) to empty its old storage; only `put` is gone. That is
  the one intended exception to "nothing in `ctx.storage`".

## Data model and what not to break

- `migrations/013_no_file_chunks.sql` drops `file_chunks` after a guard
  that stops the update (`RAISE EXCEPTION`, nothing changed, 0.21.1 keeps
  running) while a complete file still has its bytes only there (0.21.1
  moves those). Never edit released migrations; add the next one.
- **Auto sort reads `mod_downloads.*` itself** (`files`, `extractions`,
  `mail_seen`, `mail_training`, `email_check_state`) when an admin presses
  "Bring over Import's files" there. It never deletes from this schema, and
  it needs every file row to carry `document_id`. Don't rename or drop these
  tables or columns.
- `files` keeps a file's name, type, size, hash and dates readable (backups
  save it as CSV); its bytes are the document `files.document_id`.

## Checks

```sh
npm test                                   # node --test test/*.test.mjs, no database
(pg_isready || service postgresql start) >/dev/null
TEST_DATABASE_URL=postgres://postgres:postgres@127.0.0.1:5432/postgres \
  sh scripts/check.sh [--serve 8098]       # Ledger's module checker on this repo
```

- `test/fake-ledger.mjs` is a stand-in Ledger `ctx` (db rows, stored files,
  organizations, documents, dashboard, logs); `test/move.test.mjs` covers
  the move, `test/server.test.mjs` the startup, `/status`, the notice and
  the 410 routes. Extend the fake when the code uses more of `ctx`.
- `scripts/check.sh` finds a Ledger checkout (`$LEDGER_DIR`, a sibling
  `../Accounting`, `../Bookeeping`, `../ledger`, or a shallow clone) and runs
  its checker (`tools/modules/check-module.ts`, or
  `.claude/skills/ledger-module/scripts/check-module.ts` on older Ledger)
  on this repository.

## Release

`.github/workflows/release.yml` tags `v<version>` and creates the Release
when a pushed `ledger-module.json` on `main` has an unreleased version; note
the change in the README.
