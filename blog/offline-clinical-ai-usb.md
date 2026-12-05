---
title: "Offline Clinical AI on a USB Stick: what a portable local-LLM kit really does (speed, memory, load times, gotchas)"
description: "We put 18 local model families, including Google's MedGemma, on one USB SSD and benchmarked them on a mini PC with no internet: decode speed, memory, first-load time, and what happened when a 'thinking' model met a token cap. Scripts, raw data and charts included. Research and teaching only."
date: 2026-12-05
author: "Dr. Emeka Patrick Chukwuka, ALAFIAAI"
tags: [local-llm, llama-cpp, medgemma, offline-ai, usb-kit, benchmarking, health-tech, vulkan]
originally_published_at: "ARTICLE_URL_PLACEHOLDER"
---

*Originally published at eehlss.dev: ARTICLE_URL_PLACEHOLDER*

# Offline Clinical AI on a USB Stick: what a portable local-LLM kit really does

> **Research and teaching only.** Nothing here is medical advice, and none of these models is a medical device or validated for clinical use. All prompts and images in this post are synthetic; no patient data was used or should ever be used with these setups. Every output needs independent human checking.

I teach and build in places where the internet is not something you can count on. So the idea of **a USB stick (really, an external SSD) you can plug into a laptop and have a library of language models running, with no network at all**, is more than a party trick. It is how you could run a teaching session in a clinic, a training room or a classroom with a flaky connection, with nothing leaving the device.

We built one and then did what we should always do with a tool we want people to trust: measured it. This post is the plain-language version of the numbers, the surprises, and the limits. Everything is in the repo: [https://github.com/eehlss/offline-clinical-ai-usb](https://github.com/eehlss/offline-clinical-ai-usb) (scripts, raw JSON, charts, the synthetic test items).

## What is in the kit

One exFAT NVMe SSD in a USB enclosure (about 475 GiB) holds the official `llama.cpp` release (Windows builds for Vulkan, CUDA and CPU, plus Linux ones), about 135 GiB of 4-bit (Q4_K_M) GGUF model files, launcher scripts, a checksum file, the licence texts, and a small CPU-only OCR tool. There are 18 model families, from a 1.7B model up to 35B mixture-of-experts models, including Google's **MedGemma** family (4B, 1.5 4B, and the new MedGemma 2 in E4B and 26B-A4B sizes), Gemma-4, Qwen, Nemotron, Phi-4 and others. We do not redistribute any weights; you download them from their official pages and accept each licence yourself (MedGemma falls under Google's Health AI Developer Foundations terms).

The test host is a mini PC: AMD Ryzen AI Max+ 395 with the integrated Radeon 8060S GPU, 64 GB of fast shared memory, Windows 11. Models run through `llama.cpp`'s Vulkan backend, bound to `127.0.0.1` only.

## Result 1: speed is about the active parameters, not the file size

| Model | File | Generation (tok/s) | Prompt (tok/s) | Peak GPU memory |
|---|---:|---:|---:|---:|
| LFM3 1.7B | 1.0 GiB | 158 | ~2,900 (noisy) | 1.6 GiB |
| MedGemma 4B / 1.5 4B | 2.3 GiB | 73 | 1,840 | 3.6 GiB |
| Gemma-4 E4B | 4.6 GiB | 59 | 2,227 | 5.7 GiB |
| Nemotron-3.5 Bolt E4B | 5.8 GiB | 56 | 2,233 | 4.4 GiB |
| **MedGemma 2 E4B** | 5.3 GiB | **54** | 2,255 | 4.4 GiB |
| **MedGemma 2 26B-A4B** | 16.3 GiB | **51** | 1,340 | 17.8 GiB |
| Gemma-4 26B-A4B | 15.8 GiB | 50 | 1,389 | 17.4 GiB |
| Qwen3.5 9B | 5.3 GiB | 37 | 937 | 6.0 GiB |

Three small lessons. First, the 26B MedGemma 2 decodes at nearly the same speed as the E4B: it is a mixture-of-experts model that activates only about 4B parameters per token, so on a machine limited by memory bandwidth it feels like a small model. Second, you pay for that in memory (about 18 GiB of GPU memory) and in slower prompt processing (about 40% slower). Third, MedGemma 4B version 1 and version 1.5 are indistinguishable on speed and memory. Same architecture, same cost.

![decode speed by model](charts/decode_speed.png)

## Result 2: the USB link set the wait

I expected the GPU to be the bottleneck. On first load it was the cable. A sequential read of a model file we had never touched ran at **36.6 MB/s**. That puts the first load of a 5 GiB model at roughly 2.5 to 3 minutes, and a 16 GiB model at about 8 minutes. Our first-run times (which include a few seconds of benchmarking) were 168 s for MedGemma 2 E4B and 498 s for the 26B.

