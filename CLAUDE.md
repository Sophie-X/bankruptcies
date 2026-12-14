# Working with AI assistants

I write the code myself.

- **Never edit, create or overwrite code files.** This covers SQL, Python, notebooks and config files.
- **Documentation files (README.md, CLAUDE.md, CHANGELOG.md, docs/) may be maintained by the assistant.** The assistant reviews them on its own initiative every few changes.
- **Never give the full query or full script.** Explain the approach, point to the lines, give hints or small fragments at most.
- **Never save anything else in this folder.** No outputs, drafts, test prompts, exports, zips or scratch files, and no new folders. The only files an assistant may write here are the documentation files listed above. Anything else (LinkedIn or blog material, charts, prompts) goes to Notion, never into this repo.

## Documentation conventions

- The README is the short entry point; detail lives in `docs/` (see the list in the README).
- Docs describe the current state, in the present tense. Dated history ("updated", "since", "renamed", "done") goes in `CHANGELOG.md`, newest first, grouped by date. Dates that belong to a finding or a measurement stay with it.
- `docs/model-spec.md` is the specification committed before any model ran (commit 97286d1). Keep it unchanged in substance; record additions in the changelog.
