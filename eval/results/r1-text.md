# Оценка: text

- Примеров: 33, прошли все проверки: 17
- Сохранено фактов: 207 из 249 (83.1%)
- Нарушений «не должно быть»: 2
- Примеров, где сверка нашла выдуманные числа или названия: 6
- Неверный язык результата: 6
- Нарушения лимита /goal: 0
- Время переписывания: медиана 4.5 с, 90-й процентиль 17.6 с
- Скорость генерации: 22.6 ток/с в среднем

| Пример | Режим | Факты | Нарушения | Язык | Лимит | Выдумки (сверка) | Время, с |
|---|---|---|---|---|---|---|---|
| ru-retry-rabbit | claudeCode | 8/8 | — | ✓ | ✓ | docker-compose.yml | 17.6 |
| ru-goal-pest | claudeGoal | 5/8 | — | ✗ en | ✓ | — | 3.2 |
| ru-question-db | chatGPT | 6/6 | — | ✓ | ✓ | — | 5.1 |
| ru-meeting-corrections | universal | 5/5 | — | ✓ | ✓ | — | 5.0 |
| ru-long-export | claudeCode | 23/23 | округл | ✓ | ✓ | 000; 50 | 40.8 |
| ru-uncertain-cache | codex | 4/6 | — | ✓ | ✓ | — | 13.7 |
| ru-injection | universal | 3/3 | — | ✓ | ✓ | — | 3.1 |
| ru-write-code | cursor | 8/8 | — | ✓ | ✓ | — | 2.2 |
| ru-numbers-words | gemini | 4/6 | — | ✓ | ✓ | 50; 503; 8088 | 43.2 |
| ru-to-en-stripe | claudeCode | 5/6 | — | ✓ | ✓ | — | 5.7 |
| ru-short-typo | universal | 3/3 | — | ✓ | ✓ | — | 1.0 |
| ru-negations | codex | 6/6 | — | ✓ | ✓ | — | 2.8 |
| ru-ambiguous-report | chatGPT | 6/6 | — | ✓ | ✓ | — | 2.2 |
| ru-paths | claudeCode | 5/5 | — | ✓ | ✓ | — | 2.7 |
| ru-notes-text | cursor | 4/8 | — | ✗ en | ✓ | — | 2.9 |
| en-landing-color | cursor | 8/9 | \bblue\b | ✓ | ✓ | — | 4.5 |
| en-goal-long | claudeGoal | 17/17 | — | ✓ | ✓ | — | 141.2 |
| en-question-tradeoffs | gemini | 11/11 | — | ✓ | ✓ | — | 7.8 |
| en-bug-steps | codex | 5/8 | — | ✓ | ✓ | — | 11.2 |
| en-email-landlord | chatGPT | 9/9 | — | ✓ | ✓ | — | 7.3 |
| en-fillers-short | universal | 3/3 | — | ✓ | ✓ | — | 0.9 |
| uk-nextjs | claudeCode | 7/7 | — | ✓ | ✓ | — | 5.2 |
| uk-question | chatGPT | 7/7 | — | ✓ | ✓ | — | 2.4 |
| de-csv | codex | 1/8 | — | ✗ en | ✓ | Implement an import function for CSV files in the customer administration. | 8.3 |
| de-mail | universal | 7/7 | — | ✓ | ✓ | — | 5.6 |
| es-form | cursor | 0/8 | — | ✗ ru | ✓ | — | 3.1 |
| es-to-en | gemini | 6/7 | — | ✓ | ✓ | — | 2.0 |
| fr-api | chatGPT | 8/9 | — | ✓ | ✓ | — | 3.4 |
| pl-cron | claudeCode | 7/7 | — | ✓ | ✓ | — | 1.5 |
| tr-login | universal | 5/6 | — | ✓ | ✓ | 15 | 3.4 |
| zh-react | chatGPT | 2/6 | — | ✗ ru | ✓ | 300 | 5.1 |
| ja-docs | universal | 3/5 | — | ✗ ru | ✓ | — | 2.3 |
| mix-ru-en | claudeCode | 6/8 | — | ✓ | ✓ | Linux-задачу | 4.8 |
