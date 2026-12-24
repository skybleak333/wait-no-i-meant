#!/bin/zsh
# Главный сценарий целиком: голос через микрофон → живой текст → правка → вставка в Claude Code в Терминале.
# e2e-claude-code.sh <папка для снимков> "<фраза>" [goal]. Enter в Claude Code не нажимается.
cd "${0:A:h}/.." || exit 1
out=$1; phrase=$2; goal=$3; mkdir -p "$out"
log="$HOME/Library/Application Support/Meant/Logs/events.log"
front() { osascript -e 'tell application "System Events" to get name of first application process whose frontmost is true'; }
wid=$(osascript -e 'tell application "Terminal" to get id of front window')
osascript -e 'tell application "Terminal" to get name of front window' | grep -q claude || { echo "впереди не Claude Code"; exit 1; }
pkill -x Meant; sleep 0.5; : > "$log"
dist/Meant.app/Contents/MacOS/Meant >/dev/null 2>&1 & app=$!; sleep 3
osascript -e 'tell application "Terminal" to activate'; sleep 0.8
[ "$(front)" = Terminal ] || { echo "впереди $(front)"; kill $app; exit 1; }
tap() { build/keypress 61 option-down; sleep 0.08; build/keypress 61 option-up; }
shot() { read x y w h <<< "$(build/windows $app | awk '$2>500{print $6, $7, $2, $3; exit}')"; [ -n "$x" ] && screencapture -x -R "$x,$((y+h-$2)),$w,$2" "$out/$1.png"; }
tap; sleep 1.2; grep -q "start" "$log" || { echo "запись не началась"; kill $app; exit 1; }
say -v "${VOICE:-Milena}" -r 185 "$phrase" & voice=$!
for i in 1 2 3; do sleep 3; shot live-$i 420; done
wait $voice; sleep 0.8
[ "$(front)" = Terminal ] || { echo "фокус ушёл: $(front)"; kill $app; exit 1; }
tap
for i in {1..80}; do grep -qE "review|failed" "$log" && break; sleep 0.5; done; sleep 0.8; shot review 760
[ "$(front)" = Terminal ] || { echo "фокус ушёл: $(front)"; kill $app; exit 1; }
build/keypress 36 command
for i in {1..20}; do grep -q "inserted" "$log" && break; sleep 0.5; done; sleep 1.2
screencapture -x -o -l "$wid" "$out/pasted.png"
sed -E 's/^[0-9:.]+ //' "$log" | cut -c1-190
ps -o rss= -p $app | awk '{printf "app %.0f MB\n", $1/1024}'
kill $app
