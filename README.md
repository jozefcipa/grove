<p align="center"><img src="Resources/icon-preview.png" width="128" alt="Grove icon"></p>

<h1 align="center">Grove</h1>

<p align="center">A small, fast, native macOS app to see every git worktree of a repo at a glance.</p>

![Grove](docs/screenshot.png)

## Why

AI agents already write the code and commit it, often in several worktrees at once. You still want to review what they did. Sourcetree is great for that, but it doesn't support worktrees natively. Grove has a UI inspired by Sourcetree and shows every worktree out of the box, with nothing extra to set up.

## Features

- **All workspaces in one sidebar** — every `git worktree`, plus branches and remotes, with change counts. Workspaces appear and disappear on their own (refresh every 30 s and whenever the window gets focus).
- **History with "New changes" on top** — uncommitted work is the first row; below it the log with conventional-commit types colour-coded and one colour per author.
- **Stage files and single hunks** — `Space` toggles the selected file, one click stages a hunk. Staging only; Grove never commits, pushes or pulls.
- **Clickable `#123` and `AB#456`** — turn commit messages into links. Rules are one editable list of *regex → URL* (GitHub and Azure DevOps by default, owner/repo/org/project are read from `origin`).
- **Copy the short hash** (hover it) and **open the commit on GitHub / Azure DevOps** with one click.
- **One window per repo** — `⌃⌘→` / `⌃⌘←` cycle between them, windows are restored at launch, `⌘N` opens the project wizard with your 10 most recent repos.
- **Five colour schemes** (Lagoon, Grove, Meadow, Sunset, Violet) and light / dark / system appearance.
- **Terminal friendly** — `grove .` opens the current repo.
- Pure AppKit, no dependencies, talks to the `git` already on your Mac.

## Install

Requires macOS 15 and the Xcode command line tools.

```sh
git clone <this repo> && cd grove
./Scripts/build-app.sh     # builds, installs /Applications/Grove.app, links `grove` into your PATH
grove ~/code/my-repo
```

Run the tests with `./Scripts/test.sh`.

## Settings

**File → Settings… (⌘,)** — pick a colour scheme and appearance, and edit the link rules. Example rule:

| Pattern | URL |
|---|---|
| `AB#(\d+)` | `https://dev.azure.com/my-org/_workitems/edit/{1}` |

`{1}`… are capture groups; `{owner}`, `{repo}`, `{org}` and `{project}` come from the origin URL. The first rule that resolves wins, a rule that can't be filled in is skipped.
