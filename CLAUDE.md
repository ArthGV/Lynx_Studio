# CLAUDE.md

Lynx Studio is a Mac app (`app/`, Swift) that talks to a small Python engine (`engine/`), which runs Lynx.

## Three rules

1. **The engine never writes to the user's project.** It returns the text to save; the app writes it, only in `FileStore`.
2. **The engine has one command: preview.** Opening a file is a preview of a script with only the `read` line.
3. **One process per request.** Cancelling means killing it.

The app knows no Lynx rules, and the engine knows nothing about drawing. Keep it simple: no layer without a need.

## Commands

```bash
make setup      # Python environment
make check      # check-engine (ruff, mypy, pytest) and check-app (swift test)
make run        # build and open the app
make contract   # rewrite contract/cases after an intended change of the engine's replies
make language   # refresh the editor's syntax after moving to a new Lynx version
```

## Layout

| Folder | Holds |
|---|---|
| `engine/lynx_studio/` | `preview` (run a script safely), `describe` (what to draw, what changed), `summary` (column facts), `language` (syntax export) |
| `contract/` | Sample files, and engine replies checked by both the Python and the Swift tests |
| `app/Sources/LynxStudio/Engine/` | Processes and messages |
| `…/Files/` | Disk: list, read, write, watch, name |
| `…/Syntax/` | Tokenizer and code editor. `language.json` is generated |
| `…/Model/` | State and decisions, no drawing |
| `…/Views/` | Drawing, no decisions. `Data/` has one view per Lynx type |
| `…/Theme.swift` | Every colour, font and shared size |

## Where to change things

- **A new Lynx type:** a function in `describe.py`, a case in `EngineMessages.swift`, a view in `Views/Data/`.
- **A newer Lynx:** change the commit in `engine/pyproject.toml`, then `make setup language check`.
- **What Apply does:** `Model/DataDocument.swift`.

## Traps

- Line 1 of a live script is the fixed `read` line, so the editor's first line is line 2 (`LiveScript.headerLines`).
- Do not use `Process.waitUntilExit()` from another thread: it can wait forever.
- An `NSCell` subclass with Swift properties must override `copy(with:)`, or it crashes when freed.
