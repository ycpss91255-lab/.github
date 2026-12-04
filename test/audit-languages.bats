#!/usr/bin/env bats

setup() {
  fixtures="$BATS_TEST_DIRNAME/fixtures/audit-languages"
  mkdir -p "$BATS_TEST_TMPDIR/script"
  script="$BATS_TEST_TMPDIR/script/audit-languages.sh"
  cp "$BATS_TEST_DIRNAME/../script/audit-languages.sh" "$script"
  cp "$fixtures/topics.yaml" "$BATS_TEST_TMPDIR/topics.yaml"
  export PATH="$fixtures:$PATH"
  export GH_FIXTURE="$fixtures/responses.json"
  export GH_LOG="$BATS_TEST_TMPDIR/gh.log"
}

@test "--validate 離線驗證合法 topics.yaml" {
  run bash "$script" --validate
  [[ "$output" == "topics.yaml 結構有效。" ]]
  [[ "$status" -eq 0 ]]
  [[ ! -e "$GH_LOG" ]]
}

@test "--validate 離線拒絕未宣告的 topic" {
  printf '  invalid: [unknown]\n' >> "$BATS_TEST_TMPDIR/topics.yaml"
  run bash "$script" --validate
  [[ "$output" == *"invalid: 未宣告的 topic: unknown"* ]]
  [[ "$status" -eq 1 ]]
  [[ ! -e "$GH_LOG" ]]
}

@test "--dry-run 列出跨頁 repo 的排序語言分布與缺少 manifest 的 repo" {
  run bash "$script" --dry-run
  [[ "$output" == *"clean | Rust=90 B (90.0%), Shell=10 B (10.0%) | rust | 符合"* ]]
  [[ "$output" == *"outside | Python=100 B (100.0%) | — | 未列入 topics.yaml"* ]]
  [[ "$output" == *"empty | — | rust | 無語言資料"* ]]
  [[ "$status" -eq 0 ]]
}

@test "--dry-run 對照語言 topics 並標記有 .base 且 Shell/Go 過半的 repo" {
  run bash "$script" --dry-run
  [[ "$output" == *"inflated | Go=45 B (45.0%), Shell=40 B (40.0%), Rust=15 B (15.0%) | rust | 主要語言不符；疑似受 base 影響"* ]]
  [[ "$output" == *"wrong | Python=85 B (85.0%), Rust=15 B (15.0%) | rust | 主要語言不符"* ]]
  [[ "$output" == *"shell-app | Shell=100 B (100.0%) | bash | 符合"* ]]
  [[ "$status" -eq 0 ]]
}

@test "--dry-run 標出 docker/.base 與根目錄的 .base 並計入彙總" {
  run bash "$script" --dry-run
  [[ "$output" == *"nested | Shell=70 B (70.0%), Go=20 B (20.0%), Rust=10 B (10.0%) | rust | 主要語言不符；疑似受 base 影響 (docker/.base/)"* ]]
  [[ "$output" == *"疑似受 base 影響 (.base/)"* ]]
  [[ "$output" == *"總計 7 個 repo，主要語言不符 3，疑似受 base 影響 2，無語言資料 1，未列入 topics.yaml 1，API 失敗 0。"* ]]
  [[ "$status" -eq 0 ]]
  [[ "$(wc -l < "$GH_LOG")" -eq 12 ]]
}

@test "--dry-run 回報 API 失敗並繼續稽核其他 repo" {
  export FAIL_ENDPOINT=repos/ycpss91255-lab/clean/languages
  run bash "$script" --dry-run
  [[ "$output" == *"clean: 無法讀取 languages"* ]]
  [[ "$output" == *"wrong | Python=85 B"* ]]
  [[ "$output" == *"API 失敗 1。"* ]]
  [[ "$status" -eq 1 ]]
}

@test "拒絕寫入模式" {
  run bash "$script" --apply
  [[ "$output" == *"用法："* ]]
  [[ "$status" -eq 2 ]]
  [[ ! -e "$GH_LOG" ]]
}
