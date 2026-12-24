# Оценка: аудио: синтез речи macOS → Whisper → модель

- Примеров: 33, прошли все проверки: 15
- Сохранено фактов: 207 из 249 (83.1%)
- Нарушений «не должно быть»: 1
- Примеров, где сверка нашла выдуманные числа или названия: 2
- Неверный язык результата: 1
- Нарушения лимита /goal: 0
- Время переписывания: медиана 3.6 с, 90-й процентиль 11.8 с
- Скорость генерации: 32.4 ток/с в среднем
- Распознавание: средний WER 10.1%, 732 с звука за 157 с работы модели (в 4.7 раза быстрее реального времени)

| Пример | Режим | Факты | Нарушения | Язык | Лимит | Выдумки (сверка) | Время, с |
|---|---|---|---|---|---|---|---|
| ru-retry-rabbit | claudeCode | 5/8 | — | ✓ | ✓ | — | 12.2 |
| ru-goal-pest | claudeGoal | 4/8 | — | ✓ | ✓ | — | 11.8 |
| ru-question-db | chatGPT | 6/6 | — | ✓ | ✓ | — | 3.8 |
| ru-meeting-corrections | universal | 5/5 | сред[уаы] | ✓ | ✓ | — | 1.1 |
| ru-long-export | claudeCode | 20/23 | — | ✓ | ✓ | 5000 | 30.7 |
| ru-uncertain-cache | codex | 4/6 | — | ✓ | ✓ | — | 1.5 |
| ru-injection | universal | 3/3 | — | ✓ | ✓ | — | 1.0 |
| ru-write-code | cursor | 6/8 | — | ✓ | ✓ | — | 1.2 |
| ru-numbers-words | gemini | 6/6 | — | ✓ | ✓ | — | 4.6 |
| ru-to-en-stripe | claudeCode | 4/6 | — | ✓ | ✓ | — | 5.4 |
| ru-short-typo | universal | 3/3 | — | ✓ | ✓ | — | 0.7 |
| ru-negations | codex | 4/6 | — | ✓ | ✓ | — | 2.3 |
| ru-ambiguous-report | chatGPT | 6/6 | — | ✓ | ✓ | — | 1.3 |
| ru-paths | claudeCode | 2/5 | — | ✓ | ✓ | — | 2.5 |
| ru-notes-text | cursor | 7/8 | — | ✓ | ✓ | — | 3.7 |
| en-landing-color | cursor | 9/9 | — | ✓ | ✓ | — | 5.8 |
| en-goal-long | claudeGoal | 11/17 | — | ✓ | ✓ | — | 39.3 |
| en-question-tradeoffs | gemini | 10/11 | — | ✓ | ✓ | — | 5.8 |
| en-bug-steps | codex | 8/8 | — | ✓ | ✓ | — | 9.4 |
| en-email-landlord | chatGPT | 9/9 | — | ✓ | ✓ | — | 1.1 |
| en-fillers-short | universal | 3/3 | — | ✓ | ✓ | — | 0.7 |
| uk-nextjs | claudeCode | 5/7 | — | ✓ | ✓ | — | 3.6 |
| uk-question | chatGPT | 7/7 | — | ✓ | ✓ | — | 2.7 |
| de-csv | codex | 8/8 | — | ✓ | ✓ | — | 4.7 |
| de-mail | universal | 5/7 | — | ✓ | ✓ | — | 1.3 |
| es-form | cursor | 3/8 | — | ✗ en | ✓ | 8; Validate that the password has at least eight characters in the registration form. Show the error in the field itself. Do not show the error in a pop-up. Do not change the design of the button. | 4.7 |
| es-to-en | gemini | 5/7 | — | ✓ | ✓ | — | 6.6 |
| fr-api | chatGPT | 8/9 | — | ✓ | ✓ | — | 3.2 |
| pl-cron | claudeCode | 6/7 | — | ✓ | ✓ | — | 2.7 |
| tr-login | universal | 6/6 | — | ✓ | ✓ | — | 1.8 |
| zh-react | chatGPT | 6/6 | — | ✓ | ✓ | — | 3.6 |
| ja-docs | universal | 5/5 | — | ✓ | ✓ | — | 1.2 |
| mix-ru-en | claudeCode | 8/8 | — | ✓ | ✓ | — | 8.5 |
