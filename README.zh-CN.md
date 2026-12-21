<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="Resources/Brand/logo-dark.svg">
    <img src="Resources/Brand/logo.svg" alt="Toque" width="280">
  </picture>
</p>

<h3 align="center">一条由你设计的触控栏。</h3>

<p align="center">
  在 Claude Code 里打开它，说出你想要的触控栏；或者用几行 JSON 写一个主题，保存的同时就能看到变化。
  按钮可以运行任何东西。<br>
  Claude Code、你的 CI、任何脚本或 API，都在指尖。免费、开源。
</p>

<p align="center">
  <a href="https://github.com/jotage0410/toque/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/jotage0410/toque/actions/workflows/ci.yml/badge.svg"></a>
  <a href="LICENSE"><img alt="MIT License" src="https://img.shields.io/badge/license-MIT-0E0F13"></a>
  <img alt="macOS 12 or later" src="https://img.shields.io/badge/macOS-12%2B-0E0F13">
  <img alt="Apple silicon and Intel" src="https://img.shields.io/badge/Apple%20silicon%20%2B%20Intel-universal-0E0F13">
</p>

<p align="center">
  <a href="https://jotage0410.github.io/toque/"><b>网站</b></a> ·
  <a href="docs/gallery.md"><b>主题画廊</b></a> ·
  <a href="docs/themes.md">主题</a> ·
  <a href="docs/integrations.md">集成</a> ·
  <a href="docs/widgets.md">组件</a> ·
  <a href="ROADMAP.md">路线图</a> ·
  <a href="README.md">English</a> ·
  <a href="README.pt-BR.md">Português</a>
</p>

<p align="center">
  <img src="docs/images/hero.gif" alt="真实的触控栏在几个 Toque 主题之间切换，然后是 Palco 主题，吉祥物宣布构建已通过" width="100%">
</p>

> 文档（docs/）目前只有英文版。应用本身支持简体中文。

## 让 Claude 帮你定制

