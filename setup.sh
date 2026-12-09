#!/data/data/com.termux/files/usr/bin/bash
# Sets up automatic Obsidian sync on Android via Git and Termux.
# https://github.com/oleksiisedun/android-obsidian-sync
#
# Run in Termux:
#   curl -fsSLO https://raw.githubusercontent.com/oleksiisedun/android-obsidian-sync/main/setup.sh && bash setup.sh
#
# The script can be re-run: it skips steps that are already done.

set -e
RAW="https://raw.githubusercontent.com/oleksiisedun/android-obsidian-sync/main"

if [ ! -d /data/data/com.termux/files/usr ]; then
  echo "This script is meant for Termux on Android."; exit 1
fi

step()  { printf '\n\e[1;34m==> %s\e[0m\n' "$1"; }
ok()    { printf '\e[32m✓\e[0m %s\n' "$1"; }
die()   { printf '\e[31m✗ %s\e[0m\n' "$1"; exit 1; }
ask()   { local a; read -r -p "$1${2:+ [$2]}: " a < /dev/tty; echo "${a:-$2}"; }
pause() { read -r -p "${1:-Press Enter to continue...}" _ < /dev/tty; }

# ------------------------------------------------------------------ 1. packages
step "1/7 Installing packages (this may take a few minutes)"
pkg update -y >/dev/null 2>&1 || true
apt-get -y -o Dpkg::Options::=--force-confold full-upgrade >/dev/null
apt-get -y -o Dpkg::Options::=--force-confold install git openssh termux-api curl >/dev/null
ok "git, openssh, termux-api installed"

if ! timeout 20 termux-job-scheduler -p >/dev/null 2>&1; then
  die "The Termux:API app is not responding. Install it from F-Droid (the same source as Termux), open it once, and run setup.sh again."
fi
ok "Termux:API works"

# ------------------------------------------------------------------ 2. storage
step "2/7 Phone storage access"
if [ ! -d "$HOME/storage/shared" ] || ! ls "$HOME/storage/shared" >/dev/null 2>&1; then
  echo "Android will now ask for file access permission — allow it."
  termux-setup-storage
  for _ in $(seq 60); do ls "$HOME/storage/shared" >/dev/null 2>&1 && break; sleep 1; done
  ls "$HOME/storage/shared" >/dev/null 2>&1 || die "No storage access. Allow it and run setup.sh again."
fi
ok "Storage access OK"

