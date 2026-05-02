# Benchmark Results

All runs on:
- 2× NVIDIA RTX PRO 6000 Blackwell Workstation Edition (sm_120, 96 GB GDDR7 each, no NVLink)
- vLLM 0.19.2rc1.dev107
- PyTorch 2.11.0, CUDA 13.0, NCCL 2.28.9, driver 580.126.18
- Model: Qwen3-Coder-Next 80B-A3B (Mixture-of-Experts: 80B total, 10/512 experts active per token)

Methodology: 1 warmup discarded + 3 timed runs averaged. Identical 45-token
prompt, `max_tokens=300`, `temperature=0` for reproducibility. Times include
both prefill and decode (end-to-end request latency).

## 1. Quantization × Tensor-Parallel matrix

| # | Quant         | TP | Avg tok/s | GPU mem/rank | Quality vs FP16 | Notes                                        |
|---|---------------|----|-----------|--------------|-----------------|----------------------------------------------|
| A | INT4 GPTQ-Mln | 2  | 174.96    | 25 GB        | ~95%            | the config this repo unblocks                |
| B | INT4 GPTQ-Mln | 1  | **157.70** | 56 GB        | ~95%            | slowest — single-card bandwidth bound        |
| C | FP8           | 2  | 174.95    | 49 GB        | ~99%            | matches A; PCIe SHM cost ≈ bandwidth gain    |
| D | FP8           | 1  | **176.55** | 87 GB        | ~99%            | **fastest** — Blackwell FP8 + zero comm      |

### Takeaways

- **TP=2 is not faster than TP=1 FP8 on this hardware.** PCIe SHM transport
  overhead from `NCCL_P2P_DISABLE=1` cancels out the bandwidth doubling for
  this MoE model. TP=2 is needed when the model doesn't fit one card, not
  for speed.
- **FP8 ≈ INT4 throughput at this size.** Blackwell's native FP8 tensor
  cores compensate for INT4-Marlin's smaller weight footprint. Pick FP8 if
  quality matters (≤0.5% MMLU drop vs INT4's 1–3%).
- **MoE makes weight size matter less than expected.** Only 10/512 experts
  active per token, so the bandwidth difference between 47 GB (INT4) and
  75 GB (FP8) of total weights is amortized.

## 2. Power limit sweep — FP8 TP=1 (the fastest config)

| Power cap | Avg tok/s | Actual draw | GPU clock | Verdict        |
|-----------|-----------|-------------|-----------|----------------|
| 150W      | 126.70    | 149.7 W (capped) | 1447 MHz | **chokes the card** |
| **300W**  | **176.47** | 255 W       | 2812 MHz  | sweet spot     |
| 400W      | 176.77    | 255 W       | 2805 MHz  | identical      |
| 600W      | 175.87    | 257 W       | 2805 MHz  | wasted ceiling |

### Takeaways

- The card never wants more than ~255 W during inference. **Anything above
  300W is wasted ceiling.** Anything below 300W chokes the boost clock.
- LLM token generation is **memory-bandwidth bound, not compute bound.**
  The GPU spends most cycles waiting on GDDR7 reads — raising the power
  cap doesn't make memory faster.
- 150W is *physically* a valid power level for this card, but functionally
  too low for inference: the card can't sustain its needed clock.
- Recommended cap: **300W per card.** Same throughput as default 600W,
  ~150W less heat, longer hardware life.

See `gpu-power-limit.service` to apply on boot.

## 3. Reproducibility notes

These are end-to-end numbers (curl-to-curl). They include HTTP overhead,
JSON parsing, and prefill — they are NOT a pure decode benchmark. For
decode-only numbers, use vLLM's built-in `--profile` or `lm-eval` with a
longer generation length to amortize prefill.

The benchmark is deliberately small (45-token prompt, 300-token max) to
keep variance low across runs. Standard deviation across the 3 timed runs
in every config above was under 0.5 tok/s, so the rankings are robust.
