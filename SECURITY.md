# Security Policy

## Reporting

If you discover a vulnerability, misconfiguration, or potential security
issue in any of the scripts or documentation in this repository, please
**do not open a public issue**. Instead, contact the maintainer privately:

- GitHub: open a private security advisory at
  https://github.com/ai-xcode/vllm-blackwell-tp2-fix/security/advisories/new

I'll acknowledge within 7 days and aim to address within 30 days.

## Scope

In scope:

- Misconfigurations in the example scripts that could weaken security
  (e.g., exposing the vLLM endpoint to the public internet by default)
- Hardcoded secrets, paths, or credentials in any committed file
- Disclaimers or claims that materially mislead about hardware safety

Out of scope:

- Vulnerabilities in vLLM, NCCL, CUDA, NVIDIA driver, or any model — those
  belong with their respective upstream projects
- General security advice about running LLM inference exposed to networks
- Performance issues unrelated to security

## What this repo does NOT contain

- No model weights
- No tokens, API keys, or credentials
- No private network configuration

If you ever see one of those committed, that's a security bug — report it
under "Reporting" above.
