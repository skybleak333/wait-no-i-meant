#!/usr/bin/env python3
"""Показать прогон оценки: show-eval.py <имя> [id ...] — сводка и тексты (без id — только сводка и потери)."""
import json, statistics as st, sys
r = json.load(open(f'eval/results/{sys.argv[1]}.json')); ids = sys.argv[2:]
t = sorted(x['rewriteSeconds'] for x in r); s = [x['tokensPerSecond'] for x in r if x['tokensPerSecond']]
print(f"{sys.argv[1]}: факты {sum(x['keptFacts'] for x in r)}/{sum(x['totalFacts'] for x in r)}, нарушений {sum(1 for x in r if x['violations'])}, выдумок {sum(1 for x in r if x['checkerInvented'])}, "
      f"повторов {sum(1 for x in r if x['attempts'] > 1)}, медиана {st.median(t):.1f} с, макс {t[-1]:.1f} с, {sum(s) / max(1, len(s)):.0f} ток/с, ошибок {sum(1 for x in r if x.get('error'))}")
for x in r:
    bad = x['keptFacts'] < x['totalFacts'] or x['violations'] or x['checkerInvented'] or x.get('error')
    if bad: print('  -', x['id'], f"{x['keptFacts']}/{x['totalFacts']}", x['missedFacts'], x['violations'] or '', x['checkerInvented'] or '', x.get('error') or '')
    if x['id'] in ids or ids == ['all']: print(x['output'], '\n')
