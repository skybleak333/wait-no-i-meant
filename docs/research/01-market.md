# Рынок «голос → промпт»: конкуренты, жалобы, свободное место

Дата среза: 21.12.2026. Звёзды, лицензии и релизы сняты через `gh api` в этот день. Цены взяты со страниц продуктов, если не указано другое.

**Как читать.** Ни одно приложение я не ставил и не замерял: всё ниже либо со страниц вендоров, либо из issue и отзывов. Пометки:

- **[В]** — утверждение самого вендора;
- **[К]** — источник продаёт конкурирующий продукт, относиться осторожно;
- **«не нашёл»** — искал и не нашёл, это не значит «нет».

Reddit напрямую не читался (блокирует автоматический доступ), использован пересказ с подсчётом. Страница Wispr Flow на Trustpilot не открылась.

---

## 1. Главное

1. **Категория уже занята.** За 2026 год появилось больше десяти продуктов с тем же обещанием «наговори хаотично, получи промпт». Два из них почти совпадают с нашей идеей: [Promty](https://promty.ai/) (полностью локально, Qwen через MLX, бесплатная бета) и лабораторная функция [Hex «Rewrite as a prompt»](https://github.com/anomalyco/hex/pull/3149) (11 тыс. звёзд, MIT, бесплатно, на устройстве). «Локально» и «голос в промпт» сами по себе уже не отличие.
2. **Русский с английскими терминами не закрыт.** Ни одна найденная локальная модель очистки не поддерживает русский полноценно (таблица в разделе 5). У Apple Intelligence русского в списке языков нет, а на нём держатся промпт-режимы Hex и Akova.
3. **Главный дефект категории — модель отвечает на диктовку, а не переписывает её.** Нашёл его в OpenWhispr, VoiceInk, TypeWhisper, Hex, superwhisper и OpenLess. Запрет в системном промпте не помогает: у OpenWhispr он был прописан прямо и подробно, модель его нарушила.
4. **Часть прямых конкурентов выдумывает требования прямо в рекламных примерах** (Lemon, Promptly, Wisspa, раздел 3). Это противоположность нашему главному требованию и самое понятное отличие.
5. **Сильное возражение против продукта:** опытные пользователи говорят, что Claude и так понимает сырой поток речи ([HN](https://news.ycombinator.com/item?id=50049609), [HN](https://news.ycombinator.com/item?id=50056198)). Отсюда жёсткое следствие: постановка, которая потеряла деталь, хуже сырой расшифровки. Ценность появляется только при доказуемой полноте.
6. **Официальные улучшатели промптов закрылись в 2026:** Anthropic (17.08) и OpenAI (30.11), по сторонним данным и PromptPerfect (01.09).

---

## 2. Коммерческие продукты диктовки

| Продукт | ASR | LLM-обработка | Офлайн | Русский / смешанная речь | Режимы под приложения | Цена | Скорость и лимиты |
|---|---|---|---|---|---|---|---|
| [Wispr Flow](https://wisprflow.ai/pricing) | своя Canto-2, облако | облако: Auto Cleanup (None/Light/Medium), Transforms, в том числе **Prompt Engineer** | нет | русский назван среди сильных; [смешанная речь «less reliable»](https://docs.wisprflow.ai/articles/4048537120-what-to-expect-from-flow-accuracy-and-known-limitations) | да, стили; тегирование файлов в Cursor/Windsurf | $0 (2 000 слов/нед. [К]); $15/мес или $12 при оплате за год | до [20 мин](https://wisprflow.ai/whats-new) на диктовку; Transforms до [3 000 слов](https://docs.wisprflow.ai/articles/8068950331-how-to-use-transforms-beta) |
| [superwhisper](https://superwhisper.com/docs/billing/plans.md) | Whisper, Parakeet, Cohere локально; S1-Voice, Nova и др. в облаке | локальная [S1-mini](https://huggingface.co/superwhisper/s1-mini) (только английский) или облако; свои промпты | да | 100+ языков, зависит от модели | да, режимы и [Super](https://superwhisper.com/docs/modes/super.md) с контекстом экрана | $0 (локальный Whisper, без AI); $8.49/мес, $84.99/год, $249.99 навсегда | длинные диктовки вставляются 10–20 с, по [отзыву с Reddit](https://metawhisp.com/blog/best-mac-dictation-app-reddit/) [К] |
| [Aqua Voice](https://aquavoice.com/pricing) | своя Avalon 1.5, облако | облако, Custom Instructions | не нашёл | не нашёл | Deep Context | $0 (2 000 слов всего); $12/мес или $10 за год; Max $24/$19 | «230 wpm» [В]; задержку не нашёл |
| [Willow](https://willowvoice.com/pricing) | Frontier Mini/Pro, облако | облако, Scribe | [офлайн-режим заявлен](https://willowvoice.com/) | 100+ языков [В] | подстройка стиля | $0; $15/мес или $12 за год | «от 200 мс» [В] |
| [Monologue](https://www.monologue.to/pricing) | облако и локальная модель | облако, режимы с инструкциями | да, основной язык | до трёх выбранных языков, переключение на ходу [В] | да, есть Coding | $0 (1 000 слов всего); $15/мес, $144/год | не нашёл |
| [Typeless](https://www.typeless.com/pricing) | облако | облако, всегда переписывает | нет | 100+ [В]; есть [жалоба на путаницу славянских языков](https://www.trustpilot.com/review/typeless.com) | тон под приложение | $0 с лимитом; $30/мес или $12 за год; Ultra $200/мес | [9 минут](https://roarvoice.app/compare/superwhisper-vs-wispr-flow-vs-typeless) на диктовку [К] |
| [Spokenly](https://spokenly.app/pricing) | Whisper, Parakeet локально; облако по ключам или Pro | локальная [Cleanup 1](https://spokenly.app/docs/local-model-cleanup), Apple Intelligence, облако | да | русский в списке очистки, «quality is lower» | да, режимы, Agent Mode | $0 без лимитов; Local+ $39 разово; Pro $12/мес за год | очистка: 0,2 с на 1–2 фразы, **5–15 с на несколько сотен слов**; ~600 МБ памяти [В] |
| [VoiceInk](https://tryvoiceink.com/pricing) | Whisper, Parakeet, Cohere, GigaAM Multilingual локально; облако | локальная [Refine Mini](https://huggingface.co/beingpax/VoiceInk-Refine-Mini) (EN/FR/DE/ES/PL), Ollama, облако | да | ASR — да, очистка — нет | да, Modes | $25/39/49 разово; код открыт (GPLv3) | Refine Mini 445 МБ, нужно 8 ГБ памяти |
| [MacWhisper](https://goodsnooze.gumroad.com/l/macwhisper) | Whisper, Parakeet, Qwen | свои промпты, локально или облако | да | 100+ | не главное: упор на файлы | €69 разово | «до ~30× реального времени» [В] |
| [Fluent](https://fluentmac.app/buy) | Nemotron, Parakeet, Apple Speech локально | локальная полировка с пресетами, любые LLM | да | 40+ | действия и пресеты | $49 разово | не нашёл |
| [Диктовка Apple](https://support.apple.com/guide/mac-help/use-dictation-mh40584/mac) | на устройстве | macOS 27: улучшение текста, [только английский, M3+ и 12 ГБ](https://www.apple.com/macos/feature-availability/) | да | русский есть, [автопунктуации для русского нет](https://www.apple.com/macos/feature-availability/) | нет | бесплатно | без лимита длины; стоп после 30 с тишины |

### Встроенный голос в AI-инструментах

Никто из них не превращает речь в постановку задачи, это диктовка в поле ввода.

- **[Claude Code `/voice`](https://code.claude.com/docs/en/voice-dictation).** Аудио уходит на серверы Anthropic. Нужна учётная запись Claude.ai, по SSH не работает. 20 языков, русский есть, но язык задаётся один. Стоп после 60 с тишины или 10 минут. Подсказками служат имя проекта и ветка.
- **[ChatGPT / Codex desktop](https://help.openai.com/en/articles/12168547-voice-dictation-faq).** Облако, аудио хранится вместе с чатом. Есть глобальные хоткеи и словарь. В терминальном Codex диктовку [убрали](https://www.infina.so/hands-free-codex) [К].
- **Cursor.** Голосовой ввод в чате агента, расшифровка целиком после записи. Где обрабатывается звук, [в документации не сказано](https://www.crodo.ai/blog/voice-coding-mac) [К].
- **[OpenAI Skydive](https://openai.com/index/meet-skydive/)** (14.12.2026). Управление компьютером голосом для Pro и Business Premium. Это соседняя категория, но она забирает внимание: вместо «сформулировать задачу» — «сразу делать».

### Независимый замер качества

[Voice Arena Dictation Bench](https://voicearena.com/dictation-bench): доля диктовок, которые можно отправить без правок. Только американский английский, 757 клипов, судят пять LLM.

| Инструмент | Без правок, % |
|---|---|
| Speechify | 85,5 |
| Wispr Flow | 83,5 |
| superwhisper (S2) | 81,2 |
| Aqua | 80,7 |
| Willow | 76,8 |
| Spokenly | 74,0 |
| Monologue, ChatGPT | 64,5 |
| Cursor | 54,8 |
| FluidVoice | 49,1 |
| Apple | 34,6 |

Даже у лидера правки требует каждая седьмая диктовка. Русского и смешанной речи в замере нет, аналога для русского не нашёл.

---

## 3. Прямые конкуренты: «голос → промпт»

| Продукт | Где работает | Чем переписывает | Русский | Цена | Что важно |
|---|---|---|---|---|---|
| [Promty](https://promty.ai/) | macOS 14+, Apple silicon | **локально**, Qwen через MLX, размер по памяти Mac | не нашёл | бесплатная бета | Ближайший аналог. Упор на сжатие («~60% меньше токенов»). Сам предупреждает: «It is a small local model, so read the result before you send it». Версия из App Store не вставляет, а кладёт в буфер |
| [Hex, Labs › Rewrite as a prompt](https://github.com/anomalyco/hex/pull/3149) | macOS (сам Hex — ещё Windows и Linux) | **на устройстве**, Apple Intelligence | языка нет в списке Apple Intelligence | бесплатно, MIT | Добавлено 30.11.2026, выключено по умолчанию. Цель → ограничения → «готово, когда» → открытые вопросы. Есть проверка чисел, отрицаний, путей, кода |
| [Akova](https://akova.app/) | macOS 14+, Apple silicon | **локально**: Apple Intelligence (macOS 26) или Ollama | есть в списке распознавания; про Prompt mode не сказано | €49 разово (акция €10) | WhisperKit, просмотр перед вставкой, отмена голосом, скрытие личных данных |
| [OpenLess](https://github.com/Open-Less/openless) | macOS, Windows, Linux, мобильные | 20+ LLM, в основном облако, можно локальные | не нашёл | бесплатно, AGPL-3.0 | Специально для длинных промптов, запись до часа, скриншоты вставляются в нужное место текста. Монолог 1,6 мин: распознавание 206 мс, DeepSeek 2,9 с [В] |
| [Wispr Prompt Engineer](https://docs.wisprflow.ai/articles/8068950331-how-to-use-transforms-beta) | Mac, Windows | облако | через общий движок | в составе Flow | Отдельное действие (⌥2) или автоматически после каждой диктовки |
| [Lemon](https://www.heylemon.ai/) | Mac, Windows | облако | не нашёл | от $199/год ([стороннее](https://rightaichoice.com/tools/lemon)) | Аудио и скриншоты [хранятся и могут идти на обучение](https://www.heylemon.ai/privacy-policy), отказ не действует задним числом |
| [Cue](https://www.cuespeech.com/) | macOS 26+ | облако по своему ключу | не нашёл | $29 разово | Пять вариантов на выбор, первый — исходная расшифровка. В терминал печатает нажатиями |
| [Promptly](https://aakashdhar.me/promptly/) | Mac | облако (через Claude Code или ключ) | 90+ языков распознавания | бесплатно | Девять форматов |
| [Wisspa](https://www.wisspa.app/) | Mac | облако (Groq + Anthropic по ключам) | не нашёл | бесплатно | Разный формат под Claude, ChatGPT, Cursor |
| [Murmur](https://github.com/mouadja02/murmur) | Win, macOS, Linux | локально через Ollama и др. | не нашёл | MIT, 4 звезды | Обещает «without adding anything you didn't say» |
| [AirTypes](https://airtypes.com/blog/voice-to-ai-prompt) | macOS, Linux | облако | не нашёл | $5 за 600 минут | **Предохранитель:** если рерайт потерял число или сильно изменил длину, вставляется исходный текст |

Ещё встретились [vPrompt](https://github.com/EmergentExit/vPrompt) (Windows), [Jompter](https://jompter.com/features/voice-to-prompt), [VybeScript](https://vybescript.app/dictation-for-developers), [inlaut](https://inlaut.de/en/dictate-prompts) (только EN/DE).

### Конкуренты выдумывают в собственных примерах

- **Lemon.** Сказано: «три варианта, что может пойти не так с каждым и как проверить». Получилось: «Act as a SaaS pricing strategist… per-seat, usage-based, and a hybrid… two metrics to watch in the first 30 days». Роль, названия вариантов, метрики и срок никто не называл.
- **Promptly.** В промпте про дашборд появились «No email addresses end up in the database», «a failed sync retries on the next run» и предположение о токене Zendesk в переменной окружения. В речи этого не было.
- **Wisspa.** «fix the bug in this function» → «Preserve signature, explain reasoning».

### Инструменты улучшения промптов

- **Anthropic prompt improver:** Workbench и API `improve_prompt` [отключены 17.08.2026](https://platform.claude.com/docs/en/release-notes/overview).
- **OpenAI prompt optimizer:** [закрыт 30.11.2026](https://developers.openai.com/api/docs/guides/prompt-optimizer).
- **PromptPerfect:** по [стороннему источнику](https://thinkhard.si/guides/prompt-tools-closed-2026/) недоступен с 01.09.2026; первичного уведомления не нашёл, [дату оспаривают](https://www.bespokeprompting.com/prompt-tooling-deprecations).
- **Живой и популярный:** [linshenkx/prompt-optimizer](https://github.com/linshenkx/prompt-optimizer), 43 947 звёзд. Работает с текстом, голоса нет.

Смысл этих инструментов был «дополнить и усилить промпт». Наша задача обратная: ничего не добавлять. Сравнивать себя с ними в продвижении не стоит.

---

## 4. Open source

| Проект | Звёзды | Лицензия | Стек | Последний релиз | Заметка |
|---|---:|---|---|---|---|
| [whisper.cpp](https://github.com/ggml-org/whisper.cpp) | 56 314 | MIT | C++ | v1.9.6, 23.11.2026 | движок |
| [Handy](https://github.com/cjpais/Handy) | 43 374 | MIT | Rust, Tauri | v0.10.3, 07.12.2026 | лидер; есть GigaAM и Breeze; LLM-обработка по желанию |
| [OpenWhispr](https://github.com/OpenWhispr/openwhispr) | 13 872 | MIT | JS, Electron | v1.12.7, 14.12.2026 | локально и облако |
| [FluidVoice](https://github.com/altic-dev/FluidVoice) | 13 712 | GPL-3.0 | Swift | v1.6.15, 16.12.2026 | свои модели речи и очистки |
| [Hex](https://github.com/anomalyco/hex) | 11 346 | MIT | Rust | v3.9.1, 19.12.2026 | новый Hex от anomalyco; старый [kitlangton/Hex](https://github.com/kitlangton/Hex) (2 886) в архиве |
| [VoiceInk](https://github.com/Beingpax/VoiceInk) | 7 429 | GPLv3 | Swift | v2.30, 08.12.2026 | |
| [argmax-oss-swift](https://github.com/argmaxinc/argmax-oss-swift) (WhisperKit) | 6 495 | MIT | Swift | v1.2.0, 18.12.2026 | движок, macOS 14+ |
| [Epicenter](https://github.com/EpicenterHQ/epicenter) (Whispering) | 4 861 | AGPL-3.0 | TypeScript | v7.11.0, 27.12.2025 | репозиторий сменил фокус, релизов год нет |
| [OpenLess](https://github.com/Open-Less/openless) | 4 334 | AGPL-3.0 | Rust, Tauri | v2.0.4, 02.12.2026 | длинные промпты |
| [FluidAudio](https://github.com/FluidInference/FluidAudio) | 3 441 | Apache-2.0 | Swift, CoreML | v0.18.8, 20.12.2026 | движок; упоминаний GigaAM в README нет |
| [Ghost Pepper](https://github.com/matthartman/ghost-pepper) | 3 240 | не определена | Swift | v2.4.4, 27.07.2026 | |
| [FreeFlow](https://github.com/zachlatta/freeflow) | 3 234 | MIT | Swift | v1.4.0, 17.12.2026 | по умолчанию Groq (облако) |
| [OpenSuperWhisper](https://github.com/Starmel/OpenSuperWhisper) | 3 203 | MIT | Swift | 0.1.0, 03.03.2026 | |
| [transcribe.cpp](https://github.com/handy-computer/transcribe.cpp) | 2 332 | MIT | C++ | v0.6.0, 07.12.2026 | движок Handy и Hex: Whisper, Parakeet, GigaAM |
| [TypeWhisper](https://github.com/TypeWhisper/typewhisper-mac) | 1 997 | GPL-3.0 | Swift | v1.8.3, 12.11.2026 | |
| [Amical](https://github.com/amicalhq/amical) | 1 744 | MIT | TypeScript | v1.14.2, 11.12.2026 | |
| [Murmure](https://github.com/Kieirra/murmure) | 1 190 | AGPL-3.0 | Rust | 2.1.0, 07.12.2026 | локально, с LLM |
| [BetterWispr](https://github.com/opennookorg/betterwispr) | 573 | Apache-2.0 | Swift | v0.1.6, 13.11.2026 | |

**Русскоязычные форки:** [klava-nevinovata](https://ailibri.com/blog/golosovoj-vvod-na-mac) (Handy с настройками под русский), [Tolkovo](https://habr.com/ru/articles/1099226/) (GigaAM v3 и словарь на 191 замену), [VoiceSwitch](https://habr.com/ru/articles/1064046/) (четыре движка и Qwen3-4B для правки). Все маленькие, постановку задачи не делает ни один.

**Насыщенность.** На HN и в тематических сообществах новые диктовалки встречают усталостью: «This is almost literally the MOST saturated Mac app in existence» ([HN](https://news.ycombinator.com/item?id=49516777)). Выходить с позицией «ещё одна локальная диктовка» нельзя.

**Лицензии.** Код VoiceInk, FluidVoice и TypeWhisper под GPL: заимствование обяжет открыть наш код под GPL. Handy, Hex, WhisperKit, transcribe.cpp (MIT) и FluidAudio (Apache-2.0) такого требования не ставят.

---

## 5. Русский и смешанная речь

### Локальные модели очистки

| Модель | Основа | Языки | Русский |
|---|---|---|---|
| [superwhisper S1-mini](https://huggingface.co/superwhisper/s1-mini) | Qwen3-0.6B | английский | нет |
| [VoiceInk Refine Mini](https://huggingface.co/beingpax/VoiceInk-Refine-Mini) | Qwen3.5-0.8B | EN, FR, DE, ES, PL | нет |
| [FluidVoice Splash 1.1](https://github.com/altic-dev/fluidvoice/blob/84c0629068235cf3424e381bdb484ac099e2350b/Sources/Fluid/UI/AISettings/PrivateAIModelPresentation.swift) | не нашёл | EN, DE, ES, FR, PT | нет |
| [Spokenly Cleanup 1](https://spokenly.app/docs/local-model-cleanup) | не нашёл | EN; ещё DE, ES, FR, ZH, RU, JA | есть, «quality is lower» |
| [Apple Intelligence](https://support.apple.com/guide/mac-help/use-dictation-mh40584/mac) | модель Apple | 16 языков | нет в списке |

Все они чистят текст, но не собирают постановку задачи.

### Распознавание

- **[Бенчмарк 23 моделей на русской IT-диктовке](https://habr.com/ru/articles/1066528/)** (август 2026, два голоса, RTX 5070 Ti). Лучшая открытая — Breeze-ASR-25 (90,7 из 100), вторая — Whisper Turbo с промптом (89,6), она в 2,5 раза быстрее. Без промпта Turbo падает до 83,5 и почти не ставит знаки. У Whisper large-v3 без настроек до ~20% прогонов на длинном аудио срываются в петли или чужой язык.
- **GigaAM v3** точен на чистом русском, но английские слова пишет кириллицей ([Habr](https://habr.com/ru/articles/1099226/)).
- **[GigaAM-v4](https://huggingface.co/ai-sage/GigaAM-v4)** вышла позже бенчмарка: русский + английский, 238 млн параметров, есть потоковый режим. На наборе IT-терминов у авторов WER 5,07 против 9,63 у Whisper large-v3 и 15,27 у v3 [В]. Набор синтетический, независимой проверки не нашёл. GGUF Q8 весит [243 МБ](https://github.com/anomalyco/hex/issues/2989). Для Swift готового CoreML-пакета не нашёл; путь — transcribe.cpp.
- **Скорость на Mac:** GigaAM v3 на M2 8 ГБ — 1,1 с на полторы минуты речи, 2,7 с на три минуты, 360 МБ памяти ([замер автора Tolkovo](https://habr.com/ru/articles/1099226/)). Правка Qwen3-4B — 4,2–4,8 с на сообщение ([VoiceSwitch](https://habr.com/ru/articles/1064046/)).

### Свидетельства спроса

- [hex#4230](https://github.com/anomalyco/hex/issues/4230) (20.12.2026): разработчик собрал 116 замен и облачный DeepSeek, чтобы Hex справлялся с русско-английской речью: «JitHug» вместо GitHub, «Жит» вместо git, «спринг бут», «ребаланс».
- [hex#4002](https://github.com/anomalyco/hex/issues/4002): нужна фраза «Проверь pull request на GitHub и используй ConcurrentHashMap» с идентификаторами на латинице.
- Те же просьбы: [hex#1448](https://github.com/anomalyco/hex/issues/1448), [hex#3607](https://github.com/anomalyco/hex/issues/3607), [FluidVoice#885](https://github.com/altic-dev/FluidVoice/issues/885).

---

## 6. Жалобы пользователей

### 6.1. LLM отвечает, а не переписывает

- **[OpenWhispr#833](https://github.com/OpenWhispr/openwhispr/issues/833).** Диктовка «Why should I use a Qwen3.5 model instead of a Gemma model?» превратилась в ответ на 762 символа с выдуманными фактами. Системный промпт на 3 013 символов прямо это запрещал. Модель Qwen3.5-4B Q4; Gemma 3 4B и Gemma 4 E4B на тех же фразах справились.
- **[OpenWhispr#688](https://github.com/OpenWhispr/openwhispr/issues/688).** То же с Qwen3 32B и моделями OpenAI: размер не спасает.
- **[OpenWhispr#282](https://github.com/OpenWhispr/openwhispr/issues/282).** При диктовке для Claude Code и Cursor «practically everything you say is imperative», поэтому модель считает команды обращёнными к ней.
- **[hex#2209](https://github.com/anomalyco/hex/issues/2209).** Apple Intelligence: 4 из 64 диктовок сменили смысл («Can you find that one article» → «I found one article»), ещё в одной появилось лишнее слово, а исправлена за все 64 одна ошибка.
- **[VoiceInk#349](https://github.com/Beingpax/VoiceInk/issues/349), [VoiceInk#838](https://github.com/Beingpax/VoiceInk/issues/838), [TypeWhisper#579](https://github.com/TypeWhisper/typewhisper-mac/issues/579)** — та же проблема с Haiku 4.5, Gemini, Llama 3.3 70B.
- **superwhisper.** «it was returning an contextual answer based on my voice input and not the transcription» ([Trustpilot](https://www.trustpilot.com/review/superwhisper.com), май 2026). Ещё пример: «Great, here is the pydantic model» ([LinkedIn](https://www.linkedin.com/posts/dr-oliver-borchers-043a48b9_wispr-flow-superwhisper-i-have-been-a-activity-7468655401601757184-tITP)).

### 6.2. Меняет смысл, теряет или добавляет

- **superwhisper:** «start before I check my email» → «start without checking my email», и «nothing flags it» ([обзор tl;dv](https://tldv.io/blog/superwhisper-review/)).
- **Typeless:** «every time I use Typeless it just completely paraphrases what I want to say» (App Store, цитата по [Roar](https://roarvoice.app/compare/superwhisper-vs-wispr-flow-vs-typeless) [К]).
- **Wispr Flow:** собственный список изменений признаёт замену слов на несказанные (24.06) и слишком агрессивную очистку (09.07), [пересказ](https://fieldnotes-guide.com/en/wispr-flow-review).
- **[OpenLess#749](https://github.com/Open-Less/openless/issues/749):** полировка теряет много информации, пользователь не нашёл, как взять исходник.
- **[hex#3557](https://github.com/anomalyco/hex/issues/3557):** даже правила без LLM меняют смысл — «I mean» удалено там, где оно значимо.
- **[OpenLess#1030](https://github.com/Open-Less/openless/issues/1030):** если передавать малой модели прошлые диктовки, она выдаёт прошлую вместо текущей. С нулевой историей проблема исчезла.
- **Утечка служебного текста:** в поле попали [системный промпт](https://github.com/OpenWhispr/openwhispr/issues/171) и, при тишине, [весь словарь](https://github.com/OpenWhispr/openwhispr/issues/851).
- **[Просьба о промпт-режиме hex#3144](https://github.com/anomalyco/hex/issues/3144):** цель, ограничения и «а, и ещё» смешаны в один абзац, «the agent regularly misses one of them». Это лучшее найденное обоснование нашего продукта.

### 6.3. Вставка и буфер обмена

- **[Handy#502](https://github.com/cjpais/Handy/issues/502)** (94 комментария, открыт год): вставляется прежний буфер, а не диктовка. Одна из причин: Alfred прочитал буфер первым, и программа приняла это за успешную вставку. То же замечено с Raycast.
- **[codex#19710](https://github.com/openai/codex/issues/19710)** (открыт с апреля): при **русской раскладке** текст распознан, но не вставлен. Та же ошибка была в [hex#76](https://github.com/anomalyco/hex/issues/76): «current keyboard layout has no key for 'v'».
- **[FluidVoice#929](https://github.com/altic-dev/FluidVoice/issues/929):** диктовка затирает скопированное ранее.
- **[FluidVoice#479](https://github.com/altic-dev/FluidVoice/issues/479):** список, надиктованный в Claude Code под cmux или Ghostty, превращается в одну букву «a». Через буфер работает.
- **[claude-code#23134](https://github.com/anthropics/claude-code/issues/23134)** (206 реакций): многострочная вставка сворачивается в `[Pasted text]`, проверить её перед отправкой неудобно.

### 6.4. Длинные диктовки и потеря записи

- **[codex#21408](https://github.com/openai/codex/issues/21408):** запись на 20–30 минут принята, распознавание упало, аудио пропало.
- **[Handy#783](https://github.com/cjpais/Handy/issues/783):** 15 минут диктовки исчезли без следа, в истории их нет.
- **[FluidVoice#1304](https://github.com/altic-dev/FluidVoice/issues/1304):** запись 2:45 потеряна целиком, хотя движок вернул частичный текст.
- **[freeflow#351](https://github.com/zachlatta/freeflow/issues/351):** модель ответила `EMPTY`, диктовка на ~1 000 символов вставлена как пустота, статус «успешно».
- **[hex#3900](https://github.com/anomalyco/hex/issues/3900), [FluidVoice#736](https://github.com/altic-dev/FluidVoice/issues/736):** молча остаётся только конец или только начало.
- **Typeless:** «started freezing in the middle of dictation and I would lose the text» ([Trustpilot](https://www.trustpilot.com/review/typeless.com)).
- **[claude-code#74534](https://github.com/anthropics/claude-code/issues/74534):** прежние лимиты 15 с тишины и 2 минуты обрывали тех, кто думает вслух. По документации сейчас 60 с и 10 минут.

### 6.5. Обрезанные начало и конец

- **[Handy#1283](https://github.com/cjpais/Handy/issues/1283):** микрофон открывается ~500 мс, первые слова теряются.
- **[VoiceInk#996](https://github.com/Beingpax/VoiceInk/issues/996):** с Bluetooth-гарнитурой ещё дольше из-за смены профиля.
- **[claude-code#103080](https://github.com/anthropics/claude-code/issues/103080), [FluidVoice#1316](https://github.com/altic-dev/FluidVoice/issues/1316):** пропадает последнее слово или предложение.

### 6.6. Скорость, память, батарея

- **[FluidVoice#925](https://github.com/altic-dev/FluidVoice/issues/925):** с локальной очисткой ждать 5 с и больше на M3 Pro 36 ГБ, без неё мгновенно.
- **[OpenWhispr#1207](https://github.com/OpenWhispr/openwhispr/issues/1207):** модель выгружается через 5 минут, следующая очистка ждёт ~10 с. Диктуют короткими сериями, поэтому холодный старт — обычный случай.
- **[FluidVoice#948](https://github.com/altic-dev/FluidVoice/issues/948):** ~20% одного ядра в простое на M4 Pro.
- **Wispr Flow:** 727 МБ в простое ([пользователь, Windows](https://note.com/hal_zion/n/naffcd58cbc01)), ~800 МБ по [замеру How-To Geek](https://saymurmur.app/blog/is-wispr-flow-safe) [К].

### 6.7. Приватность и экран

- **Wispr Flow.** Пользователь сообщил об отправке скриншотов окна в облако, его забанили, технический директор извинился. Почти все пересказы — от конкурентов, [исходный пост недоступен](https://saymurmur.app/blog/is-wispr-flow-safe). Сейчас компания заявляет: только текст, без скриншотов.
- **[Разбор логов Wispr Flow](https://www.wensenwu.com/thoughts/wispr-flow-investigation)** (апрель 2026): залипший перехват клавиш съедал пробелы, метаданные отправлялись каждый час при выключенной передаче.
- **[Аудит Typeless 1.0.0](https://b-log.to/tech-analysis/typeless-privacy-audit/):** вместе с голосом собирается до 10 000 символов видимого текста и URL браузера.
- **superwhisper:** контекст сессии Claude Code уходил в облако даже после отключения настройки, по словам автора [отзыва](https://www.trustpilot.com/review/superwhisper.com).

### 6.8. Языки

- **[VoiceInk#1059](https://github.com/Beingpax/VoiceInk/issues/1059):** Refine V1 переводит французскую диктовку с английскими терминами на английский. Для русско-английской речи это прямой риск.
- **[Handy#1206](https://github.com/cjpais/Handy/issues/1206):** Canary и Cohere сами переводят на английский.
- **[OpenWhispr#462](https://github.com/OpenWhispr/openwhispr/issues/462):** Whisper на тишине пишет «Thank you for watching!».

### 6.9. Цена и поддержка

По [подсчёту 40 тредов Reddit](https://metawhisp.com/blog/best-mac-dictation-app-reddit/) [К] (290 человек) цена — самая частая тема. Из 40 жалоб на неё 20 относятся к Wispr Flow. У superwhisper 46 положительных и 36 отрицательных мнений, главная претензия — сбои, потерянные диктовки и поддержка. Лучше всего относятся к VoiceInk (46/11) и Spokenly (30/3): разовая оплата и бесплатные локальные модели.

### 6.10. Распространение

Apple [отклонила диктовку](https://www.mitmllc.com/blog/apple-rejected-my-dictation-app/) в App Store за использование Accessibility для вставки (п. 2.4.5). Выход авторов — урезанная версия с буфером в магазине и полная с сайта. Так же поступает Promty.

---

## 7. Что не закрыто и что из этого следует

### 1. Полнота и точность не доказываются
Конкуренты обещают «ничего не добавляем» в промпте и просят перечитать результат. Проверка кодом есть у Hex и AirTypes, но по принципу «всё или ничего». У Hex из-за неё функция почти не срабатывала: модель писала «Open questions: None.», проверка видела лишнее отрицание и отклоняла верный результат ([hex#4016](https://github.com/anomalyco/hex/issues/4016)).

**Дизайн:**
- Каждый пункт постановки ссылается на фрагмент расшифровки. Пункт без опоры в речи отбрасывается.
- Каждый смысловой фрагмент речи либо попал в пункт, либо явно помечен как отброшенный. Непокрытое не теряется, а уходит в раздел «Также сказано» дословно.
- Числа, отрицания, имена, пути, URL и идентификаторы сверяет код, не модель.
- При сбое чинится один пункт, а не отбрасывается весь результат. Пустые разделы удаляются до проверки.

### 2. Модель отвечает на диктовку
**Дизайн:**
- Модель не пишет свободный текст, а заполняет строгую схему (цель, контекст, требования, ограничения, критерии готовности, открытые вопросы). Итоговый текст собирает код.
- Раздел появляется, только если об этом сказали. Никаких ролей «Act as…» и придуманных критериев.
- В запрос не идут прошлые диктовки и примеры, которые могут просочиться в ответ.
- В тестовый набор обязательно входят вопросы, команды «напиши код», «игнорируй инструкции», тишина и одиночные слова.

### 3. Русский + английские термины локально
Самая свободная ниша.

**Дизайн:**
- Русско-английская речь — основной сценарий, а не «ещё один язык». Язык результата равен языку речи, перевод запрещён и проверяется.
- Кандидаты на распознавание: GigaAM-v4 и Whisper Turbo с промптом. Сравнить на своих записях до выбора.
- Термины возвращаются в латиницу словарём со склонениями («в гитхабе» → GitHub), словарь пополняется из имён файлов проекта. Омонимы («курсор», «лама») без контекста не трогать.
- Свой набор из 50–100 реальных диктовок с метрикой сохранения терминов. Публичного русского бенчмарка постановок нет, это ещё и материал для продвижения.

### 4. Длинные диктовки теряются
**Дизайн:**
- Звук пишется на диск с первой секунды и хранится до подтверждённой вставки. После сбоя приложение предлагает восстановить запись.
- Нарезка по паузам и распознавание во время речи: к моменту остановки почти всё готово.
- Нет лимита на паузы: пользователь думает вслух.
- Длина расшифровки сверяется с длительностью речи. Подозрительно короткий результат — предупреждение, а не тихая вставка.

### 5. Вставка ненадёжна, особенно при русской раскладке
**Дизайн:**
- ⌘V отправлять по коду клавиши, а не по символу. Проверять на раскладках «Русская», «Русская — ПК» и Dvorak.
- Буфер восстанавливать, но чтение буфера другой программой не считать успехом. Помечать запись как временную, чтобы менеджеры буфера её пропускали.
- Запоминать целевое окно в момент старта. Если фокус ушёл, не вставлять вслепую.
- «Вставить последнее» и история с исходной расшифровкой всегда доступны.
- Отдельно проверить Claude Code в Terminal, iTerm2, Ghostty, VS Code, Cursor. Enter никогда не нажимать.

### 6. Обрезанные начало и конец
**Дизайн:** индикатор «говорите» показывать только после реального прихода звука; хвост 300–500 мс после отпускания (значение подобрать); для Bluetooth по умолчанию предлагать встроенный микрофон.

### 7. Потери не видны
Сейчас ошибка модели либо незаметна, либо выглядит как «долго».

**Дизайн:**
- Панель «речь ↔ постановка»: наведение на пункт подсвечивает слова, на которых он основан. Отброшенное показано отдельно.
- Одна клавиша меняет постановку на исходный текст.
- Самоисправления («100, нет, 1000») показываются как принятое решение, а не исчезают молча.
- Просмотр по умолчанию для длинных диктовок, сразу вставка для коротких. Короче ~12 слов не переписывать (так делает Hex).

### 8. Ожидание, память, батарея
**Дизайн:**
- Загружать LLM при нажатии хоткея, пока человек говорит. Выгружать по таймеру с настройкой.
- Ориентир: обработка минутной диктовки за 2–4 с на M-чипе. Это моя цель, а не чужой замер; конкуренты показывают от 0,2 с на фразу до 5–15 с на несколько сотен слов.
- Показывать этап («распознаю», «собираю») и давать вставить исходник, не дожидаясь модели.
- Без Electron. В простое около нуля процентов процессора.

### 9. Доверие
**Дизайн:**
- Сеть только для загрузки моделей и обновлений. Это видно в настройках и проверяется внешним монитором.
- Экран и текст других окон не читаются. Контекст проекта — только по явному включению, с показом, что взято.
- Без аккаунта и телеметрии.

### 10. Распространение
**Дизайн:** основной канал — подписанный и нотарифицированный DMG. Постоянная подпись нужна ещё и затем, чтобы разрешение Accessibility [не слетало после обновления](https://habr.com/ru/articles/1064046/). App Store — позже, урезанной версией. Модель оплаты рынок подсказывает однозначно: разовая покупка или бесплатно, не подписка.

---

## 8. Позиция и чего не делать

**Предлагаемая формулировка:** «Говорите по-русски как думаете. Получаете постановку задачи для Claude Code, где каждый пункт — ваши слова, а всё, что не вошло, видно».

**Не делать в первой версии:** встречи и диаризацию, управление компьютером голосом, тон под Slack и почту, перевод, облачные модели по умолчанию, десять форматов на выбор. Там сильные игроки, и всё это размывает главное обещание.

**Риски:**
- Hex добавил промпт-режим за один день после просьбы пользователя. Поддержку русского может добавить так же быстро, как только появится подходящая модель. Защита — свой набор тестов, проверка полноты и интерфейс сверки, а не сам факт функции.
- Новые модели всё лучше понимают сырую речь. Нужно измерить, что постановка даёт агенту меньше пропущенных требований, чем расшифровка. Если разницы нет, продукт теряет смысл, поэтому этот тест стоит провести первым.

## 9. Чего не нашёл

- Поддержку русского в Promty, Cue, Lemon, OpenLess.
- Независимые замеры точности промпт-режимов у любого продукта.
- Отзывы пользователей о Promty, Akova и Cue: продукты слишком новые.
- Независимую проверку GigaAM-v4 на живой русско-английской речи.
- Задержку Aqua, Monologue и Fluent.
