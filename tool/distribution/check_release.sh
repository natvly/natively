#!/usr/bin/env bash
# Run immediately before staging a public release. Local rehearsals stay offline.
set -euo pipefail
cd "$(dirname "$0")/../.."
repo=natvly/natively
sha=$(git rev-parse HEAD)
if [[ -n "$(git status --porcelain)" ]]; then
  echo "Release requires a clean checkout." >&2
  exit 1
fi
if [[ "$(gh api "repos/$repo/commits/main" --jq .sha)" != "$sha" ]]; then
  echo "Release requires the current public main commit." >&2
  exit 1
fi

# Check the post-merge runs. A green PR can have a different merge tree.
for workflow in ci.yaml platform-ci.yaml; do
  run=$(gh run list --repo "$repo" --workflow "$workflow" --branch main \
    --commit "$sha" --event push --limit 1 --json databaseId --jq '.[0].databaseId // empty')
  if [[ -z "$run" ]]; then
    echo "No main run for $workflow at $sha." >&2
    exit 1
  fi
  gh run view "$run" --repo "$repo" --json conclusion,jobs,headSha |
    jq -e --arg sha "$sha" --arg workflow "$workflow" '
      .headSha == $sha and .conclusion == "success" and
      (.jobs | length) >= (if $workflow == "ci.yaml" then 3 else 2 end) and
      all(.jobs[]; .conclusion == "success")
    ' >/dev/null || {
      echo "Release blocked. Check https://github.com/$repo/actions/runs/$run" >&2
      exit 1
    }
done
echo "All main checks passed for $sha."
