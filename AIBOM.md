# AI Bill of Materials (AIBOM)

**Project:** GHCPCLI Local
**Date:** 31/05/2026

This document inventories all AI components used by this project  -  inference
engines, model sources, and the verified models known to work with the GitHub
Copilot CLI. Models are user-selected and not bundled with this project.

---

## AI Services

### GitHub Copilot CLI

| Attribute | Value |
|---|---|
| Component | GitHub Copilot CLI |
| Version | 1.0.56 |
| Provider | GitHub (Microsoft) |
| Role | AI coding assistant  -  orchestrates tool calls, file operations, and shell commands |
| Deployment | Installed via `curl -fsSL https://gh.io/copilot-install \| bash` |
| Inference | Redirected to a local backend by this project; no cloud inference used in offline mode |
| Terms | <https://docs.github.com/en/site-policy/github-terms/github-terms-for-additional-products-and-features> |

---

## Inference Engines

These are the local LLM servers that execute model inference. At least one must
be running. They serve an OpenAI-compatible API that Copilot CLI connects to.

### Ollama

| Attribute | Value |
|---|---|
| Component | Ollama |
| Version tested | 0.24.0 |
| Provider | Ollama Inc. |
| Licence | MIT |
| Role | Local inference server  -  downloads, manages, and serves GGUF/safetensors models |
| API | OpenAI-compatible at `http://<host>:11434/v1` (appended automatically by this project) |
| Model source | Ollama model library: <https://ollama.com/library> |
| Project URL | <https://ollama.com> |
| Source code | <https://github.com/ollama/ollama> |

### llama.cpp (`llama-server`)

| Attribute | Value |
|---|---|
| Component | llama.cpp server |
| Version tested | build b1-d6588da |
| Provider | Georgi Gerganov and contributors |
| Licence | MIT |
| Role | Local inference server for GGUF quantised models |
| API | OpenAI-compatible at `http://<host>:<port>/v1` |
| Model source | Hugging Face Hub (user-provided GGUF files) |
| Project URL | <https://github.com/ggerganov/llama.cpp> |
| Server docs | <https://github.com/ggerganov/llama.cpp/blob/master/examples/server/README.md> |

### LM Studio

| Attribute | Value |
|---|---|
| Component | LM Studio |
| Version tested | varies (user-installed) |
| Provider | LM Studio Inc. |
| Licence | Proprietary (LM Studio EULA) |
| Role | GUI-based local inference server with model management |
| API | OpenAI-compatible at `http://<host>:1234/v1` |
| Model source | Hugging Face Hub (downloaded via LM Studio UI) |
| Project URL | <https://lmstudio.ai> |
| API docs | <https://lmstudio.ai/docs/local-server> |

---

## Default Models

These are the three default models configured in `copilot-local.sh`. They are
not bundled  -  users download them independently from the sources listed.

| Backend | Model | Parameters | Context | Tool use | Quantisation | Licence | Source |
|---|---|---|---|---|---|---|---|
| Ollama | `qwen3.6:35b` | 35B (MoE) | 128k | Yes | Q4_K_M | Apache 2.0 | <https://ollama.com/library/qwen3.6> |
| llama.cpp | `Qwen3.6-35B-A3B-UD-Q4_K_M.gguf` | 35B (MoE) | 128k | Yes | Q4_K_M | Apache 2.0 | <https://huggingface.co/unsloth/Qwen3-30B-A3B-GGUF> |
| LM Studio | `qwen/qwen3-8b` | 8B | 128k | Yes | varies | Apache 2.0 | <https://huggingface.co/Qwen/Qwen3-8B> |

---

## Model Selection Requirements

All models used with Copilot CLI must meet these requirements:

| Requirement | Minimum | Recommended | How to verify |
|---|---|---|---|
| Tool use / function calling | Required | Required | Ollama/llama.cpp: checked automatically by `--list-models`. LM Studio: check model card manually |
| Context window | 32 768 tokens | 65 536+ tokens | Shown in `--list-models` output |

---

## Data Flow

```
User prompt
    │
    ▼
GitHub Copilot CLI (local process)
    │  OpenAI-compatible API (HTTP)
    ▼
Local inference engine (Ollama / llama.cpp / LM Studio)
    │  model weights loaded from local disk
    ▼
LLM model (GGUF / safetensors  -  runs entirely on local hardware)
    │
    ▼
Response → Copilot CLI → tool calls → file/shell operations
```

No data is sent to external AI services when `COPILOT_OFFLINE=true` (the
default). All inference runs on the local machine or a machine on the local
network.

---

## Responsible AI Notes

- All models listed above are open-weight models released under permissive
  licences (Apache 2.0, MIT, or Meta Llama community licences).
- Models run entirely on-premises  -  no prompts, code, or responses leave the
  local network.
- Users are responsible for complying with the licence terms of the specific
  model weights they download and use.
- Model outputs should be reviewed before being applied  -  Copilot CLI tool
  calls (file writes, shell commands) can modify the local filesystem.
