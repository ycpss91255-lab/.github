#!/usr/bin/env bats

@test "ci-rollup 明確安裝語言稽核所需的 jq" {
  run python3 - "$BATS_TEST_DIRNAME/../.github/workflows/ci.yaml" <<'PY'
import sys

import yaml

with open(sys.argv[1], encoding="utf-8") as stream:
    workflow = yaml.safe_load(stream)
for step in workflow["jobs"]["ci-rollup"]["steps"]:
    for line in step.get("run", "").splitlines():
        if line.startswith("sudo apt-get install "):
            print(*line.split()[4:], sep="\n")
PY
  [[ "$output" == *$'\njq' || "$output" == jq ]]
  [[ "$status" -eq 0 ]]
}
