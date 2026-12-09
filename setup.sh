#!/data/data/com.termux/files/usr/bin/bash
# Налаштування автоматичної синхронізації Obsidian на Android через Git і Termux.
# https://github.com/oleksiisedun/android-obsidian-sync
#
# Запуск у Termux:
#   curl -fsSLO https://raw.githubusercontent.com/oleksiisedun/android-obsidian-sync/main/setup.sh && bash setup.sh
#
# Скрипт можна запускати повторно: зроблені кроки він пропускає.

set -e
RAW="https://raw.githubusercontent.com/oleksiisedun/android-obsidian-sync/main"

if [ ! -d /data/data/com.termux/files/usr ]; then
  echo "Цей скрипт призначений для Termux на Android."; exit 1
fi

step()  { printf '\n\e[1;34m==> %s\e[0m\n' "$1"; }
ok()    { printf '\e[32m✓\e[0m %s\n' "$1"; }
die()   { printf '\e[31m✗ %s\e[0m\n' "$1"; exit 1; }
ask()   { local a; read -r -p "$1${2:+ [$2]}: " a < /dev/tty; echo "${a:-$2}"; }
pause() { read -r -p "${1:-Натисніть Enter, щоб продовжити...}" _ < /dev/tty; }

# ------------------------------------------------------------------ 1. пакети
step "1/7 Встановлюю пакети (це може зайняти кілька хвилин)"
pkg update -y >/dev/null 2>&1 || true
apt-get -y -o Dpkg::Options::=--force-confold full-upgrade >/dev/null
apt-get -y -o Dpkg::Options::=--force-confold install git openssh termux-api curl >/dev/null
ok "git, openssh, termux-api встановлено"

if ! timeout 20 termux-job-scheduler -p >/dev/null 2>&1; then
  die "Застосунок Termux:API не відповідає. Встановіть його з F-Droid (з того самого джерела, що й Termux), відкрийте один раз і запустіть setup.sh знову."
fi
ok "Termux:API працює"

# ------------------------------------------------------------------ 2. пам'ять
step "2/7 Доступ до пам'яті телефону"
if [ ! -d "$HOME/storage/shared" ] || ! ls "$HOME/storage/shared" >/dev/null 2>&1; then
  echo "Зараз Android запитає дозвіл на доступ до файлів — дозвольте."
  termux-setup-storage
  for _ in $(seq 60); do ls "$HOME/storage/shared" >/dev/null 2>&1 && break; sleep 1; done
  ls "$HOME/storage/shared" >/dev/null 2>&1 || die "Немає доступу до пам'яті. Дозвольте його й запустіть setup.sh знову."
fi
ok "Доступ до пам'яті є"

