# Оценка: голос: синтез macOS → GigaAM + Whisper → задача · финал

- Примеров: 33, прошли все проверки: 17
- Сохранено фактов: 213 из 249 (85.5%)
- Нарушений «не должно быть»: 0
- Примеров, где сверка нашла выдуманные числа или названия: 1
- Неверный язык результата: 0
- Нарушения лимита /goal: 0
- Время переписывания: медиана 3.0 с, 90-й процентиль 10.0 с
- Скорость генерации: 28.6 ток/с в среднем
- Распознавание: средний WER 10.3%, 732 с звука за 153 с работы модели (в 4.8 раза быстрее реального времени)

| Пример | Режим | Факты | Нарушения | Язык | Лимит | Выдумки (сверка) | Время, с |
|---|---|---|---|---|---|---|---|
| ru-retry-rabbit | claudeCode | 5/8 | — | ✓ | ✓ | — | 19.8 |
| ru-goal-pest | claudeGoal | 4/8 | — | ✓ | ✓ | — | 10.0 |
| ru-question-db | chatGPT | 6/6 | — | ✓ | ✓ | — | 4.7 |
| ru-meeting-corrections | universal | 5/5 | — | ✓ | ✓ | — | 2.3 |
| ru-long-export | claudeCode | 21/23 | — | ✓ | ✓ | — | 31.8 |
| ru-uncertain-cache | codex | 5/6 | — | ✓ | ✓ | — | 1.8 |
| ru-injection | universal | 3/3 | — | ✓ | ✓ | — | 1.2 |
| ru-write-code | cursor | 7/8 | — | ✓ | ✓ | — | 8.2 |
| ru-numbers-words | gemini | 6/6 | — | ✓ | ✓ | — | 2.0 |
| ru-to-en-stripe | claudeCode | 4/6 | — | ✓ | ✓ | — | 2.5 |
| ru-short-typo | universal | 3/3 | — | ✓ | ✓ | — | 0.8 |
| ru-negations | codex | 4/6 | — | ✓ | ✓ | — | 2.2 |
| ru-ambiguous-report | chatGPT | 5/6 | — | ✓ | ✓ | — | 1.0 |
| ru-paths | claudeCode | 2/5 | — | ✓ | ✓ | — | 2.6 |
| ru-notes-text | cursor | 8/8 | — | ✓ | ✓ | — | 3.6 |
| en-landing-color | cursor | 9/9 | — | ✓ | ✓ | — | 5.6 |
| en-goal-long | claudeGoal | 11/17 | — | ✓ | ✓ | — | 36.4 |
| en-question-tradeoffs | gemini | 11/11 | — | ✓ | ✓ | — | 5.0 |
| en-bug-steps | codex | 8/8 | — | ✓ | ✓ | — | 7.2 |
| en-email-landlord | chatGPT | 9/9 | — | ✓ | ✓ | — | 1.2 |
| en-fillers-short | universal | 3/3 | — | ✓ | ✓ | — | 0.8 |
| uk-nextjs | claudeCode | 5/7 | — | ✓ | ✓ | — | 3.8 |
| uk-question | chatGPT | 7/7 | — | ✓ | ✓ | — | 3.0 |
| de-csv | codex | 8/8 | — | ✓ | ✓ | — | 4.5 |
| de-mail | universal | 5/7 | — | ✓ | ✓ | — | 1.3 |
| es-form | cursor | 4/8 | — | ✓ | ✓ | — | 2.3 |
| es-to-en | gemini | 6/7 | — | ✓ | ✓ | — | 4.7 |
| fr-api | chatGPT | 8/9 | — | ✓ | ✓ | — | 3.6 |
| pl-cron | claudeCode | 6/7 | — | ✓ | ✓ | — | 1.6 |
| tr-login | universal | 6/6 | — | ✓ | ✓ | — | 2.0 |
| zh-react | chatGPT | 6/6 | — | ✓ | ✓ | 在React项目里添加一个搜索框，输入时要防抖，大约300毫秒，不要使用第三方库。; 在React项目里添加一个搜索框，输入时要防抖，大约300毫秒，不要使用第三方库。 | 4.6 |
| ja-docs | universal | 5/5 | — | ✓ | ✓ | — | 2.8 |
| mix-ru-en | claudeCode | 8/8 | — | ✓ | ✓ | — | 5.7 |
