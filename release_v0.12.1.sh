#!/usr/bin/env bash
# Tag and publish curveRcore v0.11.0 as a GitHub release.
# Requirements: git, GitHub CLI (gh) authenticated via `gh auth login`.
# Run from the root of your local curveRcore clone.
set -euo pipefail

VERSION="0.12.1"
TAG="v${VERSION}"
BRANCH="main"          # change if your default branch is "master"
# Release notes are generated from this tag up to the new one.
# v0.8.0 = last published release, so the notes cover everything users
# haven't seen on the Releases page yet (including what went into v0.10.0).
# Set to "v0.10.0" if you only want PR#8-era changes listed.
NOTES_FROM="v0.8.0"

echo "==> Preflight checks"
command -v gh >/dev/null || { echo "GitHub CLI (gh) not installed"; exit 1; }
gh auth status >/dev/null 2>&1 || { echo "Run 'gh auth login' first"; exit 1; }

if [[ -n "$(git status --porcelain)" ]]; then
  echo "Working tree is not clean. Commit or stash changes first."; exit 1
fi

echo "==> Syncing ${BRANCH} (includes merged PR#8)"
git checkout "$BRANCH"
git pull --ff-only origin "$BRANCH"
git fetch --tags --force origin

if git rev-parse -q --verify "refs/tags/${TAG}" >/dev/null || \
   git ls-remote --exit-code --tags origin "refs/tags/${TAG}" >/dev/null 2>&1; then
  echo "Tag ${TAG} already exists locally or on origin. Aborting."; exit 1
fi

git rev-parse -q --verify "refs/tags/${NOTES_FROM}" >/dev/null || {
  echo "Notes start tag ${NOTES_FROM} not found. Edit NOTES_FROM."; exit 1; }

# Bump the R package version in DESCRIPTION if it isn't already 0.11.0
if [[ -f DESCRIPTION ]]; then
  CURRENT=$(grep -E '^Version:' DESCRIPTION | awk '{print $2}')
  echo "==> DESCRIPTION version: ${CURRENT}"
  if [[ "$CURRENT" != "$VERSION" ]]; then
    sed -i.bak -E "s/^Version:.*/Version: ${VERSION}/" DESCRIPTION && rm -f DESCRIPTION.bak
    git add DESCRIPTION
    git commit -m "Bump version to ${VERSION}"
    git push origin "$BRANCH"
  fi
fi

echo
echo "About to tag $(git rev-parse --short HEAD) as ${TAG} and publish a release."
read -r -p "Continue? [y/N] " ans
[[ "$ans" =~ ^[Yy]$ ]] || { echo "Cancelled."; exit 0; }

echo "==> Creating and pushing annotated tag ${TAG}"
git tag -a "$TAG" -m "curveRcore ${TAG}"
git push origin "$TAG"

echo "==> Publishing GitHub release"
gh release create "$TAG" \
  --verify-tag \
  --title "curveRcore ${TAG}" \
  --generate-notes \
  --notes-start-tag "$NOTES_FROM" \
  --latest

echo "==> Done:"
gh release view "$TAG" --web 2>/dev/null || gh release view "$TAG"
