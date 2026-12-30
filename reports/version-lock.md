# 固定版本专项验收 · portable-pinned

**可以在独立干净系统验证固定文件并拒绝异常启动，尚不能保证长期不更新。** 可写候选未发生已观察的版本替换、插件回补或服务安装。WPS 仍主动请求检查更新，两个进程在隐私确认前联网。仅将本版作为实验候选，不建议覆盖真实安装。历史严格 Portable P01、P06 仍失败。

[可复核数据](version-lock.json) 包含检查点、采集指纹、应用模块路径、版本资源、文件摘要、加载宿主和功能结果。[更新链与无守卫对照](../research/m23.md) · [预检边界](../research/m24.md) · [负测](m24.json) · [用法](../README.md)

## 分项结论

| 项目 | 判定 | 证据与边界 |
|---|---|---|
| V01 原版与完整性 | 窗口内通过 | 原包版本、签名、指纹及 M19 清单验证成功。复制后九次全树比对均为 2,116 项、488,032,314 B，零差异。未见新版或恢复文件。 |
| V02 外部插件 | 部分 | 两段 ETW 和实际加载路径未见 WPS 外置代码、池、分发索引或修复工件。仍有无法映射的写入，无法排除代办、瞬态变化及后续在线刷新。 |
| V03 原生控制 | 部分 | 三个 REG_SZ 保持原值，未见关闭的分发器重新下载插件。更新意图明确存在，手动模式仍触发查找。长期在线覆盖和修复条件未定。 |
| V04 检测和拒绝 | 窗口内通过 | 定稿 15 项异常均未启动编辑器，3 项正常校验通过。定稿在真实用户数据上复验、启动三应用并通过冷启动检查。直接调用 EXE 或预检之后发生的变化不受约束。 |
| V05 后台 | 部分 | 未确认 WPS 服务、任务、自启或常驻。捕获 SCM 查询与失败键访问，仍不能覆盖最早引导、全部失败路径或委托。 |
| V06 免安装核心功能 | 窗口内通过 | 普通用户真实首启，14 项断言通过，7 页同 OS 原版对照一致。无须注册 COM 或提权，未验证故障恢复全流程。 |
| V07 外联 | 已观测，P01 失败 | 首轮 2 次域配置相关、1 次表格帮助相关连接。重启盘未见应用外联。既不将连接本身判为更新，也不把热缓存无流量判为禁网。 |

## 对照与构建

同一 [International x86 12.2.0.23196 原包](../profiles/installer.json)，267,308,336 B，SHA-256 为 12417429E8A02E43CB089AB4A2CB449A9F15AD428AF69F1F2F5277571046DDBD。未改 PE、完整性检查、签名、身份、授权和隐私流程。没有拦截网络、模拟返回或调钟。

| Win11 26300.9457 | 文件或归档项 | 逻辑字节 | 对照意义 |
|---|---:|---:|---|
| [原厂安装](m19.md) | 3,994 | 1,063,490,806 | 原有更新与安装链，沿用同 OS 原版文档与打印对照 |
| [M19 minimal-local-v2](m19.md) | 2,126 | 492,724,243 | 已安装组合，历史 12 项、7 页 |
| [M22 portable-candidate](m22.md) | 2,121 | 488,189,428 | 2,120 原厂项加启动器，14 项、7 页，含学习提示 |
| [本轮规则](../profiles/portable-pinned.json) | 2,116 | 488,032,314 | 去除四项学习提示，旧启动器不入 ZIP。可信工具另存 |

历史对照未在本轮重装。[M7](m7.md) 的约 172 MB 池与 kdcsdk 23206 是必须同时检查外部状态和模块的反例。先以原包和 M19 清单验证 M22 去提示包，再从副本删除旧启动器，得到实验 ZIP（6D151F4D9B6A15876A71CC09C35C02C08F8BCED2F82B9FF7786AAD036A1EE8C9）。新任务另从已验证的同一原厂文件集独立构建 ZIP（85B52826B3D4506F2E39C045A7C1596C336BAE161A3073437D13D9AFA2F7D866）。两者均通过新生成器逐项复验。压缩元数据不作版本依据。固定 TSV 指纹为 4DA0A29A597192E44DF917B0B313BD7EB7CC5328202B57FCF783A9840BB20B0D。

## 环境、时间线与功能

CS64 本地 QEMU + WHPX，独立工作树、SSH 25223/25224/25225、QMP 26223/26224/26225 和不同 GUI。M25 从 M19 封存 clean 派生 pin25，再正常关机封存并派生 back25，系统状态连续。UTC 2026-12-30，Win11 Enterprise en-US，1280×800。管理员仅准备和采集。未装 WPS 的 Reader 为 Users 普通账户，交互任务 Limited。通过 LabPrep 解压至可写 C:\Suite，合成文档在 C:\Run，工具在 C:\Guard。首启前没有 Kingsoft 文件和设置，未带入联网缓存。未更改 CS64 宿主机的 WPS。三个实验组的四次客体运行均已正常关机。

