# Технический выбор: ASR, локальная LLM, рантайм, облако

Дата среза: 21.12.2026. Целевая машина: Apple M4 (10 ядер GPU, 120 ГБ/с), 16 ГБ, macOS 26.7.4, Xcode 27.3, Swift 6.4.

Пометки источников:
- **[замер]** — проверено мной на этой машине 21.12.2026;
- **[вендор]** — цифры автора модели;
- **[независимо]** — чужой тест, не автор модели;
- **[расчёт]** — посчитано из других чисел в этом файле.

## 1. Рекомендация

| Слой | Выбор | Файл | Размер |
|---|---|---|---|
| ASR по умолчанию (ru + en) | GigaAM-v4 e2e RNN-T, Q8_0, MIT | [gigaam-v4-e2e-rnnt-Q8_0.gguf](https://huggingface.co/handy-computer/gigaam-v4-e2e-rnnt-gguf/resolve/main/gigaam-v4-e2e-rnnt-Q8_0.gguf) | 255 076 352 байт |
| ASR для остальных языков | Whisper large-v3-turbo q5_0, уже на диске | скачивать не нужно | 574 041 195 байт |
| Рантайм ASR | transcribe.cpp v0.6.0, MIT | [TranscribeCpp.xcframework.zip](https://github.com/handy-computer/transcribe.cpp/releases/download/v0.6.0/TranscribeCpp.xcframework.zip) | 12 033 552 байт |
| LLM по умолчанию | Qwen3.5-4B, Q4_K_M, Apache 2.0, без thinking | [Qwen3.5-4B-Q4_K_M.gguf](https://huggingface.co/unsloth/Qwen3.5-4B-GGUF/resolve/main/Qwen3.5-4B-Q4_K_M.gguf) | 2 740 937 888 байт |
| Рантайм LLM | llama.cpp v1.2.0 (сборка b13368), MIT | [llama-b13368-xcframework.zip](https://github.com/ggml-org/llama.cpp/releases/download/b13368/llama-b13368-xcframework.zip) | 80 475 881 байт |

**Главный блокер — диск.** GigaAM-v4 и Qwen3.5-4B вместе занимают 2,996 ГБ. Свободно было 2,2–2,8 ГиБ (значение гуляло в течение сессии) **[замер]**. То есть комплект либо не влезет, либо забьёт диск до нуля. До скачивания нужно освободить место, разумно иметь 6 ГБ и больше.

Если места не прибавится:
- `Qwen3.5-4B-IQ4_XS.gguf`, 2,48 ГБ: та же модель, сжата сильнее, потерю качества на русском не измерял никто из найденных источников;
- `gemma-4-E2B-it-qat-UD-Q2_K_XL.gguf`, 2,19 ГБ: вдвое быстрее, но русский слабее.

Файл Whisper лежит в папке приложения Fluent (`~/Library/Application Support/Fluent/Models/`). Он чужой: Fluent может его удалить или обновить. Для продукта нужна своя копия или ссылка с проверкой наличия.

### Запасные LLM для сравнения на своих записях

| Кандидат | Файл и размер | Зачем сравнивать |
|---|---|---|
| Gemma 4 E2B QAT | [UD-Q4_K_XL](https://huggingface.co/unsloth/gemma-4-E2B-it-qat-GGUF/resolve/main/gemma-4-E2B-it-qat-UD-Q4_K_XL.gguf), 2 620 370 976 байт | ~57 ток/с против ~30 у Qwen3.5-4B. Проверить, хватает ли русского |
| Qwen3-4B-Instruct-2507 | [Q4_K_M](https://huggingface.co/unsloth/Qwen3-4B-Instruct-2507-GGUF/resolve/main/Qwen3-4B-Instruct-2507-Q4_K_M.gguf), 2 497 281 120 байт | Thinking нет вообще, обычный трансформер: проще кэш префикса и prompt lookup |
| LFM3-1.7B | [Q4_K_M](https://huggingface.co/LiquidAI/LFM3-1.7B-GGUF/resolve/main/LFM3-1.7B-Q4_K_M.gguf), 1 099 627 808 байт | Самый маленький с официальным русским. Лицензия ограничивает коммерцию |

## 2. ASR

### 2.1. Сводка на одном движке

Все строки, кроме отмеченных, взяты из каталога [transcribe.cpp](https://github.com/handy-computer/transcribe.cpp/tree/main/catalog): FLEURS, WER в процентах, веса Q8_0. Время — Metal, запись 35,3 с.

| Модель | WER ru | WER en | Q8_0 / Q4_K_M, МБ | Время 35 с | Чип | Языков | Лицензия |
|---|---:|---:|---:|---:|---|---:|---|
| **GigaAM-v4** | 4,36 | 4,92 | 255 / 144 | 0,30 с | M1 | 2 | MIT |
| **GigaAM Multilingual-v2** | 4,03 | 4,52 | 828 / 465 | 1,05 с | M1 | 21 | MIT |
| Whisper large-v3 | 4,96 | 4,03 | 1669 / 997 | 4,28 с | M4 | 100 | Apache 2.0 |
| Voxtral Mini 4B Realtime | 5,41 | 6,27 | 4732 / 2830 | 14,5 с | M4 | 13 | Apache 2.0 |
| Parakeet Ultra | 5,63 | 4,26 | 740 / 486 | 0,58 с | M4 | 25 | CC-BY-4.0 |
| Whisper large-v3-turbo | 5,93 | 4,38 | 886 / 536 | 2,35 с | M4 | 100 | MIT |
| Qwen3-ASR 1.7B | 6,25 | 3,23 | 2185 / 1320 | 3,34 с | M4 | 30 | Apache 2.0 |
| Parakeet TDT 0.6B v3 | 6,54 | 4,83 | 740 / 485 | 0,48 с | M4 | 25 | CC-BY-4.0 |
| Nemotron Unified ASR 0.6B | 7,15 | 4,74 | 740 / 485 | 1,05 с | M1 | 25 | OpenMDW-1.1 |
| Canary 1B v2 | 7,83 | 4,47 | 1144 / 735 | 0,91 с | M4 | 25 | CC-BY-4.0 |
| Qwen3-ASR 0.6B | 10,30 | 4,23 | 850 / 590 | 1,52 с | M4 | 30 | Apache 2.0 |
| Cohere Transcribe 2.0 | нет русского | 3,27 | 2352 / 1405 | не нашёл | — | 14 | Apache 2.0 |
| Moonshine | нет русского варианта в каталоге | — | — | — | — | — | — |

Для GigaAM замеров на базовом M4 нет, авторы каталога взяли M1 как замену. M4 должен быть не медленнее.

### 2.2. Русская речь с английскими терминами

Это главный сценарий, и источники здесь **расходятся**.

| Источник | Результат |
|---|---|
| [Карточка GigaAM-v4](https://huggingface.co/ai-sage/GigaAM-v4) **[вендор]**, синтетические IT-термины | WER: v4 5,07; Whisper large-v3 9,63; Parakeet Ultra 12,57; GigaAM-v3 15,27; Qwen3-ASR 1.7B 15,31 |
| Там же, речь с запинками (Disordered Speech) | v4 12,88; Whisper large-v3 33,69; Parakeet Ultra 32,13 |
| [Карточка ru+en-версии](https://huggingface.co/egorsok/gigaam-multilingual-v2-ruen-e2e-rnnt-gguf), IT-диктовка, 2 диктора **[независимо от Сбера]** | Multilingual-v2 «ru+en»: q 90,70, WER 6,64, термины 80,1. v4: q 88,74, WER 7,81, термины 75,9. Breeze-ASR-25: q 90,74 |
| [Хабр, 23 модели](https://habr.com/ru/articles/1066528/) **[независимо]**, август, до выхода v4 | Q: Whisper turbo 89,6; Qwen3-ASR 1.7B 79,6; Parakeet v3 75,2; Canary 1B v2 74,3; GigaAM-**v3** 71,8 |
| [aindev.ru](https://aindev.ru/news/1503-gigaam-v4-whisper-russian-asr-benchmark) **[независимо]** | Русский WER: v4 9,54, Whisper large-v3 16,38. Но латиницей из 15 терминов: Whisper 13, v4 7, Multilingual-v2 в режиме `ru` 0 |
| [Хабр, Glas](https://habr.com/ru/articles/1122676/) **[независимо]**, 100 записей с терминами | Термины верно: v4 42,4 %, v3 22,8 %. После их дообучения v4 — до 96,9 % на коротких диктовках. Весов на Hugging Face не нашёл |
| [diktuy.ru](https://diktuy.ru/blog/gigaam-v4-protiv-v3-2026) **[независимо]**, 80 фраз | WER: v4 6,9; v3 8,1; Whisper turbo 9,3. В шуме −5 дБ: 11,9 / 12,7 / 20,1 |

Выводы:
- По WER на русском GigaAM-v4 точнее Whisper в тестах Сбера, aindev, diktuy и TypeWhisper. По общей оценке IT-диктовки они почти равны: q 88,7 у v4 и 89,6 у Whisper turbo (прогоны разного времени, метод один). v4 при этом втрое меньше по файлу и в разы быстрее.
- На рабочих созвонах v4 получила WER 13,8 % против 11,4 % у v3 ([Хабр](https://habr.com/ru/articles/1113600/)), на слух автор разницы не нашёл.
- Термины v4 часто пишет кириллицей. Это исправимо на шаге LLM: в промпт нужен список терминов пользователя.
- GigaAM Multilingual-v2 с языком `ru` теряет латиницу (термины 25,9 против 80,1). Брать нужно версию `ruen` или режим `auto` (72,3).

### 2.3. Альтернатива по умолчанию, если есть место

[gigaam-multilingual-v2-ruen-e2e-rnnt-Q5_K_M.gguf](https://huggingface.co/egorsok/gigaam-multilingual-v2-ruen-e2e-rnnt-gguf/resolve/main/gigaam-multilingual-v2-ruen-e2e-rnnt-Q5_K_M.gguf), 555 713 664 байт. 21 язык одной моделью и лучше держит термины. Минусы: примерно втрое медленнее v4, это неофициальная правка одной строки весов, а на смешанной речи автор проверял только Q8_0 (827 548 800 байт).

### 2.4. Словарь, пунктуация, потоковый режим

| Модель | Подсказка терминов | Пунктуация и регистр |
|---|---|---|
| GigaAM-v4, Multilingual-v2 | **Нет** ([таблица поддержки](https://github.com/handy-computer/transcribe.cpp/blob/main/docs/prompting.md)) | Есть |
| Whisper | Есть: `vocabulary`, `prompt`, `prefix` | Есть; turbo без промпта часто её пропускает ([Хабр](https://habr.com/ru/articles/1066528/)) |
| Parakeet (TDT, RNN-T) | Есть, усиление фраз при декодировании | Есть |
| Qwen3-ASR | Есть: `vocabulary` и контекст | Есть |

GigaAM-v4 умеет поток по 160/320/640 мс, но порт в transcribe.cpp потоковый режим не поддерживает. Для схемы «нажал — сказал — отпустил» он не нужен.

### 2.5. Swift-интеграция

| Библиотека | Версия | Что даёт | Замечания |
|---|---|---|---|
| [transcribe.cpp](https://github.com/handy-computer/transcribe.cpp) | v0.6.0, 07.12.2026, MIT | 16+ семейств моделей, Metal, xcframework, обёртка Swift | API версии 0.x. Отдельного SPM-репозитория ещё нет (404): обёртку брать из `bindings/swift` тега v0.6.0 |
| [whisper.cpp](https://github.com/ggml-org/whisper.cpp) | v1.9.6, 23.11.2026, MIT | Whisper и Parakeet (`parakeet.h` в заголовках) | xcframework лежит не в v1.9.6, а в [b5907](https://github.com/ggml-org/whisper.cpp/releases/download/b5907/whisper-b5907-xcframework.zip), 67 242 929 байт |
| [WhisperKit → argmax-oss-swift](https://github.com/argmaxinc/argmax-oss-swift) | v1.2.0, 18.12.2026, MIT | Whisper на Core ML, чистый SPM | Turbo: вариант `openai_whisper-large-v3-v20240930_turbo_632MB` |
| [FluidAudio](https://github.com/FluidInference/FluidAudio) | v0.18.8, 20.12.2026, Apache 2.0 | Parakeet v3/Ultra на Neural Engine, словарь через CTC | GigaAM в коде не нашёл. GPU остаётся свободным для LLM |

### 2.6. Замер на этой машине **[замер]**

Связал `llama.framework` (b13368) и `CTranscribe.framework` (v0.6.0) в одну программу и распознал примеры файлом `ggml-large-v3-turbo-q5_0.bin`:

| Запись | Whisper turbo q5_0, Metal |
|---|---:|
| ru, 4,5 с | 1,5 с |
| ru, 7,9 с | 1,5–1,6 с |
| en, 11,0 с | 1,6–2,0 с |
| ru, 33,8 с | 3,3 с |

- Старый формат `.bin` от whisper.cpp в transcribe.cpp **загружается**, текст верный. Первая загрузка заняла 6,4 с.
- Для GigaAM-v4 своего замера нет: модель не скачивал. Память в работе тоже не мерил; независимый замер int8 на CPU дал 0,64–0,71 ГБ ([TypeWhisper](https://github.com/TypeWhisper/typewhisper-benchmark/pull/36), [voiceinput](https://git.stit.tech/akadmin/voiceinput)).

## 3. Локальная LLM

### 3.1. Кандидаты

Размеры получены через Hugging Face API 21.12.2026.

| Модель | GGUF Q4 | MLX 4 бит | Лицензия | Контекст | Русский | Thinking |
|---|---:|---:|---|---|---|---|
| **Qwen3.5-4B** | [2,741 ГБ](https://huggingface.co/unsloth/Qwen3.5-4B-GGUF) Q4_K_M; 2,477 IQ4_XS; 2,293 Q3_K_M | [3,034 ГБ](https://huggingface.co/mlx-community/Qwen3.5-4B-MLX-4bit) | Apache 2.0 | 262K | 201 язык | Отключается: `enable_thinking=False` |
| Qwen3.5-2B | [1,281 ГБ](https://huggingface.co/unsloth/Qwen3.5-2B-GGUF) | есть | Apache 2.0 | 262K | Заявлен, на деле слабый | По умолчанию выключен |
| Gemma 4 E4B | [4,977 ГБ](https://huggingface.co/unsloth/gemma-4-E4B-it-GGUF); QAT 4,216; QAT-mobile 3,220 | 5,147 ГБ | Apache 2.0 | 128K | 35+ языков | Отключается |
| Gemma 4 E2B | 3,107 ГБ; [QAT 2,620](https://huggingface.co/unsloth/gemma-4-E2B-it-qat-GGUF); [QAT-mobile 2,186](https://huggingface.co/unsloth/gemma-4-E2B-it-qat-mobile-GGUF) | 3,551 ГБ | Apache 2.0 | 128K | 35+ языков | Отключается |
| Qwen3-4B-Instruct-2507 | [2,497 ГБ](https://huggingface.co/unsloth/Qwen3-4B-Instruct-2507-GGUF) | не проверял | Apache 2.0 | 262K | Есть | Отсутствует |
| LFM3-1.7B | [1,100 ГБ](https://huggingface.co/LiquidAI/LFM3-1.7B-GGUF) | [0,973 ГБ](https://huggingface.co/LiquidAI/LFM3-1.7B-MLX-4bit) | LFM Open License: коммерция до $10 млн выручки | 256K | В списке 16 языков | Отключается, но «inconsistent» по карточке |
| Ministral 3 3B | [2,147 ГБ](https://huggingface.co/mistralai/Ministral-3-3B-Instruct-2512-GGUF) | не проверял | Apache 2.0 | 256K | В карточке не назван | Instruct без thinking |
| Granite 4.2 3B | [2,244 ГБ](https://huggingface.co/ibm-granite/granite-4.2-3b-GGUF) | не проверял | Apache 2.0 | 128K | Нет в списке проверенных | Отключается |

Отсеяны:

| Модель | Причина |
|---|---|
| T-lite-it-2.1 | 5,03 ГБ. Лучший русский IFEval среди 8B, но не проходит по размеру |
| Nemotron 3.5 Bolt E2B | 4,09 ГБ в официальном GGUF, хотя инструкции держит лучше базовой Gemma E2B |
| RusMind Моментум 4.7 | 2,51 ГБ, сильный русский, но лицензия запрещает коммерцию и встраивание в продукты |
| Tiny Aya | CC-BY-NC |
| MiniCPM5-2B, K2-Horizon, Aion 1.0 | Русский не заявлен |
| GigaEdge-LLM (129M) | Только команды умного дома |
| Phi, SmolLM3 | Новых версий в этом классе к декабрю 2026 не нашёл |
| Qwen4 | Официально вышла только 35B-A3B |

### 3.2. Качество

**Русский без thinking, до и после сжатия в 4 бита** — [arXiv 2608.09941](https://arxiv.org/html/2608.09941) **[независимо]**, MMLU-ProX Lite, %:

| Модель | Исходная | 4 бита (nf4) | Потеря |
|---|---:|---:|---:|
| **Qwen3.5-4B** | 61,2 | **62,8** | −1,6 (в пределах шума) |
| Gemma 4 E4B | 58,5 | 52,9 | 5,6 |
| Gemma 4 E2B | 51,4 | 44,7 | 6,7 |
| Qwen3.5-2B | 23,6 | 7,5 | 16,1 |

Это основной довод за Qwen3.5-4B и против Qwen3.5-2B. Оговорки: сжатие там nf4, а не GGUF; QAT-версии Gemma не проверяли; тест на знания, а не на переписывание.

**Следование инструкциям:**

| Модель | IFEval | MMMLU | Режим и источник |
|---|---:|---:|---|
| Qwen3.5-4B | 89,8 | 76,1 | thinking, [карточка](https://huggingface.co/Qwen/Qwen3.5-4B). Без thinking вендор цифр не даёт |
| Qwen3-4B-2507 | 83,4 | 64,9 | без thinking, [карточка Qwen3.5-2B](https://huggingface.co/Qwen/Qwen3.5-2B) |
| Qwen3.5-2B | 61,2 | 56,9 | без thinking, там же |
| Gemma 4 E4B / E2B | не дано | 76,6 / 67,4 | [карточка](https://huggingface.co/google/gemma-4-E4B-it) |
| LFM3-1.7B | 96,66 | не нашёл | thinking, [карточка](https://huggingface.co/LiquidAI/LFM3-1.7B) |

IFEval между вендорами несравним: у Gemma 4 E4B он 90,0 в таблице Liquid и 44,4 у OpenBMB ([разбор](https://gpuwerk.com/blog/best-small-language-models/)).

На [LLMTF](https://dialogue-conf.org/wp-content/uploads/2026/06/TikhomirovMetal.072.pdf) **[независимо]** Qwen3-4B-Instruct получила IFEval (en+ru) 0,783, T-lite-2.1 — 0,795. Qwen3.5-4B там нет.

**Прямого теста «хаотичная русская речь → постановка задачи» не нашёл ни для одной модели.** Нужен свой набор из 20–30 диктовок. Готовые модели для чистки диктовки ([пример](https://huggingface.co/hasanchadaram/dictation-cleanup-qwen3.5-4b-gguf)) обучены на английском.

### 3.3. Скорость на базовом M4

| Модель | Генерация, ток/с | Чтение промпта, ток/с | Память | Источник |
|---|---:|---:|---:|---|
| Qwen3.5-4B Q4 | 28–33 | 350–465 | 3,8–4,0 ГБ | [oMLX](https://omlx.ai/benchmarks/performance/upnw412j), [llamaperf](https://llamaperf.com/model/qwen3-5/m4-16gb), [latlas](https://latlas.dev/en/benchmarks/mac-mini-m4-24gb) |
| Qwen3.5-2B Q4 | 65–85 | ~1100 | 1,9–2,1 ГБ | [oMLX](https://omlx.ai/benchmarks/performance/mxibzj8t), [Inpherio](https://inpherio.co.uk/benchmarks/mac-mini-m4) |
| Gemma 4 E2B Q4 | 57 | 578 | 3,4 ГБ | [smolbenchmark](https://yuvrajsingh.io/posts/mac-mini-m4-moe-benchmark/) |
| Gemma 4 E4B Q4 | 30 | 288 | 5,6 ГБ | там же |
| Qwen3-4B Q4 | 33–37 | не нашёл | не нашёл | llamaperf, Inpherio |
| LFM3-1.7B | не нашёл для M4 | — | ~1 ГБ весов | — |

У llamaperf есть и выбросы: 10,0 ток/с для той же Qwen3.5-4B.

**Задержка одной диктовки на Qwen3.5-4B [расчёт]:**

| Этап | Время |
|---|---:|
| GigaAM-v4, до 1 минуты речи | до ~0,6 с |
| Чтение промпта 2000 токенов без кэша | 4,3–5,7 с |
| Чтение 400 новых токенов при сохранённом системном промпте | ~1 с |
| Генерация 150 / 400 токенов | ~5 с / 12–14 с |

Отсюда два требования к продукту: кэшировать системный промпт и требовать короткий ответ. Gemma 4 E2B сделает те же 400 токенов примерно за 7 с.

## 4. Рантаймы

| | llama.cpp | MLX Swift LM | Core ML / ANEMLL |
|---|---|---|---|
| Версия | [v1.2.0](https://github.com/ggml-org/llama.cpp/releases/tag/v1.2.0), 16.12.2026; ночная b13569, 21.12.2026 | [3.33.0](https://github.com/ml-explore/mlx-swift-lm/releases/tag/3.33.0), 17.11.2026 | [0.3.5_beta](https://github.com/Anemll/Anemll/releases), 14.02.2026 |
| Установка | Готовый xcframework, 80 МБ zip; срез macOS 32 МБ (arm64 + x86_64) | SPM из исходников | Конвертация моделей |
| Metal Toolchain | **Не нужен** | **Нужен.** Здесь не установлен **[замер]**: `xcodebuild -downloadComponent MetalToolchain`. Через `swift build` шейдеры не собираются | Не нужен |
| Qwen3.5, Gemma 4, LFM3 | Есть | Есть | Не проверял |
| Сохранение состояния | `llama_state_seq_*` в память и файл | Есть кэш промпта | Не проверял |
| Speculative / prompt lookup | В `llama-server` есть (MTP, n-gram). В xcframework функций `common_speculative` **нет [замер]** | Есть из коробки: `promptLookup`, MTP | Не проверял |
| Стабильность API | С декабря есть теги 1.x, но `llama.h` меняется | Мажор 3.x ломал API | Бета |

Почему llama.cpp: готовый бинарник, не нужен Metal Toolchain, файл модели меньше (2,74 против 3,03 ГБ), больше вариантов сжатия. MLX стоит вернуть в сравнение, если упрёмся в скорость генерации: там prompt lookup и MTP доступны прямо из Swift.

Детали для реализации:
- **Qwen3.5 — гибрид с рекуррентными слоями.** Откатить его состояние на произвольную позицию нельзя. Правильно: прогнать системный промпт, снять снимок `llama_state_seq_get_data`, перед каждой диктовкой восстанавливать `llama_state_seq_set_data`. Откат через `n_rs_seq` помечен в `llama.h` как EXPERIMENTAL.
- **MTP для Qwen3.5-4B:** [отдельный GGUF](https://huggingface.co/unsloth/Qwen3.5-4B-MTP-GGUF), Q4_K_M 2,835 ГБ, Unsloth обещает 1,5–2×. Из Swift через xcframework это придётся писать самим.
- **Отключение thinking:** собрать строку по `chat_template.jinja` модели с `enable_thinking=false`. Как `llama_chat_apply_template` обрабатывает Qwen3.5, не проверял.

### Конфликт символов ggml **[замер]**

| Фреймворк | Тип | Экспортируемых функций `ggml_*` |
|---|---|---:|
| llama b13368 | динамический | 1136 |
| whisper (лежит в `Vendor/`) | динамический | 1108 |
| CTranscribe v0.6.0 | динамический | **0** |

- **llama + CTranscribe** работают в одном процессе, проверено запуском (п. 2.6). ggml внутри CTranscribe скрыт.
- **llama + whisper:** оба экспортируют ggml и оба кладут в модуль свои `ggml.h`, `gguf.h`. Импорт обоих в одном Swift-модуле может столкнуться по типам. Запуском эту пару не проверял. Безопаснее развести их по разным SPM-таргетам или заменить whisper на CTranscribe: он читает тот же файл Whisper.

## 5. Облако

Условия: 1 минута аудио, 2000 входных и 400 выходных токенов; месяц = 40 диктовок × 30 дней = 1200. Кэш промпта не учтён. **[расчёт]** по официальным ценам на 21.12.2026.

**Распознавание:**

| Сервис | Цена | За диктовку | В месяц |
|---|---|---:|---:|
| [Groq](https://console.groq.com/docs/speech-to-text) whisper-large-v3-turbo | $0,04/час | $0,00067 | $0,80 |
| Groq whisper-large-v3 | $0,111/час | $0,00185 | $2,22 |
| [OpenAI](https://developers.openai.com/api/docs/pricing) gpt-4o-mini-transcribe | ~$0,003/мин | $0,0030 | $3,60 |
| [Gemini](https://aistudio.google.com/docs/pricing) Transcribe 1 | $0,0019 + $0,0013/мин | $0,0032 | $3,84 |
| OpenAI gpt-transcribe | ~$0,0045/мин | $0,0045 | $5,40 |
| [Deepgram](https://deepgram.com/pricing) Nova-3 Multilingual, запись | $0,0052/мин | $0,0052 | $6,24 |

**Переписывание:**

| Модель | Вход / выход за 1 млн | За диктовку | В месяц |
|---|---|---:|---:|
| Gemini 2.5 Flash-Lite | $0,10 / $0,40 | $0,00036 | $0,43 |
| [Claude Haiku 5.5](https://platform.claude.com/docs/en/about-claude/pricing) | $0,10 / $0,50 | $0,00040 | $0,48 |
| OpenAI gpt-6-luna | $0,10 / $0,50 | $0,00040 | $0,48 |
| Gemini 3.1 Flash-Lite | $0,25 / $1,50 | $0,00110 | $1,32 |
| Gemini 3.5 Flash-Lite | $0,30 / $2,50 | $0,00160 | $1,92 |
| Gemini 3.8 Flash до 31.12.2026 | $0,75 / $3,75 | $0,00300 | $3,60 |
| Gemini 3.8 Flash с 01.01.2027 | $1,50 / $7,50 | $0,00600 | $7,20 |

**Связки:**

| Связка | За диктовку | В месяц |
|---|---:|---:|
| Groq turbo + Haiku 5.5 | $0,0011 | **$1,28** |
| Gemini Transcribe 1 + 3.5 Flash-Lite | $0,0048 | $5,76 |
| OpenAI gpt-transcribe + gpt-6-luna | $0,0049 | $5,88 |
| Deepgram Nova-3 + Haiku 5.5 | $0,0056 | $6,72 |

Оговорки:
- Токены рассуждений оплачиваются как выходные. У Haiku 5.5 thinking включён по умолчанию, его нужно отключить, иначе счёт и задержка вырастут.
- Токенизатор Claude 4.7 и новее даёт примерно на 30 % больше токенов на тот же текст.

**Задержка.** Официальных гарантий не нашёл. Groq заявляет 216× реального времени для turbo: минута аудио за ~0,3 с без сети **[расчёт]**. По [Artificial Analysis](https://artificialanalysis.ai/models/comparisons/claude-haiku-5-5-low-vs-gpt-6-luna-low) на низком effort: Haiku 5.5 — 185 ток/с, gpt-6-luna — 125 ток/с. Время до первого токена там включает рассуждения (12,8 и 3,2 с), для режима без них цифр не нашёл.

**Качество на русских IT-терминах** ([тест на двух подкастах](https://gist.github.com/dannote/1c4e14b88af811db0639b68acdc7769d), судья — LLM): Gemini 3.5 Transcribe 93,1 %, ElevenLabs Scribe v2 88,2 %, GPT Transcribe 73,6 %, Whisper large-v3 56,2 %, Deepgram Nova-3 29,2 %.

Итог: деньги не аргумент за локальный вариант, облако стоит $1–7 в месяц. Аргументы — приватность, работа без сети и независимость от поставщиков. Облако стоит оставить необязательным запасным режимом.

## 6. Что не проверено

1. Качество Qwen3.5-4B, Gemma 4 E2B и остальных на самой задаче переписывания: данных нет.
2. GigaAM-v4 на этой машине и на голосе пользователя: модель не скачивал.
3. Русский у IQ4_XS, Q3_K_M и QAT-mobile: измерений не нашёл.
4. Связка llama + whisper xcframework в одном процессе.
5. Размер загрузки Metal Toolchain.

## 7. Контрольные суммы (SHA-256)

```
debd6179b9948beba5c60c0944285e577f732610dd50dee1233884e4b46e3e29  gigaam-v4-e2e-rnnt-Q8_0.gguf
f1c0a119f88af8593810ad0874ea3557d9ada81af01a36df08e93de5f7dd73f4  gigaam-multilingual-v2-ruen-e2e-rnnt-Q5_K_M.gguf
00fe7986ff5f6b463e62455821146049db6f9313603938a70800d1fb69ef11a4  Qwen3.5-4B-Q4_K_M.gguf
658a9e7e406deb06d0179755e3c14f6a82915a4be4962a2f92a64d948d2e572f  Qwen3.5-4B-IQ4_XS.gguf
e531007218dfab990486a5de7676a6932d6ea8dea233d1f698d7c21cf8a16889  gemma-4-E2B-it-qat-UD-Q4_K_XL.gguf
0a5bbc20f91f92da96ab4870fa71b356c45b8500a7b8b9c3e0eb48359b72da28  gemma-4-E2B-it-qat-UD-Q2_K_XL.gguf
3605803b982cb64aead44f6c1b2ae36e3acdb41d8e46c8a94c6533bc4c67e597  Qwen3-4B-Instruct-2507-Q4_K_M.gguf
3793e1e6e2266919d6e015287221b41100175a98eddaba92e111aed3b05c93c4  LFM3-1.7B-Q4_K_M.gguf
f28118bb9223a5165319fff039af5ba0c8d645b55840ea9644c7d9ca88363ccd  TranscribeCpp.xcframework.zip
00ecc2c07b9f3c8fbbc428015e11757b431eec126ef8761b5f67dc18fa40fef6  llama-b13368-xcframework.zip
2482ad38f3c8f25a0521d284c9ad3e5838aaa812f57c936f32624b9b7b1bc36c  whisper-b5907-xcframework.zip
```
