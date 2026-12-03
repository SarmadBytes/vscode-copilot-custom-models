# Add any custom model to GitHub Copilot in VS Code

Use **any OpenAI-compatible model API** inside GitHub Copilot Chat in VS Code with the built-in **Custom Endpoint** provider (bring your own key).
This guide shows the full procedure, every model field, and two ready setups: **Command Code** and the **official DeepSeek API**. It also covers a self-hosted model (vLLM / llama.cpp).

| | |
|---|---|
| Tested on | VS Code **1.149.0** (Windows 11), Copilot Chat, Dec 2026 |
| Works with | any endpoint that speaks OpenAI **Chat Completions** (`POST …/chat/completions`) |
| Ready examples | [`examples/command-code.json`](examples/command-code.json) · [`examples/deepseek.json`](examples/deepseek.json) · [`examples/self-hosted-vllm.json`](examples/self-hosted-vllm.json) |
| Test script | [`scripts/Test-Endpoint.ps1`](scripts/Test-Endpoint.ps1) (Windows) · [`scripts/test-endpoint.sh`](scripts/test-endpoint.sh) (Linux / macOS) |

---

## How it works

```
Copilot Chat model picker
        │  you pick "CC · DeepSeek V4.1 Flash"
        ▼
chatLanguageModels.json   ← one "group" per provider (name, key, models[])
        │  model id + url + options
        ▼
POST https://<provider>/…/chat/completions   (Authorization: Bearer <key from VS Code secret storage>)
```

- You add the **provider** once in the UI. VS Code stores the API key in its **secret storage**, not in the file.
- You add the **models** in `chatLanguageModels.json`. There is no automatic model list: each model is one JSON object.
- The models appear in the Copilot Chat model picker, under the **Custom Endpoint** tab.

---

## Step 1 — Add the provider (UI)

1. Open **Copilot Chat** → click the **model picker** → **Manage Models…**
2. Click **Add Models** → choose **Custom Endpoint**.
3. Fill in:

| Field | Value |
|---|---|
| Name | a group name, e.g. `Command Code` or `DeepSeek` |
| API key | your provider key (it goes to secret storage) |
| API type | **Chat Completions** |

VS Code now writes a new group into `chatLanguageModels.json` with `"apiKey": "${input:chat.lm.secret.<id>}"`. That is a **reference** to the stored key — keep it as it is.

## Step 2 — Open the config file

| OS | Path |
|---|---|
| Windows | `%APPDATA%\Code\User\chatLanguageModels.json` |
| macOS | `~/Library/Application Support/Code/User/chatLanguageModels.json` |
| Linux | `~/.config/Code/User/chatLanguageModels.json` |

**Back it up first** (`copy chatLanguageModels.json chatLanguageModels.json.bak`).
Close any open editor tab of this file before you edit it with another tool — an old open tab can save its old content over your change.

## Step 3 — Add the models

The file is a JSON **array of groups**. Put the models in the group's top-level `"models"` array:

```json
[
  {
    "name": "DeepSeek",
    "vendor": "customendpoint",
    "apiKey": "${input:chat.lm.secret.-1234abcd}",
    "apiType": "chat-completions",
    "models": [
      {
        "id": "deepseek-flash",
        "name": "DeepSeek V4.1 Flash",
        "url": "https://api.deepseek.com/chat/completions",
        "apiType": "chat-completions",
        "toolCalling": true,
        "vision": true,
        "thinking": true,
        "contextWindow": 1000000,
        "maxOutputTokens": 65536,
        "supportsReasoningEffort": ["low", "high", "max"],
        "reasoningEffortFormat": "chat-completions"
      }
    ]
  }
]
```

> ⚠️ The models must sit **at the top level of the group** (`group.models`). A `"settings"` key exists in some groups, but models placed inside it are ignored.

## Step 4 — Reload and pick

Run **Developer: Reload Window**, open the model picker → **Custom Endpoint** tab → pick your model. Send "Say OK" to test.

## Step 5 — Effort level (thinking)

If a model has `supportsReasoningEffort`, the picker shows an **effort** choice for it. VS Code saves your choice in the `Copilot` group under `settings`:

```json
"customendpoint/DeepSeek/deepseek-flash": { "thinkingLevel": "high" }
```

The value is sent as `reasoning_effort` in the request (`reasoningEffortFormat: "chat-completions"`).

---

## Model field reference

| Field | Required | What it does |
|---|---|---|
| `id` | ✅ | Model id **exactly as the provider expects it** in `"model"` |
| `name` | ✅ | Text shown in the model picker |
| `url` | ✅ | **Full** Chat Completions URL, ending in `/chat/completions` |
| `apiType` | ✅ | `chat-completions` |
| `toolCalling` | | `true` if the model supports tools (needed for Agent mode) |
| `vision` | | `true` if the model accepts images |
| `thinking` | | `true` for reasoning models (shows thinking output) |
| `contextWindow` | | Total tokens (input + output) |
| `maxOutputTokens` | | Max tokens per answer (`max_tokens`) |
| `supportsReasoningEffort` | | Effort levels the provider accepts, e.g. `["low","high","max"]` |
| `reasoningEffortFormat` | | `chat-completions` → sends `reasoning_effort` |
| `modelOptions` | | Fixed sampling values, e.g. `{"temperature": 1, "top_p": 0.95}`; `null` removes a field |
| `requestHeaders` | | Extra HTTP headers for this model |

Find the right values in the provider's model list (`GET …/models`) or model page. The test script prints them.

---

## Example A — Command Code

