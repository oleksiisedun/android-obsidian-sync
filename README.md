# android-obsidian-sync

Automatic Obsidian vault sync on Android via Git: no Obsidian plugins and no paid services. The Android scheduler runs the sync every 15 minutes through Termux, so it works even when Termux is closed.

## Installation

1. Install **Termux** and **Termux:API** from **F-Droid**, and **Obsidian** from Google Play.
2. In Termux, run:

   ```bash
   curl -fsSLO https://raw.githubusercontent.com/oleksiisedun/android-obsidian-sync/main/setup.sh && bash setup.sh
   ```

3. In Obsidian, open the created folder as a vault.
4. Android Settings → Apps → Termux and Termux:API → Battery → "Unrestricted".

Step-by-step guide: <!-- link to article -->

## Commands

| Command | What it does |
| --- | --- |
| `obsidian-sync` | Sync now |
| `obsidian-sync status` | Check that everything works |
| `obsidian-sync log` | Error and conflict log |
| `obsidian-sync schedule 30` | Change the interval (15 min minimum) |

## Conflicts

Git merges changes in different parts of the same note on its own. If the same lines were changed on two devices, the note is committed with `<<<<<<<` `=======` `>>>>>>>` markers, and for images and PDFs your version is kept next to it as `file.conflict-date`. No data is lost.

## Development

`make check` runs `bash -n`, `shellcheck` and `shfmt -d`; `make fmt` applies formatting.

## On a computer (Linux, macOS)

```bash
curl -fsSL https://raw.githubusercontent.com/oleksiisedun/android-obsidian-sync/main/obsidian-sync -o ~/.local/bin/obsidian-sync
chmod +x ~/.local/bin/obsidian-sync
mkdir -p ~/.config/obsidian-sync && echo "$HOME/Notes" > ~/.config/obsidian-sync/vault
( crontab -l 2>/dev/null; echo "*/10 * * * * $HOME/.local/bin/obsidian-sync" ) | crontab -
```
