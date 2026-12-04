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