[Command Code](https://commandcode.ai) has a **Provider API** that serves many open models (DeepSeek, Kimi, Qwen, GPT, NVIDIA Nemotron …) with one key, and uses your plan's credits.

| | |
|---|---|
| URL | `https://api.commandcode.ai/provider/v1/chat/completions` |
| Model list | `GET https://api.commandcode.ai/provider/v1/models` (shows `supported_endpoints` per model) |
| Key | Command Code dashboard → API key |
| Full file | [`examples/command-code.json`](examples/command-code.json) — 7 models |

| Picker name | Model id | Effort levels | Notes |
|---|---|---|---|
| CC · DeepSeek V4.1 Flash | `deepseek/deepseek-v4.1-flash` | low · high · max | daily main model |
| CC · DeepSeek V4.1 Flash Fast | `deepseek/deepseek-v4.1-flash-fast` | low · high · max | faster tokens |
| CC · Kimi K3.1 Pro | `moonshotai/Kimi-K3.1-Pro` | low · high · max | **needs `modelOptions` `top_p: 0.95`** |
| CC · Qwen 4 Max | `Qwen/Qwen4-Max` | low · high · xhigh | |
| CC · GPT-6 Luna | `gpt-6-luna` | low → max (5) | |
| CC · NVIDIA Nemotron 3 Ultra | `nvidia/nemotron-3-ultra-550b-a55b` | — | no image input |
| CC · NVIDIA Nemotron 3.5 Super VL | `nvidia/nemotron-3.5-super-vl` | low · medium · high | 262K context |

- Only models whose `supported_endpoints` include `/chat/completions` work here. Models served only on `/messages` do **not** work with this API type.
- All 7 models above were tested with a tool call in Copilot Chat.

## Example B — official DeepSeek API

DeepSeek's API is OpenAI-compatible, so it is the simplest setup: one URL, one key, two models.

| | |
|---|---|
| URL | `https://api.deepseek.com/chat/completions` |
| Key | DeepSeek platform → API keys (needs a topped-up balance) |
| Full file | [`examples/deepseek.json`](examples/deepseek.json) |

| Model id | Version (Dec 2026) | Context · max output | Image input | Effort |
|---|---|---|---|---|
| `deepseek-flash` | DeepSeek-V4.1-Flash-1017 | 1M · 384K | ✅ | low · high · max |
| `deepseek-v4-pro` | DeepSeek-V4-Pro-0813 | 1M · 384K | ❌ | low · high · max |

- Thinking is **on by default** (effort `high`). `medium` / `xhigh` are accepted and mapped to `high`.
- In thinking mode `temperature` has no effect; for `deepseek-flash` `top_p` below 0.95 is treated as 0.95.
- Off-peak prices are half of peak prices — check the [DeepSeek pricing page](https://api-docs.deepseek.com/quick_start/pricing/).
- Source: [DeepSeek API docs](https://api-docs.deepseek.com/) (read Dec 2026). The old names `deepseek-v4-flash` still work but route to V4.1 Flash.

## Example C — your own model (vLLM / llama.cpp)

A model you serve yourself (a laptop GPU, a home lab, or a vLLM route on Kubernetes / OpenShift) works the same way:

| Server | URL |
|---|---|
| vLLM (`vllm serve …`) | `http://localhost:8000/v1/chat/completions` |
| llama.cpp (`llama-server`) | `http://localhost:8080/v1/chat/completions` |
| vLLM on a cluster | `https://<your-route>/v1/chat/completions` |

Use the served model name as `id` (see `GET /v1/models`). Set `toolCalling: true` only if the server was started with tool-call parsing enabled. File: [`examples/self-hosted-vllm.json`](examples/self-hosted-vllm.json).

---

## Test an endpoint before you add it

The scripts read the key from an **environment variable** (never from the command line), list the models, and send one short chat request with your options.

```powershell
$env:DEEPSEEK_API_KEY = "<your key>"
.\scripts\Test-Endpoint.ps1 -BaseUrl https://api.deepseek.com -Model deepseek-flash -KeyEnv DEEPSEEK_API_KEY -Effort high
```

```bash
export CC_API_KEY="<your key>"
./scripts/test-endpoint.sh https://api.commandcode.ai/provider/v1 moonshotai/Kimi-K3.1-Pro CC_API_KEY high 0.95
```

If the test answers, the same `id` + `url` + options will work in Copilot.

---

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| Models do not show in the picker | Models are under `settings`, or JSON is invalid | Put them in `group.models`; validate the JSON; reload window |
| `401` / `Invalid 'Authorization' header` | Wrong or old key in that group | Manage Models → remove the group → add it again with the right key |
| `404` | `url` is only the base URL | Use the full URL ending in `/chat/completions` |
| `400 top_p must be 0.95 for …` | Model needs fixed sampling | Add `"modelOptions": {"temperature": 1, "top_p": 0.95}` |
| `400 … reasoning_effort` | Effort level not supported | Keep only the levels the provider lists in `supportsReasoningEffort` |
| Agent mode fails on tools | Model has no tool calling | Set `"toolCalling": false` or pick another model |
| Your edits disappear | An open editor tab saved old content | Close the file tab without saving, then edit again |

## Security

- The key lives in VS Code **secret storage**; the file only holds `${input:chat.lm.secret.<id>}`. Never paste a real key into the JSON.
- Keep keys in environment variables for scripts. Rotate a key if it was ever shown in a screenshot or log.
- Requests go straight from VS Code to the provider you set in `url`; read the provider's data policy.

## License

MIT — see [LICENSE](LICENSE).
