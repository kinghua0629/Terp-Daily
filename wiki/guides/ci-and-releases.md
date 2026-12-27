---
type: guide
tags: [guide, ci, releases]
updated: 2026-12-26
sources: [raw/2026-12-26-github-actions-request.md]
---
# CI and releases

`.github/workflows/ci.yml` has two jobs. Standard GitHub runners are free because the repository is public; `-large` and `-xlarge` ones are not.

- **test**: all tests and the wiki lint, on every pull request, push to `main` and published release. A failed run keeps its `.xcresult` for 7 days.
- **package**: after the tests pass for a published release, builds the tag and adds `UMDEvents-<tag>-unsigned.ipa` to it.

## Making a release
Publish it on GitHub or with `gh release create`; the package follows by itself. For a release that has none, open Actions → CI → Run workflow and enter its tag. The workflow file comes from `main`, so this works for tags older than the workflow.

## Why it is set up this way
- **Xcode 26.6 on `macos-26`**, although development uses Xcode 27.3. Simulators hang on GitHub's public Xcode 27 runners (runner-images issue 15553). It also checks the README's claim that the iOS 26 SDK is enough. Code that needs the iOS 27 SDK will fail here.
- **The package is unsigned**, because signing needs a paid Apple account and its certificate in GitHub secrets. An iPhone refuses it until a sideloading tool signs it with the user's own Apple account.
- Ad-hoc signatures are added only to record the App Group. A tool that renames the group leaves the widget without data, since `Shared/CampusSnapshot.swift` has a fixed name. Not tried on an iPhone.

See [[testing-and-debugging]] for running tests locally and [[bundle-identifier]] for the ID.
