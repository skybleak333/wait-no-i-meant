# wait, no, I meant…

**You ramble. Your AI gets a clear task.** Meant is a free, native macOS app: tap one key in any text field, talk the way you actually talk, and it pastes a clean prompt for Claude Code, `/goal`, ChatGPT, Codex, Gemini or Cursor. Everything runs on your Mac: no account, no subscription, no telemetry.

**[Download for macOS](https://github.com/skybleak333/wait-no-i-meant/releases/latest)** · [По-русски](#по-русски)

> 🎙️ “Okay so, um, on the pricing page, the, uh, the plan cards, I want the recommended plan to stand out. Make its border blue. **No, actually,** use the brand color from the theme, not plain blue. And add a little Most popular badge on top. Oh and please don't touch the header, someone else is redesigning it.”

```text
Make the recommended plan card on the pricing page stand out. Add a border using the brand color from the theme (not plain blue). Add a "Most popular" badge on top of the card.
Constraints: do not touch the header; someone else is redesigning it.
```

<sub>Real output from the test set, example `en-landing-color`.</sub>

![Live text while you talk](docs/screens/panel-listening-dark-1.png)

![Review before pasting](docs/screens/panel-review-goal-dark-1.png)

- **The last decision wins.** “Three retries. No wait, five” becomes 5.
- **Checked by code, not only by the model.** Numbers, paths, names and bans from your speech are compared with the result. A lost thought is added back word for word.
- **Doubt stays doubt.** “Maybe Redis, not sure” does not turn into a requirement.
- **99 languages**, mixed speech included. You can speak one language and get the task in another.
- **You see the text live** and can fix it before it is pasted.

**Needs:** macOS 26, Apple Silicon, about 3.6 GB for the models (downloaded once). Tested on one Mac: M4, 16 GB.

**Good to know:** the interface is in Russian for now. The app is not notarized, so macOS blocks the first launch: open System Settings → Privacy & Security → “Open Anyway”. A long, tangled dictation takes about 10 seconds to process.

**Build it yourself:** `brew install xcodegen && xcodegen generate && scripts/build-app.sh Release`. No Apple developer account needed.

[MIT](LICENSE) · [third-party components](THIRD_PARTY.md) · [how it was tested](docs/TESTING.md) (in Russian)

---

# По-русски

**Meant** — нативное приложение для macOS: говорите как думаете — с запинками, повторами, «нет, подожди, не три, а пять» — и получайте в активном поле ввода чёткую постановку задачи для Claude Code, `/goal`, ChatGPT, Codex, Gemini или Cursor.

Всё работает на этом Mac: распознавание речи (GigaAM-v4 и Whisper) и переписывание (Qwen3.5 4B) — бесплатно, без подписки и без отправки данных.

## Что умеет

- **Одна клавиша.** Коснитесь правого ⌥ в любом поле ввода — откроется панель и пойдёт запись; коснитесь ещё раз — закончится. Можно держать клавишу и говорить, пока держите. Esc отменяет. Запасное сочетание — ⌃⌥M, всё меняется в настройках.
- **Слова видны сразу.** Текст появляется по ходу речи, как в диктовке ChatGPT. После остановки можно поправить и расшифровку, и готовую задачу, и только потом вставить её по ⌘↩ в то поле, где стоял курсор.
- **Задача вместо расшифровки.** Убирает слова-паразиты и повторы, учитывает самоисправления (последнее решение побеждает), объединяет мысли, сохраняет сомнения («может быть, Redis, но я не уверен»), не превращает вопрос в поручение.
- **Ничего не выдумывает и не теряет — и это проверяется кодом.** Числа, пути, названия и мысли из речи сверяются с результатом. Испорченное число восстанавливается, потерянная мысль попадает дословно в «Также сказано», строка без опоры в речи удаляется.
- **Формат под систему.** Claude Code (до 800 знаков и 3 строк, чтобы вставка не сворачивалась), `/goal` (одна строка, не длиннее 4000 знаков), ChatGPT, Codex (Цель / Контекст / Ограничения / Готово, когда), Gemini (ограничения в начале, задача в конце), Cursor, универсальный. Режим определяется по активному приложению и заголовку окна или выбирается вручную.
- **Выбор системы прямо в панели.** «Задача» или `/goal`, Claude Code, Codex, ChatGPT… Формат пересобирается мгновенно, без модели; выбор запоминается для приложения. Можно вставить и саму речь без обработки. В настройках есть режим «вставлять сразу».
- **Выделенный текст → задача.** ⌃⌥⇧M превращает выделенные заметки в постановку и заменяет их.
- **Языки.** 99 языков с автоопределением и смешанной речью. Русскую речь сверяют две модели: GigaAM-v4 точнее слышит живой голос, Whisper — термины; язык задачи — как в речи или любой из списка («говорю по-русски — задача по-английски»). Словарь терминов подсказывает и распознаванию, и модели.
- **Длинные диктовки.** Речь режется в паузах и распознаётся во время записи; звук пишется на диск, и диктовка переживает сбой приложения.

## Проверено

Подробно, с входом и выходом каждого примера: [docs/TESTING.md](docs/TESTING.md).

- **117 автоматических тестов** проходят, включая распознавание настоящими моделями.
- **71 пример на 10 языках, все 7 режимов:** сохранено 598 из 599 обязательных деталей, неверный язык 0, отменённых версий в результате 0, нарушений лимита `/goal` 0. Настоящих выдуманных чисел нет; одно название модель дописала сама («DaVinci» → DaVinci Resolve). 30 примеров — длинная сбивчивая речь.
- **Языковая модель выбрана вслепую** из трёх бесплатных: на сбивчивой речи Qwen3.5-4B лучше прежней в 16 случаях из 24.
- **Живая русская речь** (20 записей подкаста, 1165 слов): 5,7% ошибок против 7,6% у одного Whisper turbo; с шумом и эхом 8,3% против 11,8%.
- **Те же 33 основных примера голосом через синтез macOS:** 213 из 249 деталей. Почти все потери — термины и пути, которые синтез произносит неразборчиво.
- **Вживую:** микрофон → живой текст → правка → вставка в Claude Code; вставка в Codex CLI, Gemini CLI, ChatGPT.app, Claude.app и Gemini.app. Cursor не проверялся: не установлен.
- **Скорость:** от остановки записи до текста в поле 2,7–2,8 с для фраз 7–8 с (замер голосом на прежней модели; новая на той же задаче на треть быстрее). Длинная речь с разбором на пункты — около 10 с. Первая диктовка после запуска дольше: загружаются модели.
- **Память:** 77 МБ в простое; во время работы — приложение около 1 ГБ и языковая модель 3,3 ГБ; через 10 мин простоя модели выгружаются.

## Требования

- macOS 26 и Mac на Apple Silicon (проверено на M4, 16 ГБ).
- ~3,6 ГБ на диске для моделей: GigaAM-v4 255 МБ, Whisper 574 МБ, Qwen3.5 4B 2,7 ГБ, Silero VAD 1 МБ. По желанию — быстрая Gemma 4 E2B (2,6 ГБ) или компактная Qwen3 4B (2,1 ГБ).

## Установка и первый запуск

1. Скачайте `Meant-1.0.0.zip` из [релизов](https://github.com/skybleak333/wait-no-i-meant/releases/latest), распакуйте, перенесите `Meant.app` в «Программы» и откройте. Значок появится в строке меню, в Dock приложения нет.
2. Окно приветствия попросит два разрешения:
   - **Микрофон** — кнопка «Разрешить».
   - **Универсальный доступ** — кнопка откроет Системные настройки → Конфиденциальность и безопасность → Универсальный доступ; включите Meant. Нужен, чтобы вставлять текст и брать выделение. Без него результат кладётся в буфер обмена.
3. Модели: если их нет, кнопка «Скачать» загрузит их один раз (проверяется SHA-256). Если такая же модель Whisper уже лежит у другого приложения (например, Fluent), Meant подключит её жёсткой ссылкой без загрузки.
4. Поставьте курсор в поле ввода, коснитесь правого ⌥ и говорите.

Сборка из релиза подписана ad-hoc и не нотаризована, поэтому первый запуск macOS заблокирует: откройте Системные настройки → Конфиденциальность и безопасность и нажмите «Всё равно открыть». После обновления macOS может заново спросить разрешения. Контрольная сумма архива лежит рядом с ним.

## Сборка из исходников

```sh
brew install xcodegen         # один раз
xcodegen generate             # Meant.xcodeproj из project.yml
scripts/build-app.sh Release  # → dist/Meant.app
```

По умолчанию сборка подписывается ad-hoc и не требует аккаунта разработчика. Чтобы macOS не спрашивала разрешения после каждой сборки, создайте `App/Signing.local.xcconfig` со своим сертификатом (образец — в `App/Signing.xcconfig`).

Тесты и проверки:

```sh
cd Packages/MeantKit && swift test                          # модульные и интеграционные тесты
scripts/build-cli.sh -c release
Packages/MeantKit/.build/release/meant-cli eval eval/cases.json --out eval/results/run.json          # текст
Packages/MeantKit/.build/release/meant-cli eval eval/cases.json --audio --out eval/results/audio.json # речь
Packages/MeantKit/.build/release/meant-cli rewrite --mode claudeGoal --text "…"                     # один пример
scripts/e2e-claude-code.sh /tmp/shots "фраза"      # микрофон → живой текст → вставка в Claude Code в Терминале
REGION=1 MEANT_BACKDROP=1 scripts/shoot.sh panel-review dark docs/screens/x  # снимок экрана в демо-режиме
```

## Как устроено

Подробно — в [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md). Исследования, на которых основан выбор: [рынок и конкуренты](docs/research/01-market.md), [модели и рантаймы](docs/research/02-tech.md), [официальные рекомендации платформ](docs/research/03-prompting-guides.md). Результаты проверок — [docs/TESTING.md](docs/TESTING.md).

## Структура

```
App/Meant/            приложение: панель диктовки, строка меню, настройки, вставка, горячие клавиши
Packages/MeantKit/    ядро (MeantCore), речь (MeantSpeech), meant-cli, тесты
Vendor/               whisper и transcribe.cpp (arm64), llama-server с библиотеками (сборка b13569)
eval/                 пять наборов примеров и результаты прогонов
docs/                 архитектура, исследования, проверки, снимки экранов
scripts/              сборка, значок, снимки экранов, сквозной тест
```

## Лицензия

Код — [MIT](LICENSE). Движки и модели — [THIRD_PARTY.md](THIRD_PARTY.md).
