---
type: guide
tags: [guide, ci, releases]
updated: 2026-12-26
sources: [raw/2026-12-26-github-actions-request.md, raw/2026-12-26-nightly-request.md, raw/2026-12-26-required-tests-request.md]
---
# CI and releases

`.github/workflows/ci.yml` has two jobs. Standard GitHub runners are free because the repository is public; `-large` and `-xlarge` ones are not.

- **test**: all tests and the wiki lint, on every pull request, push to `main` and published release. A failed run keeps its `.xcresult` for 7 days.
- **package**: after the tests pass, builds an unsigned `.ipa`. A push to `main` updates the nightly; a published release gets `UMDEvents-<tag>-unsigned.ipa`.

## Merging needs passing tests
The GitHub ruleset "Tests must pass on main" requires the `test` check, for administrators too. It is a repository setting (Settings → Rules → Rulesets), not a file here.

- Commits that haven't passed can't be pushed straight to `main` either, so every change needs a pull request.
- The check is matched by the job's name. Renaming `test` in the workflow, or skipping it for some files, leaves pull requests waiting forever until the ruleset is changed too.
- The tests compile a debug build. The release build is only compiled after merging, for the nightly.

## Nightly
One pre-release called `nightly` is updated after every push to `main` that passes the tests, so its page and download link stay the same. Its tag moves to the commit that was built; run `git fetch --tags --force` to follow it.

- Commits pushed together are built once, as the newest. If several pushes arrive during a build, only the newest waiting one is built. Failed tests leave the previous nightly in place.
- Pull requests are tested but not published.
- It has the same bundle ID as a numbered release, so installing one replaces the other.

## Making a release
Publish it on GitHub or with `gh release create`; the package follows by itself. For a release that has none, open Actions → CI → Run workflow and enter its tag. The workflow file comes from `main`, so this works for tags older than the workflow.

## Checking the workflow locally
The `run:` steps are ordinary shell, so run them by hand in a fresh `git clone` with `TAG` set, using a simulator that exists on this Mac. Two things differ: this Mac has a newer Xcode (leave out `DEVELOPER_DIR`), and triggers, `${{ }}` expressions and permissions are only evaluated on GitHub.

- Rehearse **Publish** with a stand-in `gh` script earlier in `PATH` that only prints its arguments. The real one changes the public release.
- `actionlint` checks syntax and expressions. `act push -j test -P macos-26=-self-hosted` runs a job directly on the Mac, without isolation; never run the `package` job that way with a token. Neither tool has been tried here.
- Opening a pull request is the only full check of the test job.

## Why it is set up this way
- **Xcode 26.6 on `macos-26`**, although development uses Xcode 27.3. Simulators hang on GitHub's public Xcode 27 runners (runner-images issue 15553). It also checks the README's claim that the iOS 26 SDK is enough. Code that needs the iOS 27 SDK will fail here.
- **The package is unsigned**, because signing needs a paid Apple account and its certificate in GitHub secrets. An iPhone refuses it until a sideloading tool signs it with the user's own Apple account.
- Ad-hoc signatures are added only to record the App Group. A tool that renames the group leaves the widget without data, since `Shared/CampusSnapshot.swift` has a fixed name. Not tried on an iPhone.

See [[testing-and-debugging]] for running tests locally and [[bundle-identifier]] for the ID.

## Version numbers

Set `MARKETING_VERSION` (what people see, such as 1.1.0) and `CURRENT_PROJECT_VERSION` (one higher for every release) in all six
places in `UMDEvents.xcodeproj/project.pbxproj`. The app and its widget must have the same numbers. Describe the version in
`CHANGELOG.md`, merge that into `main`, then publish the release from `main` with the tag `v<version>`.
