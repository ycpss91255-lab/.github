#!/usr/bin/env bats
#
# topics.yaml 的 manifest 測試（離線，不呼叫 GitHub）。
# 結構檢查（topic 是否都在 allowed 內）由 `sync-topics.sh --validate` 負責；
# 這裡確認內容符合已定案的決策。

setup() {
  root="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
}

@test "每個未封存的 repo 恰好有一個第一層分類，已封存的沒有" {
  python3 - "$root/topics.yaml" <<'PY'
import sys
import yaml

with open(sys.argv[1], encoding="utf-8") as f:
    config = yaml.safe_load(f)
categories = set(config["allowed"]["category"])
for repo, topics in config["repos"].items():
    count = len(categories & set(topics))
    if "archived" in topics:
        assert count == 0, f"{repo}: archived repo carries a category"
    else:
        assert count == 1, f"{repo}: {count} categories in {topics}"
PY
}

@test "第一層分類有 algorithm 與 system（vision_system#1 D24、D27）" {
  python3 - "$root/topics.yaml" <<'PY'
import sys
import yaml

with open(sys.argv[1], encoding="utf-8") as f:
    config = yaml.safe_load(f)
category = config["allowed"]["category"]
assert "algorithm" in category
assert "system" in category
PY
}

@test "領域 topic 有 vision 系統用到的六個（vision_system#1 D27）" {
  python3 - "$root/topics.yaml" <<'PY'
import sys
import yaml

with open(sys.argv[1], encoding="utf-8") as f:
    config = yaml.safe_load(f)
domain = config["allowed"]["domain"]
for topic in ["vision", "depth", "preprocessing", "postprocessing",
              "visualization", "pose"]:
    assert topic in domain, topic
PY
}

@test "vision 系統各 repo 的 topic 符合架構決策（vision_system#1 D27）" {
  python3 - "$root/topics.yaml" <<'PY'
import sys
import yaml

with open(sys.argv[1], encoding="utf-8") as f:
    config = yaml.safe_load(f)
expected = {
    # seggpt 由 application 改為 algorithm（算法層，D24）。
    "seggpt": ["algorithm", "docker", "vision", "segmentation", "ml", "python"],
    # 改名（vision_system#1 D6、D19）：vision_manager → vision_segmentation，
    # vision_modules → vision_preprocess。
    "vision_segmentation": ["algorithm", "vision", "segmentation"],
    "vision_preprocess": ["algorithm", "vision", "preprocessing"],
    # 通用排程器不屬於 vision（D2），語言為 Rust（D31）。
    "pipeline_scheduler": ["tool", "scheduling", "rust"],
    # 對外的 ROS 2 訊息與文件（D23）。
    "vision_interfaces": ["algorithm", "vision", "ros2", "interfaces"],
    "vision_depth": ["algorithm", "vision", "depth"],
    "vision_postprocess": ["algorithm", "vision", "postprocessing"],
    "vision_system": ["system", "vision"],
    # 可視化是通用元件，不加 vision（D22）。
    "visualizer": ["tool", "visualization"],
    # 物件座標與座標比對屬於應用層（D24、D26）。
    "object_pose": ["application", "pose"],
    "pose_compare": ["application", "pose"],
    # 2D mask 比對，屬於應用層（vision_system#1 D41）。
    "mask_compare": ["application", "vision", "segmentation"],
    # Rust ROS 2 node 的 base，由 rust_ros2_template 改名（vision_system#1 D50）。
    "ros_node-rs": ["tool", "template", "rust", "ros2", "humble"],
}
for repo, topics in expected.items():
    assert config["repos"].get(repo) == topics, (repo, config["repos"].get(repo))
# 改名前的舊名稱不應留在清單中。
for old in ["vision_manager", "vision_modules", "rust_ros2_template"]:
    assert old not in config["repos"], old
PY
}

