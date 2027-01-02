#!/usr/bin/env bats

setup() {
  export PATH="$BATS_TEST_TMPDIR:$PATH" LOG="$BATS_TEST_TMPDIR/calls"
  export GH_TOKEN=job MERGE_TOKEN='' PR=42 REPO=org/project HEAD_SHA=abc
  export BASE_BRANCH=main MERGE_METHOD=merge TIMEOUT_MINUTES=30
  export CLOSE_ISSUES=true CLOSE_COMMENT='由 PR #<number> 合併完成。' POST_MERGE_WORKFLOW=''
  export AUTO=false QUEUE=false PROTECTED=false STATES='open merged'
  cd "$BATS_TEST_TMPDIR"
  touch calls
  printf '#!/bin/bash\nexit 0\n' > sleep
  cat > gh <<'SH'
#!/bin/bash
set -eu
[[ ! -v MERGE_TOKEN ]] || exit 1
echo "$GH_TOKEN $*" >> "$LOG"
case "$*" in
  *closingIssuesReferences*)
    echo '{"data":{"repository":{"pullRequest":{"closingIssuesReferences":{"nodes":[
      {"repository":{"nameWithOwner":"org/project"},"number":1,"state":"OPEN"},
      {"repository":{"nameWithOwner":"org/project"},"number":2,"state":"CLOSED"},
      {"repository":{"nameWithOwner":"org/other"},"number":3,"state":"OPEN"}]}}}}}' ;;
  *dequeuePullRequest*) exit 0 ;;
  *'node(id:'*) echo '{"data":{"node":{"state":"OPEN","isInMergeQueue":true}}}' ;;
  "api graphql "*)
    read -ra states <<< "$STATES"
    i=$(wc -l < snapshots)
    echo x >> snapshots
    draft=false state=OPEN head=abc queued=false request=null
    case "${states[i]:-missing}" in
      open) ;;
      waiting) request='{"mergeMethod":"MERGE"}' ;;
      squash) request='{"mergeMethod":"SQUASH"}' ;;
      rebase) request='{"mergeMethod":"REBASE"}' ;;
      draft) draft=true ;;
      queued) queued=true ;;
      changed) head=def ;;
      closed) state=CLOSED ;;
      merged) state=MERGED ;;
      *) exit 1 ;;
    esac
    echo "{\"data\":{\"repository\":{\"autoMergeAllowed\":$AUTO,\"pullRequest\":{
      \"isMergeQueueEnabled\":$QUEUE,\"isInMergeQueue\":$queued,\"autoMergeRequest\":$request,
      \"id\":\"PR_node\",\"headRefOid\":\"$head\",\"baseRefName\":\"$BASE_BRANCH\",\"isDraft\":$draft,
      \"isCrossRepository\":false,\"state\":\"$state\"}}}}" ;;
  "api repos/org/project/branches/"*) echo "{\"protected\":$PROTECTED}" ;;
  *--disable-auto) exit "${DISABLE_STATUS:-0}" ;;
  "workflow run "*) exit "${DISPATCH_STATUS:-0}" ;;
  "pr merge "*) exit "${MERGE_STATUS:-0}" ;;
  "issue close "*) ;;
  *) exit 1 ;;
esac
SH
  chmod +x gh sleep
  touch snapshots
}

execute() {
  python3 "$BATS_TEST_DIRNAME/extract-auto-merge.py" > merge.sh && bash merge.sh
}

no_writes() {
  ! grep -E ' (pr merge|issue close|workflow run) ' calls
}

@test "direct merge pins the tested head and closes only open local issues" {
  run execute
  [ "$status" -eq 0 ]
  grep -Fx 'job pr merge 42 --repo org/project --merge --match-head-commit abc' calls
  grep -Fx 'job issue close 1 --repo org/project --reason completed --comment 由 PR #42 合併完成。' calls
  [ "$(grep -c ' issue close ' calls)" -eq 1 ]
  ! grep 'workflow run' calls
}

