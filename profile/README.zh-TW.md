**[English](README.md)** | **[繁體中文](README.zh-TW.md)** | **[简体中文](README.zh-CN.md)** | **[日本語](README.ja.md)**

[![CI](https://github.com/ycpss91255-lab/.github/actions/workflows/check-topics.yaml/badge.svg)](https://github.com/ycpss91255-lab/.github/actions/workflows/check-topics.yaml) [![License](https://img.shields.io/badge/License-Apache--2.0-blue?style=flat-square)](https://github.com/ycpss91255-lab/.github/blob/main/LICENSE)

# ycpss91255-lab

ROS 機器人開發、AI Agent 工具與應用部署的 Docker 容器化環境。

---

### 快速開始（任何環境 repo）

```bash
./build.sh && ./run.sh
```

### 如何選擇？

兩個環境 repo 分別涵蓋 ROS 1 與 ROS 2；用 `BASE_IMAGE` 變體選擇 distro 與映像風格：

- **ROS 1 vs ROS 2** → `ros_distro`（Noetic、Kinetic）vs `ros2_distro`（Humble、Jazzy、Iron）
- **`ros:` vs `osrf/ros:` 變體** → `ros:` 支援多架構（x86_64 + ARM）的 ros-base；`osrf/ros:` 僅 x86_64 但含 desktop-full（RViz、Gazebo）

### 依主題篩選

使用 GitHub 主題篩選瀏覽各類 repo：
[`environment`](https://github.com/orgs/ycpss91255-lab/repositories?q=topic:environment) ·
[`application`](https://github.com/orgs/ycpss91255-lab/repositories?q=topic:application) ·
[`tool`](https://github.com/orgs/ycpss91255-lab/repositories?q=topic:tool)

### GitHub 語言統計

在 repo 根目錄的 `.gitattributes` 中，以 `linguist-vendored` 標記 base subtree（依 subtree prefix 位於 `.base/` 或 `docker/.base/`）及所有外部匯入的原始碼，包括上游 repo 副本、`third_party/` 和 vendored 依賴。匯入的文件可用 `linguist-documentation`，自動產生的檔案可用 `linguist-generated`。這些屬性會將符合的檔案排除於語言統計之外。GitHub 預設也會在 diff 中隱藏自動產生的檔案。

請依各 repo 的 subtree prefix 選用其中一條 base 規則，並依實際路徑調整其他規則。路徑結尾的 `/**` 會遞迴比對該目錄下各層的檔案。

```gitattributes
/.base/** linguist-vendored
/docker/.base/** linguist-vendored
/upstream/** linguist-vendored
/third_party/** linguist-vendored
/vendor/** linguist-vendored
/docs/imported/** linguist-documentation
/generated/** linguist-generated
```

在本組織 repo 執行 `script/audit-languages.sh --dry-run`，即可查看語言分布並與 `topics.yaml` 比對。存在 `.base/` 或 `docker/.base/` 且 Shell 與 Go 合計位元組過半時，稽核會標記為疑似受 base 影響，並列出偵測到的路徑。GitHub API 只提供各語言的總量，請在複查時確認實際路徑。

Repo 自己的規則放在 `# managed by template: line endings end (do not remove)` 結束標記之後。base 變更合併前，請在該標記之後手動加入 base subtree 的規則。合併後，base 的 `init` 與 `upgrade` 會在 managed 區塊內產生該規則。 [base #2523](https://github.com/ycpss91255-lab/base/issues/2523)

[GitHub Linguist 覆寫規則](https://github.com/github-linguist/linguist/blob/main/docs/overrides.md)

---

## 倉庫索引

<details>
<summary><strong>環境 — 開發容器</strong></summary>

每個 repo 為單一 Dockerfile，透過 `BASE_IMAGE` build arg 切換 distro 與映像風格。

| 倉庫 | ROS | 發行版 | 變體 |
|------|-----|--------|------|
| [ros_distro](https://github.com/ycpss91255-lab/ros_distro) | ROS 1 | Noetic、Kinetic | `ros:*-ros-base`（x86_64 + ARM）、`osrf/ros:*-desktop-full`（x86_64） |
| [ros2_distro](https://github.com/ycpss91255-lab/ros2_distro) | ROS 2 | Humble、Jazzy、Iron | `ros:*-ros-base`（x86_64 + ARM）、`osrf/ros:*-desktop-full`（x86_64） |

> 早期單一 distro repo（`ros_noetic`、`ros_kinetic`、`ros2_humble`、`osrf_ros_noetic`、`osrf_ros_kinetic`、`osrf_ros2_humble`）已 archived，可透過 [`archived`](https://github.com/orgs/ycpss91255-lab/repositories?q=topic:archived) 主題瀏覽。

</details>

<details>
<summary><strong>應用 — 部署容器</strong></summary>

| 倉庫 | 說明 |
|------|------|
| [ros1_bridge](https://github.com/ycpss91255-lab/ros1_bridge) | ROS 1（Noetic）↔ ROS 2（Humble + Jazzy）橋接容器；多架構（amd64 + arm64/Jetson） |
| [urg_node_humble](https://github.com/ycpss91255-lab/urg_node_humble) | ROS 2 Humble 容器化 Hokuyo URG LiDAR 驅動 |
| [urg_node_noetic](https://github.com/ycpss91255-lab/urg_node_noetic) | ROS 1 Noetic 容器化 Hokuyo URG LiDAR 驅動 |
| [realsense_humble](https://github.com/ycpss91255-lab/realsense_humble) | ROS 2 Humble 容器化 Intel RealSense 驅動 |
| [realsense_noetic](https://github.com/ycpss91255-lab/realsense_noetic) | ROS 1 Noetic 容器化 Intel RealSense 驅動 |
| [sick_humble](https://github.com/ycpss91255-lab/sick_humble) | ROS 2 Humble 容器化 SICK Safety Scanner 驅動 |
| [sick_noetic](https://github.com/ycpss91255-lab/sick_noetic) | ROS 1 Noetic 容器化 SICK Safety Scanner 驅動 |
| [solidworks_urdf_exporter](https://github.com/ycpss91255-lab/solidworks_urdf_exporter) | SolidWorks 轉 URDF 匯出工具 |
| [Solidworks-MCP](https://github.com/ycpss91255-lab/Solidworks-MCP) | 以 Claude 自動操作 SolidWorks 的 MCP 伺服器 |
| [config_manager](https://github.com/ycpss91255-lab/config_manager) | 具 Web UI 與 Git 後端的集中式設定管理 |
| [isaac-sim-webrtc-mediamtx](https://github.com/ycpss91255-lab/isaac-sim-webrtc-mediamtx) | Isaac Sim WebRTC 用戶端多工，將影像串流至多個目的地 |

</details>

<details>
<summary><strong>工具</strong></summary>

| 倉庫 | 說明 |
|------|------|
| [base](https://github.com/ycpss91255-lab/base) | 共用模板 — 腳本、測試、CI workflows |
| [multi_run](https://github.com/ycpss91255-lab/multi_run) | 同時啟動多個不同工作區的 Docker 容器 |
| [vendor_kit](https://github.com/ycpss91255-lab/vendor_kit) | Vendoring 引擎：將發行樹安裝到使用端 repo，並管理升級與回滾 |
| [github_runner](https://github.com/ycpss91255-lab/github_runner) | 佈建與管理自架 GitHub Actions runner |

</details>

<details>
<summary><strong>AI Agent</strong></summary>

| 倉庫 | 說明 |
|------|------|
| [ai_agent](https://github.com/ycpss91255-lab/ai_agent) | 單一容器提供 Claude Code、Codex 與 Antigravity CLI（agy），共用主機的設定與記憶 |

</details>

> 已封存的 AI Agent repo（`claude_code`、`gemini_cli`、`codex_cli`）不再列出，可透過 [`archived`](https://github.com/orgs/ycpss91255-lab/repositories?q=topic:archived) topic 瀏覽。
