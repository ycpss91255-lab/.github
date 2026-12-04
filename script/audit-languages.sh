#!/usr/bin/env bash
#
# 唯讀稽核 GitHub 語言統計。需要 gh、python3（PyYAML）與 jq。

set -euo pipefail

readonly ORG="ycpss91255-lab"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly YAML_FILE="${SCRIPT_DIR}/../topics.yaml"

usage() {
  cat <<EOF_USAGE
用法：$(basename "$0") [--validate | --dry-run]
  --validate  離線驗證 topics.yaml。
  --dry-run   列出可見的組織 repo、語言分布與稽核結果。讀取失敗時回傳 1。
EOF_USAGE
}

if [[ $# -ne 1 ]]; then
  usage >&2
  exit 2
fi
case "$1" in
  -h|--help) usage; exit 0 ;;
  --validate|--dry-run) ;;
  *) usage >&2; exit 2 ;;
esac

python3 - "$YAML_FILE" "$ORG" "$1" <<'PY'
import json
import subprocess
import sys

import yaml

LANGUAGE_TOPICS = {"bash": "Shell", "python": "Python", "rust": "Rust"}


def load_topics(path):
    with open(path, encoding="utf-8") as stream:
        manifest = yaml.safe_load(stream)
    groups = manifest["allowed"]
    repos = manifest["repos"]
    if not isinstance(groups, dict) or not isinstance(repos, dict):
        raise ValueError("allowed 與 repos 必須是 mapping")
    allowed = set()
    for group in groups.values():
        if not isinstance(group, (dict, list)) or not all(
            isinstance(topic, str) for topic in group
        ):
            raise ValueError("allowed 的群組必須列出字串 topic")
        allowed.update(group)
    for repo, topics in repos.items():
        if not isinstance(repo, str) or not isinstance(topics, list) or not all(
            isinstance(topic, str) for topic in topics
        ):
            raise ValueError(f"{repo}: repos 必須將 repo 名稱對應到 topic 清單")
        unknown = set(topics) - allowed
        if unknown:
            raise ValueError(f"{repo}: 未宣告的 topic: {', '.join(sorted(unknown))}")
    return {repo.casefold(): topics for repo, topics in repos.items()}


def gh_api(*args):
    return subprocess.check_output(["gh", "api", *args], text=True)


def list_repos(org):
    pages = gh_api("--paginate", f"orgs/{org}/repos?per_page=100")
    names = subprocess.check_output(
        [
            "jq", "-ecs",
            'if length > 0 and all(.[]; type == "array" and all(.[]; (.name | type) == "string")) '
            'then map(.[] | .name) | unique else error("無效的 repo 清單") end',
        ],
        input=pages,
        text=True,
    )
    return json.loads(names)


def read_languages(endpoint):
    languages = json.loads(gh_api(f"{endpoint}/languages"))
    if not isinstance(languages, dict) or any(
        type(size) is not int or size < 0 for size in languages.values()
    ):
        raise ValueError("語言回應須為各語言的非負整數位元組數")
    return {language: size for language, size in languages.items() if size}


def read_directories(endpoint):
    entries = json.loads(gh_api(endpoint))
    if not isinstance(entries, list) or any(not isinstance(entry, dict) for entry in entries):
        raise ValueError("目錄回應須為檔案清單")
    return {entry.get("name") for entry in entries if entry.get("type") == "dir"}


def base_paths(endpoint):
    contents = f"{endpoint}/contents"
    directories = read_directories(contents)
    paths = [".base/"] if ".base" in directories else []
    if "docker" in directories and ".base" in read_directories(f"{contents}/docker"):
        paths.append("docker/.base/")
    return paths


def audit(org, manifest):
    repos = list_repos(org)
    mismatches = suspected = empty = unlisted = failures = 0
    print("Repo | GitHub 語言分布 | 語言 topics | 結果")
    for repo in repos:
        endpoint = f"repos/{org}/{repo}"
        topics = manifest.get(repo.casefold())
        expected = [topic for topic in topics or [] if topic in LANGUAGE_TOPICS]
        findings = []
        if topics is None:
            unlisted += 1
            findings.append("未列入 topics.yaml")
        distribution = "—"
        try:
            languages = read_languages(endpoint)
        except (subprocess.CalledProcessError, ValueError) as error:
            print(f"{repo}: 無法讀取 languages ({error})", file=sys.stderr)
            failures += 1
            findings.append("語言讀取失敗")
        else:
            if not languages:
                empty += 1
                findings.append("無語言資料")
            else:
                total = sum(languages.values())
                ordered = sorted(languages.items(), key=lambda item: (-item[1], item[0]))
                distribution = ", ".join(
                    f"{name}={size} B ({size / total:.1%})" for name, size in ordered
                )
                top_size = ordered[0][1]
                if expected:
                    if any(languages.get(LANGUAGE_TOPICS[topic]) == top_size for topic in expected):
                        findings.append("符合")
                    else:
                        mismatches += 1
                        findings.append("主要語言不符")
                # 語言 API 只有整個 repo 的合計。確認 base 路徑後才加上疑似標記。
                if 2 * (languages.get("Shell", 0) + languages.get("Go", 0)) > total:
                    try:
                        paths = base_paths(endpoint)
                        if paths:
                            suspected += 1
                            findings.append(f"疑似受 base 影響 ({', '.join(paths)})")
                    except (subprocess.CalledProcessError, ValueError) as error:
                        print(f"{repo}: 無法讀取 contents ({error})", file=sys.stderr)
                        failures += 1
                        findings.append("base 路徑讀取失敗")
        print(f"{repo} | {distribution} | {', '.join(expected) or '—'} | {'；'.join(findings) or '—'}")
    print(
        f"總計 {len(repos)} 個 repo，主要語言不符 {mismatches}，疑似受 base 影響 {suspected}，"
        f"無語言資料 {empty}，未列入 topics.yaml {unlisted}，API 失敗 {failures}。"
    )
    return int(failures > 0)


path, org, mode = sys.argv[1:]
try:
    manifest = load_topics(path)
except (OSError, ValueError, KeyError, TypeError, yaml.YAMLError) as error:
    sys.exit(f"topics.yaml: {error}")

if mode == "--validate":
    print("topics.yaml 結構有效。")
else:
    try:
        sys.exit(audit(org, manifest))
    except (OSError, subprocess.CalledProcessError, ValueError) as error:
        sys.exit(f"無法讀取 {org} 的 repo 清單：{error}")
PY
