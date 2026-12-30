# WPS International 12.2.0.23196 离线实验

## M33　原生深色模式与系统主题跟随

**当前版本为 [12.2.0.23196-pinned.5](https://github.com/dsoyet/wps/releases/tag/v12.2.0.23196-pinned.5)。** Writer、Spreadsheet、Presentation 默认跟随 Windows 的**应用模式**。在 Windows 11「设置 → 个性化 → 颜色」中使用自定义模式时，决定编辑器外观的是「选择默认应用模式」。Windows 桌面模式可以不同。文档页面、单元格和幻灯片仍使用文档自身的颜色。所测系统支持实时切换，若个别窗口延迟，请正常关闭全部编辑器后重开。

安装前核对 [WPS 许可](https://www.wps.com/eula/) 及下文授权边界。已添加 [dev bucket](https://github.com/dsoyet/dev) 的用户执行 `scoop install wps`，全局部署用管理员终端执行 `scoop install wps -g`，使用时均以普通用户运行 `wps`、`et`、`wpp` 或打开开始菜单快捷方式。从公开 pinned.4 升级时，先退出全部编辑器，再执行 `scoop update wps`（全局版加 `-g`）。启动守卫只允许同一 Scoop 应用目录下由 .4 迁移至 .5 的固定 SDK 路径，仍核对版本、完整运行树和用户状态。跨目录混装仍会拒绝。无 checkver、autoupdate 或新增后台服务。WPS 自身的联网和更新检查仍可能发生。

### 原厂设置与守卫

[原厂外观说明](https://help.wps.com/c/software-installation/2089984791198646273-guide-to-using-the-appearance-settings-feature-of-the-wps-pc-client) 列出了亮色、深色和跟随系统。23196 的 kskincenter 提供 Light、Dark 和 Follow system settings，kprometheus 读取 AppsUseLightTheme 并响应变化。原有裁剪保留了所需皮肤和控件，2,035 个程序文件及清单指纹不变。启动器不写 Windows 主题，不轮询，不加载在线皮肤。

默认设置位于 `HKCU\Software\Kingsoft\Office\6.0\plugins\kskincenter`。守卫校验后只补齐缺失的字符串值，已有合法选择保留。仅设置跟随开关且上次皮肤为空时，实测首次深色启动可能仍显示亮色，因此同时初始化内置皮肤名。

| WPS 偏好 | 默认值 | 允许值 |
| --- | --- | --- |
| `followSystem` | `true` | `true` 跟随，`false` 固定 |
| `users\default\wpsoffice\lastSkin` | `2018white` | `2018white` 亮色，`2018white_dark` 深色 |

守卫只接受此分支中的已知层级、字段和取值。Roaming 下的 `Kingsoft\office6\skinsv3` 只放行三个编辑器各自的使用时间 INI，检查路径、长度和时间记录格式。未知皮肤名会拒绝启动。请勿从外部复制皮肤、插件或重设文件基线。

### M33 构建与验收

按下文本地构建条件准备原包，在 dist 中保留 `WPSOffice_23196.exe`，依次运行 `task release -- --theme` 和 `task standalone -- --theme`。省略参数仍可重建 M32。公开 Release 仅含项目工具和摘要，个人完整包仍按 M32 的授权条件本地保存。

| 产物 | SHA-256 |
| --- | --- |
| 公开 wps-tools-12.2.0.23196-pinned.5.zip | `398436e36cecbb5d2174383cac5f994bd0635ca1c17f429a99a8951a3c2e77e3` |
| 本地 wps-12.2.0.23196-pinned.5.zip | `7a353a1c14524e11a48ea2ad16da126fd73d438af3369d6d6f0a86f7a84ece91` |

CS64 独立 Windows 11 x64 客体分别以普通和全局 Scoop 布局验证。两个标准用户会话从相反的应用模式启动，保持 Windows 桌面模式为亮色。三款编辑器均验证了亮色、深色、运行中双向切换及关闭后重开。三路 Microsoft Print to PDF 分别为 2、1、2 页，Writer 原生导出 2 页。相同样本文档的 7 页输出在两种模式下页尺寸及 144 DPI 渲染像素逐页一致。验证了 .4 SDK 路径迁移和异常皮肤名拒绝。未覆盖其他 Windows 版本、高对比度或第三方皮肤。

## M32　固定版本归档与独立 Scoop 分发

**完整 ZIP 只在本地保留。** [WPS EULA](https://www.wps.com/eula/) 第 2 节限制复制、修改、拆分和再分发。未确认本版本具备相应书面授权，不公开上传原厂文件，不改历史 Release。[公开清单](https://github.com/dsoyet/dev/blob/main/bucket/wps.json) 依然需要官方 EXE、项目工具和 7zip。仅在适用许可或另行授权允许的范围内归档、安装和使用，个人备份或全局部署本身不会扩大许可。

持有合法本地归档时，按 [dev 个人清单说明](https://github.com/dsoyet/dev#从个人归档安装) 从可信目录生成本地清单。Scoop 用内置下载器读取一个 ZIP，验证摘要、解压并创建命令及快捷方式。无需官方链接、解包工具或本地裁剪。普通与全局安装任选其一，全局版由管理员部署，启动编辑器仍用普通账户。请勿将归档或含本机路径的清单放入公开 bucket。

| 固定输入或输出 | 字节 | SHA-256 |
| --- | ---: | --- |
| WPSOffice_23196.exe | 267308336 | `12417429e8a02e43cb089ab4a2cb449a9f15ad428af69f1f2f5277571046ddbd` |
| wps-tools-12.2.0.23196-pinned.4.zip | 162472 | `49c5eb7c246b8388e2bcebe84815ad283ba1d21aa62d42dcc0cf237e3cc5e029` |
| wps-12.2.0.23196-pinned.4.zip | 221793654 | `7f84212d41d5a949da2b33b54560a8803ae63825cb16a86c78b57b82c9008ed3` |

**恢复与重建。** 长期备份含官方签名 EXE、工具包、固定源码与规则、清单生成器、完整 ZIP、摘要和 SHA256SUMS。恢复时先对照上表校验。需要从原包重建时将源码解压到新的本地目录，执行下文的 `task release -- --installer <备份的 EXE 路径>`，再执行 `task standalone`。构建使用 Windows x64、CPython 3.15.3 和 zlib 1.3.1.zlib-ng。压缩器版本可能影响字节结果。脚本固定工具和最终包摘要，差异会终止生成。输出位于 dist，附带 .sha256。完整包保留 Guard、三入口、说明和预建的空 office6/startup 目录，不带安装器和裁剪脚本。

**最小验收。** CS64 两个独立的 Windows 11 x64 QEMU 客体分别从本机 personal bucket 执行 `scoop install wps` 和管理员 `scoop install wps -g`。两端均通过单 ZIP 校验和解压。普通用户检查了三个菜单目标并用 wps、et、wpp 打开文档，每次守卫均验证 2,035 个程序文件，清单 SHA-256 为 `dc93e689b57ca043e47044fe5aff9d8738009e5b32c8fefc716757387a0ed1e0`。两端均在正常退出后从 DOCX、XLSX 和 PPTX 的 XML 读回新增文本，程序树内无残留进程。普通及全局卸载均移除了安装目录、命令和快捷方式，保留文档、每用户的三项偏好和 AppData。原生控制和守卫的适用边界仍见下文。此次未用公开清单复测双源安装。

## 第十轮　固定版本 12.2.0.23196-pinned.4

**非官方项目，限有权采用本地组件选择和界面配置的用户。** 安装前阅读 [WPS EULA](https://www.wps.com/eula/)，尤其是第 1、2 节的区域、用途、修改及分发限制。涉及修改时须取得适用的书面许可。仓库和 [GitHub Release](https://github.com/dsoyet/wps/releases/tag/v12.2.0.23196-pinned.4) 只提供项目工具、规则和校验材料，不授予 WPS 使用、修改或分发权。请勿上传本地完整归档。

已测 Windows 11 Enterprise x64 26300.9457 en-US、WOW64、64 位 Windows PowerShell 5.1，WPS International x86。使用无其他 WPS 安装及用户插件的独立普通账户。三款编辑器支持本地文档、打印和 Writer PDF 导出。**仍会联网、检查更新并查找用户插件清单。** 固定版也不会自动接收官方安全修复。详见 [交付验收](reports/m31.md)、[固定版本报告](reports/version-lock.md)、[更新链](research/m29.md)、[运行期检测](research/m30.md)。

### Scoop 安装

已加入 [dev bucket](https://github.com/dsoyet/dev/blob/main/bucket/wps.json) 时直接运行 `scoop install wps`。首次添加自定义 bucket 若缺 Git，可先 `scoop install git`。与其他 bucket 的同名清单冲突时用 `scoop install dev/wps`。无需删除现有 bucket。

~~~powershell
scoop bucket add dev https://github.com/dsoyet/dev
scoop install wps
wps
et "C:\Docs\季度 汇总.xlsx"
wpp
~~~

Scoop 负责 7zip 依赖，分别校验工具 ZIP 和 WPS 官方原包。只在本地解包生成 Suite 和分离的 Guard。安装无需 Task、虚拟机、已有 WPS 或管理员。三个命令和开始菜单的 WPS Writer、WPS Spreadsheet、WPS Presentation 均调用守卫。可不带参数或给一个匹配的本地 DOC/DOCX、XLS/XLSX、PPT/PPTX。首次干净启动才初始化三项偏好，隐私和授权流程照常由用户完成。保留 HKCU、AppData、缓存与文档恢复数据。没有 checkver 或 autoupdate。需要冻结本项目后续修订时可自行执行 `scoop hold wps`。

每次启动前校验程序文件和设置。看到 requested 表示 WPS 写过更新请求。直接运行厂商 EXE 可绕过预检。默认安装由当前用户控制，程序、工具可能被同权限进程修改，守卫不拦截运行期代码。可选 [M28 只读实验部署](research/m28.md) 仍独立使用 v2 包和对应工具，Scoop 不改 ACL。请勿跨版本混用清单和工具。

如遇拒绝，从终端运行相应命令查看原因。退出编辑器并备份文档，保留异常证据，排查原有安装、外置插件、版本路径、关键设置和摘要，勿清空用户目录或就地批准新基线。`scoop uninstall wps` 仅卸载 Scoop 管理项，用户数据保留，7zip 单独管理。重装使用同一版本和原路径，已有异常仍会拒绝。回退到旧实验版请在独立干净环境按下文重建，避免已有 SDK 路径冲突。

### 本地构建

从 [固定来源](profiles/installer.json) 获取原包。在可信 Windows 构建机使用 Task、uv、7-Zip 和 Windows PowerShell。执行 `task release -- --installer C:\Input\WPSOffice_23196.exe`。生成器逐项复核并在 dist 下生成完整的 `portable-pinned-v3.zip`（仅本地）与 `wps-tools-12.2.0.23196-pinned.4.zip`（仅工具），各有 SHA-256 文件。完整包解压到新的本地普通目录后使用根部 wps.cmd、et.cmd、wpp.cmd。仅检查时用 64 位 PowerShell 在真实版本目录调用 `Guard\start-pinned.ps1 -Candidate <Suite 绝对路径>`，避免传入 Scoop 的 current 联接。

## 第九轮　portable-pinned-v2

**固定 23196，适用独立、未装 WPS 的 Win11 普通用户环境。仍有自动更新检查和联网请求。** [验收与限制](reports/m28.md) · [固定版本专项](reports/version-lock.md) · [实际触发链](research/m26.md) · [裁剪矩阵](research/m27.md) · [可选只读保护](research/m28.md)

在 M25 基础上移出 81 个安装、更新、修复和差分备份文件，保留 2,035 个原厂文件。WPS 退出时仍会查找 wpsupdate.exe 和 updateself.exe，也会写入下一次启动检查标记。没有找到安全、独立且能切断这条路径的原生用户开关。保持原有三项 HKCU 设置，不修改授权、隐私、产品和安全检查。允许正常用户数据、缓存和文档备份。

在可信构建环境准备与 M25 相同的正版原包和经过验证的 M19 Win11 版本目录。只使用本地生成的文件，不分发原厂程序。

```powershell
$src = Join-Path $env:LOCALAPPDATA 'Kingsoft\WPS Office\12.2.0.23196'
task portable-pinned-v2 -- -Installer C:\Lab\WPSOffice_23196.exe -Source "$src"
```

默认方式不要求管理员。把 `dist/portable-pinned-v2.zip` 解压到新的可写目录，例如 `C:\Suite`。另将 `dist/guard-v2` 四件套放到独立可信目录，例如 `C:\Guard`。用 [v2 profile](profiles/portable-pinned-v2.json) 的 entrySha256 核对 start-pinned.ps1，勿与上一版工具混用。首次显式初始化，照常完成厂商的隐私和授权流程。以下命令使用 64 位 PowerShell。

```powershell
& C:\Guard\start-pinned.ps1 -Candidate C:\Suite -Editor wps -LocalSettings
& C:\Guard\start-pinned.ps1 -Candidate C:\Suite -Editor et -Document C:\Run\items.xlsx
& C:\Guard\start-pinned.ps1 -Candidate C:\Suite -Editor wpp
& C:\Guard\start-pinned.ps1 -Candidate C:\Suite
```

最后一行仅检查。可信仓库中可用 `task verify-portable-v2 -- -Candidate C:\Suite`，参数相同。报告 requested 表示发现原生更新请求，守卫不清空它。沿用 [M24 的严格校验](research/m24.md)，另拒绝维护程序或编辑器 App Paths 共存注册及已知保护路径的 VirtualStore 覆盖。遇到拒绝时先停用该副本、保留异常记录并备份个人文档，在干净系统从可信原包重新生成并复验。不要修改摘要、清空用户目录或双击 EXE 绕开守卫。

可选只读部署限专用 WPS-LAB 客体，由管理员一次性创建独立新目录，见 [部署步骤](research/m28.md)。编辑器始终以普通用户运行。该权限层限制程序树及守卫被改写，无法阻止管理员、外部高权限服务、写入用户目录或运行中加载其他代码。预检仅覆盖启动时刻，不常驻。旧版构建、检测和恢复仍按下文独立使用。

## 第八轮　portable-pinned 固定版本候选

**仅供独立干净的 Win11 x64 环境。仍有外联和更新检查。** [固定版本专项报告](reports/version-lock.md) · [更新和修复入口](research/m23.md) · [预检覆盖范围](research/m24.md)

复用 M22 的原生三项设置，排除独立更新器及 Writer 学习提示。WPS 仍会自行写入下次更新检查请求，未证实能完全禁止运行中的更新、修复或插件分发。首次运行须照常完成原厂隐私和授权流程。允许普通 HKCU、AppData 设置、备份和缓存。历史严格 Portable 判定不变。

1. 在专用构建环境使用自己持有的固定原包与 M19 Win11 已验证版本目录。以下任务按独立 profile 生成或复验 ZIP，并从仓库生成外置守卫和固定清单。已有 ZIP 仅复验。不要从待检目录重建信任，也不要分发原厂文件。

```powershell
$src = Join-Path $env:LOCALAPPDATA 'Kingsoft\WPS Office\12.2.0.23196'
task portable-pinned -- -Installer C:\Lab\WPSOffice_23196.exe -Source "$src"
```

2. 在无 WPS 安装、无旧用户状态的目标上，把 `dist/portable-pinned.zip` 解压至普通用户可写的空目录，例如 `C:\Suite`。将可信 `dist/guard` 四个文件独立保管，例如 `C:\Guard`，用可信仓库 [记录的 SHA-256](reports/m24.json) 核对入口。以下均用普通用户的 64 位 PowerShell，首次显式初始化，随后每次都通过同一入口启动。

```powershell
& C:\Guard\start-pinned.ps1 -Candidate C:\Suite -Editor wps -LocalSettings
& C:\Guard\start-pinned.ps1 -Candidate C:\Suite -Editor et -Document C:\Run\items.xlsx
& C:\Guard\start-pinned.ps1 -Candidate C:\Suite -Editor wpp
# After closing all editors
& C:\Guard\start-pinned.ps1 -Candidate C:\Suite
```

有可信仓库、PowerShell 7 和本地构建产物时也可用 `task verify-portable -- -Candidate C:\Suite`，同样接受上述可选参数。命令行自动化用 `powershell.exe -NoProfile -File` 以获取非零失败码。看到 `forceUpdateOnStart=requested` 表示 WPS 要求检查更新。只有既定更新程序缺失、未发现已知外置入口并且其余检查均通过时才放行。预检发现异常会报错并拒绝本次启动。关闭正在运行的编辑器，保留异常路径、原因和指纹，备份个人文档，在独立干净环境用可信原包与工具重建复验。不要删除整个用户目录、覆盖冲突键、手工接受新摘要或直接打开 EXE 绕过守卫。预检不常驻，无法约束已运行的编辑器或通过关联、快捷方式发起的其它启动。

## 第七轮　普通用户免安装候选（仅 Win11 实验）

**严格 Portable 未通过。** [专项检测 P01–P08](reports/portable-detection.md) · [网络归因](research/m20.md) · [构建清单与路径](research/m21.md) · [复验与盲区](reports/m22.md)

[portable-candidate](profiles/portable-candidate.json) 独立于已安装的 minimal-local-v2。干净 Windows 11 Enterprise 26300.9457 上，普通用户可直接运行 Writer、Spreadsheets、Presentation，完成六格式编辑保存、打印和 Writer 本地导出。依赖 Windows 的 x86 支持、字体及打印功能。无需在目标上安装 WPS、注册 COM 或设置默认关联。换用未运行的副本到另一干净用户和含空格路径仍可启动。使用 Ctrl+N / Ctrl+O 或直接传入本地文档。

- 构建仅在专用构建环境使用自己持有的锁定原包及已验证的 Win11 M19 版本目录。命令核验签名和清单，已存在的 ZIP 仅复验，不覆盖。只传递全新本地归档，不携带账户、授权或同意状态，不分发厂商程序。
- 目标以普通用户解压到空目录。下例在首次启动时显式写入三个持久 HKCU 设置，其他同用户安装也可能读到，**不要在已有 WPS 的主机或用户上试用**。首次隐私、授权界面按原厂流程操作。实验未同意设置默认应用。未经三键配置的独立实验出现了提权请求、插件回补和后台驻留。
- 加三键后仍见域配置和学习帮助外联，包括隐私选择前的连接。存在注册表、缓存、日志与备份外写。观察期未见 WPS 服务、任务或退出后 WPS 进程，但无法证明从未尝试注册，打印后系统辅助进程仍在。不要依赖删除程序目录恢复用户状态。回退实验请使用未运行的只读父盘新建覆盖盘，已安装版仍按原 restore 流程处理。

```powershell
# Build guest, from this repository
$src = "$env:LOCALAPPDATA\Kingsoft\WPS Office\12.2.0.23196"
task portable -- -Installer C:\Lab\WPSOffice_23196.exe -Source "$src"
# Clean target, after copying dist/portable-candidate.zip
$dest = "$env:USERPROFILE\Portable Experiment"
Expand-Archive .\portable-candidate.zip -DestinationPath $dest
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File "$dest\start-editor.ps1" wps -LocalSettings
```

可用 et、wpp 替换 wps，编辑器名后可传入文档绝对路径。另有仅短测的构建参数 `-WithoutLearningTips -Archive dist/tips-test.zip`，隔离 Writer 学习提示仍不能禁止表格帮助或共享域请求。默认构建保留完整验收树。专用客体用 `task detect` 或原生脚本分阶段记录，再在 CS64 运行 `task evidence` 和 `task test -- dist/run22 --gui`，参数及前置见 [M22](reports/m22.md)。

## 已安装版实验

本轮支持下表注明的两套专用 x64 实验客体。固定版本也会冻结安全修复，请仅打开可信文档。宿主机不要运行安装和裁剪。详见[原版](reports/baseline.md)、[组件](research/components.md)、[实验](research/experiments.md)。

第六轮 [minimal-local-v2](profiles/minimal-local-v2.json) 适用于全新安装。见 [M17 原厂新建](research/m17.md)、[M18 剩余依赖和数据事件](research/m18.md)、[M19 部署](research/m19.md) 和[双系统验收](reports/m19.md)。**请用第二行工具栏的空白纸张和文件夹，或 Ctrl+N / Ctrl+O**。标题栏 Home 与 + New 仍是失效入口。未在宿主机现有安装部署。

| 系统与区域 | 版本 | 验证条件 |
|---|---|---|
| Windows 11 Enterprise en-US | 26H2 26300.9457 | WPS en_US，1280×800，96 DPI，QEMU 标准 VGA，单用户 |
| Windows Server 2025 Standard zh-CN 桌面体验 | 26100.32995 | 同上 |

v2 对版本、系统区域和安装指纹有精确检查。其它构建、语言、已有用户数据或非空插件状态请勿套用。原始规则按 Server 环境保留。

第五轮 [minimal-local](profiles/minimal-local.json) 面向本地文档。见 [M14 启动与浏览器](research/m14.md)、[M15 独立应用和注册](research/m15.md)、[M16 共享组件和数据事件](research/m16.md) 与[验收](reports/m16.md)。仅用于同版全新安装、en_US、标准 VGA 96 DPI、专用单用户实验机。请先看下方入口限制。保留综合首页与原版浏览器时选 compact。

第四轮入口为 [compact](profiles/compact.json)。详见 [M11 本地直启与 CEF](research/m11.md)、[M12 功能注册与外联](research/m12.md)、[M13 组件取舍](research/m13.md) 和 [合并验收](reports/m13.md)。只用于全新 en_US 安装、首次打开前、实验标准 VGA 和 96 DPI。本次联网编辑和离线重启未出现版本漂移（O03 通过）。仍有外联（O02 未完全通过），请优先离线使用。

第三轮见 [M8 原生开关](research/oem.md)、[M9 组件拆分](research/m9.md)、[M10 部署验收](reports/m10.md)。deep 使用原厂插件管理器的宿主排除设置，本次联网编辑、重开和断网重启未出现插件或主目录漂移（O03 通过）。仍有联网请求，O02 未完全通过，不能保证长期固定。旧版 minimal 和 local 曾实测下载插件并替换 DLL，见 [M5](research/m5.md)、[M7](reports/m7.md)。

| 规则 | 主安装目录 | 范围 |
| --- | --- | --- |
| minimal-local-v2.json | 2,126 文件，Server 492,724,242 B，Win11 492,724,243 B，均减少 53.67% | 继承 minimal-local，追加首页文件面板、JS 自动化与网页桥、在线素材及渐变组件隔离。 |
| minimal-local.json | 2,176 文件，530,210,109 B，减少 50.14% | 继承 compact，移走 CEF、综合首页、独立 PDF、Photos、可选样本及同义词库。保留三编辑器、英文拼写和本地 PDF 输出。 |
| compact.json | 2,638 文件，831,694,212 B，减少 21.80% | 继承 deep，追加 CEF 图形组件、未用语言资源和智能拼写插件隔离，Writer 保留原厂本地拼写。 |
| deep.json | 3,419 文件，882,654,159 B，减少 17.00% | 在 local 上追加宿主排除、AI 插件及标签注销、运营、共享、模板和 Vulkan 组件隔离。只用于全新安装、首次打开前。 |
| local.json | 3,833 文件，942,619,625 B，减少 11.37% | M7 离线回退，包含 minimal，追加隔离云同步宿主插件、办公空间、两个后台 AI 模块和 CEF 英国英语包。仅验证 en-US 浏览器界面。 |
| minimal.json | 3,897 文件，995,413,618 B，减少 6.40% | [M4 回退配置](reports/acceptance.md)，不传 Profile 时沿用此配置。移除更新程序、两个云程序和非英语拼写及同义词数据。 |

所有配置保留原厂首次确认。四个旧配置还保留共享浏览器、首页和登录界面。compact 和 deep 仍有云端和在线 AI 网页入口，断网可能显示加载中或网络错误。动态扩展功能可能不可用。只验证了 QEMU 标准 VGA、en-US 浏览器资源和规定本地工作流。不同配置使用独立干净快照。compact.json 需要同目录的 deep.json 及其全部依赖。deep.json 需要同目录的 native.json、local.json、minimal.json。native.json 是中间数据，单独使用会留下空白标签，工具拒绝单独应用。

## minimal-local-v2 与 minimal-local 本地入口与限制

- v2 在三个编辑器的快速访问工具栏、撤销/重做之后追加原厂本地命令。先打开文档，再点击带加号的白纸新建同类文件，或文件夹打开文件。窄窗口可能折叠。最后一份文件建议 Alt+F4 正常退出，按提示保存。若已进入空工作区，先 Ctrl+O，或退出再使用快捷方式。
- v2 还移除在线学习、网页反馈和 Facebook 菜单项，放弃 JS 自动化及网页扩展。三类原生 COM 保留。除下述 M16 设置外，另将原先不存在的 modopsend 设为字符串 false。Win11 编辑和重开期间仍见两条 cloud.wpscdn.com 连接，O02 部分通过。

- 在桌面或开始菜单选择 **WPS Writer**、**WPS Spreadsheet**、**WPS Presentation**。它们调用下文原版 /nostartpage 命令。首次打开须自行确认厂商隐私政策。双击已有六类 Office 文档沿用原厂关联。编辑中用 Ctrl+N 新建同类空白文档，用 Ctrl+O 选择本地文件，F12 另存，Ctrl+Tab 切换。
- **不要用标题栏的 + New 新建**。本版该按钮由外层程序实现，仍可能显示加载框，点叉关闭后可回到原文档。左上首页图标仍在，无法打开综合首页。关闭最后一个文档后可能停在空工作区，可用 Ctrl+O 打开文件或 Alt+F4 退出。需要这些入口时使用 compact。
- 本配置放弃综合首页、最近列表、在线创建与推荐、应用中心、网页 AI / 云盘 / 帮助、独立 PDF 阅读编辑与输入转换、EPUB / MOBI、WPS Photos、部分模板示例和英文同义词建议。部分在线或增值按钮可能仍可见，登录和在线业务不在本地工作流内。用系统已有的其他应用查看 PDF 和独立图片，导出 PDF 完成后选择 Close。文档内插图和 Microsoft Print to PDF 仍保留。
- 原厂 disableGlobalInfoCollect 设为字符串 1。M16 短时联网对照从 10 条连接降至 4 条，O02 仍未完全通过。联网编辑和离线重启未发现版本漂移，O03 在本次窗口通过。原厂在线参数可回写。未使用外部网络封锁。官方安装和运行数据、恢复备份另占空间。

## 准备

1. 使用合法取得的[原版离线 EXE](https://wdl1.pcfg.cache.wpscdn.com/wpsdl/wpsoffice/download/12.2.0.23196/500.1001/WPSOffice_23196.exe)，独立保留原包。宿主机在仓库根目录执行 ./scripts/check.ps1 -Path $Installer，参数为本地文件路径。
2. 从只读干净 QCOW2 建立独立差分盘，默认无外网。使用空白账户、Microsoft Print to PDF、中文系统字体和 1280×800、96 DPI 桌面。传入已核验的安装程序及 scripts、profiles 目录，保持目录关系。勿共享整个 dist，其中包括密钥和虚拟盘。
3. 仅在客体执行以下命令。使用默认当前用户安装位置。安装完成先勿打开编辑器。在同一账户执行计划及应用。若 WPS 已运行，保存文件并正常退出。若后台进程无法正常退出或预检不匹配，回到干净安装快照，不要强行结束进程。

~~~powershell
$p = Start-Process -FilePath $Installer -ArgumentList '-S' -PassThru
$p.WaitForExit()
if ($p.ExitCode -ne 0) { throw "Installer exit $($p.ExitCode)" }
$rules = './profiles/minimal-local-v2.json'
./scripts/trim.ps1 plan $rules
./scripts/trim.ps1 apply $rules
./scripts/trim.ps1 verify $rules
~~~

v2 和 minimal-local 需保留 profiles、scripts 同版全部文件。仅在专用客体使用具有本机 WPS Capabilities 写权限的安装账户。安装完成到 apply 之间不要重启，否则原厂任务可能先启动。若 Windows 已选择 WPS 打开 PDF、图片或电子书，先用系统默认应用设置选择自己的其他程序。工具拒绝冲突的 UserChoice 和未识别的外部插件注册。不要在已应用 compact 的同一安装上叠加。

v2 的 plan 应列出 1,868 项隔离、24 份保留资源转换、4 个任务、宿主排除、两项原生数据事件设置及快捷方式、独立应用规则。应用后再执行同一条 apply 应为 0。正常重启，从 Writer 快捷方式首启，核对并自行决定是否接受原厂隐私政策。单独使用 m17.json 或 m18.json 无效。需要 M16 回退时在独立干净 Server 盘选择 profiles/minimal-local.json，不能混合备份。

minimal-local 的 plan 应列出 1,818 个隔离文件、4 个任务、16 份界面资源、宿主策略及原生数据事件设置，另有 home 和 apps 两份规则，分别覆盖快捷方式及独立应用注册。完整规则见 [home](profiles/home.json)、[apps](profiles/apps.json)。本机首次操作 2,036 项，数量受已存在的 Explorer OpenWithProgids 项影响，重复应用应为 0。完成后正常重启，再从桌面快捷方式首启。

compact 的 plan 应列出 1,356 个隔离文件、4 个任务、9 份界面配置和 1 项宿主配置。首次 apply 为 1,370 项，重复为 0。不支持切换界面语言。需要原先的 deep 时，在独立全新安装中选择 profiles/deep.json。

deep 的 plan 应列出 575 个隔离文件、4 个任务、4 份界面配置和 1 项宿主配置。apply 首次 changes=584，重复为 0。必须保留全部规则及备份。只接受原本没有 HKCU\Software\Kingsoft\Office\6.0\plugins\kpluginmgr 子键的安装，已有本版本相关界面缓存时不要在原系统清理或覆盖。

plan 和 verify 不写入应用或隔离区。verify 报告 original、trimmed 或 restored，部分状态报错。用独立 powershell.exe 运行时异常返回非零退出码。

需要已核验的实际文件清单时，执行 `./scripts/trim.ps1 verify $rules -Inventory`，JSON 中的 files 含相对路径和散列。

若 %APPDATA%\Kingsoft\wps\addons 下 pool 或 list 非空，或存在 plgindex 注册表键，plan、apply 和 verify 会拒绝未知插件状态。restore 不清理插件和运行数据，仍要求主目录与任务符合已知状态。**曾联网的盘发生过主目录 DLL 自动替换，此时 restore 也会拒绝操作。** 请先保存并另行备份自己的文档，保留异常盘，从未联网的父盘新建差分盘。需要原版时用 original，需要重新安装时用 clean。不要手动清空用户数据目录。

可直接通过文件关联打开，也可启动 wps.exe、et.exe、wpp.exe 并传入本地文档路径。首次使用需要本人决定是否接受隐私政策。未登录仍可能看到云端、AI、登录及订阅入口。

~~~powershell
$bin = Join-Path $env:LOCALAPPDATA 'Kingsoft\WPS Office\12.2.0.23196\office6'
Start-Process "$bin\wps.exe" -ArgumentList ('"'+$Document+'"')
~~~

minimal-local 已在首次使用前验证以下参数。旧配置完成首次使用并正常退出 WPS 后，可用任务栏的原厂入口直达空白页。将 $app 设为 wps、et 或 wpp。M11 在 deep 叠加四项 CEF 隔离后验证了三种路径。主动点击首页或网页功能仍可启动浏览器。

~~~powershell
$app = 'wps'
Start-Process "$bin\wps.exe" -ArgumentList "/prometheus /nostartpage /newFromJumplist=$app /from=taskbar_new_$app"
~~~

## 恢复

关闭所有编辑器。v2 和 minimal-local 额外需要同一隔离区内的 home.zip 和 apps.zip。恢复会还原原始快捷方式、已核实的 WPS 注册、数据事件值和界面资源，并保留运行后生成的对应版本缓存副本。勿在操作中打开或编辑日志。保留 %LOCALAPPDATA%\WPS-Lab-12.2.0.23196 中的 original.zip、state.json 和 operations.jsonl。中断时先检查日志、排除占用，再运行恢复。若内容、任务或隔离数据不匹配，请保留现场并使用独立快照或原版重装。恢复原文件和任务启用状态。compact 还恢复九份 XML（deep 为四份），移除完整匹配的宿主配置，并将首次应用后生成的对应版本界面缓存改名保留为 .bak，位置见 operations.jsonl。不回滚文档或账户设置。

~~~powershell
$rules = './profiles/minimal-local-v2.json'  # Use the same profile as apply.
./scripts/trim.ps1 restore $rules
./scripts/trim.ps1 verify $rules
~~~

v2 还恢复新增的资源和注册，移除精确匹配的 modopsend。规则依赖系统基线，建议在系统变更前恢复或保留可启动快照。恢复后正常重启，核对原厂快捷方式和关联。**回退 compact** 时先保存文档，另从干净系统盘重装，首次打开前在上面的命令中选择 ./profiles/compact.json。不同配置的隔离区和备份不可混用。

## 实验复现

### M19

使用 M16 同批次 fixtures。按下节 M16 流程将开关换为 -MinimalLocalV2，verify 指向 minimal-local-v2.json。Windows 11 先单独建立同系统原版 dist/control，使用 A4、同一打印机和 DPI。按 [M19](research/m19.md) 区分两套导出对话框。不要直接用 Server 的 control 断言 Win11。每个系统各用独立 worktree 和 dist。验收、恢复及联网的具体结果见[报告](reports/m19.md)。

### M16

使用与 dist/control 同批次的 dist/fixtures，从 clean 派生独立差分盘。按 M13 流程，将 stage.ps1、state.ps1 的参数改为 -MinimalLocal，清单使用 minimal-local.json。执行 fresh、正常关机、同盘离线重启、settled。通过 desktop.ps1 gui.ps1 在客体桌面启动 WPS Writer.lnk，核对隐私政策并正常确认。三编辑器本地新建、选择、拼写后退出临时文档。关联打开 form.docx，最大化窗口，按共用步骤运行 replay、replay-rest、legacy、filter、layout。收回结果执行 task test -- dist/run16。正常关机封存，再分别派生恢复盘和联网盘。恢复盘执行 ./state.ps1 recover -MinimalLocal，联网盘及同盘离线重启按 M13 执行。

### M13

沿用 M10 流程，从 clean 新建独立差分盘，stage.ps1 和 state.ps1 的 -Deep 改为 -Compact，verify 指向 compact.json。使用与 dist/control 同批次的 dist/fixtures 输入，重新生成的 OOXML 可能因 ZIP 时间戳不同而无法逐字节匹配。按下文 GUI 和 COM 步骤执行，另验 Writer 本地拼写、首页、空白新建、账户、filter.ps1 和 layout.ps1。收集结果到 dist/run13，执行 task test -- dist/run13。离线正常关机后封存。单独派生恢复盘执行 ./state.ps1 recover -Compact，另从封存盘派生联网盘执行 ./desktop.ps1 cycle.ps1，完成后正常关机、同盘默认离线启动执行 ./desktop.ps1 offline.ps1。

### M10

从 clean 新建差分盘，运行 task fixtures、`./scripts/stage.ps1 dist/WPSOffice_23196.exe -Deep`。确认客体 install.log 退出 0 后，在客体 Lab 依次执行 `./state.ps1 fresh -Deep`、正常关机离线重启、`./state.ps1 settled -Deep`。按下文共用步骤执行 GUI 及 COM。确认隐私政策界面并正常操作后，先将编辑器最大化，关闭默认应用提示时可勾选不再提醒。deep 导出窗口完成后点 Close，再正常退出。校验清单用 `./trim.ps1 verify deep.json files.csv -Inventory`。额外的排版和图表检查可单独用 desktop.ps1 layout.ps1 运行。恢复与联网分别派生，详见 [M10](reports/m10.md)。

### M7

从 clean 引导后在仓库根目录运行 ./scripts/stage.ps1 $Installer -Local。此路径把文件平铺至客体 Lab，平铺后使用 ./trim.ps1 verify local.json files.csv。客体 install.log 显示退出 0 后执行 ./state.ps1 fresh -Local，正常关机再启动后执行 ./state.ps1 settled -Local。GUI 与 COM 步骤见下文。首次打开 items.xlsx 时也可能弹出默认应用提示。遇到提示时先关闭它，确保表格在前台且尚未输入，再执行 ./replay-rest.ps1 -FromSheet。演示文稿初次打开同理，可在 review.pptx 前台执行 ./replay-rest.ps1 -FromSlides。使用同版本的 gui.ps1，若日志出现 Expected foreground window，该组已停止，先核对客体对话框。打印保存对话框若尚未关闭，须确认输出路径和 PDF，再继续相应步骤。离线恢复使用 ./state.ps1 recover -Local。联网破坏性对照必须从已正常关机封存的离线状态另建差分盘，详见 [M7](reports/m7.md)。

### M4 基线与共用步骤

本机使用 Windows PowerShell 5.1 客体和 PowerShell 7 宿主机。task lab -- status 和 task lab -- capture 依赖本地 dist/settings.ps1 提供 Qemu、Port、Monitor、account 变量及匹配的 dist/lab 密钥和 SSH 主机记录。建盘复用了本地离线部署工具，仓库不含镜像。

- uv run tests/fixtures.py 生成样本。实验把文件平铺在客体系统盘 Lab 目录，调用 ./trim.ps1 plan minimal.json files.csv，其他操作同理。inventory.ps1 加不同标签分别采集安装前后快照。files.ps1 加标签采集文件详情。
- desktop.ps1 以交互用户启动单个脚本。gui.ps1 在客体内读取 steps.json，收到 quit 或超时退出。先 Shell 打开 form.docx，核对并处理首次对话框。确认文档在前台后执行 replay.ps1。待 prompt.png 出现，关闭默认应用提示，确认 filled.docx 在前台再执行 replay-rest.ps1。不要在已有同名结果的客体重放。
- 检查 export.png 和实际输出，关闭导出窗口和编辑器，结束 GUI 执行者，再用 desktop.ps1 legacy.ps1 执行 COM 测试。原版输出和日志收回 dist/control，组合版单独放 dist/merge。uv run tests/check.py dist/control 及 uv run tests/check.py dist/merge 比较文档结构和 PDF 渲染。还须检查截图和弹窗。
- bench.ps1 用于启动短测。online.ps1 仅在临时联网的专用客体执行，短暂开启连接审核并恢复。关机后恢复网络隔离。

### 本地实验入口

宿主机仓库中的 dist 为唯一实例目录。已封存的 acceptance 是经过恢复和故障测试的原版，prepared 从它派生并重新应用了 101 项变更，ready 又更新了插件池预检脚本。下列命令仅用于本机，实验编号必须未使用。启动后待用户会话建立再调用 SSH。

~~~powershell
task lab -- boot demo01 ready
task lab -- status
./scripts/lab.ps1 run -Command './trim.ps1 verify minimal.json files.csv'
task lab -- capture
task lab -- stop
~~~

默认使用无窗口后端，截图保存在 dist/screen.png。不要把封存盘当作可写盘启动，不要改动或单独移动父盘。桌面自动化用 ./desktop.ps1 gui.ps1 启动，待就绪后向客体 Lab 目录传一个 UTF-8 steps.json，样例如下。等待 gui.log 中对应的 done 后才可提交下一组步骤。

~~~json
{"id":"open","steps":["open form.docx","wait 7000","shot writer"]}
~~~

仅在专用客体中执行交互，首次打开需处理厂商隐私政策。停止交互执行者用 steps 数组 ["quit"]。关机前正常关闭编辑器。独立重现安装时，改从 clean 派生空白可写盘，执行 task fixtures 及 ./scripts/stage.ps1 $Installer，待客体 install.log 显示退出 0 后传入 tests/state.ps1 并执行 ./state.ps1 fresh。该流程要求原包文件名为 WPSOffice_23196.exe。正常重启后执行 ./state.ps1 settled，再跑 GUI 和旧格式测试。完成后执行 ./state.ps1 recover 验证两次恢复。interrupted.ps1 只用于专用恢复测试，不应用于日常办公。