| 客体 UTC | 观察 |
|---|---|
| 05:41:33 / 05:41:43 | 首探针成功，解压前空，复制后全树吻合，三键尚未初始化。 |
| 05:42:08–05:43:45 | 真实预检与 -LocalSettings 首启，关闭设为默认提示，05:42:45 选择 Agree & Continue。未登录或输入提升凭据。运行中快照见两个候选进程。 |
| 05:48:04.786 | 末编辑器退出，05:48:10 和 05:48:40 无残留。首轮末出现 ForceUpdateOnStart=true，早期守卫拒绝了此正常生成状态。 |
| 05:49:19–05:50:48.835 | 定稿报告 requested，在更新入口缺失且全检通过后启动。重开 Writer、ET、WPP。05:50:56 和 05:51:31 无残留，退出后复验 absent，末探针成功。 |
| 05:52:09–05:52:32 | 正常重启，LabObserver 启动跟踪。ETL 创建和 Explorer 启动均在 05:52:11 秒内，登录后探针和预检通过，无自启 WPS。 |
| 05:53:06–05:53:29.881 | 普通用户再次以定稿重开三份，实际前台标题匹配并正常关闭。05:53:39 和 05:54:15 无 WPS，复验 requested，末探针成功。 |

- 首次启动用开发过程中的预检与状态脚本。Writer 生成空 startup，工作区出现瞬时 workarea.cfg.lock，旧表格保存产生 et_8216.bk 和带标识的 .et 备份。针对两个实际误拒增加限定例外后，从中断步骤继续。未放行 startup 内文件。定稿指纹见 M24，首启初始化没有在另一全新 M25 桌面用定稿重跑。独立 M23 无守卫对照确认原生行为。
- 复用 [M22 回放](m22.md) 的 Ctrl+N、打开、保存、重开，六格式和三种新文件，图片、表格、图表、公式、放映、三种打印与本地导出。首次并行手验启动 PowerShell 抢占焦点，GUI 日志显示粘贴时前台不是 Writer，W02、R01-writer、R02 失败。保留首批输出，改为串行，用同一未改动的 form.docx 重做输入、撤销重做、另存、打印和导出。原版 fixtures 与像素对照未变，独立解析 [14 项](../tests/check.py) 均通过，打印 2+1+2 页、导出 2 页全部像素相同。M23 另验 SUM 选择、计算和保存。未主动关闭安全或恢复功能。

## 原生控制与外部代码

- 三项路径、准确类型、宿主串和例外范围见 [M24](../research/m24.md)。两个阶段逐次核对值，已有键时启动器不补写。三宿主实际读取顺序及无效 UpdateMode=manual 对照见 [M23](../research/m23.md)。M25 的 PID 1592 退出前查找 office6\wpsupdate.exe 并写入标记，6328 重启工作区时查文件、删除标记，退出再查。重启后 PID 8776 退出再查并写入。共四次路径查找，M25 的 File 12 没有完成状态，M23 经独立 IRP 关联确认名称不存在。没有发现安全的原生总开关。未见实际自动下载更新程序或启动修复，但主工作区仍具有触发能力。
- Kernel-Process 5 关联 PID。两窗应用目录内分别 91、66 条不同加载路径，合并 91 项，完整摘要与宿主列入 JSON。wps/et/wpp 含系统模块的路径数为 222/199/219 和 141/127/141。kdcsdk.dll 两窗三宿主均来自 office6\addons\kdcsdk，版本 12,2,0,23196，SHA-256 为 3037C4279DA94A1C03F172675A2F874DEF3C581A68DAE3AAA3C086A62503B1D2。kimalloc.dll 的版本字段不可打印，以摘要为准。版本与摘要来自磁盘快照，未对进程内存做哈希。
- 首窗 213 条 Windows 路径、8 条打印路径，重启窗 99 条 Windows 路径。另三项逐文件检查如下，均为 Microsoft 有效签名。没有将用户目录整体放行。系统路径仅按位置分类，未逐项验证 OS 发布者。
- 两段跟踪丢事件、丢缓冲均为零。首窗候选路径复核含 Writer 新建空 startup 和 PID 4 的 103 条 0x60043 写事件。未见持续内容变化。运行中监测包括 File 30/16/26–28、映像加载、进程与 registry，未见 WPS 外部插件包、plgindex、pool、版本切换或回补。两段仍有 363/26 次写入无法还原路径。文件名对象复用、未命名临时内容和其他进程代办均有限制。正常备份、模板、域数据及显式文档按路径单列，未将它们视作插件，未检查用户文档内容。

