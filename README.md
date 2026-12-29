# WPS International 12.2.0.23196 离线实验

范围限于 Windows Server 2025 桌面体验 x64 中文专用实验客体。固定版本也会冻结安全修复，请仅打开可信文档。宿主机不要运行安装和裁剪。详见[原版](reports/baseline.md)、[组件](research/components.md)、[实验](research/experiments.md)。

第四轮入口为 [compact](profiles/compact.json)。详见 [M11 本地直启与 CEF](research/m11.md)、[M12 功能注册与外联](research/m12.md)、[M13 组件取舍](research/m13.md) 和 [合并验收](reports/m13.md)。只用于全新 en_US 安装、首次打开前、实验标准 VGA 和 96 DPI。本次联网编辑和离线重启未出现版本漂移（O03 通过）。仍有外联（O02 未完全通过），请优先离线使用。

第三轮见 [M8 原生开关](research/oem.md)、[M9 组件拆分](research/m9.md)、[M10 部署验收](reports/m10.md)。deep 使用原厂插件管理器的宿主排除设置，本次联网编辑、重开和断网重启未出现插件或主目录漂移（O03 通过）。仍有联网请求，O02 未完全通过，不能保证长期固定。旧版 minimal 和 local 曾实测下载插件并替换 DLL，见 [M5](research/m5.md)、[M7](reports/m7.md)。

| 规则 | 主安装目录 | 范围 |
| --- | --- | --- |
| compact.json | 2,638 文件，831,694,212 B，减少 21.80% | 继承 deep，追加 CEF 图形组件、未用语言资源和智能拼写插件隔离，Writer 保留原厂本地拼写。 |
| deep.json | 3,419 文件，882,654,159 B，减少 17.00% | 在 local 上追加宿主排除、AI 插件及标签注销、运营、共享、模板和 Vulkan 组件隔离。只用于全新安装、首次打开前。 |
| local.json | 3,833 文件，942,619,625 B，减少 11.37% | M7 离线回退，包含 minimal，追加隔离云同步宿主插件、办公空间、两个后台 AI 模块和 CEF 英国英语包。仅验证 en-US 浏览器界面。 |
| minimal.json | 3,897 文件，995,413,618 B，减少 6.40% | [M4 回退配置](reports/acceptance.md)，不传 Profile 时沿用此配置。移除更新程序、两个云程序和非英语拼写及同义词数据。 |

保留原厂首次使用、共享浏览器、首页及登录。compact 和 deep 仍有云端和在线 AI 网页入口，断网可能显示加载中或网络错误。动态扩展功能可能不可用。只验证了 QEMU 标准 VGA、en-US 浏览器资源和规定本地工作流。不同配置使用独立干净快照。compact.json 需要同目录的 deep.json 及其全部依赖。deep.json 需要同目录的 native.json、local.json、minimal.json。native.json 是中间数据，单独使用会留下空白标签，工具拒绝单独应用。

## 准备

1. 使用合法取得的[原版离线 EXE](https://wdl1.pcfg.cache.wpscdn.com/wpsdl/wpsoffice/download/12.2.0.23196/500.1001/WPSOffice_23196.exe)，独立保留原包。宿主机在仓库根目录执行 ./scripts/check.ps1 -Path $Installer，参数为本地文件路径。
2. 从只读干净 QCOW2 建立独立差分盘，默认无外网。使用空白账户、Microsoft Print to PDF、中文系统字体和 1280×800、96 DPI 桌面。传入已核验的安装程序及 scripts、profiles 目录，保持目录关系。勿共享整个 dist，其中包括密钥和虚拟盘。
3. 仅在客体执行以下命令。使用默认当前用户安装位置。安装完成先勿打开编辑器。在同一账户执行计划及应用。若 WPS 已运行，保存文件并正常退出。若后台进程无法正常退出或预检不匹配，回到干净安装快照，不要强行结束进程。

~~~powershell
$p = Start-Process -FilePath $Installer -ArgumentList '-S' -PassThru
$p.WaitForExit()
if ($p.ExitCode -ne 0) { throw "Installer exit $($p.ExitCode)" }
$rules = './profiles/compact.json'
./scripts/trim.ps1 plan $rules
./scripts/trim.ps1 apply $rules
./scripts/trim.ps1 verify $rules
~~~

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

已完成首次使用并正常退出 WPS 后，可用任务栏的原厂入口直达空白页。将 $app 设为 wps、et 或 wpp。M11 在 deep 叠加四项 CEF 隔离后验证了三种路径。主动点击首页或网页功能仍可启动浏览器。

~~~powershell
$app = 'wps'
Start-Process "$bin\wps.exe" -ArgumentList "/prometheus /nostartpage /newFromJumplist=$app /from=taskbar_new_$app"
~~~

## 恢复

关闭所有编辑器。保留 %LOCALAPPDATA%\WPS-Lab-12.2.0.23196 中的 original.zip、state.json 和 operations.jsonl。中断时先检查日志、排除占用，再运行恢复。若内容、任务或隔离数据不匹配，请保留现场并使用独立快照或原版重装。恢复原文件和任务启用状态。compact 还恢复九份 XML（deep 为四份），移除完整匹配的宿主配置，并将首次应用后生成的对应版本界面缓存改名保留为 .bak，位置见 operations.jsonl。不回滚文档或账户设置。

~~~powershell
$rules = './profiles/compact.json'  # Use the same profile as apply.
./scripts/trim.ps1 restore $rules
./scripts/trim.ps1 verify $rules
~~~

## 实验复现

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