# ------------------------------------------------------------------ 3. settings
step "3/7 Settings"
echo "Address of the repository with your notes, e.g. git@github.com:user/notes.git"
REPO_URL=$(ask "Repository address")
[ -n "$REPO_URL" ] || die "No address given."
# https://host/user/repo(.git) → git@host:user/repo.git
if [[ "$REPO_URL" =~ ^https?://([^/]+)/(.+)$ ]]; then
  REPO_URL="git@${BASH_REMATCH[1]}:${BASH_REMATCH[2]%.git}.git"
  echo "Using the SSH address: $REPO_URL"
fi
[[ "$REPO_URL" =~ ^[^@]+@([^:]+): ]] || die "Unrecognized address. An SSH address like git@github.com:user/notes.git is required."
GIT_HOST="${BASH_REMATCH[1]}"

REPO_NAME=$(basename "$REPO_URL" .git)
FOLDER=$(ask "Vault folder in phone storage" "Documents/$REPO_NAME")
VAULT="/storage/emulated/0/${FOLDER#/}"

if [ -z "$(git config --global user.name || true)" ]; then
  git config --global user.name "$(ask "Name for commits" "Android")"
fi
if [ -z "$(git config --global user.email || true)" ]; then
  git config --global user.email "$(ask "Email for commits" "android@localhost")"
fi
# files in phone storage belong to another Android user — let Git work with them
git config --global --get-all safe.directory | grep -qx '\*' || git config --global --add safe.directory '*'
ok "Settings saved"

# ------------------------------------------------------------------ 4. SSH key
step "4/7 SSH key for repository access"
KEY="$HOME/.ssh/id_ed25519"
if [ ! -f "$KEY" ]; then
  mkdir -p "$HOME/.ssh"
  ssh-keygen -q -t ed25519 -N "" -C "obsidian-android" -f "$KEY"
  ok "Key created"
fi

ssh_works() {
  ssh -o BatchMode=yes -o StrictHostKeyChecking=accept-new -o ConnectTimeout=20 -T "git@$GIT_HOST" 2>&1 \
    | grep -qiE "successfully authenticated|welcome to|logged in as|You've successfully"
}

until ssh_works; do
  echo
  echo "Add this public key on $GIT_HOST:"
  echo
  cat "$KEY.pub"
  termux-clipboard-set < "$KEY.pub" 2>/dev/null && echo && echo "(the key is already copied to the clipboard)"
  echo
  echo "GitHub: repository → Settings → Deploy keys → Add deploy key → be sure to tick "Allow write access"."
  echo "GitLab: repository → Settings → Repository → Deploy keys → "Grant write permissions"."
  pause "Press Enter once the key is added..."
done
ok "Access to $GIT_HOST works"

# ------------------------------------------------------------------ 5. repository
step "5/7 Vault"
if [ -d "$VAULT/.git" ]; then
  ok "Repository already exists: $VAULT"
elif [ -d "$VAULT" ] && [ -n "$(ls -A "$VAULT" 2>/dev/null)" ]; then
  die "The folder $VAULT already exists and is not empty. Rename it or choose another folder and run setup.sh again."
else
  mkdir -p "$VAULT"
  GIT_SSH_COMMAND="ssh -o BatchMode=yes" git clone -q "$REPO_URL" "$VAULT"
  ok "Cloned into $VAULT"
fi
git -C "$VAULT" config core.fileMode false   # Android storage does not keep file permissions

# Obsidian's constantly changing state files and the trash are not synced
GI="$VAULT/.gitignore"
for line in ".obsidian/workspace.json" ".obsidian/workspace-mobile.json" ".trash/"; do
  grep -qxF "$line" "$GI" 2>/dev/null || echo "$line" >> "$GI"
done
ok ".gitignore configured"

# ------------------------------------------------------------------ 6. obsidian-sync
step "6/7 Installing obsidian-sync"
curl -fsSL "$RAW/obsidian-sync" -o "$PREFIX/bin/obsidian-sync"
# The Android scheduler runs the script directly, without the path rewriting the Termux
# terminal does, and Android has no /usr/bin/env — so we hard-code the full path to bash
sed -i "1s|.*|#!$PREFIX/bin/bash|" "$PREFIX/bin/obsidian-sync"
chmod +x "$PREFIX/bin/obsidian-sync"
mkdir -p "$HOME/.config/obsidian-sync"
echo "$VAULT" > "$HOME/.config/obsidian-sync/vault"
ok "The obsidian-sync command is ready"

echo "First sync..."
obsidian-sync || die "The first sync failed. Details: obsidian-sync log"

# ------------------------------------------------------------------ 7. scheduler
step "7/7 Auto-run"
obsidian-sync schedule

cat <<EOF

$(printf '\e[1;32m')Done!$(printf '\e[0m')

Two steps remain outside Termux:

  1. Obsidian → "Open folder as vault" → choose the folder $FOLDER

  2. Remove the battery restriction, otherwise Android will run the sync
     very rarely: Settings → Apps → Termux → Battery → Unrestricted.
     Same for Termux:API.

Useful commands:
  obsidian-sync          sync now
  obsidian-sync status   check that everything works
  obsidian-sync log      error and conflict log
EOF

if [ "$(ask "Open Termux settings now? (y/n)" "y")" = "y" ]; then
  am start -a android.settings.APPLICATION_DETAILS_SETTINGS -d package:com.termux >/dev/null 2>&1 || true
fi
