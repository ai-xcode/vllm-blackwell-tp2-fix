# vLLM Tensor-Parallel Fix for RTX PRO 6000 Blackwell (PCIe-only, no NVLink)

> **Community-documented workaround. Not affiliated with NVIDIA, vLLM, or any
> model author. Use at your own risk. See [`DISCLAIMER.md`](DISCLAIMER.md).**

vLLM 0.19.x deadlocks during `--tensor-parallel-size 2` startup on dual
**Blackwell workstation cards connected over PCIe** (no NVLink). This repo
documents the two distinct deadlocks involved, the two-line workaround, and
benchmarks across four `quant × TP` configurations on real hardware.

Tracks upstream issue [vllm-project/vllm#33041](https://github.com/vllm-project/vllm/issues/33041),
which was closed without an in-tree fix. The workaround here is environmental
(NCCL transport flag + a `vllm serve` flag); no patches to vLLM source.

Sibling repo: [`vllm-blackwell-nvfp4`](https://github.com/ai-xcode/vllm-blackwell-nvfp4)
— NVFP4 conversion + serve workflow for the same hardware class
(curand_kernel.h fix for CUDA 13, NiceGUI conversion UI, benched throughput
on Qwen3-4B / 14B and DeepSeek-R1-Distill-14B).

## TL;DR — the fix

Two flags. Add both whenever you launch vLLM with TP > 1 on this hardware:

```bash
export NCCL_P2P_DISABLE=1                         # bypasses deadlock #1
vllm serve $MODEL \
  --tensor-parallel-size 2 \
  --disable-custom-all-reduce \                   # bypasses deadlock #2
  ...
```

Without `NCCL_P2P_DISABLE=1`, NCCL hangs on its first cross-GPU collective
right after `pynccl.py:111 vLLM is using nccl==2.28.x` — workers stay alive
but never load weights. Forcing SHM transport via this flag bypasses it.

Without `--disable-custom-all-reduce`, vLLM's custom IPC-based all-reduce
kernel deadlocks ~30 s into CUDA-graph registration (`Registering N cuda
graph addresses` then silence). Falling back to NCCL's all-reduce avoids it.

## Tested on

| Hardware | Status |
|---|---|
| 2× RTX PRO 6000 Blackwell Workstation Edition (sm_120, no NVLink, PCIe x16) | ✅ confirmed working |

## Likely works on (not tested by author — community confirmations welcome via PR)

- 2× RTX 5090 (same Blackwell arch, also PCIe-only, no NVLink between cards)
- Other Blackwell workstation pairs without NVLink

## Will NOT help you if

- Your cards have NVLink between them (DGX, GB200, H100/H200 NVLink) —
  upstream TP works natively; you don't need any workaround.
- You're running TP=1 — no NCCL involved, no deadlock to bypass.
- You're on an older GPU arch (Hopper, Ada, Ampere) — different code paths.

## Software stack tested

- vLLM `0.19.2rc1.dev107+g4eafc7292`
- PyTorch 2.11.0
- NCCL 2.28.9 (`+cuda13.0`)
- CUDA 13.0
- Driver 580.126.18
- Python 3.12

The fix is not version-pinned to these — they're just what was on the box.

## Benchmark — Qwen3-Coder-Next 80B (MoE, 10/512 active)

Identical 45-token prompt, max 300 generation tokens, temp=0, 1 warm-up
discarded + 3 timed runs averaged. See [`RESULTS.md`](RESULTS.md) for the
power-curve sweep.

| # | Quant | TP | Avg tok/s | Notes |
|---|---|---|---|---|
| A | INT4 (GPTQ-Marlin) | 2 | 174.96 | the config this repo unblocks |
| B | INT4 (GPTQ-Marlin) | 1 | 157.70 | slowest — single-GPU bandwidth bound |
| C | FP8 | 2 | 174.95 | matches A; PCIe SHM cost ≈ extra bandwidth gain |
| D | FP8 | 1 | **176.55** | **fastest** — Blackwell-native FP8 + zero comm |

For this MoE model on PCIe-only Blackwell, **TP=2 is not faster than TP=1
FP8**. The fix exists for cases where the model is too big for one card.

## Files

- [`start_coder_tp2.sh.example`](start_coder_tp2.sh.example) — sanitized
  launcher template. Set `MODEL` and `VLLM_VENV` to your paths.
- [`bench.sh`](bench.sh) — minimal warmup + 3-run benchmark via curl.
- [`set-gpu-power.sh`](set-gpu-power.sh) +
  [`gpu-power-limit.service`](gpu-power-limit.service) — one-shot systemd
  unit to apply a power cap on boot. 300W is the perf/watt sweet spot for
  inference on this card (see RESULTS.md).
- [`RESULTS.md`](RESULTS.md) — full 4-config table + 150/300/400/600W sweep.

## Disclaimer

See [`DISCLAIMER.md`](DISCLAIMER.md). Short version: provided as-is, no
warranty, do not run on production without your own validation.

## License

[MIT](LICENSE).