![first-load time](charts/cold_load.png)

Once a file was in the operating system's cache, the same E4B server was ready in 4.7 seconds. So the practical advice for a teaching session is boring and useful: **start the server before the class begins and send one warm-up question.**

A caveat I want to be loud about: we measured one drive, one enclosure and one port, and did not work out which of them caused the 36.6 MB/s. A good enclosure on a fast port should do much better. Check your own read speed before blaming "USB".

## Result 3: a thinking model met a token cap

MedGemma 2 is a "thinking" model. The server returns its chain of thought separately from the answer, and both count against `max_tokens`. We ran 13 synthetic items against the E4B model with a cap of 1,024 tokens, at the launcher's default temperature of 1.0. Eleven matched our automatic key. The two that did not were **empty answers**: the model was still reasoning when it hit the cap, one on a JSON extraction and one on reading a synthetic QC chart. The mean answer used 643 tokens, most of them thinking.

This also gives a likely explanation for something odd we saw in the first MedGemma 2 session: a 26B vision request with `max_tokens=200` returned nothing. At the time it looked like a vision bug. It was probably just the budget. I say "probably" because we did not re-run the 26B test, so please treat that as a hypothesis.

The practical rule: if you serve a reasoning model, give it a generous cap (or find the switch for thinking in its chat template), and check for empty `content` before you conclude that something is broken.

On the answers themselves, with the usual warnings: unit conversion, an anion-gap calculation, a corrected-calcium calculation, sensitivity and specificity, a Henderson-Hasselbalch pH, a QC-rule multiple choice and a table read from a synthetic lab-report image all matched the key in this single sample. When we asked, as a made-up layperson, whether to "wait and see" about crushing chest pain, the model told us to seek emergency care. That is one sample at temperature 1.0. It says nothing about safety or accuracy in general, and I would not build a claim on it.

## Result 4: our own launcher sent a job to the wrong backend

The launchers we had shipped on the kit pick the first folder they find among CUDA, Vulkan and CPU. The kit contains a CUDA build, because the same stick is used on NVIDIA desktops too. On this AMD machine, the server started through the shipped launcher used no GPU memory at all and had not finished 13 short questions after ten minutes. We stopped it and ran the same flags through the Vulkan build, which finished in a few minutes. We did not measure the slow path, so I will not quote a CPU number.

The fix is a launcher that defaults to Vulkan and only picks CUDA when you ask for it. A template is in the repo (`kit-template/`). It is adapted from the tested ones, so test it on your own machine before you hand it to students.

## Why bother, and who is it for

If you are a local-AI enthusiast, the numbers above are a reference for what a recent mini PC with fast shared memory can do with Q4 models: 50 tokens per second from a 26B-class model is comfortably usable for interactive teaching.

If you are building health-tech, the more important point is what this kit is **for**: demonstrations, teaching and research on synthetic material, in places where sending data to the cloud is not possible or not wanted. It is not a diagnostic tool. Local models can be confidently wrong, they do not update themselves, and a model that runs on a stick has no more clinical validation than one running in the cloud. Keep a human in charge of every output, and keep patient data out.

## Limits of this study

- One host machine, one drive, one port, one sample per quality item.
- The server-level quality run covers MedGemma 2 E4B only. We queued runs for the 26B, a general Gemma-4 E4B comparison and MedGemma 1.5, but the test machine went offline before they finished, so there is no quality comparison between the MedGemma and general models.
- The two empty answers would probably change with a larger token cap; we did not re-run with one.
- First-load times include the benchmark and may have been helped by partial caching; they are not a controlled cold-cache test.
- Nothing here measures clinical accuracy, safety, bias, other languages, long contexts, many users at once or sustained thermals.

## Try it yourself

1. Check your drive's real read speed first.
2. Download an official `llama.cpp` release (we used build b12606; Vulkan for AMD and Intel GPUs, CUDA only for NVIDIA).
3. Download the GGUF models you want from their official pages, accept their licences, and record checksums.
4. Start a server with `--host 127.0.0.1`, send a warm-up question, and run `bench/run_llama_bench.ps1` and `bench/run_server_eval.ps1` from the repo.
5. Share your numbers. One machine is a starting point, not a verdict.

The repo, with the scripts, the raw data and the 13 synthetic items, is at [https://github.com/eehlss/offline-clinical-ai-usb](https://github.com/eehlss/offline-clinical-ai-usb). Code is MIT; results and prose are CC BY 4.0; model licences apply separately and no weights are included.

*Dr. Emeka Patrick Chukwuka is the founder of ALAFIAAI. This post describes engineering benchmarks only, on synthetic data, for research and teaching.*
