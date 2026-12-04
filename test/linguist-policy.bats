#!/usr/bin/env bats

@test "四語組織規範同步提供 vendored、documentation、generated 的遞迴範例" {
  for doc in "$BATS_TEST_DIRNAME"/../profile/README*.md; do
    for rule in '/.base/** linguist-vendored' '/third_party/** linguist-vendored' \
      '/vendor/** linguist-vendored' '/upstream/** linguist-vendored' \
      '/docs/imported/** linguist-documentation' '/generated/** linguist-generated'; do
      run grep -Fx "$rule" "$doc"
      [[ "$output" == "$rule" ]]
    done
    grep -F 'https://github.com/github-linguist/linguist/blob/main/docs/overrides.md' "$doc"
    grep -F 'script/audit-languages.sh --dry-run' "$doc"
  done
}

@test "四語規範同時列出兩種 base subtree prefix" {
  for locale in "" .zh-TW .zh-CN .ja; do
    doc="$BATS_TEST_DIRNAME/../profile/README${locale}.md"
    run grep -Fx '/docker/.base/** linguist-vendored' "$doc"
    [[ "$output" == '/docker/.base/** linguist-vendored' ]]
    grep -F '`.base/`' "$doc" | grep -F '`docker/.base/`'
  done
}

@test "四語規範指明 managed 結束標記及 base 自動產生規則的時機" {
  for locale in "" .zh-TW .zh-CN .ja; do
    doc="$BATS_TEST_DIRNAME/../profile/README${locale}.md"
    run grep -F '# managed by template: line endings end (do not remove)' "$doc"
    [[ "$output" == *'https://github.com/ycpss91255-lab/base/issues/2523'* ]]
    [[ "$output" == *'`init`'* && "$output" == *'`upgrade`'* ]]
  done
}
