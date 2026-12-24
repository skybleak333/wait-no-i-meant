#!/usr/bin/env python3
"""Сравнение моделей вслепую: blind-compare.py cases.json out.md key.json прогон1 прогон2 [прогон3]
Тексты перемешаны и подписаны буквами; какая буква чья — в key.json, смотреть после оценки."""
import json, random, sys
cases, out, key, runs = json.load(open(sys.argv[1])), sys.argv[2], sys.argv[3], sys.argv[4:]
data = {r: {x['id']: x['output'] for x in json.load(open(f'eval/results/{r}.json'))} for r in runs}
rng, legend, text = random.SystemRandom(), {}, []
for c in cases:
    order = runs[:]; rng.shuffle(order)
    legend[c['id']] = dict(zip('ABCDE', order))
    text.append(f"## {c['id']} [{c['mode']}]\n\nРЕЧЬ: {c['input']}\n")
    text += [f"--- {letter}\n{data[r].get(c['id'], '(нет)')}\n" for letter, r in legend[c['id']].items()]
open(out, 'w').write('\n'.join(text)); json.dump(legend, open(key, 'w'), indent=1)
print('готово', out)
