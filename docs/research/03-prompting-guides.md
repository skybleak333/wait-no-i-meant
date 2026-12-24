# Официальные рекомендации платформ: как менять формат, не добавляя требований

Дата проверки: 21.12.2026. Цитаты сверены с текстом страниц, скачанных в этот день. Пометки:
**[док]** — официальная документация; **[issue]** — публичный баг-трекер; **[локально]** — проверено на этой машине; **[вывод]** — мой вывод, в источнике так не написано.

## 0. Главное

1. **Исходные допущения устарели.**
   - ChatGPT и Codex: актуальны GPT-6.2 и GPT-6.3, а не GPT-5.x. Документация Codex переехала на `learn.chatgpt.com/docs`.
   - Gemini: актуальна линейка Gemini 4 (Carbon, Neon, Hydrogen, Helium), 3.x частично осталась. `ai.google.dev/gemini-api/docs` перенаправляет на `aistudio.google.com/docs`.
   - **Cursor с 30.11.2026 называется Grok Build.** `cursor.com/docs` перенаправляет на `docs.grok.com/build/agents-window`.
   - Windsurf с июня 2026 называется Devin Desktop (по данным Homebrew).
2. **`/goal` есть в трёх системах:** Claude Code, Codex, Grok Build (в его терминальном интерфейсе). Лимит 4 000 символов документирован у Claude Code и Codex. У Grok Build лимит не найден.
3. **Вставка ломает `/goal` в Claude Code.** Вставка длиннее 800 символов или трёх строк сворачивается в `[Pasted text #N]`, и команда внутри неё не запускается. Баг открыт, последнее подтверждение — 2.1.330 от 21.11.2026. На установленной здесь 2.1.353 не проверял. Обход — в разделе 2.
4. **Свёрнутая вставка помечается для Claude как чужой текст**, а не набранный пользователем. Для приложения, которое вставляет задачу через буфер, это довод держать результат коротким.
5. **Все платформы советуют добавить проверку, критерии или роль.** Нам это нельзя, если пользователь их не назвал. Берём порядок блоков и разметку, содержание не дописываем.
6. **Жёсткого шаблона не требует никто.** OpenAI прямо пишет, что заполнять все пункты не нужно. Пустой блок не выводим.

---

## 1. Claude Code: обычная задача

### (а) Рекомендации

