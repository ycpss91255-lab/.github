#!/usr/bin/env bats

setup() {
  root="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
  script="$root/script/sync-rulesets.sh"
  export SYNC_RULESETS_YAML="$BATS_TEST_TMPDIR/rulesets.yaml"
  export GH_CALLS="$BATS_TEST_TMPDIR/calls"
  export GH_PAYLOAD="$BATS_TEST_TMPDIR/payload.json"
  export GH_RULESETS="$BATS_TEST_TMPDIR/live.json"
  export GH_LIVE="$BATS_TEST_TMPDIR/live-ruleset.json"
  export GH_REQUIRED_CHECKS="$BATS_TEST_TMPDIR/required-checks"
  export GH_CONTENTS_CALLS="$BATS_TEST_TMPDIR/contents-calls"
  endpoint="repos/ycpss91255-lab/isaac_lab/rulesets"
  echo '[{"id":42,"name":"release tags"}]' > "$GH_RULESETS"
  mkdir "$BATS_TEST_TMPDIR/bin"
  cat > "$BATS_TEST_TMPDIR/bin/gh" <<'SH'
#!/usr/bin/env bash
set -eu
endpoint="repos/ycpss91255-lab/isaac_lab/rulesets"
if [[ "$1 $2" == "repo list" ]]; then
  echo "GET orgs/$3/repos" >> "$GH_CALLS"
  echo isaac_lab
  exit 0
fi
[[ "$1" == api ]] || { echo "Unexpected gh call: $*" >> "$GH_CALLS"; exit 1; }
shift
if [[ "$*" == *"repos/ycpss91255-lab/isaac_lab/contents/.github/required-checks"* ]]; then
  echo "$*" >> "$GH_CONTENTS_CALLS"
  if [[ -n "${GH_CONTENTS_ERROR:-}" ]]; then
    echo "$GH_CONTENTS_ERROR" >&2
    exit 1
  fi
  if [[ ! -f "$GH_REQUIRED_CHECKS" ]]; then
    echo '{"message":"Not Found","documentation_url":"https://docs.github.com/rest","status":"404"}'
    echo "gh: Not Found (HTTP 404)" >&2
    exit 1
  fi
  if [[ "$*" == *"application/vnd.github.raw"* ]]; then
    cat "$GH_REQUIRED_CHECKS"
    exit 0
  fi
  json="$(python3 -c 'import base64, json, sys
print(json.dumps({"type": "file", "encoding": "base64", "content": base64.b64encode(open(sys.argv[1], "rb").read()).decode()}))' "$GH_REQUIRED_CHECKS")"
  jq_expr=""
  while [[ $# -gt 0 ]]; do
    if [[ "$1" == --jq || "$1" == -q ]]; then jq_expr="$2"; shift 2; else shift; fi
  done
  if [[ -n "$jq_expr" ]]; then jq -r "$jq_expr" <<<"$json"; else echo "$json"; fi
  exit 0
fi
method=GET
if [[ "$1" == -X ]]; then
  method="$2"
  shift 2
fi
path="$1"
shift
echo "$method $path" >> "$GH_CALLS"
case "$method $path" in
  "GET $endpoint")
    if [[ "${1:-}" == --jq ]]; then
      python3 -c 'import json, sys
for r in json.load(open(sys.argv[1])):
    if r["name"] == "main merge queue":
        print(r["id"])' "$GH_RULESETS"
    else
      cat "$GH_RULESETS"
    fi ;;
  "GET $endpoint/28220935")
    if [[ -f "$GH_LIVE" ]]; then
      cat "$GH_LIVE"
    else
      echo '{"id":28220935,"name":"main merge queue","enforcement":"disabled","rules":[]}'
    fi ;;
  "PUT $endpoint/28220935"|"POST $endpoint")
    [[ "$*" == "--input -" ]]
    cat > "$GH_PAYLOAD" ;;
  *) echo "Unexpected gh api call: $method $path" >&2; exit 1 ;;
esac
SH
  chmod +x "$BATS_TEST_TMPDIR/bin/gh"
  export PATH="$BATS_TEST_TMPDIR/bin:$PATH"
  [[ "$(command -v gh)" == "$BATS_TEST_TMPDIR/bin/gh" ]]
}

