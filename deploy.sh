#!/usr/bin/env bash
# 오더킹 웹앱을 GitHub Pages에 올린다.
# 사용: bash deploy.sh            (기본: jkldream/orderking, 브랜치 gh-pages)
set -euo pipefail

REPO="${1:-jkldream/orderking}"
BRANCH="${2:-gh-pages}"
BASE_HREF="/${REPO#*/}/"

export PATH=/workspace/sdk/flutter/bin:$PATH
cd /workspace/orderking_app

flutter build web --release --base-href "$BASE_HREF" --pwa-strategy=none

WORK=$(mktemp -d)
cd "$WORK"
git init -q
git config user.name "jkldream"
git config user.email "jkldream@users.noreply.github.com"
cp -r /workspace/orderking_app/build/web/. .
touch .nojekyll
git add -A
git commit -qm "deploy: $(date '+%Y-%m-%d %H:%M:%S')"
git branch -M "$BRANCH"
git remote add origin "https://github.com/${REPO}.git"
git push -f origin "$BRANCH"
echo "pushed to ${REPO}#${BRANCH} (base ${BASE_HREF})"