1. Назвать файл, симптом и что значит «исправлено».
   > "If you name the file, describe the symptom, and say what "fixed" looks like up front, you usually save yourself a round of corrections later."

   [Best practices](https://code.claude.com/docs/en/best-practices)
2. Описывать результат, а не шаги.
   > "Describe the outcome, not the steps."

   [Prompt library](https://code.claude.com/docs/en/prompt-library)
3. Указывать файл через `@`: тогда его содержимое попадёт в сообщение. Лимит — 25 000 токенов, текст больше 256 КБ не включается.
   > "Use @ to quickly include files or directories without waiting for Claude to read them."

   [Common workflows](https://code.claude.com/docs/en/common-workflows)
4. Не писать IMPORTANT и капсом.
   > "Current ones follow a plainly worded line, and piling on emphasis mostly makes Claude over-apply the rule."

   [Best practices](https://code.claude.com/docs/en/best-practices)
5. Ключевое слово для глубины одно — `ultrathink`.
   > "Claude Code passes other phrases such as "think", "think hard", and "think more" through as ordinary prompt text"

   [Model config](https://code.claude.com/docs/en/model-config). Чтобы поднять ход до `xhigh`, слово должно стоять вне кавычек и скобок, а сообщение не должно начинаться с `/`.
6. Режим плана — для изменений, которые хочется сначала посмотреть. Включается `Shift+Tab` или `/plan [описание]`.
   > "For changes you want to review first, switch to plan mode."

   [Common workflows](https://code.claude.com/docs/en/common-workflows), [Commands](https://code.claude.com/docs/en/commands)
7. Просьба и поручение для модели — разные вещи.
   > "If you say "can you suggest some changes," Claude will sometimes provide suggestions rather than implementing them"

   [Prompting best practices](https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/claude-prompting-best-practices)
8. XML-теги полезны, когда смешаны инструкции, контекст и данные.
   > "XML tags help Claude parse complex prompts unambiguously, especially when your prompt mixes instructions, context, examples, and variable inputs."

   Там же. Это совет для API. В документации Claude Code примеры написаны обычным текстом.

**Структура и длина.** Обязательной структуры и рекомендованной длины нет. Общая статья говорит, что нумерованный список нужен, когда важен порядок или полнота шагов. Размытый запрос для исследования назван нормальным.

**Вставка текста.**
> "When you paste more than 800 characters or more than three lines into the prompt, Claude Code collapses the input to a placeholder"

> "Claude sees the content behind each `[Pasted text #N]` placeholder marked as text you pasted from somewhere else rather than typed."

[Terminal config](https://code.claude.com/docs/en/terminal-config#paste-large-content). Что эта пометка значит для модели, видно из [руководства по Opus 5.5](https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-opus-5-5): инструкции внутри помеченного блока выполняются только там, где об этом просит сообщение самого пользователя. Насколько это мешает на практике, надо проверить. **[вывод]**

### (б) Что применяем
- Первой строкой результат, затем симптом и контекст, затем ограничения.
- `@путь` — только если пользователь назвал путь или имя файла однозначно. Иначе имя остаётся как сказано.
- Повелительное наклонение, если человек поручал. «Поправь» вместо «ну надо бы, наверное, поправить».
- Нумерация, только если пользователь сам задал порядок.
- Одна мысль — обычный абзац без заголовков.
- Цель по размеру: до 800 символов и до 3 строк, чтобы вставка не сворачивалась. Длиннее — нормально, но с пометкой в интерфейсе приложения.

### (в) Чего нельзя
- «Напиши тест», «прогони линтер», «покажи вывод команд», если этого не было.
- `be ambitious`: это расширяет объём работы.
- `ultrathink` из слов «подумай хорошенько». Вставлять, только если названо само слово.
- Превращать вопрос или «предложи варианты» в «сделай».
- Угаданные пути, имена функций, библиотеки.
- «Без новых зависимостей», «минимальные изменения» и похожие ограничения из примеров документации.

### (г) Шаблон
```text
<Что сделать и какой нужен результат.> <Зачем, если сказано.>
<Симптом или контекст словами пользователя, @файл если назван.>
Ограничения: <названные запреты через точку с запятой>. Готово, когда: <если названо>.
```

### Claude в чате: Claude.app и claude.ai
Официальный совет для чата проще:
> "The best approach is to speak to Claude like you would a coworker or friend - naturally and conversationally."

[Get started with Claude](https://support.claude.com/en/articles/8114491-get-started-with-claude). Применяем шаблон ChatGPT из раздела 3 (г). Если внутри есть большой чужой текст, ставим его первым в тегах, задачу — после него. `@файл` и `/goal` в чате не используем: они описаны для Claude Code.

---

## 2. Claude Code: `/goal`

### (а) Что говорит документация
Источник, если не указано иное: [Keep Claude working toward a goal](https://code.claude.com/docs/en/goal).

1. **Что это.** Условие завершения для текущей сессии.
   > "The `/goal` command sets a completion condition and Claude keeps working toward it without you prompting each step."

   Одна цель на сессию, новая заменяет старую. Ход начинается сразу, само условие и есть задание.
2. **Как оценивается.** После каждого хода условие и разговор уходят малой быстрой модели. Вердиктов три: не выполнено, выполнено, невыполнимо.
   > "It does not call tools, so it can only judge what Claude has already surfaced in the conversation."
3. **Лимит подтверждён.**
   > "The condition can be up to 4,000 characters."

   В установленном Claude Code 2.1.353 есть и сообщение `Goal condition is limited to …` **[локально]**. Как считаются кириллица и эмодзи, не описано, поэтому нужен запас.
4. **Из чего состоит хорошее условие.** Список вводится словами "usually has", то есть это не требование:
   > "One measurable end state: a test result, a build exit code, a file count, an empty queue"

   > "A stated check: how Claude should prove it"

   > "Constraints that matter: anything that must not change on the way there"
5. **Формулировать то, что видно в выводе Claude.**
   > "write the condition as something Claude's own output can demonstrate"
6. **Ограничение длительности** задаётся в самом условии: `or stop after 20 turns`.
7. **Режим разрешений** не меняется. Для работы без присмотра нужен auto mode.
8. **Команда должна стоять первой.**
   > "A command is only recognized at the start of your message."

   [Commands](https://code.claude.com/docs/en/commands). Текст до `/goal` отключает её без предупреждения: [issue 67011](https://github.com/anthropics/claude-code/issues/67011).

**Примеры из документации**
```text
/goal all tests in test/auth pass and the lint step is clean
claude -p "/goal CHANGELOG.md has an entry for every PR merged this week" --permission-mode auto
```
Подходящие задачи: миграция модуля, пока всё не соберётся и тесты не пройдут; реализация по документу до выполнения всех критериев; разбиение большого файла до заданного размера; разбор очереди задач до нуля.

**Многострочный текст.** На странице `/goal` о нём ничего нет. Факты из [issue 85654](https://github.com/anthropics/claude-code/issues/85654), который воспроизвёл участник с правами в репозитории (COLLABORATOR):

| Как введено | Свернулось | `/goal` сработал |
|---|---|---|
| вставка, 2–3 строки, короткая | нет | да |
| вставка, 4 строки | да | **нет** |
| вставка, 3 строки, 910 символов | да | **нет** |
| вставка, одна строка до ~800 символов | нет | да |
| вставка, одна строка от ~806 символов | да | **нет** |
| 4 строки, набранные через `Ctrl+J` | нет | да |
| та же вставка дважды (плейсхолдер раскрывается) | нет | да |

Переносы строк сами по себе допустимы: условие сохраняется целиком. Мешает только сворачивание. Регрессия появилась в 2.1.224 ([issue 86803](https://github.com/anthropics/claude-code/issues/86803)). В `issue 85654` есть подтверждённый на 2.1.306 обход: сначала ввести `/goal ` отдельно, затем вставить условие, затем Enter.

### (б) Что применяем
- Порядок: конечное состояние → проверка → что нельзя менять → лимит. Каждая часть, только если названа.
- Одна строка с точками с запятой, до 800 символов вместе с `/goal `.
- Длиннее 800 символов или больше трёх строк: приложение вводит `/goal ` отдельно и только потом вставляет условие.
- Больше 4 000 символов: не обрезать. Показать, что не помещается, и предложить обычное сообщение.
- Вынести условие в файл здесь хуже, чем в Codex: оценщик файлов не читает. **[вывод]**
- «Сделай так, чтобы тесты проходили» → «тесты проходят». Меняется форма, смысл прежний.

### (в) Чего нельзя
- Придумать проверку: `npm test exits 0`, `git status is clean`, «линтер чистый».
- Добавить лимит ходов или времени.
- Уточнить размытое: «сделай быстрее» не превращается в «меньше 200 мс».
- Добавить «остальные файлы не меняются».
- Выбрать `/goal` молча, когда конечное состояние не названо. В этом случае приложение показывает подсказку «условие завершения не названо» **у себя**, а в текст её не пишет.

### (г) Шаблон
```text
/goal <конечное состояние>; проверка: <как сказал пользователь>; не менять: <названные ограничения>; остановиться: <лимит, если назван>
```
Минимум, если названо только состояние: `/goal <конечное состояние>`.

---

## 3. ChatGPT

Актуальные модели: GPT-6.3 Astra (флагман в API), GPT-6.2 Sol и Astra. Основной источник для приложения — [Prompting](https://learn.chatgpt.com/docs/prompting).

### (а) Рекомендации
1. Четыре части: Goal, Context, Output, Boundaries, но без обязательности.
   > "Use only the parts that help. You don't need to fill in every item or follow a required format."
2. Начинать с результата.
   > "Start with the result, not a detailed list of steps."
3. Коротко — нормально.
   > "A short prompt is often enough."
4. Ограничений немного.
   > "Focus on the one or two boundaries that matter most."
5. Разметка заголовками `# Context`, `# Instructions`, `# Additional info / Constraints`.
   > "This is a minimal recommended structure, not a fixed template."

   [ChatGPT Enterprise guide](https://developers.openai.com/cookbook/examples/chatgpt/chatgpt_prompt_guide/chatgpt_prompt_guide)
6. Markdown для разделов, XML для границ вложенного материала.
   > "XML tags can help delineate where one piece of content (like a supporting document used for reference) begins and ends."

   [Prompt engineering](https://developers.openai.com/api/docs/guides/prompt-engineering). Там же контекст советуют ставить ближе к концу.
7. Для GPT-6.3 — убирать лишние общие указания.
   > "Try removing broad instructions about formatting, coding style, and frontend design one at a time."

   [Using GPT-6.3](https://developers.openai.com/api/docs/guides/latest-model)
8. «Думай пошагово» не нужно.
   > "The models excel at understanding and responding to brief, clear instructions."

   [Reasoning best practices](https://developers.openai.com/api/docs/guides/reasoning-best-practices). Страница написана для o-серии, на GPT-6 переносить осторожно.

### (б) Что применяем
- Результат первой фразой, потом контекст, вид ответа, границы.
- Заголовки Markdown, когда есть хотя бы три разных блока. Иначе один-два абзаца.
- Длинный продиктованный материал отделить тегом или блоком цитаты.
- Аудиторию, тон и длину писать, только если названы.

### (в) Чего нельзя
- Роль («Ты — опытный маркетолог»), хотя Enterprise-гайд её советует.
- Длину, формат таблицы, аудиторию.
- «Проверь перед отправкой», «укажи источники», «не выдумывай факты».
- Примеры ответа.

### (г) Шаблон
```markdown
<Что нужно получить — одно-два предложения.>

**Контекст:** <факты и вводные>
**Вид ответа:** <формат, длина, аудитория — если названы>
**Ограничения:** <что нельзя или что сохранить — если названо>
```

---

## 4. Codex: CLI, приложение ChatGPT, расширение для IDE

### (а) Рекомендации
1. Четыре блока: Goal, Context, Constraints, Done when.
   > "What should be true before the task is complete, such as tests passing, behavior changing, or a bug no longer reproducing?"

   [Codex best practices](https://learn.chatgpt.com/guides/best-practices)
2. Что входит в полезный запрос:
   > "names the behavior you want, points to the relevant code or reproduction steps, preserves important constraints, and says how to verify the change"

   [Prompting](https://learn.chatgpt.com/docs/prompting)
3. В CLI пути указываются явно или через `@` и `/mention`. Расширение само добавляет открытые файлы.
   > "In the CLI, mention paths explicitly, or attach files with `/mention` and `@` path autocomplete."

   Там же.
4. Сложную или неясную задачу начинать с плана: `/plan` или `Shift+Tab`.
   > "If the task is complex, ambiguous, or hard to describe well, ask Codex to plan before it starts coding."

   [Codex best practices](https://learn.chatgpt.com/guides/best-practices)
5. Постоянные правила держать в `AGENTS.md`, а не в каждом запросе.
   > "A short, accurate `AGENTS.md` is more useful than a long file full of vague rules."

   Там же. Подробности: [AGENTS.md](https://learn.chatgpt.com/docs/agent-configuration/agents-md).
6. Для GPT-6.2 писать как коллеге, который знает проект.
   > "Describe what you need the way you'd ask a colleague who knows the project"

   [Prompting GPT-6.2 in Codex](https://learn.chatgpt.com/guides/prompting-gpt-6-2-astra)

**`/goal` в Codex есть.**
- Лимит:
  > "Goal objectives must be non-empty and at most 4,000 characters."

  Для более длинных инструкций документация советует положить детали в файл и сослаться на него. [Команды CLI](https://learn.chatgpt.com/docs/developer-commands?surface=cli)
- Текст цели работает и как запрос, и как критерий:
  > "The goal text becomes both the first prompt and the completion criteria for the task."

  [Long-running work](https://learn.chatgpt.com/docs/long-running-work). Там же три элемента «когда применимо»: Outcome, Constraints, Verification.
- На поддерживаемых моделях `/goal` теперь включает Persistent mode, и отдельной цели уже нет:
  > "On supported models, `/persistent` and `/goal` both turn on Persistent mode."
- Cookbook перечисляет шесть частей сильной цели: результат, способ проверки, ограничения, границы, порядок итераций, условие остановки при блокировке. [Using Goals in Codex](https://developers.openai.com/cookbook/examples/codex/using_goals_in_codex)
- Управление: `/goal`, `/goal edit`, `pause`, `resume`, `clear`.

**Вставка.** В исходниках TUI (ветка `main`) порог сворачивания — 1 000 символов. В приложении большая вставка становится вложением `Pasted text.txt`; ошибку, из-за которой `/goal` её не видел, закрыли 15.11.2026, проверка была на сборке для Windows ([issue 25346](https://github.com/openai/codex/issues/25346)). Поведение свёрнутого `/goal` в TUI на macOS не проверял.

### (б) Что применяем
- Заголовки «Цель / Контекст / Ограничения / Готово, когда». Это прямое соответствие официальной схеме.
- «Готово, когда» выводим, только если условие прозвучало.
- Шаги воспроизведения — нумерованным списком, если они названы по порядку.

### (в) Чего нельзя
- Регрессионный тест, линтер, отчёт о командах: всё это есть в примерах OpenAI, но не в словах пользователя.
- «Не меняй API», «минимальный фикс».
- Порядок итераций и «если заблокирован, сообщи», хотя cookbook их советует.
- Правила для `AGENTS.md`.

### (г) Шаблон
```text
Цель: <что изменить или построить>
Контекст: <файлы, ошибки, вводные — как названы>
Ограничения: <названные>
Готово, когда: <только если названо>
```
Для цели: `/goal <результат>, проверка: <если названа>, сохранить: <если названо>`.

---

## 5. Gemini: приложение и API

Актуальны Gemini 4 Carbon, Neon, Hydrogen и Helium. Раздел с принципами в документации по-прежнему называется «Gemini 3», отдельной страницы промптинга для Gemini 4 не нашёл. Есть [руководство по Carbon](https://aistudio.google.com/learn/gemini-4-carbon-developer-guide).

### (а) Рекомендации
Пункты 1–6: [Prompt design strategies](https://aistudio.google.com/docs/prompting-strategies).

1. Прямо и точно.
   > "State your goal clearly and concisely. Avoid unnecessary or overly persuasive language."
2. Один вид разметки на весь запрос.
   > "XML-style tags (e.g., `<context>`, `<task>`) or Markdown headings are effective. Choose one format and use it consistently within a single prompt."
3. Важные ограничения и формат ответа — в начало.
   > "Place essential behavioral constraints, role definitions (persona), and output format requirements in the System Instruction or at the very beginning"
4. Длинный контекст — сначала, вопрос — в конец.
   > "supply all the context first. Place your specific instructions or questions at the very *end* of the prompt."
5. После большого блока данных — связка, например "Based on the information above...".
6. Примеры советуют включать всегда:
   > "We recommend to always include few-shot examples in your prompts."

   Нам это недоступно, если пользователь примеров не дал.
7. Для приложения и Workspace — обычный язык, конкретика, контекст.
   > "Gemini can follow precise instructions, so avoid using ambiguous language."

   [Tips to write prompts for Gemini](https://support.google.com/a/users/answer/14200040?hl=en). Там же советуют разбивать связанные задачи на отдельные запросы.
8. Для долгих задач на Carbon важны измеримые цели и ключевые этапы, согласованные заранее.
   > "Give the model a way to verify its work"

### (б) Что применяем
- Короткий запрос: задача, затем ограничения, без тегов.
- Структурный: ограничения и формат → контекст → задача в конце.
- Не смешивать XML и Markdown.
- Убирать вежливые вводные и уговоры.

### (в) Чего нельзя
- `<role>`, few-shot-примеры, «Plan / Execute / Validate / Format» из шаблона Google.
- "Remember to think step-by-step", напоминание о годе, требование опираться только на текст.
- Самим делить одну диктовку на несколько запросов. Можно только предложить это в интерфейсе.

### (г) Шаблон
```markdown
# Ограничения и формат
<только названные>
# Контекст
<вводные, данные>
# Задача
<что сделать>
```
Блоки без содержания убрать. Если остался один, убрать и заголовок.

---

## 6. Cursor, теперь Grok Build

Приложение переименовано 30.11.2026, на [changelog Cursor](https://cursor.com/changelog) висит плашка "Cursor is now Grok Build". Правила по-прежнему лежат в `.cursor/rules`, поддерживается `AGENTS.md`.

### (а) Рекомендации
1. `@` — когда файлы известны.
   > "If you're not sure which files matter, skip it—Agent finds relevant files through its own search."

   [Prompting agents](https://docs.grok.com/build/agents-window/agent/prompting)
2. Лучше работает запрос с привязкой к коду: существующие файлы, компоненты, ясный объём.
   > "The agent follows your patterns instead of inventing new ones."

   [Working with agents](https://docs.grok.com/build/agents-window/learn/working-with-agents)
3. Известен файл — отметить, иначе описать словами.
   > "If you know the exact file, tag it. Otherwise, give the agent a general description and let it find the right files."

   Там же.
4. Главная ошибка — слишком большое изменение без плана.
   > "One of the most common mistakes is asking for too large of a change without planning."

   Там же.
5. Конкретность.
   > "Type your request. Be specific about what you want."

   [Agent mode](https://docs.grok.com/build/agents-window/help/ai-features/agent)
6. План — для сложного, для быстрых правок не нужен. `Shift+Tab`. [Plan mode](https://docs.grok.com/build/agents-window/agent/plan-mode)
7. Правила дают постоянный контекст.
   > "When applied, rule contents are included at the start of the model context."

   [Rules](https://docs.grok.com/build/agents-window/rules)
8. `/goal` в терминальном интерфейсе: `/goal [objective]. Keep going until [verifiable end state].`
   > "Say what "done" looks like, so there is something concrete to check the work against."

   [Modes and commands](https://docs.grok.com/build/modes-and-commands). Лимит длины не указан. Для Agents Window `/goal` в документации не нашёл.

`@Files & Folders`, `@Terminals`, `@Chats`, `@Commit`, `@Branch`, `@Browser` официально доступны. Прикрепится ли вставленный текстом `@файл` без выбора из меню, документация не говорит. Нужна проверка.

### (б) Что применяем
- Короткий связный текст: что сделать, где, по какому образцу (если образец назван), что не трогать.
- `@имя` для однозначно названного файла.

### (в) Чего нельзя
- «Следуй паттерну X», если пользователь образец не назвал.
- Сценарий TDD, запуск тестов, проверку типов.
- `@Branch` или `@Terminals` по догадке.

### (г) Шаблон
```text
<Что сделать.> Где: <@файл или место, если названо>.
По образцу: <если назван>.
Не трогать: <если названо>.
```

---

## 7. Общие выводы

| Вопрос | Что говорят источники | Правило приложения |
|---|---|---|
| XML или Markdown | Anthropic: XML для смешанного содержания. OpenAI: сочетание обоих. Google: любой, но один. Grok Build: указаний не нашёл | По умолчанию обычный текст или Markdown. XML — для большого вложенного материала |
| Порядок | Результат вперёд: ChatGPT, Codex, Claude Code. Длинные данные вперёд, вопрос в конце: Anthropic (от 20 тыс. токенов) и Google. OpenAI API ставит контекст ближе к концу | Диктовка короткая, поэтому задача первой. Для Gemini со структурой и для больших вставок задача в конце |
| Длина | Числовой нормы нет. OpenAI: короткого часто хватает | Не раздувать: результат не длиннее очищенной диктовки, не считая заголовков |
| Жёсткие пределы | `/goal`: 4 000 символов (Claude Code, Codex). Сворачивание: 800 символов или 3 строки (Claude Code), 1 000 символов (Codex TUI) | Счётчик в интерфейсе |
| Язык | Только у Anthropic есть данные: у Opus 5.5 13 из 14 неанглийских языков таблицы набирают 98,3–99,3% от английского, йоруба 96,3%. Русского в таблице нет. У OpenAI, Google и Grok совета писать по-английски не нашёл | Не переводить. Код, пути, команды и термины оставлять в оригинале |
| Усиления | Anthropic советует отказаться от капса и IMPORTANT | Не добавлять. Сильный запрет пользователя передать обычными словами: «нельзя», «ни в коем случае» |
| Проверка результата | Советуют все | Только если сказал пользователь |
| Роль | Советуют Anthropic (системный промпт), OpenAI Enterprise, Google | Только если сказал пользователь |

Данные по языкам: [Multilingual support](https://platform.claude.com/docs/en/build-with-claude/multilingual-support). Совет про длинные данные и оценка «до 30 процентов» для вопроса в конце — в [Prompting best practices](https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/claude-prompting-best-practices).

### Правила преобразования для всех платформ **[вывод]**
**Можно:**
- убрать повторы, слова-паразиты и самоисправления (остаётся последняя версия);
- сгруппировать сказанное по блокам и переставить их;
- перевести поручение в повелительное наклонение;
- вынести прозвучавшие запреты в отдельный блок;
- оставить сомнение сомнением: «возможно», «я не уверен».

**Нельзя:**
- писать то, чего нет в диктовке, в том числе «очевидное»;
- заполнять пустой блок;
- превращать пожелание в требование и вопрос в действие;
- заменять размытое слово числом.

**Проверка:** у каждой строки результата должен быть фрагмент диктовки, из которого она взята. Нет фрагмента — строку удалить. О том, чего не хватает, приложение сообщает у себя в интерфейсе, а не в тексте задачи.

---

## 8. Определение активной системы на macOS

### Приложения с ИИ
| Приложение | Bundle ID | Откуда |
|---|---|---|
| ChatGPT.app (чат, Work и Codex) | `com.openai.codex` | локально, 26.1212.42035 |
| ChatGPT Classic | `com.openai.chat` | Homebrew |
| Codex.app (отдельное, устарело) | `com.openai.codex` | Homebrew |
| ChatGPT Atlas (устарел) | `com.openai.atlas` | Homebrew |
| Claude.app (чат, Cowork, Code) | `com.anthropic.claudefordesktop` | локально, 18.35363.2 |
| Gemini.app | `com.google.GeminiMacOS` | локально, 1.153.4.1690 |
| Grok Build.app (бывший Cursor) | `com.todesktop.230313mzl4w4u92` | Homebrew, пути очистки |
| Devin.app (бывший Windsurf) | `com.exafunction.windsurf` | Homebrew |
| Google Antigravity / Antigravity IDE | `com.google.antigravity` / `com.google.antigravity-ide` | Homebrew |
| Perplexity.app | `ai.perplexity.macv3` | Homebrew |

**Ловушки**
- `com.openai.codex` — это весь ChatGPT, а не только Codex. По bundle ID режимы не различить.
- `com.macpaw.site.Gemini*` — чистильщик дубликатов MacPaw, к Google отношения не имеет.
- У Grok Build имя приложения новое, а идентификатор по Homebrew прежний. Официального подтверждения нет, приложения на машине нет.
- Microsoft Copilot: в Homebrew встречается `com.microsoft.m365copilot`, как основной ID не подтверждён. Нативные DeepSeek и Grok для Mac в Homebrew не нашёл.

### Терминалы
| Приложение | Bundle ID | Откуда |
|---|---|---|
| Terminal | `com.apple.Terminal` | локально |
| Ghostty | `com.mitchellh.ghostty` | локально, 1.3.1 |
| iTerm2 | `com.googlecode.iterm2` | Homebrew |
| Warp | `dev.warp.Warp-Stable` | Homebrew, исходники |
| WezTerm | `com.github.wez.wezterm` | исходники |
| Alacritty | `org.alacritty` | исходники |
| kitty | `net.kovidgoyal.kitty` | исходники |

### Редакторы
| Приложение | Bundle ID | Откуда |
|---|---|---|
| VS Code / Insiders | `com.microsoft.VSCode` / `com.microsoft.VSCodeInsiders` | Homebrew |
| VSCodium | `com.vscodium` | Homebrew |
| Zed / Preview | `dev.zed.Zed` / `dev.zed.Zed-Preview` | исходники |
| JetBrains | `com.jetbrains.intellij`, `.PhpStorm`, `.WebStorm`, `.pycharm`, `.goland`, `.CLion`, `.rider`, `.rubymine`, `.rustrover`, `.datagrip` | Homebrew |
| Android Studio | `com.google.android.studio` | Homebrew |
| Xcode | `com.apple.dt.Xcode` | локально |

Для JetBrains удобнее префикс `com.jetbrains.` без учёта регистра, но исключить `com.jetbrains.toolbox`.

### Браузеры
| Браузер | Bundle ID | Откуда |
|---|---|---|
| Safari | `com.apple.Safari` | локально |
| Chrome | `com.google.Chrome` | локально |
| Яндекс Браузер | `ru.yandex.desktop.yandex-browser` | локально |
| Arc | `company.thebrowser.Browser` | Homebrew |
| Dia | `company.thebrowser.dia` | Homebrew |
| Firefox | `org.mozilla.firefox` | Homebrew |
| Zen | `app.zen-browser.zen` | Homebrew |
| Edge | `com.microsoft.edgemac` | Homebrew |
| Brave | `com.brave.Browser` | Homebrew |
| Opera | `com.operasoftware.Opera` | Homebrew |
| Vivaldi | `com.vivaldi.Vivaldi` | Homebrew |
| Orion | `com.kagi.kagimacOS` | Homebrew |
| Comet | `ai.perplexity.comet` | Homebrew |

### Домены
Сравнивать хост целиком, поддомен `www.` отбрасывать.

| Хост | Система | Замечание |
|---|---|---|
| `claude.ai` | Claude, чат | путь `/code` — Claude Code в браузере |
| `chatgpt.com` | ChatGPT | путь `/codex` — Codex; `chat.openai.com` перенаправляет сюда |
| `gemini.google.com` | Gemini | |
| `aistudio.google.com` | Gemini, AI Studio | путь `/docs` — документация, а не чат |
| `cursor.com` | Grok Build | агент живёт на `/agents`, остальное — сайт |
| `perplexity.ai` | Perplexity | перенаправляет на `www.perplexity.ai` |
| `copilot.microsoft.com`, `copilot.com` | Copilot | первый перенаправляет на второй |
| `chat.deepseek.com` | DeepSeek | сервер ответил 403 на автоматический запрос, адрес не сверен |
| `grok.com` | Grok, чат | путь `/product/build` — сайт продукта |

### Как определять
1. **Приложение:** bundle ID активного приложения (`NSWorkspace.frontmostApplication`). Разрешения не нужны.
2. **Браузер:** адрес вкладки через AppleScript. У Chrome и Яндекс Браузера в словаре есть `active tab` и `URL` **[локально]**. Нужно разрешение «Автоматизация». Для Firefox понадобится Accessibility, способ не проверял. Адрес использовать только локально и не сохранять.
3. **Терминал:**
   - Terminal.app отдаёт у вкладки `tty` и `processes` **[локально]**, это самый надёжный случай.
   - Ghostty 1.3.1 отдаёт заголовок и рабочую папку, но не `tty` и не PID **[локально]**. Вариант: сопоставить рабочую папку с папкой процесса `claude`, `codex` или `grok`. При двух сессиях в одной папке спросить пользователя.
   - Claude Code виден в списке процессов как `claude` с номером терминала **[локально]**. ChatGPT.app держит собственные процессы `codex` без терминала, их надо исключить.
   - Заголовок окна ненадёжен: Claude Code меняет его по теме разговора, и это можно отключить.
4. **Редактор:** bundle ID не говорит, где курсор — в коде, в панели агента или во встроенном терминале. Нужен ручной выбор с запоминанием по приложению.
5. **ChatGPT.app и Claude.app:** вкладку по bundle ID не узнать. Предлагаю запоминать последний выбор. Определение через Accessibility не проверял.
6. **Ручной выбор** всегда важнее автоопределения.

### Передача текста без вставки
Обе ссылки открывают новую сессию, в текущую текст не попадёт. Отправку подтверждает пользователь.
- Claude Code: `claude-cli://open?q=<текст>&cwd=<папка>`, до 5 000 символов, переносы как `%0A`. [Deep links](https://code.claude.com/docs/en/deep-links)
- Codex в ChatGPT.app: `codex://new?prompt=<текст>&path=<папка>`. [Команды приложения](https://learn.chatgpt.com/docs/reference/commands)

Сработает ли `/goal` в начале такого текста, документация не говорит.

---

## 9. Чего не нашёл и что проверить руками

**Не нашёл**
- Официального описания многострочного `/goal` в Claude Code.
- Лимита `/goal` в Grok Build.
- Отдельного руководства по промптам для Gemini 4 и для приложения Gemini на Mac. Есть только советы Workspace и руководство по Carbon.
- Рекомендаций о языке запроса у OpenAI, Google и Grok Build. Данных Anthropic по русскому.
- Порога, при котором ChatGPT.app превращает вставку во вложение.

**Проверить на этой машине**
1. Claude Code 2.1.353 в Ghostty: одна вставка `/goal` на 4 строки. Если баг жив, проверить ввод `/goal ` с последующей вставкой.
2. Снимает ли двойная вставка пометку «вставлено» у обычного сообщения.
3. Многострочную вставку в Ghostty 1.3.1. В апреле был отчёт, что строки отправлялись по одной ([issue 54700](https://github.com/anthropics/claude-code/issues/54700)). Он закрыт за неактивностью, исправление не подтверждено.
4. Вставленный `@файл` в Claude Code, Codex и Grok Build: прикрепляется ли файл без выбора из меню.
5. Свёрнутый `/goal` в Codex TUI на macOS.
