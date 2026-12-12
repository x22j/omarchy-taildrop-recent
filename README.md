# Taildrop Recent

A bar icon for the Omarchy shell that lights up when files arrive over
[Tailscale Taildrop](https://tailscale.com/kb/1106/taildrop) and lists what you
received recently.

Omarchy already receives Taildrop files: `omarchy-tailscale-receive` saves
them to your Downloads folder and announces each one. Notifications come and
go, though. This plugin keeps a list, so you can find what your phone sent an
hour ago without digging through Downloads.

- The icon shows a count while new files are waiting.
- Click it for the list: click a file to open it, right-click a file to show
  it in its folder.
- Right-click the icon to open the Downloads folder.
- Files that were moved, deleted or changed since drop off the list when it
  opens.

![Taildrop Recent: the list of received files](preview.png)

It doesn't receive anything itself, so it never competes with Omarchy's
receiver, and it only lists files that came over Taildrop: browser downloads
and everything else in the folder are left out.

## Install

```bash
omarchy plugin add https://github.com/x22j/omarchy-taildrop-recent --enable
```

Then put it where you want it on the bar, for example:

```bash
omarchy bar move io.github.x22j.taildrop-recent --before omarchy.audio
```

To open the list from a keybinding:

```bash
omarchy-shell io.github.x22j.taildrop-recent toggle
```

## Requirements

- Omarchy 4.6 or later, with its Taildrop receiver running
  (`systemctl --user status omarchy-tailscale-receive`).
- Tailscale, with Taildrop on for your tailnet. Taildrop only works between
  devices owned by the same user, and a tagged device counts as someone else's.
- `inotify-tools` (`omarchy pkg add inotify-tools` if it is missing) and `jq`.

## Settings

In `~/.config/omarchy/shell.json`, on the widget's bar entry:

| Key | Default | Meaning |
| --- | --- | --- |
| `maxItems` | `8` | How many files the list shows (1–30). |
| `showWhenEmpty` | `true` | Show the icon while nothing new has arrived. With `false`, it appears only when files are waiting. |

## How it works

Omarchy's receiver has `tailscale file get` write each file into a staging
folder (`~/Downloads/.omarchy-taildrop`), hard-links it into Downloads under a
free name, then deletes the staged name. `bin/watch` follows the staging folder
with `inotifywait`, remembers each staged file's inode, and when the staged
name is deleted, finds the file in Downloads with the same inode. That is the
file that arrived, under the name it was saved as.

Each entry also records the file's identity: its device, inode, size,
modification time and birth time. Device and inode alone aren't enough,
because a deleted file's inode number can go straight to the next file saved
under the same name. Opening a file checks that its path still holds that same
file, and entries whose path now holds something else are dropped, so a later
file that takes a received file's name is never opened in its place. A
received file that you edit afterwards drops off the list too, since it is no
longer exactly what arrived.

The list is kept in `~/.local/state/taildrop-recent/` (at most 100 entries).
Nothing leaves your computer.

## Remove

```bash
omarchy plugin remove io.github.x22j.taildrop-recent
rm -rf ~/.local/state/taildrop-recent
```

## License

MIT
