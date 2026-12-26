#!/usr/bin/env bash
# Renders the manifests for $TARGET with exact image digests and commits them to
# env/$TARGET. Argo CD deploys that branch, so its history is the release history.
set -euo pipefail
: "${TARGET:?}" "${BASE_URL:?}" "${EXPECTED_COMMIT:?}" "${REGISTRY:?}" "${RUN_URL:?}" "${ACTOR:?}"

digest() { docker buildx imagetools inspect "$REGISTRY/$1:sha-$EXPECTED_COMMIT" --format '{{.Manifest.Digest}}'; }
api="$REGISTRY/api@$(digest api)"
web="$REGISTRY/web@$(digest web)"
branch="env/$TARGET"
out="$(mktemp -d)"

if git fetch origin "$branch" 2>/dev/null; then
  git worktree add -B "$branch" "$out" FETCH_HEAD
else
  git worktree add --orphan -b "$branch" "$out"
fi

# Releases can overlap, for example while an older one waits for approval.
if [ -f "$out/SOURCE_COMMIT" ]; then
  current="$(cat "$out/SOURCE_COMMIT")"
  if [ "$current" != "$EXPECTED_COMMIT" ] && git merge-base --is-ancestor "$EXPECTED_COMMIT" "$current"; then
    echo "$TARGET already runs the newer $current. Use the Rollback workflow to go back." >&2
    exit 1
  fi
fi

kubectl kustomize "deploy/envs/$TARGET" |
  sed -e "s|registry.invalid/api:unset|$api|" -e "s|registry.invalid/web:unset|$web|" \
      -e "s|host.invalid|${BASE_URL#https://}|" > "$out/manifests.yaml"
if grep -q '\.invalid' "$out/manifests.yaml"; then echo "Unresolved placeholder" >&2; exit 1; fi
echo "$EXPECTED_COMMIT" > "$out/SOURCE_COMMIT"

approver="$(gh api "repos/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID/approvals" --jq '[.[] | select(.state=="approved") | .user.login] | unique | join(", ")')"
pr="$(gh api "repos/$GITHUB_REPOSITORY/commits/$EXPECTED_COMMIT/pulls" --jq '.[0].html_url // "none"')"

cd "$out"
git config user.name 'github-actions[bot]'
git config user.email '41898282+github-actions[bot]@users.noreply.github.com'
git add -A
if git diff --cached --quiet; then echo "Already published"; exit 0; fi
git commit -F - <<MSG
Release ${EXPECTED_COMMIT:0:12} to $TARGET

Source-commit: $EXPECTED_COMMIT
Pull-request: $pr
Triggered-by: $ACTOR
Approved-by: ${approver:-not required}
Workflow-run: $RUN_URL
MSG
git push origin "HEAD:$branch"