write_fixture() {
  cat > "$SYNC_RULESETS_YAML" <<'YAML'
template:
  name: main merge queue
  include_ref: "~DEFAULT_BRANCH"
  github_actions_integration_id: 15368
  merge_queue:
    max_entries_to_build: 5
    min_entries_to_merge: 1
    max_entries_to_merge: 5
    min_entries_to_merge_wait_minutes: 5
    grouping_strategy: ALLGREEN
    check_response_timeout_minutes: 60
repos:
  isaac_lab:
    merge_method: MERGE
    required_checks: [gate]
    allowed_merge_methods: [merge]
    review_thread_resolution: true
YAML
  if [[ $# -gt 0 ]]; then
    printf '    check_response_timeout_minutes: %s\n' "$1" >> "$SYNC_RULESETS_YAML"
  fi
}

set_required_checks() {
  python3 - "$SYNC_RULESETS_YAML" "$@" <<'PY'
import sys
import yaml

path, *checks = sys.argv[1:]
with open(path, encoding="utf-8") as f:
    config = yaml.safe_load(f)
config["repos"]["isaac_lab"]["required_checks"] = checks
with open(path, "w", encoding="utf-8") as f:
    yaml.safe_dump(config, f)
PY
}

sync_live_ruleset() {
  bash "$script" --apply --repo isaac_lab >/dev/null
  cp "$GH_PAYLOAD" "$GH_LIVE"
  echo '[{"id":28220935,"name":"main merge queue"}]' > "$GH_RULESETS"
  : > "$GH_CALLS"
}

assert_timeout() {
  python3 - "$1" "$GH_PAYLOAD" <<'PY'
import json, sys
expected = int(sys.argv[1])
rules = json.load(open(sys.argv[2]))["rules"]
got = [r["parameters"]["check_response_timeout_minutes"] for r in rules if r["type"] == "merge_queue"]
sys.exit(0 if got == [expected] else 1)
PY
}

assert_invalid_timeout() {
  write_fixture "$1"
  run bash "$script" --validate
  [ "$status" -eq 1 ]
  [[ "$output" == *"ERROR: isaac_lab: check_response_timeout_minutes"* ]]
  [[ "$output" == *"$2"* ]]
}

@test "missing same-name ruleset is created with the template timeout of 60" {
  write_fixture
  bash "$script" --apply --repo isaac_lab
  diff -u - "$GH_CALLS" <<EOF
GET $endpoint
POST $endpoint
EOF
  assert_timeout 60
}

@test "existing same-name ruleset is updated by ID with the repo timeout of 240" {
  write_fixture 240
  cat > "$GH_RULESETS" <<'JSON'
[{"id":42,"name":"release tags"},{"id":28220935,"name":"main merge queue"}]
JSON
  bash "$script" --apply --repo isaac_lab
  diff -u - "$GH_CALLS" <<EOF
GET $endpoint
GET $endpoint/28220935
PUT $endpoint/28220935
EOF
  assert_timeout 240
}

@test "validate rejects a quoted timeout" {
  assert_invalid_timeout '"240"' integer
}

@test "validate rejects a boolean timeout" {
  assert_invalid_timeout true integer
}

@test "validate rejects a fractional timeout" {
  assert_invalid_timeout 1.5 integer
}

@test "validate rejects a timeout below 1" {
  assert_invalid_timeout 0 '1..360'
}

@test "validate rejects a timeout above 360" {
  assert_invalid_timeout 361 '1..360'
}

@test "validate accepts integer timeouts of 1, 240, and 360" {
  for timeout in 1 240 360; do
    write_fixture "$timeout"
    bash "$script" --validate
  done
}

@test "the repository manifest manages isaac_lab and isaac" {
  python3 - "$root/rulesets.yaml" <<'PY'
import sys
import yaml

with open(sys.argv[1], encoding="utf-8") as f:
    config = yaml.safe_load(f)
repo = config["repos"]["isaac_lab"]
assert repo["merge_method"] == "MERGE"
assert repo["required_checks"] == ["gate"]
assert repo["allowed_merge_methods"] == ["merge"]
assert repo["review_thread_resolution"] is True
assert repo["check_response_timeout_minutes"] == 240
assert "isaac_lab" not in config["pending"] and "isaac_lab" not in config["unsupported"]
isaac = config["repos"]["isaac"]
assert isaac["required_checks"] == ["gate"]
assert isaac["check_response_timeout_minutes"] == 240
assert "isaac" not in config["pending"] and "isaac" not in config["unsupported"]
PY
}

@test "base 只允許 merge commit" {
  python3 - "$root/rulesets.yaml" <<'PY'
import sys
import yaml

with open(sys.argv[1], encoding="utf-8") as f:
    config = yaml.safe_load(f)
methods = config["repos"]["base"]["allowed_merge_methods"]
assert methods == ["merge"], methods
PY
}

@test "同一個 repo 只能出現在一個分類" {
  python3 - "$root/rulesets.yaml" <<'PY'
import sys
import yaml

with open(sys.argv[1], encoding="utf-8") as f:
    config = yaml.safe_load(f)
seen = {}
for section in ("repos", "pending", "unsupported"):
    for repo in config[section]:
        name = repo.casefold()
        assert name not in seen, f"{repo} 同時出現在 {seen[name]} 和 {section}"
        seen[name] = section
PY
}

@test "新增的 repo 歸入指定分類，已封存的 repo 移出名單" {
  python3 - "$root/rulesets.yaml" <<'PY'
import sys
import yaml

with open(sys.argv[1], encoding="utf-8") as f:
    config = yaml.safe_load(f)
pending = {
    "Solidworks-MCP", "isaac-sim-webrtc-mediamtx", "nas_setup",
    "solidworks_urdf_exporter", "config_manager", "github_runner", "vendor_kit",
}
unsupported = {"arch_drawio", "ci_cluster", "test_level_demo"}
archived = {"ai_agent", "claude_code", "codex_cli", "gemini_cli"}
roster = set(config["repos"]) | set(config["pending"]) | set(config["unsupported"])
assert pending <= config["pending"].keys(), pending - config["pending"].keys()
assert unsupported <= config["unsupported"].keys(), unsupported - config["unsupported"].keys()
assert archived.isdisjoint(roster), archived & roster
PY
}

@test "seggpt 的 merge queue check timeout 為 180 分鐘" {
  python3 - "$root/rulesets.yaml" <<'PY'
import sys
import yaml

with open(sys.argv[1], encoding="utf-8") as f:
    config = yaml.safe_load(f)
assert config["repos"]["seggpt"]["check_response_timeout_minutes"] == 180
PY
}

@test "omniverse_web_viewer 由 merge queue 管理，必要 check 為 gate" {
  python3 - "$root/rulesets.yaml" <<'PY'
import sys
import yaml

with open(sys.argv[1], encoding="utf-8") as f:
    config = yaml.safe_load(f)
repo = config["repos"]["omniverse_web_viewer"]
assert repo["merge_method"] == "MERGE"
assert repo["required_checks"] == ["gate"]
assert repo["allowed_merge_methods"] == ["merge"]
assert repo["review_thread_resolution"] is True
# gate 要等 GPU runner 上的 Tier B，與 isaac 相同。
assert repo["check_response_timeout_minutes"] == 240
assert "omniverse_web_viewer" not in config["pending"]
assert "omniverse_web_viewer" not in config["unsupported"]
PY
}

@test "Gazebo 與 MuJoCo 的四個 repo 由 merge queue 管理，必要 check 為 ci-rollup" {
  python3 - "$root/rulesets.yaml" <<'PY'
import sys
import yaml

with open(sys.argv[1], encoding="utf-8") as f:
    config = yaml.safe_load(f)
names = {"gazebo", "gazebo_web_viewer", "mujoco", "mujoco_web_viewer"}
missing = names - config["repos"].keys()
assert not missing, f"repos 缺少：{', '.join(sorted(missing))}"
for name in sorted(names):
    repo = config["repos"][name]
    assert repo["merge_method"] == "MERGE", name
    assert repo["required_checks"] == ["ci-rollup"], name
    assert repo["allowed_merge_methods"] == ["merge"], name
    assert repo["review_thread_resolution"] is True, name
    assert "check_response_timeout_minutes" not in repo, name
    assert name not in config["pending"], name
    assert name not in config["unsupported"], name
PY
}

@test "mujoco_ros_io 沿用 mujoco 的 merge queue 設定" {
  python3 - "$root/rulesets.yaml" <<'PYTEST'
import sys
import yaml

with open(sys.argv[1], encoding="utf-8") as f:
    config = yaml.safe_load(f)
repos = config["repos"]
assert "mujoco_ros_io" in repos, "repos 缺少：mujoco_ros_io"
assert repos["mujoco_ros_io"] == repos["mujoco"]
PYTEST
}

@test "Gazebo 與 MuJoCo 的物理測試 repo 由 merge queue 管理，必要 check 為 ci-rollup" {
  python3 - "$root/rulesets.yaml" <<'PY'
import sys
import yaml

with open(sys.argv[1], encoding="utf-8") as f:
    config = yaml.safe_load(f)
names = {"gazebo_physics_test", "mujoco_physics_test"}
missing = names - config["repos"].keys()
assert not missing, f"repos 缺少：{', '.join(sorted(missing))}"
for name in sorted(names):
    repo = config["repos"][name]
    assert repo["merge_method"] == "MERGE", name
    assert repo["required_checks"] == ["ci-rollup"], name
    assert repo["allowed_merge_methods"] == ["merge"], name
    assert repo["review_thread_resolution"] is True, name
    assert "check_response_timeout_minutes" not in repo, name
    assert name not in config["pending"], name
    assert name not in config["unsupported"], name
PY
}

@test "已有 gate 的 vision repo 由 merge queue 管理，必要 check 為 gate" {
  python3 - "$root/rulesets.yaml" <<'PY'
import sys
import yaml

with open(sys.argv[1], encoding="utf-8") as f:
    config = yaml.safe_load(f)
names = {
    "ros_node-rs",
    "vision_interfaces",
    "pipeline_scheduler",
    "vision_preprocess",
    "vision_segmentation",
    "vision_depth",
    "mask_compare",
    "object_pose",
    "pose_compare",
    "vision_system",
    "visualizer",
}
missing = names - config["repos"].keys()
assert not missing, f"repos 缺少：{', '.join(sorted(missing))}"
for name in sorted(names):
    repo = config["repos"][name]
    assert repo["merge_method"] == "MERGE", name
    assert repo["required_checks"] == ["gate"], name
    assert repo["allowed_merge_methods"] == ["merge"], name
    assert repo["review_thread_resolution"] is True, name
    assert repo["check_response_timeout_minutes"] == 180, name
    assert name not in config["pending"], name
    assert name not in config["unsupported"], name
PY
}

@test "新建的 repo 列在 pending" {
  python3 - "$root/rulesets.yaml" <<'PY'
import sys
import yaml

with open(sys.argv[1], encoding="utf-8") as f:
    config = yaml.safe_load(f)
names = {"vision_postprocess", "solidworks_urdf_exporter2"}
pending = config["pending"]
missing = names - pending.keys()
assert not missing, f"pending 缺少：{', '.join(sorted(missing))}"
for name in sorted(names):
    reason = pending[name]
    assert isinstance(reason, str) and reason.strip(), f"{name} 的原因必須是非空字串"
PY
}

@test "sam_manager 已改名為 vision_segmentation，不再出現在名單" {
  python3 - "$root/rulesets.yaml" <<'PY'
import sys
import yaml

with open(sys.argv[1], encoding="utf-8") as f:
    config = yaml.safe_load(f)
for section in ("repos", "pending", "unsupported"):
    names = {name.casefold() for name in config[section]}
    assert "sam_manager" not in names, f"sam_manager 仍在 {section}"
PY
}

@test "geometry_compensation 列在 unsupported，原因與 sim_asset 相同" {
  python3 - "$root/rulesets.yaml" <<'PY'
import sys
import yaml

with open(sys.argv[1], encoding="utf-8") as f:
    config = yaml.safe_load(f)
unsupported = config["unsupported"]
assert "geometry_compensation" in unsupported, "unsupported 缺少：geometry_compensation"
assert unsupported["geometry_compensation"] == unsupported["sim_asset"], unsupported["geometry_compensation"]
PY
}

@test "z_compensation 已改名為 geometry_compensation，不再出現在名單" {
  python3 - "$root/rulesets.yaml" <<'PY'
import sys
import yaml

with open(sys.argv[1], encoding="utf-8") as f:
    config = yaml.safe_load(f)
for section in ("repos", "pending", "unsupported"):
    names = {name.casefold() for name in config[section]}
    assert "z_compensation" not in names, f"z_compensation 仍在 {section}"
PY
}

@test "seggpt_ros 由 merge queue 管理，設定與 pose_compare 相同" {
  python3 - "$root/rulesets.yaml" <<'PY'
import sys
import yaml

with open(sys.argv[1], encoding="utf-8") as f:
    config = yaml.safe_load(f)
repos = config["repos"]
assert "seggpt_ros" in repos, "repos 缺少：seggpt_ros"
repo = repos["seggpt_ros"]
assert repo == repos["pose_compare"], repo
assert repo["merge_method"] == "MERGE", repo
assert repo["required_checks"] == ["gate"], repo
assert repo["allowed_merge_methods"] == ["merge"], repo
assert repo["review_thread_resolution"] is True, repo
assert repo["check_response_timeout_minutes"] == 180, repo
assert "seggpt_ros" not in config["pending"], "seggpt_ros 仍在 pending"
assert "seggpt_ros" not in config["unsupported"], "seggpt_ros 仍在 unsupported"
PY
}

@test "geometry_compensation_ros 列在 unsupported，原因與 geometry_compensation 相同" {
  python3 - "$root/rulesets.yaml" <<'PY'
import sys
import yaml

with open(sys.argv[1], encoding="utf-8") as f:
    config = yaml.safe_load(f)
unsupported = config["unsupported"]
assert "geometry_compensation_ros" in unsupported, "unsupported 缺少：geometry_compensation_ros"
assert unsupported["geometry_compensation_ros"] == unsupported["geometry_compensation"], unsupported["geometry_compensation_ros"]
assert "geometry_compensation_ros" not in config["repos"], "geometry_compensation_ros 仍在 repos"
assert "geometry_compensation_ros" not in config["pending"], "geometry_compensation_ros 仍在 pending"
PY
}

@test "dry-run：main 的 .github/required-checks 與 required_checks 一致（不計順序）時不報錯" {
  write_fixture
  set_required_checks gate lint
  sync_live_ruleset
  printf 'lint\ngate\n' > "$GH_REQUIRED_CHECKS"
  run bash "$script" --dry-run
  [ "$status" -eq 0 ]
  grep -q 'ref=main' "$GH_CONTENTS_CALLS"
}

@test "dry-run：main 的 .github/required-checks 與 required_checks 不一致時印出差異並以非 0 結束" {
  write_fixture
  sync_live_ruleset
  printf 'gate\nlint\n' > "$GH_REQUIRED_CHECKS"
  run bash "$script" --dry-run
  [ "$status" -ne 0 ]
  grep -q 'ref=main' "$GH_CONTENTS_CALLS"
  [[ "$output" =~ isaac_lab\ +OK ]]
  diff_lines="$(grep -v -E '^ +isaac_lab +OK$' <<<"$output")"
  [[ "$diff_lines" == *"isaac_lab"* ]]
  [[ "$diff_lines" == *"gate"* ]]
  [[ "$diff_lines" == *"lint"* ]]
}

@test "dry-run：main 沒有 .github/required-checks（404）時跳過檢查" {
  write_fixture
  sync_live_ruleset
  run bash "$script" --dry-run
  [ "$status" -eq 0 ]
  grep -q 'ref=main' "$GH_CONTENTS_CALLS"
}

@test "dry-run：讀 .github/required-checks 時 gh api 回 404 以外的錯誤，印出錯誤並以 1 結束" {
  write_fixture
  sync_live_ruleset
  printf 'gate\n' > "$GH_REQUIRED_CHECKS"
  export GH_CONTENTS_ERROR="gh: Resource not accessible by integration (HTTP 403)"
  run bash "$script" --dry-run
  [ "$status" -eq 1 ]
  [[ "$output" == *"Resource not accessible by integration (HTTP 403)"* ]]
}
