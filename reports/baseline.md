# M0 基线状态

2026-12-29，基于 SPEC 0106591。原版对照已建立，分项限制见下表。

## 已验证

- 从 [WPS CDN](https://wdl1.pcfg.cache.wpscdn.com/wpsdl/wpsoffice/download/12.2.0.23196/500.1001/WPSOffice_23196.exe) 取得原始 EXE。7-Zip 26.06 识别为 x86 PE、NSIS-3，外层含 7 个条目，其中内层可执行文件压缩后为 266,938,700 字节。文件版本、产品版本均为 12.2.0.23196。Authenticode 有效，散列与[微软清单](https://raw.githubusercontent.com/microsoft/winget-pkgs/master/manifests/k/Kingsoft/WPSOffice/12.2.0.23196/Kingsoft.WPSOffice.installer.yaml)一致。见 [installer.json](../profiles/installer.json)。未执行宿主机安装。
- 本地中文 Windows Server 2025 Standard 桌面体验 x64，WIM 索引 2，映像版本 10.0.26100.32995。DISM 离线部署到新建动态 VHDX，BCDBoot 配置 UEFI，卸载后 qemu-img 转换为只读 seed。原有 Server Core 和定制桌面未用作父盘。
- QEMU 11.2.0 (v11.2.0-12142-g6a538989ad)，q35，WHPX，host CPU，1 插槽 6 核，8 GiB，64 GiB SATA，EDK2，标准 VGA。无窗口运行以避免抢占宿主机前台，QMP 获取首次设置画面 1280×800。会话 1 实测 96 DPI，宋体、微软雅黑、黑体、Microsoft Print to PDF 可枚举。
- 网络为 e1000、user、restrict=on、ipv6=off。SSH 和 QMP 监听地址均实测为 127.0.0.1，客体 TCP 1.1.1.1:443 三秒内未连通。参数、磁盘路径和状态保存在本地 dist/clean.json。
- clean 从 seed 派生，QMP query-status 返回 running。通过 QMP send-key 完成地区选择并在产品密钥页选用“以后再说”。通过 SSH 在客体执行 PowerShell，确认 Explorer 会话号为 1。SCP 上传脚本和原创 form.docx，客体目录列出 37,436 字节。已通过 SSH 请求正常关机，确认 QEMU 退出。qemu-img info --backing-chain 确认 clean → seed，均为只读 QCOW2，均报告 corrupt=false。
- 客体 SoftwareLicensingProduct 报告 ServerStandard RETAIL，LicenseStatus=5，GracePeriodRemaining=0。依用户说明仅记录，不改变激活机制。

## 复现入口

在本机保留 dist 下原包、磁盘链、密钥、known_hosts 和 settings.ps1。不得共享该目录。以下检查不启动客体。

~~~powershell
task installer -- dist/WPSOffice_23196.exe
uv run tests/fixtures.py
~~~

以下是已执行的冒烟步骤。使用全新实验编号，保持单客体。等待登录完成后运行交互任务，再检查实际返回的文本、会话号、截图及联网结果。

~~~powershell
task lab -- boot smoke01 clean
task lab -- status
./scripts/lab.ps1 run -Command 'Get-Process explorer | Select-Object SessionId'
./scripts/lab.ps1 run -Command '.\desktop.ps1 smoke.ps1'
./scripts/lab.ps1 get -File smoke.json
./scripts/lab.ps1 get -File smoke.png
task lab -- capture
task lab -- stop
~~~

smoke01 的 WinForms 文本框通过 SendKeys 和客体剪贴板输入 Offline 本地 23196，文本读回与截图相符。正常关机后从 clean 派生 original，SSH 确认 smoke.json 不存在，form.docx SHA-256 仍与宿主机相同，Explorer 在会话 1，UBR 32995。

## 原版安装及对照

在 original 上通过交互式计划任务执行 install.ps1，校验散列后以 -S 离线安装，返回 0。安装路径为 %LOCALAPPDATA% 下 Kingsoft/WPS Office，版本目录 12.2.0.23196。inventory.ps1 pre 和 post 采集的系统快照保存在本地 dist/system.zip。包括 32/64 位 HKLM/HKCU 的 Classes、Kingsoft、RegisteredApplications、Run、Uninstall、FileExts、Shell Extensions 分支及导出状态。新注册了 KWPS、KET、KWPP.Application。新增手动服务 wpscloudsvr 指向 Program Files (x86) 中单独的服务副本。两个 WpsExternal 任务通过 wpscloudsvr 加载 ktaskschdtool，一个 WpsUpdateTask 以 -from=task 启动 wpsupdate，WpsWakeWnsLogonTask 经 ksolaunch 调用 kmessagepushcenter。未发现新增 WPS Win32_StartupCommand。任务后缀与用户及时刻有关。

关机后封存 original，并从其派生 control。首次 Shell 打开 form.docx 进入编辑器，并强制选择隐私政策。经用户授权同意。第二次打开有设置默认应用提示，选择不再提示并关闭。两个对话框均为原版行为。未登录。见 [结构及打印结果](original-checks.json)，详尽截图、交互日志与输出仅保存在 dist/control。

| 范围 | 行为和证据 | 限制 |
| --- | --- | --- |
| W01、W03、E03、P01 老格式 | 可见 COM 编辑器新建、编辑、保存及重开，legacy.log 记录文本、图片、表格、粗体或数值断言 | 未做二进制格式全量比对 |
| W02 | GUI 填写、撤销重做、另存并重开。原模板 SHA-256 不变，解析页眉页脚和表格图片 | 中文由客体剪贴板输入 |
| E01、E02 | GUI 填入 5 和复核，保存重开。合并、填充、公式、筛选范围和验证规则保留，跨表合计 63 | 未验证拒绝非法输入的对话框 |
| P01 | GUI 修改、保存、F5 放映、翻页、重开。两页有图片和中英文 | 另见老格式检查 |
| R01、R02 | 三类 GUI 预览与 Microsoft Print to PDF，Writer 指定 1-2，另用 Common PDF 离线导出。独立解析及渲染，打印分别为 2、1、2 页 A4，演示横向 | 导出只测 Writer |
| I01、I02、O01 | Shell 打开、直接入口、剪贴板、撤销重做、离线编辑。发现演示备份文件 | ShellExecute 不是实际双击，尚未验证崩溃恢复 |
| O02、O03 | 临时开启 QEMU 出站，TCP 探针可达。冷启动打开原表单，14 秒后关闭，15 秒后仍见 wpscloudsvr、wpscenter、wpsupdate。独立差分盘关机，恢复隔离 | 5156 表示放行，不代表连接成功或请求语义 |
| S01 | 留待独立验收 | 未计入通过 |

进入联网测试后客体时钟发生校正，不用跨时钟日志算耗时。客体连接审核在本次窗口内记录 97 条 WPS 放行事件，wps 45、wpscloudsvr 35、ksomisc 6、promecefpluginhost 5、wpsupdate 5、wpscenter 1。命令见 tests/online.ps1，审核策略已还原。

[短测](original-bench.json) 为同一系统会话依次直接启动 wps/et/wpp 各三次，使用编辑后样本副本。进程启动到前台可复制内容的中位数分别为 2129、1760、1528 ms，含轮询和固定等待。复制后等三秒采样安装目录进程的工作集总和及私有字节，可能重复计算共享页。后台云进程持续存在。不作为每次 OS 冷启动数据。首轮模块枚举结果无效，另用 32 位 PowerShell 采样。

原版离线复启、未首开测量。主目录 3994 文件，逻辑 1,063,490,805 B，按 FileStandardInfo.AllocationSize 合计 1,070,651,192 B，逐文件哈希与安装后相同。Roaming 51 文件 93,043,348 B（分配 93,057,400 B），ProgramData 4 文件 30,097 B（40,960 B），服务副本 1,085,432 B（1,085,440 B）。附加数据含预分配日志，不能直接按应用大小计算。