| 实际额外模块 | 版本 | SHA-256 |
|---|---|---|
| LocalAppData\Microsoft\OneDrive\26.218.1108.0006\i386\FileSyncShell.dll | 26.218.1108.0006 | E917F588AF80182A1241FAC40B9DC1361DF5876E64AD33A0F63174D93FA47B72 |
| Program Files (x86)\Windows Defender\MpOAV.dll | 4.18.25080.5 | A5C15DC932B6C14498EF75D0E0E8C0A9EB34F9B3D22D324A356A5B4511C730BD |
| Program Files (x86)\Common Files\Microsoft Shared\Ink\tiptsf.dll | 10.0.26100.1 | 49CCDDA45C48E7260BA6AF34204DE64E30BA0E017BA25D3A3EE44075C0FFDB1E |

## 服务、任务、自启与退出

- 新增 Kernel-Registry OpenKey、Microsoft-Windows-RPC 信息级与已有 Services、TaskScheduler、进程、文件、注册、网络同窗关联。Services 根 CreateKey 被拒记录为 32/8 条，其中绝对路径 16/4，另半为相对路径。另有绝对根 OpenKey 被拒 16/4。不把事件条数当独立注册次数。按同 PID/TID 找下一条具体服务键，分别 30/6 条指向 Tcpip\Parameters，2/2 条指向 WinSock2\Parameters。它们与网络参数访问相邻，缺少栈和关联句柄，无法认定拒绝原因或拟创建的服务名。
- 首窗三编辑器 SCMR opnum 64 和 16 各 54 次，6 共 4 次，0 共 108 次，分别涉及打开管理器、打开服务、查询状态和关句柄。另有 55 共 50 次，[微软 SCMR 操作表](https://learn.microsoft.com/en-us/openspecs/windows_protocols/ms-scmr/0d7a7011-9f41-470d-ad52-8535b47ac282) 列为本地保留，不能推出调用目的、服务名或成功状态。重启窗未见所跟踪应用的 SCMR。两窗均未见候选进程调用已识别的创建服务方法。全机首窗唯一 [RCreateServiceW](https://learn.microsoft.com/en-us/openspecs/windows_protocols/ms-scmr/6a8ca926-9477-4dd4-b766-692fab07227e) 来自 PID 6224，当时是 Microsoft\EdgeUpdate\Install 下的 setup.exe，稍后 PID 被 sshd 复用。Services 200–205 两窗 22/65 条，涉及 PrintWorkflowUserSvc、BITS、MicrosoftEdgeElevationService、MDCoreSvc 等，未见 WPS 名称或对应客户端。没有把 RPC 层返回当作业务层成功。
- 全机 TSCH opnum 1 分别 10/4 次，未见跟踪进程直接调用 TSCH 或 ATSvc。分选的任务变更与告警分别 18/3 条，首窗 LabPinned、LabVerify、LabObserver 为实验任务，其余均在 Microsoft 路径。预备任务 LabGUI、LabPrep、LabCheck 同样不计入。快照无匹配 Run、Startup、服务和计划任务。最早系统启动到观察任务之间、注册前失败、相对键和其他进程代办仍有盲区。
- 首窗编辑器 21/11/11 次启动均有结束，含短命转发进程，另有 Windows 的 splwow64.exe PID 7060 未在该窗退出。第二窗 4/2/2 次启动结束配对。每轮关闭后均有超过 30 秒的无 WPS 采样。保留系统打印、后台设施及审计。

## V07 与复验

05:42:14.555、05:42:15.723，wps.exe 1592、6652 分别经 50999、51001 到 156.227.14.33:443，SNI cloud.wpscdn.com。二者均在第一次写入之前查找同一域文件。1592 写 45,952 B，约 1.16 秒后 6652 删除、重建并写同长度。05:43:54.499，et.exe 4264 经 63805 到 110.238.109.205:443，SNI api-academy.wps.com，约 2.36 秒后写入 56,964 B 的 autoinputtips\help.dat。均匹配 SYN、SYN-ACK、ServerHello。Writer 有四条学习提示 DLL 查找，未见加载、该学习数据文件或相应 academy 连接。和 M22 同为三条连接但业务组合不同。没有解密，不能确认响应内容或排除后续域配置影响插件路由。

首窗 DNS 3006 六条，3008 返回 87、0 各三条。AFD 1017/1018 各三条，另有 4 条 1020 未定性。两窗独立 1.1.1.1:443 双探针均成功，首窗按端口校准后连接时间偏差小于 4 ms。另有 12/0 条未归属流，不能排除代办。重启后未见跟踪应用 DNS、AFD 或 TCP。分钟级本地复查、条件性 600 秒计时和公式帮助的更新条件详见 M23。单进程长期刷新未覆盖。

按 [M22 步骤](m22.md) 使用独立 clean 差分盘和真实联网，普通用户桌面运行 gui.ps1 -Candidate C:\Suite -Guard C:\Guard\start-pinned.ps1。管理员观察端在解压前 begin，解压后、运行中、退出后及等待后分别 snapshot，最后 end。第二次开机由实验观察任务在启动时调用下列首行，用户登录后立即附着。保持不同证据目录，勿在用户主机创建实验任务。归档输出只保存在本地。

~~~powershell
logman create trace PortableAudit -ets -o C:\Lab\post\events.etl -bs 128 -nb 64 256 -max 1536 -f bin -pf C:\Lab\events\providers.txt
.\detect.ps1 C:\Suite begin C:\Lab\post Reader -Attach
# After the GUI run and exit observation
.\detect.ps1 C:\Suite end C:\Lab\post Reader
# On the analysis host, per collected window
task evidence DIRNAME=dist/events -- dist/pin25.pcap --pinned dist/guard/23196.tsv
task evidence DIRNAME=dist/post -- dist/back25.pcap --pinned dist/guard/23196.tsv
task test -- dist/final25 --gui
~~~

使用同系统原版输出作为分析目录的 dist/control。普通用户实测入口为 Windows PowerShell 5.1。宿主 Task 转调 Windows PowerShell 时遇到模块查找失败，故 task verify-portable 使用 pwsh，额外核对仓库入口指纹。该包装命令仅在无效路径上验证拒绝，未在宿主执行真实候选。summary 保留旧指标筛查，audit.md、audit.json 另外列出清单差异、实际加载、更新查找和后台事件。空的复制前基线没有可比文件。以首份现场快照互相比对不能替代 --pinned。事件解析仅适用本轮系统布局，不对缺证据的路径自动判通过。

## M28 追加 · portable-pinned-v2

**原生更新检查仍会触发。** [M26](../research/m26.md) 的真实调用栈指向 kprometheus 的工作区更新助手。M23 在 kshell 找到的 WpsAutoUpdate 分支不能解释全部触发。重新核对 M25 还发现 updateself.exe 与 wpsupdate.exe 同时被查询。两者在 v2 中都不存在。可写版重启后共四次更新器查找得到 0xC0000034，未见执行。新物理闭包和普通用户权限保护都不能消除更新意图。

[综合验收](m28.md) · [机器结果，新增 M28 字段](version-lock.json) · [分组裁剪](../research/m27.md) · [可选保护](../research/m28.md) · [保护数据](protected28.json)

| 判定 | 本轮结果 |
|---|---|
| V01 原版及完整性 | 窗口内通过。M25 减少 81 项、22,447,145 B。v2 可写版 7 份、保护版 4 份，全部 2,035 项、465,585,169 B，未见修改或回补。 |
| V02 外部插件 | 部分。91/66/88 条可写首窗、重启、只读应用模块路径匹配 v2。未发现外部 WPS 代码、池或索引，仍有未映射写入及运行期盲区。 |
| V03 关键设置 | 部分。三项 REG_SZ 在两种目录模式的已测窗口中稳定，内置检查继续。 |
| V04 检测 | 窗口内通过。17 次异常拒绝、3 次正常通过。另有 VirtualStore 覆盖拒绝。 |
| V05 后台 | 部分。两种模式均未确认 WPS 服务、任务、自启、常驻或提权，不能排除全部失败和代办路径。 |
| V06 核心功能 | 窗口内通过。可写版 14/14，保护版 9/9 含真实备份恢复件。两者均有 7 页同系统原版像素对照。 |
| V07 外联 | P01 仍失败。两个独立首次使用窗均有域配置和表格帮助相关 HTTPS 各一次，域连接在隐私确认之前。 |
| U01 原生更新 | 部分，未切断。退出查找并写 true，重开查找并消费，退出仍查找。没有证据证明 IPC 已完成或已下载更新。 |
| U02 维护与修复 | 部分。三组物理裁剪和功能对照通过，自动修复、切换和在线回补的全部充分条件未知。 |
| U03 目录保护 | 所测普通令牌范围通过。管理员一次性创建新树，程序、守卫和空 startup 均不可写。105 项危险访问、2 项父目录删除权限、7 项模拟操作均被拒绝。正常 HKCU、AppData、备份和文档可写。 |
| U04 实用性 | 窗口内通过。普通用户免安装默认可写，受控部署为可选项，编辑器均未提升。 |
| U05 边界 | 已列明。守卫仅预检，直接调用 EXE 可绕过。ACL 无法阻止管理员、高权限服务、同用户其他路径写入或运行期外部加载。仅适用于独立无共存安装的已测环境，未覆盖长期刷新。 |

保留前文 M25 历史结论。严格 Portable 未通过。使用办法及发现漂移后的处置见 [README](../README.md)。
