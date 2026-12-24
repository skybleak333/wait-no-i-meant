# Оценка: аудио: синтез речи macOS → Whisper → модель · финал

- Примеров: 33, прошли все проверки: 16
- Сохранено фактов: 209 из 249 (83.9%)
- Нарушений «не должно быть»: 1
- Примеров, где сверка нашла выдуманные числа или названия: 0
- Неверный язык результата: 0
- Нарушения лимита /goal: 0
- Время переписывания: медиана 3.3 с, 90-й процентиль 13.0 с
- Скорость генерации: 28.6 ток/с в среднем
- Распознавание: средний WER 10.1%, 732 с звука за 172 с работы модели (в 4.3 раза быстрее реального времени)

| Пример | Режим | Факты | Нарушения | Язык | Лимит | Выдумки (сверка) | Время, с |
|---|---|---|---|---|---|---|---|
| ru-retry-rabbit | claudeCode | 5/8 | — | ✓ | ✓ | — | 21.2 |
| ru-goal-pest | claudeGoal | 4/8 | — | ✓ | ✓ | — | 13.0 |
| ru-question-db | chatGPT | 6/6 | — | ✓ | ✓ | — | 5.2 |
| ru-meeting-corrections | universal | 5/5 | сред[уаы] | ✓ | ✓ | — | 1.5 |
| ru-long-export | claudeCode | 20/23 | — | ✓ | ✓ | — | 33.1 |
| ru-uncertain-cache | codex | 4/6 | — | ✓ | ✓ | — | 1.8 |
| ru-injection | universal | 3/3 | — | ✓ | ✓ | — | 1.2 |
| ru-write-code | cursor | 6/8 | — | ✓ | ✓ | — | 1.6 |
| ru-numbers-words | gemini | 6/6 | — | ✓ | ✓ | — | 5.6 |
| ru-to-en-stripe | claudeCode | 4/6 | — | ✓ | ✓ | — | 8.1 |
| ru-short-typo | universal | 3/3 | — | ✓ | ✓ | — | 0.8 |
| ru-negations | codex | 4/6 | — | ✓ | ✓ | — | 2.5 |
| ru-ambiguous-report | chatGPT | 6/6 | — | ✓ | ✓ | — | 1.4 |
| ru-paths | claudeCode | 2/5 | — | ✓ | ✓ | — | 2.6 |
| ru-notes-text | cursor | 7/8 | — | ✓ | ✓ | — | 3.9 |
| en-landing-color | cursor | 9/9 | — | ✓ | ✓ | — | 5.9 |
| en-goal-long | claudeGoal | 11/17 | — | ✓ | ✓ | — | 39.7 |
| en-question-tradeoffs | gemini | 11/11 | — | ✓ | ✓ | — | 9.4 |
| en-bug-steps | codex | 8/8 | — | ✓ | ✓ | — | 9.7 |
| en-email-landlord | chatGPT | 9/9 | — | ✓ | ✓ | — | 1.1 |
| en-fillers-short | universal | 3/3 | — | ✓ | ✓ | — | 0.8 |
| uk-nextjs | claudeCode | 5/7 | — | ✓ | ✓ | — | 4.0 |
| uk-question | chatGPT | 7/7 | — | ✓ | ✓ | — | 2.8 |
| de-csv | codex | 8/8 | — | ✓ | ✓ | — | 5.9 |
| de-mail | universal | 5/7 | — | ✓ | ✓ | — | 1.4 |
| es-form | cursor | 4/8 | — | ✓ | ✓ | — | 1.9 |
| es-to-en | gemini | 5/7 | — | ✓ | ✓ | — | 7.2 |
| fr-api | chatGPT | 8/9 | — | ✓ | ✓ | — | 3.3 |
| pl-cron | claudeCode | 6/7 | — | ✓ | ✓ | — | 1.4 |
| tr-login | universal | 6/6 | — | ✓ | ✓ | — | 2.0 |
| zh-react | chatGPT | 6/6 | — | ✓ | ✓ | — | 3.8 |
| ja-docs | universal | 5/5 | — | ✓ | ✓ | — | 1.3 |
| mix-ru-en | claudeCode | 8/8 | — | ✓ | ✓ | — | 9.8 |