@test "vision 系統各 repo 用到的 topic 都在允許清單中" {
  python3 - "$root/topics.yaml" <<'PY'
import sys
import yaml

with open(sys.argv[1], encoding="utf-8") as f:
    config = yaml.safe_load(f)
allowed = {t for group in config["allowed"].values() for t in group}
for topic in ["scheduling", "rust", "interfaces"]:
    assert topic in allowed, topic
PY
}

@test "改名的 repo 用目前的名稱" {
  python3 - "$root/topics.yaml" <<'PY'
import sys
import yaml

with open(sys.argv[1], encoding="utf-8") as f:
    config = yaml.safe_load(f)
repos = config["repos"]
expected = {
    "ros_node-rs": ["tool", "template", "rust", "ros2", "humble"],
    "realsense_ros1":
        ["application", "docker", "ros1", "noetic", "camera", "realsense", "intel"],
    "realsense_ros2":
        ["application", "docker", "ros2", "humble", "camera", "realsense", "intel"],
}
for repo, topics in expected.items():
    assert repos.get(repo) == topics, (repo, repos.get(repo))
for old in ["ros_node_rs", "realsense_noetic", "realsense_humble"]:
    assert old not in repos, old
PY
}

@test "ai_agent 是使用中的 agent repo" {
  python3 - "$root" <<'PY'
import pathlib
import sys
import yaml

root = pathlib.Path(sys.argv[1])
topics = yaml.safe_load((root / "topics.yaml").read_text(encoding="utf-8"))["repos"]["ai_agent"]
assert sorted(topics) == ["agent", "claude", "codex", "docker"], topics
readmes = sorted((root / "profile").glob("README*.md"))
assert len(readmes) == 4, readmes
for readme in readmes:
    text = readme.read_text(encoding="utf-8")
    assert "| [ai_agent](https://github.com/ycpss91255-lab/ai_agent) |" in text, readme.name
    assert "`ai_agent`" not in text, f"{readme.name}: 仍列為已封存"
PY
}

@test "已刪除的 repo 不在名單" {
  python3 - "$root/topics.yaml" <<'PY'
import sys
import yaml

with open(sys.argv[1], encoding="utf-8") as f:
    config = yaml.safe_load(f)
repos = config["repos"]
for gone in ["ros_noetic", "ros_kinetic", "ros2_humble",
             "osrf_ros_noetic", "osrf_ros_kinetic", "osrf_ros2_humble"]:
    assert gone not in repos, gone
PY
}

@test "base 列入名單" {
  python3 - "$root/topics.yaml" <<'PY'
import sys
import yaml

with open(sys.argv[1], encoding="utf-8") as f:
    config = yaml.safe_load(f)
repos = config["repos"]
assert repos.get("base") == ["tool", "docker", "template", "bash"], repos.get("base")
PY
}

@test "seggpt_ros 與 geometry_compensation_ros 的 topic 屬於應用層 vision" {
  python3 - "$root/topics.yaml" <<'PY'
import sys
import yaml

with open(sys.argv[1], encoding="utf-8") as f:
    config = yaml.safe_load(f)
repos = config["repos"]
expected = {
    "seggpt_ros": ["application", "vision", "segmentation"],
    "geometry_compensation_ros": ["application", "vision", "depth"],
}
for repo, topics in expected.items():
    assert repos.get(repo) == topics, (repo, repos.get(repo))
PY
}

@test "nru160-realsense-gmsl 是 ROS 2 Humble 的 Jetson 相機 application repo" {
  python3 - "$root/topics.yaml" <<'PY'
import sys
import yaml

with open(sys.argv[1], encoding="utf-8") as f:
    repos = yaml.safe_load(f)["repos"]
assert "nru160-realsense-gmsl" in repos, "repos 缺少：nru160-realsense-gmsl"
assert repos["nru160-realsense-gmsl"] == [
    "application", "docker", "ros2", "humble", "camera", "realsense", "intel", "nvidia", "arm64", "jetson",
], repos["nru160-realsense-gmsl"]
PY
}