Toque 就是为“开口就改”而做的。克隆仓库，在
[Claude Code](https://docs.claude.com/en/docs/claude-code) 里打开，说出你想要什么：

```bash
git clone https://github.com/jotage0410/toque.git
cd toque
claude
```

> *给我做一条剪视频用的触控栏，深色，时间线快捷键只在 Final Cut 里出现*<br>
> *做一个和我的 VS Code 配色一致的主题*<br>
> *把走来走去的吉祥物换成一只猫*<br>
> *把我的 GitHub Actions 状态放到触控栏上*

如果你还没装 Toque，Claude 会先帮你装好，然后写好你的触控栏、应用它，并在说“完成”之前看一眼你真实的触控栏。
它遵循的步骤在 [`.claude/skills/touchbar`](.claude/skills/touchbar/SKILL.md)；Codex、Cursor
等其他代理也遵循同样的步骤（[AGENTS.md](AGENTS.md)）。你完全不用打开 JSON 文件，它写下的每样东西都是一个你能看懂、
也能撤销的小文件。

下面这条触控栏只来自一句话：*“一条用 Claude 写代码的触控栏，霓虹主题，把吉祥物换成一只猫”*，交给一个从没见过这个项目的
Claude。这是真实触控栏的截图：

<p align="center"><img src="docs/images/asked-neon-cat.png" alt="黑色触控栏，霓虹粉：esc、Claude、回答、toque 字样、一只走动的猫、Explain 按钮、旋钮上带猫的音量、时间" width="100%"></p>

这只猫在 [examples/characters](examples/characters/cat.json) 里，可以直接使用。

## 为什么选择 Toque

触控栏本是一条什么都能做的玻璃，大多数时候却只显示同样几个按钮。Toque 让它真正属于你：

- **像网页一样设计，像原生应用一样呈现。** 一个主题就是一个小小的 JSON 文件：颜色、字体、圆角、材质、动效。
  保存文件，触控栏当场重绘。[画廊](docs/gallery.md)里自带三十多个主题，菜单里的
  *主题 → 基于当前主题新建…* 会给你一份副本作为起点。
- **高级材质。** 顶边带高光、边缘带渐变的 Liquid Glass，与 Apple 原生触控栏一致的 Native 外观，磨砂玻璃、
  细线描边或纯色，可以用于整条触控栏，也可以只用于单个按钮。
- **有品位的 RGB。** 绕着按键流动的光谱、波浪、极光、呼吸、星光、从指尖荡开的涟漪，或者一碰就亮的按键。
  由 GPU 绘制（约 1% CPU），在低电量模式和“减弱动态效果”下会自动停下。
- **有个性的动效。** 按下时像果冻一样压扁、滑块会拉伸（Elástica）；或者一个舞台，吉祥物在触控栏上走来走去，
  有事发生时开口说话（Palco）。
- **Claude Code 就在指尖。** 一眼看出会话是在思考、在运行工具、在等你，还是已经完成。Claude 需要你时，
  触控栏会闪烁并轻触你的手指；点一下就把它的终端带到前台。Ask Claude 按钮可以在任何应用里修正、翻译或解释选中的文字。
- **什么都能和触控栏对话。** 在脚本、定时任务或 `toque://` 链接里执行
  `toque set deploy "live" --icon checkmark.circle.fill`，它就会出现。可以从任何 JSON API 取值，也可以运行任何快捷指令。
- **打字时，也是你的主题。** 点进文本框，触控栏中间就变成 macOS 建议的词和一个表情按钮，样式和你的其他按钮一样；
  点一个词就能输入。更喜欢 Apple 的建议？菜单里的 *输入时*。某些应用想保留它们自己的触控栏也可以：
  *使用 Chrome 自己的触控栏*。
- **你的应用，也用你的主题。** Chrome 和 Safari 里的后退、前进、刷新和你的标签页；访达里的显示方式和新建文件夹；
  邮件里的回复和归档；备忘录里的清单和样式；VS Code 里的命令面板、终端和调试；日历里的今天、视图和新建日程；
  提醒事项里的完成、旗标和缩进；照片里的收藏、旋转、编辑和裁剪；Obsidian 里的命令面板、链接和关系图；Zoom 和 Teams
  里的静音、视频、共享和举手；Keynote 讲演里的播放、幻灯片和评论；Numbers 表格里的行、列、排序和过滤；音乐里的音量和
  迷你播放器。全都画得和你的触控栏其余部分一样，而不是系统自带的样子。
- **按住 ⌥ 换一条触控栏。** 给项目加上 `"holding": "option"`，按住 ⌥（或 ⌘、⌃、⇧）时它们就会占满触控栏，松开后你的触控栏回来。快速按 ⌘C，或按住 ⇧ 打大写字母，都不会切换。
- **没有触控栏？它住在你的屏幕上。** 按 ⌃⌥⌘T，同一条触控栏就会浮在程序坞上方，任何 Mac 都可以，带着你的主题和按钮。
- **一分钟上手。** 欢迎窗口只请求它需要的那一项权限，提供一条起步触控栏（基础、开发者、媒体）和一个主题，
  并备份你原来的一切。
- **MTMR 能做的，一样不少。** 35 个以上的组件（媒体、电池、AirPods、天气、日历、番茄钟、网络、推出、随航……）、
  手势、分组、可视化定制器，首次启动时还会导入你的 MTMR 预设。支持 English、Português 和简体中文。

<p align="center">
  <img src="docs/images/themes/native.png" alt="Native 主题，接近 Apple 原生触控栏" width="100%"><br>
  <img src="docs/images/themes/liquid-glass.png" alt="Liquid Glass 主题" width="100%"><br>
  <img src="docs/images/themes/liquid-glass-light.png" alt="Liquid Glass Light 主题" width="100%"><br>
  <img src="docs/images/themes/minimal.png" alt="Minimal 主题" width="100%"><br>
  <img src="docs/images/effects/rgb.gif" alt="RGB 主题：光谱绕着每个按键流动" width="100%"><br>
  <sub>真实触控栏截图。更多见<a href="docs/gallery.md">画廊</a>。</sub>
</p>

<p align="center">
  <img src="docs/images/apps/switching.gif" alt="Palco 主题下真实的触控栏：先是输入建议，然后是带标签页的 Chrome、访达、邮件、备忘录和 VS Code 的触控栏，esc 和右侧始终不动" width="100%"><br>
  <sub>一条触控栏，随应用而变：打字时，以及在 Chrome、访达、邮件、备忘录和 VS Code 里，中间会变成那一刻需要的东西，而且是你的主题。</sub>
</p>

| Claude 正在思考 | 正在运行工具 | 需要你 | 完成 |
| --- | --- | --- | --- |
| ![正在思考](docs/images/claude-thinking.png) | ![正在运行工具](docs/images/claude-tool.png) | ![需要你](docs/images/claude-needs-you.png) | ![完成](docs/images/claude-done.png) |

## 安装

Toque 免费开源，背后没有付费的 Apple 开发者账号，所以下载的版本没有经过 Apple 公证。两种安装方式：

**下载。** 从 [Releases](https://github.com/jotage0410/toque/releases/latest) 获取
`Toque-<version>-unsigned.zip`，解压后把 Toque 移到“应用程序”文件夹并打开一次；macOS 第一次会拒绝。
打开 **系统设置 → 隐私与安全性**，滚动到关于 Toque 的提示，点击 **仍要打开**。或者在终端里执行：

```bash
xattr -dr com.apple.quarantine /Applications/Toque.app
```

更新之后，macOS 会忘记辅助功能权限：把 Toque 从列表中移除再重新添加
（[FAQ](docs/faq.md#macos-says-toque-cannot-be-opened-or-cannot-be-verified-what-do-i-do)）。

**从源码构建**，完全不会有警告：

```bash
git clone https://github.com/jotage0410/toque.git
cd toque
./build.sh run
```

`./build.sh run` 会构建一个调试版本并打开它（`./build.sh help` 列出其他命令，例如 `release` 和 `dmg`）。
想长期使用，就把 `Toque.app` 移到 `/Applications`。欢迎窗口会引导你开启辅助功能权限，Toque 需要它来发送
Esc 和媒体键等按键。如果你用过 MTMR，请先退出它：Toque 会把你的预设、字体和图片一起带过来。

系统要求：macOS 12 或更高版本。带触控栏的 MacBook Pro，或任何把触控栏显示在屏幕上的 Mac。
在 macOS 27、M2 上开发和测试。

## 打造你自己的触控栏

所有东西都在 `~/Library/Application Support/Toque/`：

| 文件 | 是什么 |
| --- | --- |
| `items.json` | 你的触控栏：放哪些项目、放在哪里、多宽（菜单里的 *打开预设*） |
| `themes/*.json` | 你的主题；`themes/examples/` 里是可以复制的内置主题 |
| `channels/*.json` | 脚本和应用放到触控栏上的值 |
| `bin/toque` | 命令行工具 |

一个完整的主题可以只有这么小：

```json
{
  "$schema": "../theme.schema.json",
  "name": "Dusk",
  "material": "liquidGlass",
  "backgroundGradient": ["#6B4A8E", "#2C2556", "#11131F"],
  "backgroundAngle": 0,
  "textColor": "#FFFFFF",
  "cornerRadius": 10
}
```

![真实触控栏上的 Dusk 主题](docs/images/themes/dusk.png)

把它保存为 `themes/dusk.json`，在 **主题** 菜单里选中，然后继续编辑：每次保存，触控栏都会跟着变。
所有键都在 [docs/themes.md](docs/themes.md)，JSON schema 让编辑器可以自动补全。示例触控栏在
[examples/presets](examples/presets)。

## 一分钟上手集成

```bash
# 把任何东西放到触控栏上（在 items.json 里加 {"type": "channel", "id": "deploy"}）
toque set deploy "deploying…" --icon arrow.up.circle --state busy
toque set deploy "live" --icon checkmark.circle.fill --color "#3CCB7F" --state done --expires 60

# 说点什么（Palco 的吉祥物会在对话气泡里说出来）
toque toast "Coffee time"

# 从脚本或快捷指令切换主题
open -g "toque://theme?use=midnight"
```

`toque` 在 `~/Library/Application Support/Toque/bin/`；把它加入 `PATH`，或者用完整路径调用。

**Claude Code：** 在触控栏里加上 `{"type": "claudeCode"}`，然后在菜单里选择 **Claude Code → 在 Claude Code
中安装钩子…**。它只报告状态：Toque 从不替 Claude 回答或批准任何东西。**Ask Claude** 按钮使用你已经装好的
[Claude Code CLI](https://docs.claude.com/en/docs/claude-code)，不带工具、不保存会话，所以不需要管理 API 密钥。
详见 [docs/integrations.md](docs/integrations.md)。

## 文档

以下文档目前为英文。

| | |
| --- | --- |
| [Themes](docs/themes.md) · [Gallery](docs/gallery.md) | 每个主题键、字体、动效、分享主题 |
| [Integrations](docs/integrations.md) | 频道、`toque`、`toque://`、Claude Code、Ask Claude、JSON、快捷指令、屏幕上的触控栏 |
| [Widgets](docs/widgets.md) | 每种项目类型、参数和动作 |
| [FAQ](docs/faq.md) | 权限、MTMR、没有触控栏、故障排除 |
| [Architecture](docs/ARCHITECTURE.md) | 代码如何组织、改什么去哪里改 |
| [Releasing](docs/releasing.md) | 如何构建和发布版本（未签名），以及分支项目如何签名 |

## 参与贡献

在 [Show and tell](https://github.com/jotage0410/toque/discussions/categories/show-and-tell)
展示你做的触控栏，在 [Q&A](https://github.com/jotage0410/toque/discussions/categories/q-a) 提问。欢迎提交
bug 报告、主题和组件：见 [CONTRIBUTING.md](CONTRIBUTING.md) 和[路线图](ROADMAP.md)。一个新主题就是一个 JSON
文件加一张截图；[主题提交](.github/ISSUE_TEMPLATE/theme_submission.yml)表单会接手后面的事。请阅读
[行为准则](CODE_OF_CONDUCT.md)，安全问题请按 [SECURITY.md](SECURITY.md) 的说明私下报告。决策方式见
[GOVERNANCE.md](GOVERNANCE.md)。欢迎用中文提问，也欢迎完善这份中文说明。

## 致谢

Toque 是 Anton Palgunov 及其贡献者的 [MTMR — My TouchBar My Rules](https://github.com/Toxblh/MTMR) 的分支。
感谢他们多年来打造了最好的开源触控栏应用。第三方声明见 [NOTICE.md](NOTICE.md)。

## 许可证

[MIT](LICENSE)，免费开源，没有付费版本。上游项目和第三方部分见 [NOTICE.md](NOTICE.md)。
