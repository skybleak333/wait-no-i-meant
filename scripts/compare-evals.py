#!/usr/bin/env python3
"""Сравнить прогоны оценки: compare-evals.py новый=старый [новый=старый ...]"""
import json, statistics as st, sys
def summary(r):
    t = sorted(x['rewriteSeconds'] for x in r)
    return dict(facts=f"{sum(x['keptFacts'] for x in r)}/{sum(x['totalFacts'] for x in r)}", passed=sum(1 for x in r if x['keptFacts'] == x['totalFacts'] and not x['violations'] and x['languageOK'] and x['limitOK']),
                violations=sum(1 for x in r if x['violations']), invented=sum(1 for x in r if x['checkerInvented']), median=round(st.median(t), 1), p90=round(t[int(len(t) * .9) - 1], 1), repeats=sum(1 for x in r if x['attempts'] > 1))
for pair in sys.argv[1:]:
    new, old = pair.split('=')
    n = json.load(open(f'eval/results/{new}.json')); o = {x['id']: x for x in json.load(open(f'eval/results/{old}.json'))}
    print(f'== {new} (было {old})\n  было ', summary([o[x['id']] for x in n if x['id'] in o]), '\n  стало', summary(n))
    for x in n:
        p = o.get(x['id'])
        if x['keptFacts'] < x['totalFacts'] or x['violations'] or x['checkerInvented'] or not x['languageOK'] or not x['limitOK']:
            print('   ', x['id'], (p or {}).get('keptFacts'), '->', x['keptFacts'], '/', x['totalFacts'], x['missedFacts'], x['violations'] or '', x['checkerInvented'] or '', '' if x['languageOK'] else 'ЯЗЫК', '' if x['limitOK'] else 'ЛИМИТ')