@test "reject squash before any API call" {
  MERGE_METHOD=squash
  run execute
  [ "$status" -ne 0 ]
  [[ "$output" == *merge-method* ]]
  [ ! -s calls ]
}

@test "queue requires a separate merge token before writes" {
  QUEUE=true
  run execute
  [ "$status" -ne 0 ]
  [[ "$output" == *merge-token* ]]
  no_writes
}

@test "queue uses app only to merge and waits for confirmation before close and dispatch" {
  QUEUE=true MERGE_TOKEN=app STATES='open waiting queued merged'
  BASE_BRANCH=release POST_MERGE_WORKFLOW=ci.yaml
  run execute
  [ "$status" -eq 0 ]
  grep -Fx 'app pr merge 42 --repo org/project --merge --match-head-commit abc --auto' calls
  [ "$(grep -c '^app ' calls)" -eq 1 ]
  [ "$(grep -c 'isInMergeQueue' calls)" -eq 4 ]
  tail -2 calls | head -1 | grep '^job issue close '
  tail -1 calls | grep -Fx 'job workflow run ci.yaml --repo org/project --ref release'
}

@test "native auto merge waits and honors disabled issue closing" {
  AUTO=true STATES='open waiting merged' CLOSE_ISSUES=false
  run execute
  [ "$status" -eq 0 ]
  grep '^job pr merge .* --auto$' calls
  ! grep 'closingIssuesReferences' calls
}

@test "protected branch or ambiguous detection never permits direct merge" {
  for PROTECTED in true null; do
    run execute
    [ "$status" -ne 0 ]
    no_writes
    : > snapshots
  done
  QUEUE=null PROTECTED=false
  run execute
  [ "$status" -ne 0 ]
  no_writes
}

@test "failed query stops before writes" {
  STATES=error
  run execute
  [ "$status" -ne 0 ]
  no_writes
}

@test "dequeue, closed PR and changed head stop all follow-up writes" {
  AUTO=true POST_MERGE_WORKFLOW=ci.yaml
  for reason in dequeued closed changed; do
    STATES="open waiting $reason"
    if [[ "$reason" == dequeued ]]; then STATES='open queued open'; fi
    run execute
    [ "$status" -ne 0 ]
    [[ "$output" == *"$reason"* ]]
    ! grep -E 'issue close|workflow run' calls
    : > snapshots
  done
}

@test "merged retry skips queue submission and preserves literal comment" {
  STATES=merged QUEUE=true CLOSE_COMMENT='$(exit 1) & #<number>'
  run execute
  [ "$status" -eq 0 ]
  ! grep 'pr merge' calls
  grep -F -- '--comment $(exit 1) & #42' calls
}

@test "already queued retry waits without submitting another merge" {
  STATES='queued merged' QUEUE=true MERGE_TOKEN=app
  run execute
  [ "$status" -eq 0 ]
  ! grep 'pr merge' calls
  grep 'issue close' calls
}

@test "poll timeout reports recovery before job termination" {
  AUTO=true
  printf '#!/bin/bash\nif [[ -s snapshots && "$*" == *graphql* ]]; then exit 124; fi\nexec /usr/bin/timeout "$@"\n' > timeout
  chmod +x timeout
  run execute
  [ "$status" -ne 0 ]
  [[ "$output" == *"timed out"* ]]
  ! grep 'issue close' calls
  grep -Fx "job pr merge 42 --repo org/project --disable-auto" calls
}

@test "passing the job token as the queue secret is rejected" {
  QUEUE=true MERGE_TOKEN=job
  run execute
  [ "$status" -ne 0 ]
  [[ "$output" == *merge-token* ]]
  no_writes
}

@test "merge failure cannot trigger issue closure or dispatch" {
  export MERGE_STATUS=1
  POST_MERGE_WORKFLOW=ci.yaml
  run execute
  [ "$status" -ne 0 ]
  grep 'pr merge' calls
  ! grep -E 'issue close|workflow run' calls
}

