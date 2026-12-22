# CodexHost 自动归档助手（Windows 版）

> 作者：**抖音：作者灵感大王AiGC**
>
> 给 CodexHost 群聊配一套**不烧 token**的后台自动归档、每日复盘、保活与定时开关机工具：选行业模板 → 一键部署 → 自动建目录、自动去重归档、自动复盘。

![Platform](https://img.shields.io/badge/Platform-Windows%2010%20%2F%2011-0078D6?logo=windows)
![.NET](https://img.shields.io/badge/.NET%20Framework-4.x-512BD4)
![Version](https://img.shields.io/badge/Version-2.0%20%E5%A4%9A%E8%A1%8C%E4%B8%9A%E6%A8%A1%E6%9D%BF-blue)
![License](https://img.shields.io/badge/License-MIT-green)

---

## 这是什么

**CodexHost 自动归档助手**是一个 Windows 桌面小工具（单文件 `.exe`，约 130 KB），用于把 CodexHost 群聊里的创作/工作产出自动整理到按日期分类的工作区，并在后台完成：

- 图片 / 视频按 **SHA256 内容哈希去重**归档，绝不重复保存
- 聊天记录按消息 **seq 增量追加**，不重复导出旧消息
- 分镜 / 剧本按用户确认口令自动归档定稿（影视创作模板）
- 每天固定时间自动 `@复盘员` 写「每日沉淀」，并更新长期「经验库」
- 守护进程保活（watcher + supervisor）、开机清锁并拉起 CodexHost
- 到点自动开机 / 唤醒、复盘完成后自动休眠（需 BIOS RTC 支持）
- 14 项自动检测，缺什么补什么

整个后台归档与守护由 PowerShell 脚本执行，**不调用 AI、不消耗 token**；只有每日复盘会由群里的复盘员 AI 完成。

## 功能特性

| 能力 | 说明 |
| --- | --- |
| 🧩 多行业模板 | 影视创作、通用办公、教育教研、设计创意、电商运营、自媒体内容、学习研究、自由自定义，共 8 套模板 |
| 📁 一键自动建目录 | 按模板每天自动创建 `工作区/YYYY年M月D日/分类文件夹/`，并可追加额外子文件夹 |
| 🖼 图片去重归档 | 读取群成员生成的图片，SHA256 哈希去重后复制到 `日期/图片类/` |
| 🎬 视频去重归档 | 扫描附件目录的视频，SHA256 哈希去重后按日期归档到 `日期/视频类/` |
| 💬 聊天记录增量存档 | 每 20 分钟检查，只追加新消息到 `日期/聊天记录/<群名> 聊天记录.md` |
| 🎞 分镜 / 剧本定稿 | 用户说「本段分镜确认」「本段剧本确认」或明确确认后，自动写入对应定稿文件并保留修订记录 |
| 📝 每日复盘 | 到点自动触发复盘员生成 `日期/沉淀/每日沉淀.md`，并合并更新 `工作区/经验库.md` |
| 🛡 后台保活 | watcher + supervisor 双层守护，异常退出自动拉起 |
| 🔁 开机清锁 | 开机自动检测并清理过期 `store.lock`，再拉起 CodexHost |
| ⏰ 定时开关机 | 到点自动开机 / 唤醒触发复盘；复盘完成后自动休眠（Windows 任务计划 + BIOS RTC） |
| 🔍 自动检测 | 14 项部署后体检：安装、运行、目录、任务、锁、休眠、自动登录、群聊、RTC 等 |
| 🧾 AGENTS.md 自动生成 | 按所选行业模板生成工作区规则；软件生成的规则重新部署会更新，用户自定义规则不覆盖 |

## 截图

> 暂无截图。欢迎在 Issues 里反馈界面问题或提交截图。

## 快速开始

### 方式一：直接下载（推荐）

1. 打开本仓库的 [Releases](../../releases) 页面，下载最新 `CodexHost-Auto-Archive_v2.0_Windows.zip`（Release 附件）；也可以直接下载仓库 [`release/`](release/) 目录里的 `CodexHost自动归档助手_v2.0_多行业模板.zip`。
2. 解压，得到唯一文件夹 `CodexHost自动归档助手/`，里面包含 `CodexHost自动归档助手.exe` 和 `使用说明.txt`。
3. 双击 `CodexHost自动归档助手.exe`（会请求管理员权限，用于写计划任务和任务计划）。
4. 在界面里：
   - 选择**行业模板**（如「影视创作」），会自动填好各分类文件夹，也可手动修改
   - 确认 CodexHost 目录、工作区目录、群聊名称、每日复盘点、复盘员句柄
   - 点 **🚀 一键部署 / 修复全部**
   - 点 **🔍 自动检测**，确认 14 项检测结果
   - 按提示完成 **BIOS RTC 定时开机**（不同主板路径不同，详见 [docs/使用说明.txt](docs/使用说明.txt)）
5. 需要重开 CodexHost 时，双击桌面的 **一键重开CodexHost.lnk**。

### 方式二：从源码构建

环境要求：Windows 10/11，自带 .NET Framework 4.x 的 `csc.exe`（`C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe`）。

```powershell
# 在仓库根目录执行
pwsh -File .\scripts\build.ps1
```

构建产物：
- `dist\CodexHost自动归档助手.exe`
- `dist\CodexHost自动归档助手_v2.0_多行业模板.zip`

脚本会把 `src\payload\` 下的 PowerShell 脚本与 Markdown 模板作为内嵌资源编译进 exe，因此最终只需要分发一个 exe 即可。

## 行业模板

| 模板 | 图片 | 视频 | 音频 | 文档 | 其他 | 聊天记录 | 复盘 | 额外子文件夹 | 分镜/剧本 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 影视创作 | 图片 | 视频 | 音频 | 文档 | 其他 | 聊天记录 | 沉淀 | — | 分镜、剧本 |
| 通用办公 | 图片 | 视频 | 录音 | 文档 | 附件 | 群聊记录 | 每日复盘 | 表格、PDF、项目资料 | — |
| 教育教研 | 图片素材 | 课程视频 | 音频 | 课件文档 | 其他 | 群聊记录 | 教研沉淀 | 教案、课件、试题、学情分析 | — |
| 设计创意 | 成品图 | 视频 | 音频 | 需求文档 | 其他 | 群聊记录 | 复盘沉淀 | 参考图、源文件、文案 | — |
| 电商运营 | 商品图 | 短视频 | 音频 | 运营文档 | 其他 | 群聊记录 | 每日复盘 | 详情页、文案、数据报表 | — |
| 自媒体内容 | 封面配图 | 视频素材 | 音频 | 脚本文案 | 其他 | 选题记录 | 复盘沉淀 | 标题库、发布清单、数据截图 | — |
| 学习研究 | 图表 | 课程视频 | 录音 | 资料文献 | 其他 | 讨论记录 | 学习沉淀 | 笔记、作业、题库 | — |
| 自由自定义 | 图片 | 视频 | 音频 | 文档 | 其他 | 聊天记录 | 沉淀 | 可自行填写 | 可选 |

## 归档后的目录结构

```text
<工作区>\
├─ AGENTS.md                         # 按行业模板生成的工作区规则（可自定义，不被覆盖）
├─ 经验库.md                          # 长期经验库（复盘时自动合并）
└─ 2026年12月22日\                    # 每天自动新建
   ├─ 图片\                          # 图片类（名称随模板变化）
   ├─ 分镜\                          # 影视模板启用时存在
   ├─ 剧本\                          # 影视模板启用时存在
   ├─ 聊天记录\<群名> 聊天记录.md
   ├─ 视频\
   ├─ 音频\
   ├─ 文档\
   ├─ 其他\
   └─ 沉淀\每日沉淀.md
```

后台脚本、状态文件、日志与归档配置放在：

```text
<CodexHost 目录>\tools\
├─ archive-config.json               # 当前行业模板与分类目录配置
├─ image-sync-watcher.ps1 等脚本
├─ *-state.json                      # 哈希去重 / 增量位置状态
└─ *.log                             # 各任务运行日志
```

## 去重与不重复机制

- **图片 / 视频**：按文件内容计算 SHA256，`sync-images-state.json` / `sync-videos-state.json` 记录已归档哈希；同时扫描工作区历史日期文件夹里已有的哈希，跨天、重启、重跑都不会重复保存。
  同一个文件 5:00 与另一个 4:49 的视频内容不同，哈希不同，都会各自保存；内容完全相同即使文件名不同也只保存一次。
- **聊天记录**：`chat-export-state.json` 记录每个群已导出的最大 `seq`，只追加大于该值的新消息。
- **分镜 / 剧本**：按「日期 + 镜头范围 / 场次」定位小节；同一小节再次确认会更新正文并追加修订记录，不重复堆叠。
- **经验库**：复盘时去重合并，不重复追加同一条经验。

## 自动检测 14 项

| Key | 检测内容 |
| --- | --- |
| `codexhost_installed` | CodexHost 是否安装、能否找到 CLI |
| `codexhost_running` | CodexHost Host / Web 是否运行 |
| `workspace_dir` | 工作区目录是否存在 |
| `archive_folders` | 当天分类目录是否齐全 |
| `watcher` | 后台归档 watcher 是否运行 |
| `supervisor` | 守护监管是否运行 |
| `task_review` | 每日复盘计划任务是否就绪 |
| `task_lock` | 开机清锁计划任务是否就绪 |
| `hibernate` | 系统休眠策略是否满足 |
| `autologon` | 自动登录是否开启 |
| `startup_lnk` | 开机启动快捷方式 / 守护是否存在 |
| `desktop_once` | 桌面「一键重开CodexHost.lnk」是否存在 |
| `room` | 是否能读取到目标群聊 |
| `bios_rtc` | 定时开机（BIOS RTC）是否已人工确认 |

## 命令行用法

```powershell
# 仅检测并输出结果到文件
.\CodexHost自动归档助手.exe --check --codexhost "D:\CodexHost" --workspace "D:\Codex工作区" --group "导演工作室" --out "check.txt"

# 部署 / 修复（适合脚本调用）
.\CodexHost自动归档助手.exe --deploy --preset "影视创作" --codexhost "D:\CodexHost" --workspace "D:\Codex工作区" --group "导演工作室" --time "23:30" --reviewer "@codex-3" --out "deploy.txt"
```

## 项目结构

```text
CodexHost-Auto-Archive/
├─ docs/使用说明.txt                  # 详细中文使用说明（含 BIOS 设置步骤）
├─ release/                          # 预编译压缩包（可直接下载）
├─ scripts/build.ps1                 # 本地一键编译打包脚本
├─ src/
│  ├─ Program.cs                     # WinForms 界面 + 引擎（检测 / 部署）
│  ├─ app.manifest                   # requireAdministrator 清单
│  └─ payload/
│     ├─ sync-group-images.ps1       # 图片哈希去重归档
│     ├─ sync-videos.ps1             # 视频哈希去重归档
│     ├─ export-group-chat.ps1       # 聊天记录 seq 增量导出
│     ├─ sync-storyboard.ps1         # 分镜定稿归档
│     ├─ sync-script.ps1             # 剧本定稿归档
│     ├─ daily-review.ps1            # 每日复盘触发
│     ├─ wake-review.ps1             # 到点唤醒 / 补做复盘
│     ├─ check-auto-shutdown.ps1     # 复盘完成后自动休眠
│     ├─ image-sync-watcher.ps1      # 后台 watcher
│     ├─ watcher-supervisor.ps1      # watcher 保活
│     ├─ start-codexhost-clean.ps1   # 开机清锁并启动
│     ├─ restart-codexhost-once.ps1  # 一键重开
│     ├─ deploy-apply.ps1            # 部署执行
│     ├─ detect.ps1                  # 14 项检测
│     ├─ AGENTS.md.template
│     └─ 经验库.md.template
├─ CHANGELOG.md
├─ LICENSE
└─ README.md
```

## 系统要求与注意事项

- 操作系统：Windows 10 / 11（x64）
- 需要已安装并至少运行过一次 CodexHost
- 程序需要管理员权限（写计划任务、快捷方式、任务计划）
- **BIOS RTC 定时开机**无法由 Windows 程序直接写入。程序会检测并给出人工确认入口，具体菜单路径随主板不同，参考 [`docs/使用说明.txt`](docs/使用说明.txt)；设置完成后在软件里点确认即可通过 `bios_rtc` 检测
- 自动登录通过 Windows 自动登录（`AutoAdminLogon`）实现，需在界面确认或手动设置
- 后台守护脚本由计划任务 / 启动项运行，不依赖 AI，不消耗 token

## 贡献

欢迎提交 Issue 反馈问题或建议，提交 PR 前请先说明改动范围。涉及新增行业模板或归档规则的改动，请同步更新 `src/payload/AGENTS.md.template` 与 `docs/使用说明.txt`。

## 许可

本项目基于 [MIT License](LICENSE) 开源。

---

## 作者

- 抖音：作者灵感大王AiGC
