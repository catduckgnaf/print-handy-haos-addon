#!/usr/bin/env bash
# Report finished jobs of a dispatched run as commit statuses.
#
#   report-checks.sh <check name>=<job result> ...
#
# GitHub does not count the check runs of a workflow_dispatch towards a pull
# request's required checks; it does count commit statuses. Only a job result
# of "success" is reported as success. Needs GH_TOKEN with statuses: write.
set -euo pipefail

for pair in "$@"; do
    result="${pair##*=}"
    state=failure
    if [[ "${result}" == success ]]; then state=success; fi
    gh api --method POST "repos/${GITHUB_REPOSITORY}/statuses/${GITHUB_SHA}" \
        -f state="${state}" -f context="${pair%=*}" -f description="Job result: ${result}" \
        -f target_url="${GITHUB_SERVER_URL}/${GITHUB_REPOSITORY}/actions/runs/${GITHUB_RUN_ID}" \
        --jq '[.context, .state] | @tsv'
done