@test "job is restricted to eligible PRs with explicit permissions" {
  python3 - "$BATS_TEST_DIRNAME/../.github/workflows/auto-merge.yml" <<'PY'
import sys
import yaml

with open(sys.argv[1]) as stream:
    workflow = yaml.load(stream, Loader=yaml.BaseLoader)
call = workflow["on"]["workflow_call"]
assert call["secrets"]["merge-token"]["required"] == "false"
assert workflow["permissions"] == {}
job = workflow["jobs"]["merge"]
assert job["permissions"] == dict.fromkeys(["contents", "issues", "pull-requests", "actions"], "write")
assert job["if"].split(" && ") == [
    "github.event_name == 'pull_request'",
    "github.event.pull_request.base.ref == inputs.base-branch",
    "github.event.pull_request.head.repo.full_name == github.repository",
    "!github.event.pull_request.draft",
]
PY
}

@test "head change disarms with the merge token" {
  AUTO=true MERGE_TOKEN=app STATES='open waiting changed'
  run execute
  [ "$status" -ne 0 ]
  [[ "$output" == *"head changed"* ]]
  grep -Fx 'app pr merge 42 --repo org/project --disable-auto' calls
}

@test "eligibility change and unmerged close disarm an existing request" {
  AUTO=true
  for reason in draft closed; do
    STATES="waiting $reason"
    run execute
    [ "$status" -ne 0 ]
    grep -Fx 'job pr merge 42 --repo org/project --disable-auto' calls
    : > calls
    : > snapshots
  done
}

@test "ambiguous submission and failed refresh both disarm" {
  AUTO=true
  for MERGE_STATUS in 1 0; do
    export MERGE_STATUS
    STATES='open error'
    run execute
    [ "$status" -ne 0 ]
    grep -Fx 'job pr merge 42 --repo org/project --disable-auto' calls
    : > calls
    : > snapshots
  done
}

@test "cancel during polling disarms on TERM and INT" {
  AUTO=true STATES='open waiting merged'
  for signal in TERM INT; do
    printf '#!/bin/bash\nkill -%s "$PPID"\n' "$signal" > sleep
    run execute
    grep -Fx 'job pr merge 42 --repo org/project --disable-auto' calls
    [ "$status" -ne 0 ]
    ! grep 'issue close' calls
    : > calls
    : > snapshots
  done
}

@test "failed disarm preserves original error and requires manual intervention" {
  export DISABLE_STATUS=1
  AUTO=true STATES='waiting changed'
  run execute
  [ "$status" -ne 0 ]
  [[ "$output" == *"head changed"* ]]
  [[ "$output" == *"::error::"*"disable-auto"*"manually"* ]]
}

@test "already queued failure uses explicit dequeue even if disable-auto succeeds" {
  QUEUE=true MERGE_TOKEN=app STATES='queued error'
  run execute
  [ "$status" -ne 0 ]
  grep -Fx 'app pr merge 42 --repo org/project --disable-auto' calls
  grep '^app api graphql .*dequeuePullRequest' calls
  grep 'PR_node' calls
}

@test "dispatch failure after confirmed MERGED never disarms" {
  export DISPATCH_STATUS=1
  AUTO=true POST_MERGE_WORKFLOW=ci.yaml
  run execute
  [ "$status" -ne 0 ]
  grep 'workflow run' calls
  ! grep -- '--disable-auto' calls
}

@test "non-MERGE pending request is disarmed on initial and later refresh" {
  AUTO=true POST_MERGE_WORKFLOW=ci.yaml
  for STATES in 'squash merged' 'open waiting rebase merged'; do
    run execute
    [ "$status" -ne 0 ]
    [[ "$output" == *"MERGE"*"rerun"* ]]
    grep 'autoMergeRequest { mergeMethod }' calls
    grep -Fx 'job pr merge 42 --repo org/project --disable-auto' calls
    ! grep -E 'issue close|workflow run' calls
    : > calls
    : > snapshots
  done
}

@test "queue controls merge method even with a different pending method" {
  QUEUE=true MERGE_TOKEN=app STATES='squash queued merged'
  run execute
  [ "$status" -eq 0 ]
  ! grep 'pr merge' calls
}
