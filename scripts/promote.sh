#!/usr/bin/env bash
# Bring a published version bump to the protected main branch.
#
#   promote.sh propose <version>  open the bump's pull request and start its CI
#   promote.sh land               merge a bump pull request that is approved
#   promote.sh release            cut the GitHub release for the version on main
#
# GitHub decides whether a merge is allowed: nothing here approves a pull
# request or bypasses branch protection. Needs GH_TOKEN and GH_REPO.
set -euo pipefail

BASE="${BASE:-main}"

# Open bumps made by the Upstream workflow, never a fork's look-alike branch.
bumps() {
    gh pr list --base "${BASE}" --state open --limit 100 \
        --json number,headRefName,headRefOid,isCrossRepository,author,reviewDecision,mergeable \
        --jq '.[] | select((.isCrossRepository | not)
                and .author.login == "app/github-actions"
                and (.headRefName | test("^upstream/[0-9]+([.][0-9]+)*$")))
            | [.number, .headRefName, .headRefOid, .mergeable, .reviewDecision] | @tsv'
}

propose() {
    local version="$1" branch="upstream/$1" url rows number other_branch
    rows="$(bumps)"
    # A re-run of a failed job finds the pull request already open.
    url="$(gh pr list --base "${BASE}" --head "${branch}" --state open \
        --json url,isCrossRepository --jq '.[] | select(.isCrossRepository | not) | .url')"
    [[ -n "${url}" ]] || url="$(gh pr create --base "${BASE}" --head "${branch}" --title "Print Handy ${version}" --body \
"Pins [Print Handy ${version}](https://github.com/catduckgnaf/print-handy/releases/tag/${version}). The app image for this version is already built, smoke-tested and published.

The Promote workflow merges this once it is approved and its checks pass, then cuts the release. Do not add packaging changes here: the published image would not contain them.")"
    echo "Proposed in ${url}"

    while IFS=$'\t' read -r number other_branch _; do
        if [[ -n "${number}" && "${other_branch}" != "${branch}" ]]; then
            gh pr close "${number}" --delete-branch --comment "Superseded by ${url}"
        fi
    done <<< "${rows}"

    # Runs for a pull request opened with GITHUB_TOKEN wait for a manual
    # approval. A dispatch does not; it reports the required checks as commit
    # statuses (report-checks.sh). Start it last so that it is the newest run.
    sleep "${DISPATCH_DELAY:-20}"
    gh workflow run lint.yaml --ref "${branch}"
    gh workflow run builder.yaml --ref "${branch}"
}

land() {
    local rows number branch sha mergeable decision failed=0
    rows="$(bumps)"
    while IFS=$'\t' read -r number branch sha mergeable decision; do
        [[ -n "${number}" ]] || continue
        if [[ "${mergeable}" == CONFLICTING ]]; then
            echo "::error::#${number} (${branch}) conflicts with ${BASE}; merge ${BASE} into it"
            failed=1
        elif [[ "${decision}" != APPROVED ]]; then
            echo "#${number} (${branch}) is waiting for an approving review"
        elif gh api --method PUT "repos/${GH_REPO}/pulls/${number}/merge" \
                -f merge_method=squash -f sha="${sha}" \
                -f commit_title="Print Handy ${branch#upstream/} (#${number})"; then
            echo "Merged #${number} (${branch})"
        else
            echo "::warning::GitHub refused to merge #${number} (${branch}); the next run tries again"
        fi
    done <<< "${rows}"
    return "${failed}"
}

release() {
    local sha version pinned
    git fetch --quiet origin "${BASE}"
    sha="$(git rev-parse FETCH_HEAD)"
    version="$(git show "${sha}:print_handy/config.yaml" | sed -n 's/^version: "\(.*\)"$/\1/p')"
    pinned="$(git show "${sha}:print_handy/Dockerfile" | sed -n 's/^ARG PRINT_HANDY_VERSION=//p')"
    if [[ -z "${version}" || "${version}" != "${pinned}" ]]; then
        echo "${version:-?} is a packaging fix on Print Handy ${pinned:-?}: no release"
    elif gh release view "${version}" > /dev/null 2>&1; then
        echo "Release ${version} already exists"
    else
        gh release create "${version}" --target "${sha}" --title "Print Handy ${version}" \
            --notes "Runs [Print Handy ${version}](https://github.com/catduckgnaf/print-handy/releases/tag/${version}). Home Assistant offers the update in Settings > Apps."
    fi
}

case "${1:-}" in
    propose) propose "${2:?version}" ;;
    land) land ;;
    release) release ;;
    *) echo "usage: promote.sh propose <version> | land | release" >&2; exit 2 ;;
esac
