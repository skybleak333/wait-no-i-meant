#!/bin/zsh
# Снимок окон Meant в демо-сцене: shoot.sh <scene> <light|dark> <out-prefix>
# REGION=1 MEANT_BACKDROP=1 — снимок области экрана на нейтральном фоне: видны стекло и свечение.
# TOP=<точек> — отрезать пустой верх прозрачного окна панели.
cd "${0:A:h}/.." || exit 1
scene=$1; look=$2; out=$3
pkill -x Meant 2>/dev/null; sleep 0.5
dist/Meant.app/Contents/MacOS/Meant --demo "$scene" --appearance "$look" >/dev/null 2>&1 &
pid=$!
sleep ${WAIT:-2.5}
n=0
build/windows $pid | while read id w h layer name; do
  [ "$w" -lt 60 ] && continue
  [ "$w" -gt 1000 ] && continue   # фон демо-режима
  n=$((n+1))
  if [ -n "$REGION" ]; then
    read x y <<< "$(build/windows $pid | awk -v id=$id '$1==id {print $6, $7}')"
    screencapture -x -R "$((x-24)),$((y-24+${TOP:-0})),$((w+48)),$((h+${BOTTOM:-48}-${TOP:-0}))" "${out}-${n}.png"
  else
    screencapture -x -o -l "$id" "${out}-${n}.png"
  fi
  echo "${out}-${n}.png ${w}x${h} layer=$layer $name"
done
kill $pid 2>/dev/null; wait $pid 2>/dev/null
