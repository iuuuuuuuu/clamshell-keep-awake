# 不眠盒

> ClamshellKeepAwake · 盒盖不休眠

一个 macOS 菜单栏小工具：通过 `pmset -a disablesleep` 让 MacBook 在合盖时也不进入睡眠。

## 下载安装

到 [Releases](https://github.com/iuuuuuuuu/clamshell-keep-awake/releases) 下载最新 Release 中的 `.dmg`，打开后把 `不眠盒.app` 拖进 `Applications`。

## 使用

- 打开应用后，菜单栏会出现笔记本图标。
- 点击图标：
  - `开启盒盖不休眠`：对电池和电源都设置 `SleepDisabled = 1`。
  - `关闭并恢复睡眠`：设置 `SleepDisabled = 0`。
  - `退出应用（自动恢复睡眠）`：退出前自动尝试恢复睡眠设置。
- 如果 App 记录为开启状态，但 `SleepDisabled` 被系统或其他工具重置为 0，会自动恢复为开启。
- 首次切换会弹出一次 macOS 管理员授权框；应用会写入一条只允许 `pmset -a disablesleep 0/1` 的 sudoers 规则（`/etc/sudoers.d/bumianhe-pmset`），之后切换不再需要授权。要撤销：`sudo rm /etc/sudoers.d/bumianhe-pmset`。

## 注意

- 开启后合盖不睡会增加耗电和发热，建议放在通风处，不要放进包里合盖运行。
- 如果应用被强制退出、系统崩溃或断电，`pmset` 的 `SleepDisabled` 可能停留在开启状态；重新打开应用点击 `关闭并恢复睡眠` 即可。
- 可在终端检查当前状态：

```bash
pmset -g | grep SleepDisabled
```

## 系统要求

- macOS 13 或更新版本
- Release 中的 DMG 为 universal（arm64 + x86_64）

## 首次打开

本项目使用本地 ad-hoc 签名，未做 Apple notarization。若 macOS 提示无法验证开发者，请在 Finder 中右键 `不眠盒.app` → `打开`，或执行：

```bash
xattr -dr com.apple.quarantine /Applications/不眠盒.app
```

## 构建

需要 Xcode Command Line Tools：

```bash
./build.sh
```

产物：`dist/不眠盒.app`

打包 DMG：

```bash
hdiutil create -volname "不眠盒" -srcfolder dist/不眠盒.app -ov -format UDZO dist/不眠盒.dmg
```
