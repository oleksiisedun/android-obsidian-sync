# android-obsidian-sync

Автоматична синхронізація сховища Obsidian на Android через Git: без плагінів Obsidian і без платних сервісів. Синхронізацію раз на 15 хвилин запускає планувальник Android через Termux, тож вона працює, навіть коли Termux закритий.

## Встановлення

1. З **F-Droid** встановіть **Termux** і **Termux:API**, з Google Play — **Obsidian**.
2. У Termux виконайте:

   ```bash
   curl -fsSLO https://raw.githubusercontent.com/oleksiisedun/android-obsidian-sync/main/setup.sh && bash setup.sh
   ```

3. В Obsidian відкрийте створену теку як сховище.
4. Налаштування Android → Застосунки → Termux і Termux:API → Батарея → «Без обмежень».

Покрокова інструкція: <!-- посилання на статтю -->

## Команди

| Команда | Що робить |
| --- | --- |
| `obsidian-sync` | Синхронізувати зараз |
| `obsidian-sync status` | Перевірити, чи все працює |
| `obsidian-sync log` | Журнал помилок і конфліктів |
| `obsidian-sync schedule 30` | Змінити інтервал (не менше 15 хв) |

## Конфлікти

Зміни в різних місцях однієї нотатки Git зливає сам. Якщо ті самі рядки змінено на двох пристроях, нотатка комітиться з маркерами `<<<<<<<` `=======` `>>>>>>>`, а для картинок і PDF ваша версія зберігається поруч як `файл.conflict-дата`. Дані не губляться.

## На комп'ютері (Linux, macOS)

```bash
curl -fsSL https://raw.githubusercontent.com/oleksiisedun/android-obsidian-sync/main/obsidian-sync -o ~/.local/bin/obsidian-sync
chmod +x ~/.local/bin/obsidian-sync
mkdir -p ~/.config/obsidian-sync && echo "$HOME/Notes" > ~/.config/obsidian-sync/vault
( crontab -l 2>/dev/null; echo "*/10 * * * * $HOME/.local/bin/obsidian-sync" ) | crontab -
```
