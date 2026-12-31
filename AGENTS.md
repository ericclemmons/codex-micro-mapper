# Codex Micro Mapper

This is Eric's personal software. These rules override the global ones for this repo.

## Merge and release without asking

- When CI passes and no review feedback is open, mark the PR ready, squash-merge it and release it. Don't ask first, and don't wait for Eric's review.
- Merging to `main` bumps the patch version and publishes the release and the Homebrew cask. If the Release run is cancelled because it got no runner, rerun it.
- Then install it: `brew update && brew upgrade --cask ericclemmons/tap/codex-micro-mapper`. Quit the app and open it again from `/Applications`.
- Check that the new version is installed and that the app is still running. Then tell Eric what changed and what to try on the Micro.
- Never copy a local build into `/Applications`: its signature differs, so macOS can drop the app's permissions.

Still ask before deleting releases or tags, changing secrets, or removing a feature Eric didn't ask to remove.

## Checks

Run `make test` before you push. It covers what the app decides, not how `blood/app` talks to macOS and the Micro. Try changes there on the real app.
