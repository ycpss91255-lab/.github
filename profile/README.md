**[English](README.md)** | **[繁體中文](README.zh-TW.md)** | **[简体中文](README.zh-CN.md)** | **[日本語](README.ja.md)**

[![CI](https://github.com/ycpss91255-lab/.github/actions/workflows/check-topics.yaml/badge.svg)](https://github.com/ycpss91255-lab/.github/actions/workflows/check-topics.yaml) [![License](https://img.shields.io/badge/License-Apache--2.0-blue?style=flat-square)](https://github.com/ycpss91255-lab/.github/blob/main/LICENSE)

# ycpss91255-lab

Docker containerized environments for ROS robotics development, AI agent tools, and deployment.

---

### Quick Start (any environment repo)

```bash
./build.sh && ./run.sh
```

### How to choose?

Two environment repos cover ROS 1 and ROS 2; pick a `BASE_IMAGE` variant to choose the distro and image flavour:

- **ROS 1 vs ROS 2** → `ros_distro` (Noetic, Kinetic) vs `ros2_distro` (Humble, Jazzy, Iron)
- **`ros:` vs `osrf/ros:` variant** → `ros:` is multi-arch (x86_64 + ARM) ros-base; `osrf/ros:` is x86_64-only desktop-full (RViz, Gazebo)

### Filter by topic

Use GitHub topic filters to browse repos by category:
[`environment`](https://github.com/orgs/ycpss91255-lab/repositories?q=topic:environment) ·
[`application`](https://github.com/orgs/ycpss91255-lab/repositories?q=topic:application) ·
[`tool`](https://github.com/orgs/ycpss91255-lab/repositories?q=topic:tool)

### GitHub language statistics

In the repository root `.gitattributes`, mark the base subtree at its subtree prefix (`.base/` or `docker/.base/`) and imported source code, including copies of upstream repositories, `third_party/`, and vendored dependencies, with `linguist-vendored`. Mark imported documentation with `linguist-documentation` and generated files with `linguist-generated` where applicable. These attributes exclude matching files from language statistics. GitHub also hides generated files by default in diffs.

Use the example that matches the repository’s subtree prefix and adjust the other paths to match the repository. A trailing `/**` matches files at every depth under a directory.

```gitattributes
/.base/** linguist-vendored
/docker/.base/** linguist-vendored
/upstream/** linguist-vendored
/third_party/** linguist-vendored
/vendor/** linguist-vendored
/docs/imported/** linguist-documentation
/generated/** linguist-generated
```

Run `script/audit-languages.sh --dry-run` from this organization repository to inspect the language breakdown and compare it with `topics.yaml`. The audit reports the detected base paths (`.base/` or `docker/.base/`) for repositories when Shell and Go together account for more than half of the reported bytes. Check those paths when reviewing the results because the GitHub API reports totals per language.

Place repository-specific rules below `# managed by template: line endings end (do not remove)`. Add the base subtree line there manually until the base change merges. After it merges, base’s `init` and `upgrade` generate the line in the managed block. [base #2523](https://github.com/ycpss91255-lab/base/issues/2523)

[GitHub Linguist overrides](https://github.com/github-linguist/linguist/blob/main/docs/overrides.md)

---

## Repository Index

<details>
<summary><strong>Environment — Development Containers</strong></summary>

Each repo is a single Dockerfile that switches distro and base image flavour via the `BASE_IMAGE` build arg.

| Repository | ROS | Distros | Variants |
|------------|-----|---------|----------|
| [ros_distro](https://github.com/ycpss91255-lab/ros_distro) | ROS 1 | Noetic, Kinetic | `ros:*-ros-base` (x86_64 + ARM), `osrf/ros:*-desktop-full` (x86_64) |
| [ros2_distro](https://github.com/ycpss91255-lab/ros2_distro) | ROS 2 | Humble, Jazzy, Iron | `ros:*-ros-base` (x86_64 + ARM), `osrf/ros:*-desktop-full` (x86_64) |

> Earlier per-distro repos (`ros_noetic`, `ros_kinetic`, `ros2_humble`, `osrf_ros_noetic`, `osrf_ros_kinetic`, `osrf_ros2_humble`) are archived; see the [`archived`](https://github.com/orgs/ycpss91255-lab/repositories?q=topic:archived) topic.

</details>

<details>
<summary><strong>Application — Deployment Containers</strong></summary>

| Repository | Description |
|------------|-------------|
| [ros1_bridge](https://github.com/ycpss91255-lab/ros1_bridge) | ROS 1 (Noetic) ↔ ROS 2 (Humble + Jazzy) bridge; multi-arch (amd64 + arm64/Jetson) |
| [urg_node_humble](https://github.com/ycpss91255-lab/urg_node_humble) | Containerized Hokuyo URG LiDAR driver for ROS 2 Humble |
| [urg_node_noetic](https://github.com/ycpss91255-lab/urg_node_noetic) | Containerized Hokuyo URG LiDAR driver for ROS 1 Noetic |
| [realsense_humble](https://github.com/ycpss91255-lab/realsense_humble) | Containerized Intel RealSense driver for ROS 2 Humble |
| [realsense_noetic](https://github.com/ycpss91255-lab/realsense_noetic) | Containerized Intel RealSense driver for ROS 1 Noetic |
| [sick_humble](https://github.com/ycpss91255-lab/sick_humble) | Containerized SICK Safety Scanner driver for ROS 2 Humble |
| [sick_noetic](https://github.com/ycpss91255-lab/sick_noetic) | Containerized SICK Safety Scanner driver for ROS 1 Noetic |
| [solidworks_urdf_exporter](https://github.com/ycpss91255-lab/solidworks_urdf_exporter) | SolidWorks to URDF exporter |
| [Solidworks-MCP](https://github.com/ycpss91255-lab/Solidworks-MCP) | MCP server that automates SolidWorks with Claude |
| [config_manager](https://github.com/ycpss91255-lab/config_manager) | Centralized config management with a Web UI and Git backend |
| [isaac-sim-webrtc-mediamtx](https://github.com/ycpss91255-lab/isaac-sim-webrtc-mediamtx) | Isaac Sim WebRTC client mux for streaming video to multiple destinations |

</details>

<details>
<summary><strong>Tool</strong></summary>

| Repository | Description |
|------------|-------------|
| [base](https://github.com/ycpss91255-lab/base) | Shared template — scripts, tests, CI workflows for all Docker container repos |
| [multi_run](https://github.com/ycpss91255-lab/multi_run) | Launch multiple Docker containers from different workspaces simultaneously |
| [vendor_kit](https://github.com/ycpss91255-lab/vendor_kit) | Vendoring engine: install, upgrade and roll back a shipped tree in a consumer repo |
| [github_runner](https://github.com/ycpss91255-lab/github_runner) | Provision and manage self-hosted GitHub Actions runners |

</details>

<details>
<summary><strong>AI Agent</strong></summary>

| Repository | Description |
|------------|-------------|
| [ai_agent](https://github.com/ycpss91255-lab/ai_agent) | Claude Code, Codex and Antigravity CLI (agy) in one container, sharing the host's settings and memory |

</details>

> Archived AI agent repos (`claude_code`, `gemini_cli`, `codex_cli`) are no longer listed; see the [`archived`](https://github.com/orgs/ycpss91255-lab/repositories?q=topic:archived) topic.
