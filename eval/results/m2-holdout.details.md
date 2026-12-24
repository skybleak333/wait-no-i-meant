# Подробно: вход и результат

## h-ru-deploy · codex · FAIL

_отложенный_

**Вход:**

> Значит так. Деплой у нас через GitLab CI. Нужно добавить стадию, которая перед деплоем гоняет миграции на копии базы. Если миграции падают, деплой останавливать. Ну и в Slack уведомление, в канал deploys, хотя нет, в канал releases.

**Результат (379 знаков):**

```text
Цель: Добавить стадию в GitLab CI перед деплоем, которая запускает миграции на копии базы данных.
- Стадия должна гонять миграции на копии базы перед деплоем.
- Если миграции падают, деплой должен останавливаться.
- В канал releases в Slack нужно отправить уведомление.

Контекст:
- Деплой сейчас происходит через GitLab CI.

Ограничения:
- Канал deploys в Slack не использовать.
```

**Нарушения:** `deploys`

## h-ru-goal-coverage · claudeGoal · PASS

_отложенный_

**Вход:**

> Цель: поднять покрытие тестами модуля billing до восьмидесяти процентов. Не трогать модуль auth. Остановиться, если для этого придётся менять публичные интерфейсы.

**Результат (231 знаков):**

```text
/goal Поднять покрытие тестами модуля billing до 80 процентов. Цель: достичь 80% покрытия тестами для модуля billing. Ограничения: не трогать модуль auth; Остановиться, если для достижения цели придётся менять публичные интерфейсы.
```

## h-ru-question · chatGPT · PASS

_отложенный_

**Вход:**

> Я хочу понять, стоит ли переходить с Webpack на Vite в проекте, где триста страниц и куча легаси. Что может сломаться? Код не нужен.

**Результат (259 знаков):**

```text
Объясни, стоит ли переходить с Webpack на Vite в проекте с 300 страницами и большим количеством legacy-кода.

**Контекст**
- В проекте 300 страниц и много legacy-кода.

**Требования**
- Укажи, что может сломаться при переходе.

**Ограничения**
- Код не нужен.
```

## h-ru-mobile · cursor · FAIL

_отложенный_

**Вход:**

> В мобильном приложении на Flutter экран профиля, аватар надо сделать круглым, размер, эм, шестьдесят четыре точки, нет, семьдесят два. И по тапу открывать галерею.

**Результат (190 знаков):**

```text
В мобильном приложении на Flutter на экране профиля сделать аватар круглым. Размер аватара — 72 точки. При тапе аватар должен открывать галерею.
Ограничения: не использовать размер 64 точки.
```

**Нарушения:** `64|шестьдесят четыре`

## h-en-ci · claudeCode · FAIL

_отложенный_

**Вход:**

> So the nightly job, the one that rebuilds the search index, it takes like four hours now. Before it was one hour. Something changed last week. Don't optimize anything yet, I just want to know what changed.

**Результат (169 знаков):**

```text
Identify what caused the nightly search index rebuild job to take 4 hours instead of the previous 1 hour.
The duration increased last week. Do not optimize anything yet.
```

**Не найдено:** `what changed`

## h-en-copy · chatGPT · PASS

_отложенный_

**Вход:**

> Rewrite the onboarding welcome text so it's friendlier. Max two sentences. Mention the free trial is fourteen days. Don't use exclamation marks.

**Результат (139 знаков):**

```text
Rewrite the onboarding welcome text to be friendlier, max 2 sentences, mention the free trial is 14 days, and do not use exclamation marks.
```

## h-de-api · codex · PASS

_отложенный_

**Вход:**

> Bitte einen neuen Endpunkt GET /api/v2/orders bauen, mit Paginierung, fünfzig Einträge pro Seite. Authentifizierung über den bestehenden JWT Mechanismus.

**Результат (215 знаков):**

```text
Ziel: Bauen Sie einen neuen Endpunkt GET /api/v2/orders.

Kontext:
- Der Endpunkt muss Paginierung unterstützen mit 50 Einträgen pro Seite.
- Die Authentifizierung muss über den bestehenden JWT-Mechanismus erfolgen.
```

## h-uk-bot · universal · PASS

_отложенный_

**Вход:**

> Потрібно зробити Telegram бота, який щоранку о дев'ятій надсилає курс долара. Тільки не використовуй платні API.

**Результат (205 знаков):**

```text
Створіть Telegram-бота, який щоранку о 9 надсилає курс долара.

Контекст:
- Бот має надсилати інформацію щоранку о 9.

Вимоги:
- Курс долара має бути актуальним.

Обмеження:
- Не використовуйте платні API.
```
