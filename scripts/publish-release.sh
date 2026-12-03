#!/usr/bin/env bash
# CI (.github/workflows/tmx.yml): publishes every file in the current folder as a GitHub release of
# this repository, and survives a flaky upload. The release is made as a draft first, each file is
# uploaded with retries and the upload is checked by name and size; only then does it go public. For
# a rolling release (tmx/staging) the draft sits under the tag <TAG>-next and the old release is
# removed only at that moment, so installs never see a half-uploaded release.
#
#   TAG=tmx/staging ROLLING=1 TARGET=<sha> TITLE=… NOTES=… [PRERELEASE=1] scripts/publish-release.sh
#   TAG=tmx/v1.2.3 TARGET=<sha> TITLE=… NOTES=… [PRERELEASE=1] scripts/publish-release.sh
#
# TARGET is the commit of this repository the tag is made at (the source lives elsewhere).
# Needs gh with GH_TOKEN, and GITHUB_REPOSITORY. Drafts left by an earlier failed run are removed.
set -euo pipefail
: "${TAG:?}" "${TITLE:?}" "${GITHUB_REPOSITORY:?}"
repo="$GITHUB_REPOSITORY"
draft="$TAG"
[ -n "${ROLLING:-}" ] && draft="$TAG-next"

# retry CMD...: up to 6 tries, waiting 10 s, 20 s, … in between.
retry() {
  local n=0
  until "$@"; do
    n=$((n + 1))
    [ "$n" -ge 6 ] && { echo "::error::gave up after $n tries: $*"; return 1; }
    echo "try $n failed, again in $((n * 10)) s: $*" >&2
    sleep $((n * 10))
  done
}
releases() { gh api "repos/$repo/releases?per_page=50" --jq "$1"; }
size() { stat -f%z "$1" 2>/dev/null || stat -c%s "$1"; }

# Drafts of an earlier run (ours or a half-finished gh release create).
for id in $(retry releases ".[] | select(.draft and (.tag_name == \"$draft\" or .tag_name == \"$TAG\")) | .id"); do
  echo "removing the draft $id left by an earlier run"
  retry gh api -X DELETE "repos/$repo/releases/$id" >/dev/null
done

args=(--repo "$repo" --draft --title "$TITLE")
[ -n "${TARGET:-}" ] && args+=(--target "$TARGET")
[ -n "${PRERELEASE:-}" ] && args+=(--prerelease)
args+=(--notes "${NOTES:-}")
# A create that failed on the way back may still have made the draft: look before trying again.
created() { [ -n "$(releases ".[] | select(.draft and .tag_name == \"$draft\") | .id")" ]; }
create() { created || gh release create "$draft" "${args[@]}" >/dev/null; }
retry create

for f in *; do
  retry gh release upload "$draft" --repo "$repo" --clobber -- "$f"
done
want=$(for f in *; do echo "$f $(size "$f")"; done | sort)
got=$(retry gh release view "$draft" --repo "$repo" --json assets --jq '.assets[] | select(.state == "uploaded") | "\(.name) \(.size)"' | sort)
if [ "$want" != "$got" ]; then
  echo "::error::the draft's files differ from the local ones"
  diff <(echo "$want") <(echo "$got") || true
  exit 1
fi

if [ -n "${ROLLING:-}" ]; then
  # The old release and its tag go now; the draft takes the tag at its target commit.
  for id in $(retry releases ".[] | select((.draft | not) and .tag_name == \"$TAG\") | .id"); do
    retry gh api -X DELETE "repos/$repo/releases/$id" >/dev/null
  done
  if gh api "repos/$repo/git/refs/tags/$TAG" >/dev/null 2>&1; then
    retry gh api -X DELETE "repos/$repo/git/refs/tags/$TAG" >/dev/null
  fi
  edit=(--tag "$TAG" --draft=false --latest=false)
else
  edit=(--draft=false)
fi
[ -n "${PRERELEASE:-}" ] && edit+=(--prerelease)
retry gh release edit "$draft" --repo "$repo" "${edit[@]}" >/dev/null
echo "published $TAG ($(echo "$want" | wc -l | tr -d ' ') files)"
