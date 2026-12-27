# Request for GitHub Actions

> 开源项目的action编译测试免费吗？免费的话，请帮我写测试action，并且编译完成的包要放在release里面

(Is building and testing with Actions free for an open source project? If so, write a test action, and put the built package in the release.)

## Findings on 2026-12-26
- GitHub docs: standard GitHub-hosted runners are free in public repositories. Larger runners (`-large`, `-xlarge`) are billed. This repository is public.
- `macos-26` runner: Xcode 26.6 is the default, with an iPhone 17 Pro simulator on iOS 26.5. Image 20261215.0569.1.
- `xcode-27` runner: Xcode 27.0 to 27.3 RC, but simulators overload the public runners since image 20261216.0451 (https://github.com/actions/runner-images/issues/15553, open).
- The development Mac has Xcode 27.3 only.
