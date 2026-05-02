# Disclaimer

**This is a community-documented workaround, not an official fix from the
vLLM project, NVIDIA, or any of the model authors. Use at your own risk.**

## What this repo is

- A reproduction of a deadlock observed during `--tensor-parallel-size 2`
  startup on a specific hardware configuration (2× RTX PRO 6000 Blackwell
  Workstation Edition, PCIe-only, no NVLink).
- A two-flag environmental workaround verified to bypass that deadlock on
  the author's hardware.
- Benchmarks measured on that same hardware.

## What this repo is NOT

- ❌ Not an official patch — the vLLM source is not modified.
- ❌ Not endorsed by vLLM, NVIDIA, Anthropic, or any model author.
- ❌ Not guaranteed to apply to your hardware. Different GPUs, different
  CUDA / NCCL / vLLM versions, different motherboards (PCIe-ACS, IOMMU
  configs) can all change the failure mode.
- ❌ Not safety-tested for production workloads. The workaround disables
  vLLM's custom IPC all-reduce kernel; performance characteristics in
  high-concurrency production use are not characterized here.

## Power limit changes

The systemd unit in this repo changes your GPU power limit. Lower limits
are physically safer than higher limits (the card is designed to operate
across its full 150W–600W range), but:

- Power-limit changes require root.
- Resetting on reboot is the default behavior unless you install the
  systemd unit, which you do at your own discretion.
- If your driver, motherboard, or BIOS interacts oddly with `nvidia-smi -pl`,
  this is on you to verify on your system before relying on it.

## Models and weights

Nothing in this repo includes model weights. Model paths are placeholders.
You are responsible for licensing of any model you serve with vLLM.

## TL;DR

> Try this on a non-production box first. If it breaks, you keep the pieces.

If you find a bug or have a result on different hardware, open an issue or
PR. Confirmed-working configurations on additional hardware are very
welcome — see the README's "Likely works on" section.
