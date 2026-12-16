# DewSpace 发布手册

在本仓库中调用 [`$release`](../.agents/skills/release/SKILL.md) 可筹备或继续发布。只想验证打包时，使用 `$release 只做本地演练`。

首版分发面向 Apple 芯片、macOS 26 及以上。使用装有完整 Xcode、Swift 6.2 或更高版本和 Python 3.9+ 的 Mac。在仓库根目录执行命令。

| 命令 | 应用 | 默认快捷键 | 更新 |
| --- | --- | --- | --- |
| `make run` | DewSpace Dev，`dev.deweyou.dewspace.dev` | ⌃⇧Space | 仅检查正式版，不安装 |
| `make production` | 本地 DewSpace，`dev.deweyou.dewspace` | ⇧⌘Space | 仅检查正式版，不安装 |
| `make release` | 正式签名的 DewSpace，同正式 Bundle ID | ⇧⌘Space | 通过 Sparkle 检查并安装更新 |

`make build` 仅构建 Dev。设置与菜单栏均可手动检查更新。Dev 和本地 production 只读取 Latest 的 appcast 版本信息，按构建号比较，不执行下载或安装。两个本地包位于 `.build/`。Dev 与正式版的偏好设置、别名和历史记录独立。本地 production 和已安装的正式版共享数据和快捷键，请避免同时启动。

## 准备版本

1. 对照上个正式标签到候选提交的改动，整理用户能感知的变化。首次发布从项目起点核对。先让用户确认中英文更新日志，再打正式包。
2. 在 [Info.plist](../Info.plist) 递增版本号和构建号。每次正式发布使用新的 X.Y.Z 和更大的正整数构建号。
3. 在 [CHANGELOG.md](../CHANGELOG.md) 的 Unreleased 下方新增 `## X.Y.Z (N)`。依次写 `### zh-Hans`、`### en`，每条用 `- ` 开头的单行纯文本。转移已完成的条目，保留旧版本。设置页、Sparkle 和 GitHub 使用最新版本段落。
4. 运行 `make release-check`。它会跑测试、用临时密钥构建 ad hoc 包、制作 DMG 和 ZIP、签名并验证 ZIP 与 appcast、核对 SHA-256，结束时清除临时产物。这个步骤不提交公证。
5. 核对 Dev 与正式版可同时唤起、设置窗口的版本和双语日志、快捷键、登录启动和旧偏好的兼容性。提交改动并确认发布 Mac 上的工作区干净。

## 发布 Mac

首次发布需在获得授权后准备 Developer ID Application 证书及私钥、notarytool 钥匙串配置和 DewSpace 专属 Sparkle 密钥。先运行 `swift build`，首次创建密钥用 `.build/artifacts/sparkle/Sparkle/bin/generate_keys --account dewspace-website`。保管好私钥备份，将公钥固定在发布环境中。后续发布沿用同一密钥，勿临时生成或复用 DewShot 的账户。

`make release` 和 `make release-preflight` 从本机 `~/.config/dewspace/release.plist` 读取以下三个字符串，非空的同名环境变量优先。配置文件仅限当前用户读写（权限 600），证书私钥、更新私钥和 Apple 凭据保留在钥匙串。

| 字段 | 内容 |
| --- | --- |
| `CODESIGN_IDENTITY` | 完整的 Developer ID Application 证书名，可与同一团队的其他应用共用 |
| `NOTARY_PROFILE` | notarytool 钥匙串配置名，可复用同一团队的公证配置 |
| `SPARKLE_PUBLIC_KEY` | DewSpace 专属的 Base64 公钥，与 `dewspace-website` 密钥配对 |

运行 `make release-preflight` 检查环境。它使用真实签名身份给临时程序签名并请求时间戳，验证 Sparkle 签名，再通过 Apple 公证历史接口检查凭据。首次使用可能出现钥匙串授权提示。此命令不打包产品、不提交公证，也不发布版本。`make release-check` 仍使用临时密钥独立演练。

获得签名和公证授权后执行 `make release`。脚本核对证书和公钥，签名应用及嵌套组件，提交应用和 DMG 到 Apple 公证，装订票据并执行 Gatekeeper 检查，最后签署更新包和更新源。产物保存在 `.build/releases/DewSpace-X.Y.Z-N-arm64/`，已有目录不会覆盖。公证失败时使用输出的提交 ID 查询 `xcrun notarytool log`。

## GitHub Releases

确认目标提交已推送至 `deweyou/dewspace`，对应标签未占用。获得创建草稿授权后执行以下命令。公证回执和 commit.txt 留在本地。

```bash
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
build=$(plutil -extract CFBundleVersion raw Info.plist)
base="DewSpace-$version-$build-arm64"
dir=".build/releases/$base"
(cd "$dir" && shasum -a 256 -c SHA256SUMS) &&
gh release create "v$version" --repo deweyou/dewspace --draft \
  --target "$(cat "$dir/commit.txt")" --title "DewSpace $version" \
  --notes-file "$dir/notes.md" "$dir/$base.dmg" "$dir/$base.zip" \
  "$dir/appcast.xml" "$dir/SHA256SUMS"
```

核对草稿中的文案、提交和四个附件。获得公开发布授权后将该版本发布为 Latest。保留版本化 ZIP 的原文件名，签名后不要改写 XML。预发布版本不得替换 Latest。

发布后从全新目录下载 Latest 的四个附件，执行 `shasum -a 256 -c SHA256SUMS`，与发布 Mac 的清单比对。确认 [更新源](https://github.com/deweyou/dewspace/releases/latest/download/appcast.xml) 指向本次标签的 ZIP，执行 `sign_update --account dewspace-website --verify appcast.xml`。从 DMG 安装到应用程序目录，验收首次启动、检查更新和版本显示。第二版起还要用上一正式版验证从检查更新到安装重启的完整路径，并确认偏好保留。

如发现问题，先将 Latest 指回已验证且含完整更新源的上一版本。已升级的用户需要更高构建号的修复版。首版无可回退版本时先暂停分发并报告影响。
