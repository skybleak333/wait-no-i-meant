# Сторонние компоненты

| Компонент | Лицензия | Где используется |
|---|---|---|
| [whisper.cpp](https://github.com/ggml-org/whisper.cpp) b5907 | MIT | `Vendor/whisper.xcframework` |
| [transcribe.cpp](https://github.com/handy-computer/transcribe.cpp) v0.6.0 | MIT (внутри ggml — MIT, miniz — MIT, Silero VAD — MIT) | `Vendor/CTranscribe.xcframework`, тексты в `Vendor/licenses/` |
| [llama.cpp](https://github.com/ggml-org/llama.cpp) b13569 | MIT | `Vendor/llama-server/` |

Модели не входят в репозиторий и в приложение: Meant скачивает их один раз и сверяет SHA-256.

| Модель | Лицензия |
|---|---|
| [GigaAM-v4](https://huggingface.co/ai-sage/GigaAM-v4), сборка [GGUF Q8_0](https://huggingface.co/handy-computer/gigaam-v4-e2e-rnnt-gguf) | MIT |
| [Whisper large-v3 turbo](https://huggingface.co/openai/whisper-large-v3-turbo), сборка [q5_0](https://huggingface.co/ggerganov/whisper.cpp) | MIT |
| [Silero VAD 5.1.2](https://huggingface.co/ggml-org/whisper-vad) | MIT |
| [Qwen3.5-4B](https://huggingface.co/Qwen/Qwen3.5-4B), сборка [Unsloth Q4_K_M](https://huggingface.co/unsloth/Qwen3.5-4B-GGUF) — по умолчанию | Apache 2.0 |
| [Gemma 4 E2B QAT](https://huggingface.co/google/gemma-4-E2B-it), сборка [Unsloth UD-Q4_K_XL](https://huggingface.co/unsloth/gemma-4-E2B-it-qat-GGUF) — по выбору | Apache 2.0 |
| [Qwen3-4B-Instruct-2507](https://huggingface.co/Qwen/Qwen3-4B-Instruct-2507), сборка [Unsloth Q3_K_XL](https://huggingface.co/unsloth/Qwen3-4B-Instruct-2507-GGUF) | Apache 2.0 |

Для проверки распознавания использовались 20 записей из набора [bond005/podlodka_speech](https://huggingface.co/datasets/bond005/podlodka_speech). В репозиторий они не входят.
