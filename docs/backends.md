# Backend Setup

Each backend serves an OpenAI-compatible API that the Copilot CLI connects to.
`copilot-local.sh` validates the backend is reachable and checks model
capabilities before launching.

---

## Model Requirements

> **Applies to all backends.**

Copilot CLI uses **tool use / function calling** to read files, run shell
commands, and interact with your codebase. A model that does not support tool
use will appear to work but will produce unusable output or silently fail when
Copilot tries to invoke a tool.

| Requirement | Minimum | Recommended |
|---|---|---|
| Tool use / function calling | Required | Required |
| Context window | 32 768 tokens (32k) | 65 536 tokens (64k) or higher |

Coding sessions consume context quickly - the system prompt, open files, git
history, and conversation can easily exceed 16k tokens. A 32k window is the
floor; 64k or higher is strongly preferred for real-world coding work.

When `jq` is installed, `--list-models` shows tool support and context window
size for every available model, colour-coded by whether they meet the minimum
requirements.

### Verified working models

| Backend | Model | Parameters | Context | Tool use |
|---|---|---|---|---|
| Ollama | `qwen3.6:35b` | 35B MoE | 128k | Yes |
| Ollama | `qwen3:14b` | 14B | 128k | Yes |
| Ollama | `qwen3:8b` | 8B | 128k | Yes |
| Ollama | `qwen2.5-coder:14b` | 14B | 128k | Yes |
| Ollama | `llama3.1:8b` | 8B | 128k | Yes |
| llama.cpp | `Qwen3.6-35B-A3B-UD-Q4_K_M.gguf` | 35B MoE | 128k | Yes |
| llama.cpp | `Qwen3-14B-Q4_K_M.gguf` | 14B | 128k | Yes |
| llama.cpp | `Llama-3.1-8B-Q4_K_M.gguf` | 8B | 128k | Yes |
| LM Studio | `qwen/qwen3-8b` | 8B | 128k | Yes |
| LM Studio | `qwen/qwen3-14b` | 14B | 128k | Yes |

### Hardware guide

| Model size | Minimum VRAM | Example GPUs |
|---|---|---|
| 7-8B parameters | 6-8 GB | RTX 3060, RX 6700 XT |
| 14B parameters | 10-12 GB | RTX 3080, RX 6800 XT |
| 32-35B parameters | 20-24 GB | RTX 3090, RTX 4090 |
| 70B parameters | 40 GB+ | Professional GPU or CPU offload |

CPU-only inference works but is significantly slower. A GPU is strongly
recommended for models 14B and above.

---

## Ollama

- **Install:** <https://ollama.com/download>
- **Docs:** <https://github.com/ollama/ollama/blob/main/docs/faq.md>
- **API reference:** <https://github.com/ollama/ollama/blob/main/docs/api.md>
- **Model library:** <https://ollama.com/library>

Ollama is the simplest option - it handles model downloading, storage,
quantisation, and serving in a single command-line tool. It automatically
uses your GPU if one is available and falls back to CPU otherwise.

### Install

```bash
curl -fsSL https://ollama.com/install.sh | sh
```

### Start the server

On Linux, Ollama runs as a systemd service after install and starts
automatically on boot:

```bash
ollama serve
```

### Network access

By default Ollama only listens on `127.0.0.1:11434`. If your LLM server is on
a different machine from where you run the Copilot CLI, set `OLLAMA_HOST`
before starting:

```bash
# Export in your shell, or add to the systemd service override:
# /etc/systemd/system/ollama.service.d/override.conf
# [Service]
# Environment="OLLAMA_HOST=0.0.0.0"
export OLLAMA_HOST=0.0.0.0
ollama serve
```

### Pull a model

```bash
ollama pull qwen3.6:35b          # 35B MoE, 128k context - default model
ollama pull qwen3:14b            # 14B, 128k context
ollama pull qwen2.5-coder:14b    # code-optimised, 128k context
ollama pull llama3.1:8b          # lightweight, 128k context
```

### Verify model capabilities

```bash
./copilot-local.sh --backend ollama --list-models
```

### Launch

```bash
# Ollama on the same machine (URL from .env)
./copilot-local.sh --backend ollama --model qwen3.6:35b

# Ollama on a remote machine
./copilot-local.sh --backend ollama --base-url http://<your-server-ip>:11434 \
    --model qwen3.6:35b
```

The script automatically appends `/v1` to the Ollama URL - provide only the
host and port.

---

## llama.cpp

- **Releases:** <https://github.com/ggerganov/llama.cpp/releases>
- **Server docs:** <https://github.com/ggerganov/llama.cpp/blob/master/examples/server/README.md>
- **Model source (GGUF):** <https://huggingface.co/models?library=gguf>

