"""Build results/summary.csv and the charts from results/llama_bench.json, results/server_eval.json and results/quality_scores.csv.
Run from the repo root:  python bench/analyze.py     (needs matplotlib)
"""
import csv, json, os
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

R = "results"; C = "charts"; os.makedirs(C, exist_ok=True)
bench = json.load(open(f"{R}/llama_bench.json", encoding="utf-8"))

with open(f"{R}/summary.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.writer(f)
    w.writerow(["model", "file_size_gib", "backend", "pp512_tok_s", "pp512_sd", "tg128_tok_s", "tg128_sd", "peak_gpu_gib", "peak_private_gib", "cold_first_load_s"])
    for b in bench:
        w.writerow([b["display"], b["size_gib"], b["backend"], b["pp512"], b["pp512_sd"], b["tg128"], b["tg128_sd"], b["peak_gpu_gib"], b["peak_private_gib"], b["wall_s"]])

vk = [b for b in bench if b["backend"] == "Vulkan"]
vk.sort(key=lambda b: b["tg128"])
col = ["#c0392b" if "MedGemma" in b["display"] else "#7f8c8d" for b in vk]

fig, ax = plt.subplots(figsize=(8, 4.6))
ax.barh([b["display"] for b in vk], [b["tg128"] for b in vk], xerr=[b["tg128_sd"] for b in vk], color=col)
ax.set_xlabel("generation speed, tokens/s (llama-bench tg128, mean of 3)")
ax.set_title("Decode speed from the USB kit on one mini PC (Vulkan, Q4_K_M)")
for y, b in enumerate(vk): ax.text(b["tg128"] + 1.5, y, f'{b["tg128"]:.0f}', va="center", fontsize=8)
plt.tight_layout(); plt.savefig(f"{C}/decode_speed.png", dpi=140); plt.close()

vk.sort(key=lambda b: b["pp512"])
fig, ax = plt.subplots(figsize=(8, 4.6))
ax.barh([b["display"] for b in vk], [b["pp512"] for b in vk], color=["#c0392b" if "MedGemma" in b["display"] else "#7f8c8d" for b in vk])
ax.set_xlabel("prompt processing, tokens/s (llama-bench pp512)")
ax.set_title("Prompt-processing speed")
plt.tight_layout(); plt.savefig(f"{C}/prompt_speed.png", dpi=140); plt.close()

vk.sort(key=lambda b: b["wall_s"])
fig, ax = plt.subplots(figsize=(8, 4.6))
ax.barh([b["display"] for b in vk], [b["wall_s"] / 60 for b in vk], color="#2c3e50")
ax.set_xlabel("minutes: first (cold) load from the USB SSD + the benchmark itself")
ax.set_title("The USB link, not the GPU, sets the wait on first load")
plt.tight_layout(); plt.savefig(f"{C}/cold_load.png", dpi=140); plt.close()

print("done")
