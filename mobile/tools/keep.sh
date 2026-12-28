#!/bin/bash
# Puts a folder on a branch of its own, in place of what was there. Used by the workflow.
set -euo pipefail
cd "$1"
rm -rf .git
git init -q -b "$2"
git add .
git -c user.name=build -c user.email=build@users.noreply.github.com commit -qm "$2 of $GITHUB_SHA"
for wait in 5 20 60 0; do
  git push -qf "https://x-access-token:$TOKEN@github.com/$GITHUB_REPOSITORY" "$2" && exit 0
  sleep "$wait"
done
exit 1
