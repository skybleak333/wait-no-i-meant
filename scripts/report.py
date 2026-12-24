#!/usr/bin/env python3
"""Собирает сводку прогонов оценки в Markdown: python3 scripts/report.py run1.json [run2.json …]"""
import json, sys, statistics

def summary(path):
    rows = json.load(open(path))
    ok = lambda r: r.get('error') is None and r['keptFacts'] == r['totalFacts'] and not r['violations'] and r['languageOK'] and r['limitOK']
    facts = sum(r['keptFacts'] for r in rows); total = sum(r['totalFacts'] for r in rows)
    times = sorted(r['rewriteSeconds'] for r in rows if r.get('error') is None)
    langs = sorted({r['lang'] for r in rows}); modes = sorted({r['mode'] for r in rows})
    wers = [r['asrWordErrorRate'] for r in rows if r.get('asrWordErrorRate') is not None]
    return dict(path=path, n=len(rows), passed=sum(ok(r) for r in rows), facts=facts, total=total,
                violations=sum(len(r['violations']) for r in rows),
                invented=sum(1 for r in rows if r['checkerInvented']),
                wrong_lang=sum(1 for r in rows if not r['languageOK']),
                limit=sum(1 for r in rows if not r['limitOK']),
                median=statistics.median(times) if times else 0,
                p90=times[min(len(times)-1, int(len(times)*0.9))] if times else 0,
                wer=statistics.mean(wers) if wers else None, langs=langs, modes=modes,
                errors=sum(1 for r in rows if r.get('error')))

for path in sys.argv[1:]:
    s = summary(path)
    print(f"### {path}\n")
    print(f"| Показатель | Значение |\n|---|---|")
    print(f"| Примеров | {s['n']} ({len(s['langs'])} языков: {', '.join(s['langs'])}; режимы: {', '.join(s['modes'])}) |")
    print(f"| Прошли все проверки | {s['passed']} из {s['n']} |")
    print(f"| Сохранено фактов | {s['facts']} из {s['total']} ({100*s['facts']/max(1,s['total']):.1f}%) |")
    print(f"| Нарушения «этого не должно быть» | {s['violations']} |")
    print(f"| Примеры с выдуманными числами или названиями (сверка) | {s['invented']} |")
    print(f"| Неверный язык результата | {s['wrong_lang']} |")
    print(f"| Нарушения лимита /goal | {s['limit']} |")
    print(f"| Ошибки выполнения | {s['errors']} |")
    print(f"| Время переписывания, медиана / 90-й процентиль | {s['median']:.1f} с / {s['p90']:.1f} с |")
    if s['wer'] is not None: print(f"| Средний WER распознавания | {100*s['wer']:.1f}% |")
    print()
