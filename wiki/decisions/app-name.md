---
type: decision
tags: [decision, naming]
date: 2026-12-27
status: accepted
sources: [raw/2026-12-27-rename-request.md]
---
# App name

**Context**: the app was called UMD Events, but it also covers news, classes, exams, deadlines and a map. The user asked for a new name.

**Decision**: the English name is **Terp Daily**. It fits more than events and works in Siri phrases such as "What's the news in Terp Daily". The Chinese name stays "UMD 校园资讯", because the user only chose an English one.

**Consequences**
- Only the visible name changed. The bundle ID, App Group, widget kinds, scheme, targets and source folders are still called UMDEvents, so installed copies keep their data and widgets ([[bundle-identifier]]).
- The name is in `project.pbxproj` (`INFOPLIST_KEY_CFBundleDisplayName`, app and widget), `UMDEvents/InfoPlist.xcstrings`, both `Localizable.xcstrings` and the Swift literals that use them as keys. Siri reads it from the display name ([[siri]], [[localization]]).
- The GitHub repository is now `kinghua0629/Terp-Daily`. GitHub redirects old links and git addresses as long as no new repository takes the name `UMD-Events`, so never create one.
- Releases up to 1.2.0 carry the old name, and files in `raw/` keep the old links.
- "Terps" is a name the university uses. An App Store release may need its permission. This hasn't been checked.