# ------------------------------------------------------------------ 3. параметри
step "3/7 Параметри"
echo "Адреса репозиторію з вашими нотатками, наприклад git@github.com:user/notes.git"
REPO_URL=$(ask "Адреса репозиторію")
[ -n "$REPO_URL" ] || die "Адресу не вказано."
# https://host/user/repo(.git) → git@host:user/repo.git
if [[ "$REPO_URL" =~ ^https?://([^/]+)/(.+)$ ]]; then
  REPO_URL="git@${BASH_REMATCH[1]}:${BASH_REMATCH[2]%.git}.git"
  echo "Використаю SSH-адресу: $REPO_URL"
fi
[[ "$REPO_URL" =~ ^[^@]+@([^:]+): ]] || die "Не розпізнаю адресу. Потрібна SSH-адреса виду git@github.com:user/notes.git"
GIT_HOST="${BASH_REMATCH[1]}"

REPO_NAME=$(basename "$REPO_URL" .git)
FOLDER=$(ask "Тека для сховища у пам'яті телефону" "Documents/$REPO_NAME")
VAULT="/storage/emulated/0/${FOLDER#/}"

if [ -z "$(git config --global user.name || true)" ]; then
  git config --global user.name "$(ask "Ім'я для комітів" "Android")"
fi
if [ -z "$(git config --global user.email || true)" ]; then
  git config --global user.email "$(ask "Пошта для комітів" "android@localhost")"
fi
# файли в пам'яті телефону належать іншому користувачу Android — дозволяємо Git із ними працювати
git config --global --get-all safe.directory | grep -qx '\*' || git config --global --add safe.directory '*'
ok "Параметри збережено"

# ------------------------------------------------------------------ 4. SSH-ключ
step "4/7 SSH-ключ для доступу до репозиторію"
KEY="$HOME/.ssh/id_ed25519"
if [ ! -f "$KEY" ]; then
  mkdir -p "$HOME/.ssh"
  ssh-keygen -q -t ed25519 -N "" -C "obsidian-android" -f "$KEY"
  ok "Ключ створено"
fi

ssh_works() {
  ssh -o BatchMode=yes -o StrictHostKeyChecking=accept-new -o ConnectTimeout=20 -T "git@$GIT_HOST" 2>&1 \
    | grep -qiE "successfully authenticated|welcome to|logged in as|You've successfully"
}

until ssh_works; do
  echo
  echo "Додайте цей публічний ключ на $GIT_HOST:"
  echo
  cat "$KEY.pub"
  termux-clipboard-set < "$KEY.pub" 2>/dev/null && echo && echo "(ключ уже скопійовано в буфер обміну)"
  echo
  echo "GitHub: репозиторій → Settings → Deploy keys → Add deploy key → обов'язково «Allow write access»."
  echo "GitLab: репозиторій → Settings → Repository → Deploy keys → «Grant write permissions»."
  pause "Коли додасте ключ, натисніть Enter..."
done
ok "Доступ до $GIT_HOST працює"

# ------------------------------------------------------------------ 5. репозиторій
step "5/7 Сховище"
if [ -d "$VAULT/.git" ]; then
  ok "Репозиторій уже є: $VAULT"
elif [ -d "$VAULT" ] && [ -n "$(ls -A "$VAULT" 2>/dev/null)" ]; then
  die "Тека $VAULT уже існує і не порожня. Перейменуйте її або виберіть іншу теку й запустіть setup.sh знову."
else
  mkdir -p "$VAULT"
  GIT_SSH_COMMAND="ssh -o BatchMode=yes" git clone -q "$REPO_URL" "$VAULT"
  ok "Склоновано в $VAULT"
fi
git -C "$VAULT" config core.fileMode false   # пам'ять Android не зберігає права файлів

# службові файли Obsidian, які змінюються постійно, і кошик — не синхронізуємо
GI="$VAULT/.gitignore"
for line in ".obsidian/workspace.json" ".obsidian/workspace-mobile.json" ".trash/"; do
  grep -qxF "$line" "$GI" 2>/dev/null || echo "$line" >> "$GI"
done
ok ".gitignore налаштовано"

# ------------------------------------------------------------------ 6. obsidian-sync
step "6/7 Встановлюю obsidian-sync"
curl -fsSL "$RAW/obsidian-sync" -o "$PREFIX/bin/obsidian-sync"
# Планувальник Android запускає скрипт напряму, без підміни шляхів, яку робить термінал Termux,
# а /usr/bin/env на Android немає — тому прописуємо повний шлях до bash
sed -i "1s|.*|#!$PREFIX/bin/bash|" "$PREFIX/bin/obsidian-sync"
chmod +x "$PREFIX/bin/obsidian-sync"
mkdir -p "$HOME/.config/obsidian-sync"
echo "$VAULT" > "$HOME/.config/obsidian-sync/vault"
ok "Команда obsidian-sync готова"

echo "Перша синхронізація..."
obsidian-sync || die "Перша синхронізація не вдалася. Подробиці: obsidian-sync log"

# ------------------------------------------------------------------ 7. планувальник
step "7/7 Автозапуск"
obsidian-sync schedule

cat <<EOF

$(printf '\e[1;32m')Готово!$(printf '\e[0m')

Залишилося два кроки поза Termux:

  1. Obsidian → «Open folder as vault» → виберіть теку $FOLDER

  2. Зніміть обмеження батареї, інакше Android запускатиме синхронізацію
     дуже рідко: Налаштування → Застосунки → Termux → Батарея → «Без обмежень».
     Те саме — для Termux:API.

Корисні команди:
  obsidian-sync          синхронізувати зараз
  obsidian-sync status   перевірити, чи все працює
  obsidian-sync log      журнал помилок і конфліктів
EOF

if [ "$(ask "Відкрити налаштування Termux зараз? (т/н)" "т")" = "т" ]; then
  am start -a android.settings.APPLICATION_DETAILS_SETTINGS -d package:com.termux >/dev/null 2>&1 || true
fi
