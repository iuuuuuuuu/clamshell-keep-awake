# 盒盖不休眠

一个 macOS 菜单栏小工具：通过 `pmset -a disablesleep` 让 MacBook 在合盖时也不进入睡眠。

## 下载安装

到 [Releases](https://github.com/iuuuuuuuu/clamshell-keep-awake/releases) 下载 `ClamshellKeepAwake.dmg`，打开后把 App 拖进 `Applications`。

## 使用

- 打开应用后，菜单栏会出现笔记本图标。
- 点击图标：
  - `开启盒盖不休眠`：对电池和电源都设置 `SleepDisabled = 1`。
  - `关闭并恢复睡眠`：设置 `SleepDisabled = 0`。
  - `退出应用（自动恢复睡眠）`：退出前自动尝试恢复睡眠设置。
- 每次切换会弹出 macOS 管理员授权框，这是修改 `pmset` 所必需的；授权由系统处理，应用不会保存密码。

## 注意

- 开启后合盖不睡会增加耗电和发热，建议放在通风处，不要放进包里合盖运行。
- 如果应用被强制退出、系统崩溃或断电，`pmset` 的 `SleepDisabled` 可能停留在开启状态；重新打开应用点击 `关闭并恢复睡眠` 即可。
- 可在终端检查当前状态：

```bash
pmset -g | grep SleepDisabled
```

## 系统要求

- macOS 13 或更新版本
- Apple Silicon / Intel Mac 均可；release 中的 DMG 为当前机器构建的 arm64 版本

## 构建

需要 Xcode Command Line Tools：

```bash
./build.sh
```

产物：`dist/ClamshellKeepAwake.app`

打包 DMG：

```bash
hdiutil create -volname "ClamshellKeepAwake" -srcfolder dist/ClamshellKeepAwake.app -ov -format UDZO dist/ClamshellKeepAwake.dmg
```
