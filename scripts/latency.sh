#!/bin/zsh
# Задержка от остановки записи до вставки: несколько диктовок подряд в одном запуске приложения.
cd "${0:A:h}/.." || exit 1
log="$HOME/Library/Application Support/Meant/Logs/events.log"
defaults write app.meant.mac hasCompletedOnboarding -bool true
defaults write app.meant.mac afterDictation insert
pkill -x Meant; sleep 0.5; : > "$log"
dist/Meant.app/Contents/MacOS/Meant >/dev/null 2>&1 &
app=$!; sleep 3
phrases=("Поправь опечатку в заголовке страницы контактов." "Добавь в форму регистрации проверку, что пароль не короче восьми символов, и не трогай кнопку." "Объясни разницу между REST и GraphQL для небольшого мобильного приложения, без кода.")
for i in 1 2 3; do
  osascript -e 'tell application "TextEdit" to activate' -e 'tell application "TextEdit" to make new document' >/dev/null; sleep 1.2
  build/keypress 46 control option; sleep 1
  say -v Milena "${phrases[$i]}"
  sleep 0.6; build/keypress 46 control option
  for j in {1..60}; do [ $(grep -c "inserted\|failed" "$log") -ge $i ] && break; sleep 1; done
  sleep 2
done
grep -E "transcribed|rewritten|inserted" "$log" | sed -E 's/^[0-9:.]+ //' | cut -c1-110
uptime
kill $app; wait $app 2>/dev/null
