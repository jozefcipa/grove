<p align="center"><img src="Resources/icon-preview.png" width="128" alt="Grove icon"></p>

<h1 align="center">Grove</h1>

<p align="center">The review companion for AI coding agents.<br>A small, fast, native macOS app that shows every git worktree your agents are working in, so you can see what they changed at a glance.</p>

![Grove](docs/screenshot.png)

## Why

AI coding agents **write the code and commit it**, and you often run several of them in parallel, each in its own `git worktree`. What's left for you is **the review**.

Grove doesn't replace your agents or your editor. It sits next to them and does one job:

> **Show you, across every worktree, what changed and what was committed, so you can review it before it moves on.**

[Sourcetree](https://www.sourcetreeapp.com/) is great for reviewing changes, but it **doesn't support worktrees natively**. Grove has a UI inspired by Sourcetree and:

- picks up **every worktree on its own**, with nothing extra to set up
- shows worktrees as **agents create or remove them**, no restart needed
- stays **read-mostly**: it stages, but never commits, pushes or pulls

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

Requires macOS 15 on Apple Silicon.

### Download

1. Download `Grove.zip` from [Releases](https://github.com/jozefcipa/grove/releases/latest), unzip it and move `Grove.app` to `/Applications`.
2. Grove isn't notarized, so clear the quarantine flag before the first launch:

   ```sh
   xattr -dr com.apple.quarantine /Applications/Grove.app
   ```

3. Optional, the `grove` terminal command:

   ```sh
   curl -fsSL https://github.com/jozefcipa/grove/releases/latest/download/grove -o /opt/homebrew/bin/grove
   chmod +x /opt/homebrew/bin/grove
   ```

### Build it yourself

Requires the Xcode command line tools.

```sh
git clone https://github.com/jozefcipa/grove.git && cd grove
make build     # builds, installs /Applications/Grove.app, symlinks `grove` onto your PATH
grove ~/code/my-repo
```

Run the tests with `make test`.

## Settings

**File → Settings… (⌘,)** — pick a colour scheme and appearance, and edit the link rules. Example rule:

| Pattern | URL |
|---|---|
| `AB#(\d+)` | `https://dev.azure.com/my-org/_workitems/edit/{1}` |

`{1}`… are capture groups; `{owner}`, `{repo}`, `{org}` and `{project}` come from the origin URL. The first rule that resolves wins, a rule that can't be filled in is skipped.
