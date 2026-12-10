#!/usr/bin/env bash
# Releases one package of this workspace to pub.dev when its pubspec version
# is new.
#
# Usage: release_package.sh <package> [<required package>]
#
# The package's version is new when neither its tag (<package>-v<version>)
# exists on origin nor pub.dev has that version; any other version is skipped
# and the script succeeds. For a new version it pushes the tag at HEAD, starts
# publish-<package>.yml on that tag, waits for that run and fails when the run
# fails. pub.dev accepts the run because its ref is the tag that the package's
# tag pattern names.
#
# With <required package>, a new version is tagged only once pub.dev has the
# required package's current workspace version; the script fails when it never
# appears.
#
# Runs from the repository root. gh needs GH_TOKEN with contents: write and
# actions: write. RELEASE_POLL_SECONDS sets the wait between polls.
set -euo pipefail

package="$1"
required="${2:-}"
poll_seconds="${RELEASE_POLL_SECONDS:-15}"

error() {
  echo "::error::$1"
  exit 1
}

pubspec_version() {
  local version
  version="$(sed -n 's/^version:[[:space:]]*//p' "packages/$1/pubspec.yaml" | tr -d "\"' \r")"
  [[ -n "$version" ]] || error "packages/$1/pubspec.yaml has no version."
  echo "$version"
}

# Succeeds when pub.dev has version $2 of package $1, fails when it doesn't,
# and exits with an error on any other answer.
on_pub_dev() {
  local status
  status="$(curl -sS -o /dev/null -w '%{http_code}' \
    "https://pub.dev/api/packages/$1/versions/$2" || true)"
  case "$status" in
    200) return 0 ;;
    404) return 1 ;;
    *) error "pub.dev answered HTTP $status for $1 $2." ;;
  esac
}

# Succeeds when tag $1 exists on origin, fails when it doesn't, and exits with
# an error when origin can't be read.
tag_exists() {
  local rc=0
  git ls-remote --exit-code --tags origin "refs/tags/$1" >/dev/null || rc=$?
  case "$rc" in
    0) return 0 ;;
    2) return 1 ;;
    *) error "git ls-remote failed with exit code $rc." ;;
  esac
}

version="$(pubspec_version "$package")"
tag="$package-v$version"

if tag_exists "$tag"; then
  echo "::notice::Tag $tag exists, so $package $version is not released again."
  exit 0
fi
if on_pub_dev "$package" "$version"; then
  echo "::notice::pub.dev already has $package $version, so it is not released again."
  exit 0
fi

if [[ -n "$required" ]]; then
  required_version="$(pubspec_version "$required")"
  found=false
  for _ in 1 2 3 4 5 6 7 8; do
    if on_pub_dev "$required" "$required_version"; then
      found=true
      break
    fi
    sleep "$poll_seconds"
  done
  [[ "$found" == true ]] ||
    error "pub.dev doesn't have $required $required_version, which $package $version is released after."
fi

git tag "$tag" HEAD
git push origin "refs/tags/$tag"
echo "Pushed tag $tag."

workflow="publish-$package.yml"
not_started="No $workflow run started on $tag. Start it by hand with \`gh workflow run $workflow --ref $tag\`; this workflow skips $tag from now on."
commit="$(git rev-parse HEAD)"
dispatched_at="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
gh workflow run "$workflow" --ref "$tag" || error "$not_started"

# The dispatched run is the one on this commit created since the dispatch.
run_id=""
for _ in $(seq 1 20); do
  run_id="$(gh run list --workflow "$workflow" --event workflow_dispatch \
    --commit "$commit" --created ">=$dispatched_at" --limit 1 \
    --json databaseId --jq '.[0].databaseId // empty' || true)"
  [[ -n "$run_id" ]] && break
  sleep "$poll_seconds"
done
[[ -n "$run_id" ]] || error "$not_started"

echo "Waiting for $workflow run $run_id."
gh run watch "$run_id" --exit-status --compact --interval "$poll_seconds" ||
  error "$workflow run $run_id failed, so pub.dev may not have $package $version. Re-run its failed jobs; this workflow skips $tag from now on."
echo "Published $package $version."
