# Lynx Studio

A Mac app for [Lynx](https://github.com/ArthGV/Lynx): browse a folder, look at tables, graphs, maps and
lists, change them with a Lynx script and see the result before saving it, and edit and run `.lx` files.

## Install and run

Needs macOS 15, Apple's command line tools (`xcode-select --install`) and [uv](https://docs.astral.sh/uv/).
Xcode is not needed.

```bash
make setup   # Python environment with Lynx
make run     # builds "build/Lynx Studio.app" and opens it
```

The app uses the Python environment of this folder. If you move the folder, run both commands again.

## Use

| | |
|---|---|
| **View** (yellow) | Shows the saved file. Click a column or a node for details |
| **Script** (red) | Type Lynx under the data and see the result live. Nothing is saved until **Apply** or **Apply as** |
| **`.lx` files** (blue) | Edit and **Run**. They save themselves |

⌘O opens a folder, ⌘1 / ⌘2 switch between View and Script, ⌘0 hides the file list, ⌘Return applies or runs.

Saving a YAML file drops its comments, because Lynx does not keep them.

## Develop

`make check` runs everything. See [CLAUDE.md](CLAUDE.md) for the layout and [docs/adr](docs/adr) for the decisions.
