#!/bin/zsh
# Сквозная проверка: горячая клавиша → речь в настоящий микрофон → вставка в TextEdit.
# e2e-dictation.sh <voice> <text-file> [preview-policy]
cd "${0:A:h}/.." || exit 1
voice=$1; text=$(cat "$2"); policy=${3:-insert}
log="$HOME/Library/Application Support/Meant/Logs/events.log"
defaults write app.meant.mac hasCompletedOnboarding -bool true
defaults write app.meant.mac afterDictation "$policy"
pkill -x Meant; sleep 0.5
: > "$log"
dist/Meant.app/Contents/MacOS/Meant >/dev/null 2>&1 &
sleep 3
osascript -e 'tell application "TextEdit" to activate' -e 'tell application "TextEdit" to make new document' >/dev/null
sleep 1.5
build/keypress 46 control option          # ⌃⌥M — начать
sleep 1.0
say -v "$voice" -r 180 "$text"
sleep 0.8
build/keypress 46 control option          # ⌃⌥M — закончить
for i in {1..120}; do grep -qE "inserted|failed|review" "$log" && break; sleep 1; done
sleep 1
echo "----- events"; cat "$log"
echo "----- TextEdit"
osascript -e 'tell application "TextEdit" to get text of document 1'
