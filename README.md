# 組織共用工作流程

| 可重用的工作流程 | 用途 |
| --- | --- |
| [gpu-self-hosted.yml](.github/workflows/gpu-self-hosted.yml) | 在組織的自管 GPU runner 上執行同一儲存庫提供的測試腳本。 |
| [auto-merge.yml](.github/workflows/auto-merge.yml) | 在呼叫端檢查通過後提出合併要求，確認合併完成後關閉相關 issue，並可再執行指定的工作流程。 |

## 使用 auto-merge.yml

以下範例適用於已有 `check` job 的 `.github/workflows/ci.yaml`。保留原本的測試，將事件與 `merge` job 加入同一份檔案。使用發布標籤固定版本，採用前請確認 `v0.5.0-rc1` 已發布。

```yaml
on:
  pull_request:
    types: [opened, synchronize, reopened, ready_for_review, edited]
  merge_group:
  workflow_dispatch:

jobs:
  merge:
    needs: check
    permissions:
      contents: write
      pull-requests: write
      issues: write
      actions: write
    uses: ycpss91255-lab/.github/.github/workflows/auto-merge.yml@v0.5.0-rc1
    secrets:
      merge-token: ${{ secrets.MERGE_TOKEN }}
    with:
      base-branch: main
      post-merge-workflow: ci.yaml
```

只有來自同一儲存庫、目標分支相符且已離開草稿狀態的 PR 才會啟動合併工作。`edited` 讓堆疊 PR 改指向主分支後能重新執行 CI。啟用合併佇列時，必要檢查也要在 `merge_group` 執行。**請勿將 merge job 設為必要檢查**，否則它會和 GitHub 互相等待。

**啟用原生自動合併或合併佇列時，必須將 merge job 的每個 `needs` job 都設為目標分支的必要檢查。** `--match-head-commit` 在送出合併或啟用自動合併時比對 SHA。具寫入權限者推送新提交後，原要求可能仍有效。GitHub 可能在工作流程停用要求前就合併，而新提交若未通過 `needs`，這次的 merge job 根本不會啟動。

- **有合併佇列**時，請將佇列的合併方式設為 merge commit，並提供可在該儲存庫合併 PR 的 GitHub App installation token 或 PAT（建議授予 Contents、Pull requests 讀寫權限）。以內建的 `GITHUB_TOKEN` 加入佇列無法觸發所需的 `merge_group` CI，缺少獨立權杖時工作會失敗。
- **只有原生自動合併**時，無佇列時，gh v2.106.0 即使收到 `--auto`，遇到 `CLEAN`、`HAS_HOOKS` 或 `UNSTABLE` 仍會以 `mergePullRequest` 和 `expectedHeadOid` 立即嘗試合併，其他狀態才申請啟用自動合併。若沒有必要檢查且 PR 可合併，就會立即合併，只有呼叫端的 `needs` 把關。沒有佇列時可以省略整段 `secrets`。
- **兩者都未啟用**時，只有 API 明確回報目標分支未受保護才會直接合併。這涵蓋未設保護的 Free 私有儲存庫。此時 `needs` 是唯一關卡，請列入所有必要測試。若分支受保護或無法確認設定，工作會失敗。

每次查詢都檢查 `autoMergeRequest.mergeMethod`。無佇列時若待處理要求的方式不是 `MERGE`，工作會嘗試停用並失敗，確認停用後重跑即可重新申請 merge commit。有佇列時由佇列在合併時決定方式，因此不依待處理要求的值拒絕 PR。

若已有待處理要求、已入列或已嘗試以 `--auto` 合併，遇到 head 或資格改變、未合併就關閉、逾時、其他錯誤或收到 INT／TERM 時，工作會盡力停用自動合併，並在確認仍在佇列時退列。確認 `MERGED` 後不再清理。清理失敗會保留原錯誤並另行報錯。若工作遭強制終止或清理失敗，請立即手動確認自動合併與佇列狀態。

合併、停用與退列使用同一權杖，優先使用 `merge-token`，未提供時使用 `GITHUB_TOKEN`（有佇列時必須提供獨立權杖）。查詢、關閉 issue 和觸發工作流程使用呼叫端的 `GITHUB_TOKEN`。呼叫端須授予範例中的四項權限，因為無法依輸入動態授予 `actions: write`。內建的 `GITHUB_TOKEN` 沒有 `workflows` 權限，合併修改 `.github/workflows/*` 的 PR 時可能遭拒，屆時工作會明確報錯。此情境尚未實測。

| 輸入 | 預設值 | 說明 |
| --- | --- | --- |
| `merge-method` | `merge` | 只接受此值。 |
| `base-branch` | `main` | PR 目標分支，也是後續工作流程使用的 ref。 |
| `close-issues` | `true` | 關閉同一儲存庫內仍開啟的 `closingIssuesReferences`，原因設為已完成。 |
| `close-comment` | `由 PR #<number> 合併完成。` | 將 `<number>` 替換為 PR 編號。 |
| `post-merge-workflow` | 空字串 | 填入要觸發的工作流程檔名。該檔須支援 `workflow_dispatch`，可用於補跑內建權杖合併後未觸發的主分支 CI。 |
| `runs-on` | `ubuntu-latest` | 預設使用 GitHub 託管的 runner，工作只呼叫 API。也可指定備有 Bash、gh、jq 和 GNU timeout 的受信任 Linux runner。 |
| `timeout-minutes` | `30` | 正整數，需涵蓋佇列等待及測試時間。腳本預留 30 秒回報逾時並清理。 |

PR 被移出佇列或逾時時，請先檢查必要檢查和佇列狀態。若有新提交，請對新 SHA 執行 CI。重跑已合併的 PR 會略過合併，重新檢查尚未關閉的 issue。若指定後續工作流程，重跑會再次觸發它。
