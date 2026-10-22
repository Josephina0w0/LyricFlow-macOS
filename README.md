# 流光歌词 · LyricFlow for macOS

一个安静待在菜单栏里的原生 macOS 歌词应用。它会跟随 Apple Music 或 Spotify，在不打断阅读、写作和工作的情况下显示当前歌词。

> A small native macOS lyrics companion for Apple Music and Spotify, designed to stay readable without getting in the way.

![Compact floating lyrics overlay](docs/compact-overlay.png)

## 功能 / Features

- 自动识别 Apple Music 与 Spotify 当前歌曲和播放进度
- LRCLIB 同步歌词，未命中时自动使用网易云音乐后备搜索
- 菜单栏显示完整当前歌词
- 两行紧凑浮窗：当前行 + 下一行
- 浮窗宽度跟随歌词长度，无边框透黑圆角背景
- 可输入 `0–95%` 调整背景深度，设置会自动保存
- 默认锁定并允许鼠标穿透；鼠标移入时自动隐藏，移开恢复
- 可解锁拖动、隐藏下一行、前后调整 0.5 秒并重新搜索
- 本机歌词缓存；重复播放无需再次联网
- LRC 百分秒、毫秒及一行多时间戳支持

## 下载 / Download

前往 [Releases](../../releases/latest) 下载 Universal ZIP，同时支持 Apple Silicon 和 Intel Mac。

本项目使用临时签名但未经过 Apple 公证。首次启动如被 macOS 拦截，请在 Finder 中右键应用并选择“打开”，或前往“系统设置 → 隐私与安全性”允许打开。

## 使用 / Usage

1. 启动 Apple Music 或 Spotify 并播放歌曲。
2. 打开“流光歌词”。
3. macOS 首次询问自动化权限时选择允许。
4. 点击菜单栏歌词可调整显示、时间偏移和背景深度。

播放器支持目前仅限 Apple Music 和 Spotify。欢迎提交其他播放器适配。

## 从源码构建 / Build from source

要求 macOS 13 或更高版本及 Xcode Command Line Tools。

```bash
git clone https://github.com/Josephina0w0/LyricFlow-macOS.git
cd LyricFlow-macOS
swift test
./build_app.sh
```

通用版应用会生成在 `dist/流光歌词.app`。

## 隐私 / Privacy

应用没有账号、广告或遥测。它只读取当前歌曲的标题、歌手、专辑、时长和播放位置。为了查找歌词，这些歌曲信息会发送给 LRCLIB；未命中时会发送给网易云音乐。歌词缓存仅保存在本机：

```text
~/Library/Application Support/LyricFlow/Lyrics
```

## 数据源与免责声明 / Sources & disclaimer

- [LRCLIB](https://lrclib.net/) — 开放歌词库
- 网易云音乐公开 Web 接口 — 中文歌曲后备搜索
- 交互方式受 [LyricsX](https://github.com/ddddxxx/LyricsX) 启发；本项目为独立实现

歌词版权属于各自权利人。本项目与 Apple、Spotify、网易云音乐或 LRCLIB 均无隶属或官方合作关系。第三方接口可能随时发生变化。

## 参与贡献 / Contributing

Bug 报告、播放器适配、歌词源和界面改进都欢迎提交 Issue 或 Pull Request。提交前请运行：

```bash
swift test
```

## License

[MIT](LICENSE)
