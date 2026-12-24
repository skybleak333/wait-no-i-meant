#!/bin/zsh
# Память, процессор и энергия Meant: в простое, после диктовки и после выгрузки моделей (простой 1 мин).
cd "${0:A:h}/.." || exit 1
log="$HOME/Library/Application Support/Meant/Logs/events.log"
defaults write app.meant.mac hasCompletedOnboarding -bool true
defaults write app.meant.mac afterDictation insert
defaults write app.meant.mac autoDetectMode -bool true
defaults write app.meant.mac idleUnloadMinutes -int 1
pkill -x Meant; sleep 0.5; : > "$log"
dist/Meant.app/Contents/MacOS/Meant >/dev/null 2>&1 &
app=$!
sample() {  # sample <label>
  local server=$(pgrep -x llama-server | head -1)
  echo "== $1"
  for pid in $app $server; do
    ps -o pid=,rss=,comm= -p $pid | awk '{n=split($3,a,"/"); printf "  %-14s %6.0f МБ", a[n], $2/1024}'
    top -l 2 -s 3 -pid $pid -stats pid,cpu,power | awk '/^PID/{n++} n==2 && $1 ~ /^[0-9]+$/ {printf "   CPU %5s%%   energy %s\n", $2, $3}'
  done
}
sleep 5; sample "простой до первой диктовки"
osascript -e 'tell application "TextEdit" to activate' -e 'tell application "TextEdit" to make new document' >/dev/null; sleep 1.2
build/keypress 46 control option; sleep 1
say -v Milena "Поправь опечатку в заголовке страницы контактов."
sleep 0.6; build/keypress 46 control option
for i in {1..60}; do grep -qE "inserted|failed" "$log" && break; sleep 1; done
grep -E "transcribed|rewritten|inserted" "$log"
sleep 10; sample "через 10 с после диктовки (модели в памяти)"
sleep 75; sample "через 85 с простоя (модели должны выгрузиться)"
kill $app; wait $app 2>/dev/null
defaults write app.meant.mac idleUnloadMinutes -int 10
