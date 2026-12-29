# WPS International 12.2.0.23196 离线实验

范围限于 Windows Server 2025 桌面体验 x64 中文专用实验客体。固定版本也会冻结安全修复，请仅打开可信文档。宿主机不要运行安装和裁剪。详见[原版](reports/baseline.md)、[组件](research/components.md)、[实验](research/experiments.md)。

## 准备

1. 使用合法取得的[原版离线 EXE](https://wdl1.pcfg.cache.wpscdn.com/wpsdl/wpsoffice/download/12.2.0.23196/500.1001/WPSOffice_23196.exe)，独立保留原包。宿主机在仓库根目录执行 ./scripts/check.ps1 -Path $Installer，参数为本地文件路径。
2. 从只读干净 QCOW2 建立独立差分盘，默认无外网。使用空白账户、Microsoft Print to PDF、中文系统字体和 1280×800、96 DPI 桌面。传入已核验的安装程序及 scripts、profiles 目录，保持目录关系。勿共享整个 dist，其中包括密钥和虚拟盘。
3. 仅在客体执行以下命令。使用默认当前用户安装位置。安装完成先勿打开编辑器。在同一账户执行计划及应用。若 WPS 已运行，保存文件并正常退出。若后台进程无法正常退出或预检不匹配，回到干净安装快照，不要强行结束进程。

~~~powershell
$p = Start-Process -FilePath $Installer -ArgumentList '-S' -PassThru
$p.WaitForExit()
if ($p.ExitCode -ne 0) { throw "Installer exit $($p.ExitCode)" }
./scripts/trim.ps1 plan
./scripts/trim.ps1 apply
./scripts/trim.ps1 verify
~~~

plan 和 verify 不写入应用或隔离区。verify 报告 original、trimmed 或 restored，部分状态报错。用独立 powershell.exe 运行时异常返回非零退出码。

可直接通过文件关联打开，也可启动 wps.exe、et.exe、wpp.exe 并传入本地文档路径。首次使用需要本人决定是否接受隐私政策。未登录仍可能看到云端、AI、登录及订阅入口。

~~~powershell
$bin = Join-Path $env:LOCALAPPDATA 'Kingsoft\WPS Office\12.2.0.23196\office6'
Start-Process "$bin\wps.exe" -ArgumentList ('"'+$Document+'"')
~~~

## 恢复

关闭所有编辑器。保留 %LOCALAPPDATA%\WPS-Lab-12.2.0.23196 中的 original.zip、state.json 和 operations.jsonl。中断时先检查日志、排除占用，再运行恢复。若内容、任务或隔离数据不匹配，请保留现场并使用独立快照或原版重装。恢复限于规则所改的文件与任务启用状态，不回滚文档或运行数据。

~~~powershell
./scripts/trim.ps1 restore
./scripts/trim.ps1 verify
~~~

## 实验复现

本机使用 Windows PowerShell 5.1 客体和 PowerShell 7 宿主机。task lab -- status 和 task lab -- capture 依赖本地 dist/settings.ps1 提供 Qemu、Port、Monitor、account 变量及匹配的 dist/lab 密钥和 SSH 主机记录。建盘复用了本地离线部署工具，仓库不含镜像。

- uv run tests/fixtures.py 生成样本。实验把文件平铺在客体系统盘 Lab 目录，调用 ./trim.ps1 plan minimal.json files.csv，其他操作同理。inventory.ps1 加不同标签分别采集安装前后快照。files.ps1 加标签采集文件详情。
- desktop.ps1 以交互用户启动单个脚本。gui.ps1 在客体内读取 steps.json，收到 quit 或超时退出。先 Shell 打开 form.docx，核对并处理首次对话框。确认文档在前台后执行 replay.ps1。待 prompt.png 出现，关闭默认应用提示，确认 filled.docx 在前台再执行 replay-rest.ps1。不要在已有同名结果的客体重放。
- 检查 export.png 和实际输出，关闭导出窗口和编辑器，结束 GUI 执行者，再用 desktop.ps1 legacy.ps1 执行 COM 测试。原版输出和日志收回 dist/control，组合版单独放 dist/merge。uv run tests/check.py dist/control 及 uv run tests/check.py dist/merge 比较文档结构和 PDF 渲染。还须检查截图和弹窗。
- bench.ps1 用于启动短测。online.ps1 仅在临时联网的专用客体执行，短暂开启连接审核并恢复。关机后恢复网络隔离。
