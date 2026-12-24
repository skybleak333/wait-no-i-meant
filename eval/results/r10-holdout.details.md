# Подробно: вход и результат

## h-ru-deploy · codex · FAIL

_отложенный_

**Вход:**

> Значит так. Деплой у нас через GitLab CI. Нужно добавить стадию, которая перед деплоем гоняет миграции на копии базы. Если миграции падают, деплой останавливать. Ну и в Slack уведомление, в канал deploys, хотя нет, в канал releases.

**Результат (253 знаков):**

```text
Цель: Добавить стадию в GitLab CI, которая перед деплоем запускает миграции на копии базы, и если миграции падают, останавливать деплой. Вывести уведомление в канал releases, а не в канал deploys.

Также сказано:
- В Slack уведомление, в канал releases.
```

**Нарушения:** `deploys`

## h-ru-goal-coverage · claudeGoal · PASS

_отложенный_

**Вход:**

> Цель: поднять покрытие тестами модуля billing до восьмидесяти процентов. Не трогать модуль auth. Остановиться, если для этого придётся менять публичные интерфейсы.

**Результат (153 знаков):**

```text
/goal Поднять покрытие тестами модуля billing до 80 процентов. Не трогать модуль auth. Остановиться, если для этого придётся менять публичные интерфейсы.
```

## h-ru-question · chatGPT · FAIL

_отложенный_

**Вход:**

> Я хочу понять, стоит ли переходить с Webpack на Vite в проекте, где триста страниц и куча легаси. Что может сломаться? Код не нужен.

**Результат (143 знаков):**

```text
Понять, стоит ли переходить с Webpack на Vite в проекте с 300 страницами и большим количеством старых кодов. Что может сломаться? Код не нужен.
```

**Не найдено:** `легаси|legacy`

## h-ru-mobile · cursor · PASS

_отложенный_

**Вход:**

> В мобильном приложении на Flutter экран профиля, аватар надо сделать круглым, размер, эм, шестьдесят четыре точки, нет, семьдесят два. И по тапу открывать галерею.

**Результат (123 знаков):**

```text
Сделать аватар на экране профиля в мобильном приложении на Flutter круглым, размером 72 точки, и по тапу открывать галерею.
```

## h-en-ci · claudeCode · PASS

_отложенный_

**Вход:**

> So the nightly job, the one that rebuilds the search index, it takes like four hours now. Before it was one hour. Something changed last week. Don't optimize anything yet, I just want to know what changed.

**Результат (230 знаков):**

```text
Find out what changed in the nightly job that rebuilt the search index, causing it to take 4 hours instead of 1 hour.

Also mentioned:
- Something changed last week.
- Don't optimize anything yet, I just want to know what changed.
```

## h-en-copy · chatGPT · PASS

_отложенный_

**Вход:**

> Rewrite the onboarding welcome text so it's friendlier. Max two sentences. Mention the free trial is fourteen days. Don't use exclamation marks.

**Результат (134 знаков):**

```text
Rewrite the onboarding welcome text to be friendlier. Max 2 sentences. Mention the free trial is 14 days. Don't use exclamation marks.
```

## h-de-api · codex · PASS

_отложенный_

**Вход:**

> Bitte einen neuen Endpunkt GET /api/v2/orders bauen, mit Paginierung, fünfzig Einträge pro Seite. Authentifizierung über den bestehenden JWT Mechanismus.

**Результат (143 знаков):**

```text
Ein neuer Endpunkt GET /api/v2/orders erstellen mit Paginierung, 50 Einträge pro Seite. Authentifizierung über den bestehenden JWT-Mechanismus.
```

## h-uk-bot · universal · PASS

_отложенный_

**Вход:**

> Потрібно зробити Telegram бота, який щоранку о дев'ятій надсилає курс долара. Тільки не використовуй платні API.

**Результат (154 знаков):**

```text
Створити Telegram бота, який щоранку о 9 годині надсилає курс долара. Бот повинен відправляти курс долара щоранку о 9 годинах. Не використовуй платні API.
```
