#!/bin/bash
# Minimal vLLM throughput benchmark — 1 warmup + 3 timed runs.
# Hits OpenAI-compatible /v1/chat/completions on localhost.
#
# Usage:
#   ./bench.sh                                    # defaults: localhost:8004
#   PORT=30000 MODEL=Qwen3-Coder-80B ./bench.sh   # override
set -e

PORT="${PORT:-8004}"
MODEL="${MODEL:-Qwen3-Coder-80B}"
URL="http://127.0.0.1:${PORT}/v1/chat/completions"

PROMPT='Write a Python function called fibonacci(n) that returns the nth Fibonacci number using memoization. Include a short docstring and one usage example. Output only the code in a single block.'
PAYLOAD=$(jq -n --arg p "$PROMPT" --arg m "$MODEL" \
    '{model:$m,messages:[{role:"user",content:$p}],max_tokens:300,temperature:0}')

run_once() {
    local label="$1" outfile="$2"
    local t0=$(date +%s.%3N)
    curl -fsS --max-time 60 "$URL" -H 'content-type: application/json' \
        -d "$PAYLOAD" >"$outfile"
    local t1=$(date +%s.%3N)
    local ct=$(jq -r '.usage.completion_tokens // 0' "$outfile")
    local pt=$(jq -r '.usage.prompt_tokens // 0'     "$outfile")
    local elapsed=$(awk "BEGIN{printf \"%.3f\",$t1-$t0}")
    local tps=$(awk "BEGIN{printf \"%.2f\",$ct/$elapsed}")
    printf "%-8s prompt=%s gen=%s time=%ss → %s tok/s\n" \
        "$label" "$pt" "$ct" "$elapsed" "$tps"
    echo "$ct $elapsed"
}

echo "=== warmup (discarded) ==="
run_once warmup /tmp/r0.json >/dev/null

echo "=== 3 timed runs ==="
sumct=0; sumtime=0
for i in 1 2 3; do
    read ct elapsed <<< "$(run_once "run $i" "/tmp/r$i.json" | tail -1)"
    sumct=$(awk "BEGIN{print $sumct+$ct}")
    sumtime=$(awk "BEGIN{print $sumtime+$elapsed}")
done

avg=$(awk "BEGIN{printf \"%.2f\",$sumct/$sumtime}")
echo
echo "=== average: ${avg} tok/s ==="
