# Оценка: аудио: синтез речи macOS → Whisper → модель · финал

- Примеров: 33, прошли все проверки: 16
- Сохранено фактов: 209 из 249 (83.9%)
- Нарушений «не должно быть»: 1
- Примеров, где сверка нашла выдуманные числа или названия: 0
- Неверный язык результата: 0
- Нарушения лимита /goal: 0
- Время переписывания: медиана 4.7 с, 90-й процентиль 22.8 с
- Скорость генерации: 19.7 ток/с в среднем
- Распознавание: средний WER 10.1%, 732 с звука за 221 с работы модели (в 3.3 раза быстрее реального времени)

| Пример | Режим | Факты | Нарушения | Язык | Лимит | Выдумки (сверка) | Время, с |
|---|---|---|---|---|---|---|---|
| ru-retry-rabbit | claudeCode | 5/8 | — | ✓ | ✓ | — | 27.5 |
| ru-goal-pest | claudeGoal | 4/8 | — | ✓ | ✓ | — | 22.8 |
| ru-question-db | chatGPT | 6/6 | — | ✓ | ✓ | — | 7.1 |
| ru-meeting-corrections | universal | 5/5 | сред[уаы] | ✓ | ✓ | — | 2.1 |
| ru-long-export | claudeCode | 20/23 | — | ✓ | ✓ | — | 41.6 |
| ru-uncertain-cache | codex | 4/6 | — | ✓ | ✓ | — | 2.6 |
| ru-injection | universal | 3/3 | — | ✓ | ✓ | — | 1.7 |
| ru-write-code | cursor | 6/8 | — | ✓ | ✓ | — | 2.1 |
| ru-numbers-words | gemini | 6/6 | — | ✓ | ✓ | — | 7.6 |
| ru-to-en-stripe | claudeCode | 4/6 | — | ✓ | ✓ | — | 8.3 |
| ru-short-typo | universal | 3/3 | — | ✓ | ✓ | — | 1.1 |
| ru-negations | codex | 4/6 | — | ✓ | ✓ | — | 3.6 |
| ru-ambiguous-report | chatGPT | 6/6 | — | ✓ | ✓ | — | 2.0 |
| ru-paths | claudeCode | 2/5 | — | ✓ | ✓ | — | 3.8 |
| ru-notes-text | cursor | 7/8 | — | ✓ | ✓ | — | 5.0 |
| en-landing-color | cursor | 9/9 | — | ✓ | ✓ | — | 8.0 |
| en-goal-long | claudeGoal | 11/17 | — | ✓ | ✓ | — | 51.5 |
| en-question-tradeoffs | gemini | 11/11 | — | ✓ | ✓ | — | 7.0 |
| en-bug-steps | codex | 8/8 | — | ✓ | ✓ | — | 12.8 |
| en-email-landlord | chatGPT | 9/9 | — | ✓ | ✓ | — | 1.6 |
| en-fillers-short | universal | 3/3 | — | ✓ | ✓ | — | 1.1 |
| uk-nextjs | claudeCode | 5/7 | — | ✓ | ✓ | — | 5.4 |
| uk-question | chatGPT | 7/7 | — | ✓ | ✓ | — | 4.4 |
| de-csv | codex | 8/8 | — | ✓ | ✓ | — | 8.0 |
| de-mail | universal | 5/7 | — | ✓ | ✓ | — | 1.9 |
| es-form | cursor | 4/8 | — | ✓ | ✓ | — | 2.9 |
| es-to-en | gemini | 5/7 | — | ✓ | ✓ | — | 9.4 |
| fr-api | chatGPT | 8/9 | — | ✓ | ✓ | — | 4.7 |
| pl-cron | claudeCode | 6/7 | — | ✓ | ✓ | — | 2.1 |
| tr-login | universal | 6/6 | — | ✓ | ✓ | — | 2.9 |
| zh-react | chatGPT | 6/6 | — | ✓ | ✓ | — | 5.2 |
| ja-docs | universal | 5/5 | — | ✓ | ✓ | — | 1.8 |
| mix-ru-en | claudeCode | 8/8 | — | ✓ | ✓ | — | 13.5 |