llama.cpp is a highly optimised inference engine for GGUF-quantised models.
It supports CPU, CUDA (NVIDIA), ROCm (AMD), and Vulkan.
The server binary is called `llama-server`.

### Install

Download a pre-built release for your platform from the releases page. Choose
the build that matches your hardware:

| Build archive | Hardware |
|---|---|
| `llama-*-bin-linux-cuda-cu12.x-x64.zip` | Linux - NVIDIA GPU (CUDA 12.x) |
| `llama-*-bin-linux-x64.zip` | Linux - CPU only |

Extract the archive and add `llama-server` to your `PATH`, or run it directly
by full path.

### Download a model

Models are GGUF files from Hugging Face. Recommended quantisation levels:

| Quantisation | Quality | VRAM usage | Best for |
|---|---|---|---|
| `Q4_K_M` | Good | Low | General use - best balance |
| `Q6_K` | Better | Medium | Higher accuracy |
| `Q8_0` | Best | High | Near-lossless quality |

Download via `huggingface-cli`:

```bash
pip install huggingface_hub

# Example: Qwen3 14B Q4_K_M
huggingface-cli download Qwen/Qwen3-14B-GGUF Qwen3-14B-Q4_K_M.gguf \
    --local-dir ~/models

# Example: Qwen3.6 35B (MoE) Q4_K_M
huggingface-cli download unsloth/Qwen3-30B-A3B-GGUF Qwen3.6-35B-A3B-UD-Q4_K_M.gguf \
    --local-dir ~/models
```

### Start the server

```bash
# Local only (default - binds to 127.0.0.1)
llama-server --model ~/models/Qwen3-14B-Q4_K_M.gguf --port 28080

# Network accessible
llama-server --model ~/models/Qwen3-14B-Q4_K_M.gguf --port 28080 --host 0.0.0.0

# With NVIDIA GPU acceleration and custom context size
llama-server --model ~/models/Qwen3-14B-Q4_K_M.gguf --port 28080 \
    --host 0.0.0.0 --n-gpu-layers 99 --ctx-size 65536
```

`--n-gpu-layers 99` offloads all layers to the GPU. Reduce if you run out of
VRAM. `--ctx-size` sets the context window - set this to at least your
`MAX_PROMPT_TOKENS` value.

### Verify model capabilities and launch

```bash
./copilot-local.sh --backend llamacpp --list-models

./copilot-local.sh --backend llamacpp \
    --base-url http://<your-server-ip>:28080/v1 \
    --model Qwen3-14B-Q4_K_M.gguf
```

The model name passed to `--model` must exactly match the ID the server reports
in `/v1/models` - use `--list-models` to confirm.

---

## LM Studio

- **Install:** <https://lmstudio.ai/>
- **Local server docs:** <https://lmstudio.ai/docs/local-server>
- **API reference:** <https://lmstudio.ai/docs/api/rest-api>

LM Studio provides a graphical interface for discovering, downloading, and
serving models. It is the easiest option if you prefer not to use the command
line for model management.

### Install

Download the installer for your OS from <https://lmstudio.ai/>. LM Studio
supports Windows and Linux.

### Download a model

1. Open LM Studio and go to the **Discover** tab (magnifying glass icon).
2. Search for a model that supports tool use - recommended: `qwen3`, `llama-3.1`.
3. Select a quantisation level (`Q4_K_M` is a good default) and click **Download**.

### Start the local server

1. Go to the **Developer** tab (the `<->` icon in the left sidebar).
2. Select the model you want to serve from the model dropdown at the top.
3. Click **Load Model** and wait for it to load into memory.
4. Click **Start Server**. The server listens on `localhost:1234` by default.

### Allow network access

To connect from another machine, before clicking Start Server:

1. Expand the **Network** section in the server panel.
2. Change the bind address from `localhost` to `0.0.0.0`.
3. Note the port (default: `1234`).

Verify the server is accessible from another machine:

```bash
curl http://<your-lmstudio-ip>:1234/v1/models
```

### Verify model capabilities and launch

```bash
# List currently-loaded models
./copilot-local.sh --backend lmstudio --list-models

# /v1 is optional - appended automatically if omitted
./copilot-local.sh --backend lmstudio \
    --base-url http://<your-lmstudio-ip>:1234 \
    --model qwen/qwen3-8b
```

> **Model names:** LM Studio only lists models that are currently loaded - not
> everything on disk. The model ID must match exactly what the server reports.
>
> **Tool support:** LM Studio does not expose tool use capability via its API.
> Check the model card on Hugging Face to confirm the model supports function
> calling. Models in the `qwen3` and `llama-3.1` families are known to work.
