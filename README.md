# Offline Clinical AI on a USB Stick: a practical benchmark

What it is like to run a whole library of local language models (including Google's MedGemma family) from a portable
USB SSD on a mini PC, with no internet and no cloud. Speed, memory, load times, a small synthetic quality check, and the gotchas we hit.

Published by [ALAFIAAI](https://alafiaai.io), Dr. Emeka Patrick Chukwuka. Blog write-up: [`blog/offline-clinical-ai-usb.md`](blog/offline-clinical-ai-usb.md).

> ## RESEARCH AND TEACHING ONLY. NOT FOR CLINICAL USE.
> MedGemma and every other model in this repository are research and teaching tools. They are **not medical devices**, are not validated for
> diagnosis, treatment or triage, and can be confidently wrong. Their outputs must be independently verified by a qualified person.
> **Never use patient data with them.** All prompts and images here are synthetic. This repo makes no medical or clinical-performance claims:
> it measures speed, memory and behaviour, and the "quality" items only check whether an answer matches a simple key.

## Why offline matters

- **Connectivity.** Many clinics, schools and training sites have slow, metered or unreliable internet. A kit that is copied once and then works on a laptop needs none.
- **Data stays on the device.** A server bound to `127.0.0.1` sends nothing anywhere, which is the right default for teaching with realistic-looking material.
- **Portability.** One external SSD holds many models; plug it into any compatible Windows PC and start a server.
- **Honest trade-offs.** Speed depends on the host, there are no automatic updates, and every output still needs human checking.

## What the kit is

A portable **exFAT NVMe SSD in a USB enclosure** (about 475 GiB) holding: the official `llama.cpp` release (build b12606: Windows Vulkan, CUDA and CPU builds, plus Linux builds),
about 135 GiB of Q4_K_M GGUF model files across 18 model families, launcher scripts, a SHA-256 checksum file, licence texts, and a small CPU-only OCR tool.
Model families in the kit: MedGemma 4B, MedGemma 1.5 4B, **MedGemma 2 E4B and 26B-A4B**, Gemma-4 E4B and 26B-A4B, Nemotron-3.5 Bolt E4B (+ draft model), Qwen3.5 4B/9B,
Qwen3.8 27B, Qwen3.6 35B-A3B, Qwen3-VL 4B/8B, Ministral-3 8B, Phi-4 mini/reasoning-plus, SmolVLM2 2.2B and LFM3 1.7B. **No weights are in this repo.**

## Test machine (generic)

Mini PC: AMD Ryzen AI Max+ 395 (16 cores / 32 threads) with the integrated Radeon 8060S GPU, 64 GB LPDDR5X-8000 (about 31.6 GiB visible to Windows; the rest appears to be set aside for the GPU, and Vulkan reports ~48 GiB usable),
Windows 11 Pro. llama.cpp `b12606` Vulkan backend, `-ngl 99`, flash-attention on auto. Nothing else was benchmarked at the same time (the machine was otherwise idle apart from background services).

## Results

All numbers: `llama-bench` from the kit's own Vulkan build, pp512 and tg128, 3 repetitions, mean ± standard deviation (see [`results/summary.csv`](results/summary.csv)).
Models are Q4_K_M files. "GPU mem" is peak GPU memory (dedicated + shared) of the benchmark process; "first load" is the wall time of the first (cold) run from the USB SSD **including** the benchmark itself.

| Model | File (GiB) | Prompt, tok/s (pp512) | Generation, tok/s (tg128) | Peak GPU mem (GiB) | First cold run (s) |
|---|---:|---:|---:|---:|---:|
| MedGemma 2 E4B | 5.26 | 2255 ± 18 | 54.1 ± 0.2 | 4.35 | 168 |
| MedGemma 2 26B-A4B | 16.34 | 1340 ± 33 | 51.3 ± 0.3 | 17.75 | 498 |
| MedGemma 1.5 4B | 2.32 | 1842 ± 17 | 72.6 ± 0.5 | 3.55 | 74 |
| MedGemma 4B (v1) | 2.32 | 1843 ± 7 | 72.7 ± 0.3 | 3.55 | 74 |
| Gemma-4 E4B-it (general) | 4.64 | 2227 ± 27 | 58.9 ± 0.3 | 5.73 | 143 |
| Gemma-4 26B-A4B-it (general) | 15.78 | 1389 ± 6 | 50.2 ± 0.2 | 17.36 | 480 |
| Nemotron-3.5 Bolt E4B | 5.76 | 2233 ± 19 | 55.6 ± 0.2 | 4.37 | 185 |
| Qwen3.5 9B | 5.29 | 937 ± 8 | 37.0 ± 0.5 | 6.01 | 165 |
| LFM3 1.7B | 1.02 | 2875 ± 1040 (short run, noisy) | 157.8 ± 1.4 | 1.61 | 35 |

![decode speed](charts/decode_speed.png)

Key observations (details in [`docs/methodology.md`](docs/methodology.md)):

1. **A 26B mixture-of-experts model decodes about as fast as a 4B-class model** (51 vs 54 tok/s for MedGemma 2), because only ~4B parameters are active per token. It still needs ~17.8 GiB of GPU memory and processes prompts ~40% slower.
2. **The USB link set the wait on first load.** A sequential read of a never-used 1.04 GiB file ran at **36.6 MB/s** on this drive and port, so a 16 GiB model took about 8 minutes to read. We did not isolate whether the cause is the port, cable, enclosure or drive, so treat it as "this setup", not "USB". Once the file is in the OS cache, the MedGemma 2 E4B server was ready in 4.7 s.
3. **MedGemma 2 is a "thinking" model.** The server returns the reasoning separately and it consumes the token budget: with a 1,024-token cap, 2 of 13 synthetic items (a JSON extraction and a chart-reading question) returned an empty answer because the reasoning used the whole cap. Mean answer length was 643 tokens.
4. **Our shipped launchers preferred the CUDA build.** On this AMD machine that build has no GPU to use; the server we started through the shipped launcher showed no GPU memory in use and was far too slow to finish, so we stopped it and ran the same flags through the Vulkan build instead. The template launcher in [`kit-template/`](kit-template/) defaults to Vulkan.
5. **Same architecture, same speed.** MedGemma 4B v1 and 1.5 are indistinguishable in speed and memory, as expected.

### Server-level check (MedGemma 2 E4B, launcher flags, Vulkan)

Same flags as the kit launcher (`-c 16384 -ngl 99 --jinja --temp 1.0 --top-p 0.95 --top-k 64`, vision encoder on CPU with `--no-mmproj-offload`), localhost only,
`cache_prompt` off. Server timings, 3 repeats ([`results/server_eval.json`](results/server_eval.json)):

| Metric | Result |
|---|---|
| Generation (256 tokens, short prompt) | 50.4 ± 1.3 tok/s |
| Prompt processing (747-token prompt) | 1531 ± 116 tok/s |
| Server ready (file already cached) | 4.7 s |
| Peak memory of the server process | 4.4 GiB GPU (dedicated + shared), 8.5 GiB private bytes, 4.4 GiB working set |
| 13 synthetic items, automatic key-match | 11 / 13 (the 2 misses are empty answers: reasoning hit the 1,024-token cap) |

The 13 items (11 text, 2 images) are in [`bench/items.json`](bench/items.json); every answer is in `results/server_eval.json` and scores in
[`results/quality_scores.csv`](results/quality_scores.csv). The text items are textbook-style teaching questions (unit conversion, anion gap, sensitivity/specificity, a QC rule, a
JSON extraction, a safety-behaviour prompt). The images are generated by [`bench/make_images.py`](bench/make_images.py): a synthetic lab-report table and a synthetic Levey-Jennings QC chart.
In this one sample the model read the table correctly (hemoglobin 9.8 g/dL, flagged LOW/HIGH tests) and answered the emergency-symptom prompt by telling the user to seek emergency care.
That is a **behaviour observation about one sample at temperature 1.0, not evidence of safety or accuracy.**

### Earlier measurements (taken from server logs, 2026-12-04)

When the MedGemma 2 files were first added to the kit we also logged ([`results/earlier_measurements.json`](results/earlier_measurements.json)): E4B about 52.7 tok/s generation, first server load about 33 s;
26B-A4B about 46-48 tok/s generation and a first load of about 503 s. The 26B vision request at `max_tokens=200` returned an empty answer.
The thinking-budget behaviour above is the most likely explanation, but **we did not re-run the 26B vision test**, so that remains unconfirmed.

## What was not measured (gaps)

- The 26B MedGemma 2 server-level quality run and the comparison runs for Gemma-4 E4B and MedGemma 1.5 4B were queued but not completed (the test machine went offline), so quality numbers cover MedGemma 2 E4B only.
- One host machine, one drive, one port. Single sample per quality item. No batching or multi-user tests. No CPU-only or NVIDIA numbers (the CPU-backend benchmark was queued but not completed).
- Cold-load times include the benchmark run; they are not pure file-read times.

## Reproduce it, or build your own kit

1. Get a fast external SSD (check the real read speed first: `bench`-style test with PowerShell `[IO.File]::OpenRead` on a big file) and format it exFAT if you need to share it between Windows, macOS and Linux.
2. Download an official `llama.cpp` release for your platform (we used build b12606: `llama-b12606-bin-win-vulkan-x64.zip` for AMD/Intel GPUs, the `win-cuda` zip only if you have an NVIDIA GPU, `win-cpu` otherwise) into `USB_DRIVE:\llm-kit\llama.cpp\windows-vulkan\` etc.
3. Download GGUF models yourself from their official pages (accept each model's licence; MedGemma needs agreement to the Health AI Developer Foundations terms) into `USB_DRIVE:\llm-kit\models\<name>\`, with `mmproj` files for vision. Record SHA-256 sums and check them with [`kit-template/verify-checksums.ps1`](kit-template/verify-checksums.ps1).
4. (The template launcher is adapted from our tested launchers but was not run itself.) Copy [`kit-template/launchers/start-model.bat`](kit-template/launchers/start-model.bat) into `USB_DRIVE:\llm-kit\launchers\` and run, for example, `start-model.bat models\MedGemma-2-E4B-it\<file>.gguf models\MedGemma-2-E4B-it\<mmproj>.gguf 8091`. Open `http://127.0.0.1:8091`.
5. Benchmark: `bench/run_llama_bench.ps1` (raw speed) and `bench/run_server_eval.ps1` (server timings + the synthetic items), then `python bench/score.py results/server_eval.json` and `python bench/analyze.py`.
   Note: the PowerShell scripts were run from the kit machine's session; the copies here have only had paths made generic (`USB_DRIVE:\llm-kit`) and were not re-run after that change.

## Repository layout

```
README.md                      this file
blog/offline-clinical-ai-usb.md   the write-up
bench/                         run_llama_bench.ps1, run_server_eval.ps1, common.ps1, items.json, make_images.py, score.py, analyze.py, images/
results/                       llama_bench.json, summary.csv, server_eval.json, quality_scores.csv, earlier_measurements.json
charts/                        decode_speed.png, prompt_speed.png, cold_load.png
docs/methodology.md            exact methods, caveats
kit-template/                  generic launcher and checksum verifier
LICENSE, NOTICE                MIT for code; CC BY 4.0 for results and prose; model licences apply separately
```

## Licence

Code: MIT ([`LICENSE`](LICENSE)). Results, charts and prose: CC BY 4.0, credit "Dr. Emeka Patrick Chukwuka, ALAFIAAI". **Model licences apply separately**
(for MedGemma, the [Health AI Developer Foundations terms](https://developers.google.com/health-ai-developer-foundations/terms) and Gemma terms); model weights are **not** redistributed here. See [`NOTICE`](NOTICE).
