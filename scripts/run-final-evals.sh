#!/bin/zsh
# Финальные прогоны: основной набор (текст), отложенный набор, основной набор через синтез речи.
# Результаты пишутся после каждого примера, прогон можно продолжить флагом --resume.
cd "${0:A:h}/.." || exit 1
C=Packages/MeantKit/.build/release/meant-cli
$C eval eval/cases.json --label "текст · финал" --out eval/results/f1-text.json > eval/results/f1-text.log 2>&1
$C eval eval/holdout.json --label "отложенный набор · после исправлений" --out eval/results/f2-holdout.json > eval/results/f2-holdout.log 2>&1
$C eval eval/cases.json --audio --label "аудио: синтез речи macOS → Whisper → модель · финал" --out eval/results/f3-audio.json > eval/results/f3-audio.log 2>&1
echo finished > eval/results/final2.status
