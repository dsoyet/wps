# 23196 验收

**结论为离线回归通过，未达到 SPEC 第 9 节全部条件。** 独立重装能重现物理裁剪和恢复。O02 以及联网后再离线的 O03 失败。编辑器会引入、加载其它版本的插件，且退出后有残留进程。最终脚本拒绝这种未知状态，未解决下载机制。建议只在未联网的专用差分盘离线试用。

实验范围仅限同一台宿主机的 Windows Server 2025 Standard 桌面体验 26100.32995 中文 x64 客体，6 vCPU、8 GiB、标准 VGA、1280×800、96 DPI。详见[环境及对照](baseline.md)、[加载证据](../research/components.md)和[实验](../research/experiments.md)。

## 空间与规则

| 主安装目录 | 原版 | 组合版 | 减少 |
| --- | ---: | ---: | ---: |
| 文件数 | 3994 | 3897 | 97 |
| PE 文件 | 355 | 352 | 3 |
| 逻辑字节 | 1063490805 | 995413618 | 68077187（6.40%） |
| 文件 AllocationSize 合计，实测 | 1070651192 | 1002430216 | 68220976 |

实际文件清单是 [files.csv](../profiles/files.csv) 减去 [minimal.json](../profiles/minimal.json) 的相对路径集合，结果逐项核验 SHA-256。原版的 Roaming、ProgramData 与服务目录单独统计，未从主目录净值扣减。隔离备份占空间，不代表装置可用空间等额增加。未计入文件系统元数据、运行中缓存波动和 QCOW2 分配开销。

- 物理隔离更新执行程序 1741816 B、两个用户态云程序 1364976 B、94 个非英语校对和同义词文件 64970395 B。失去对应语言的离线校对能力。
- 禁用四个任务，保留恢复信息。手动系统服务副本未删；本次联网窗口内状态为 Stopped。保留文件关联、COM、卸载程序和厂商恢复数据。
- 主要保留项包括 CEF（整组隔离触发加载错误）、三个编辑器内核、PDF 与共享 UI、英语词典。AI 模块随编辑器加载，尚未证明可以分离且保持入口完整。保留 qingbangong、登录、云端和首页资源，未改动安全检查、授权或任何原厂机器码。

## 短测与联网

原始样本见 [control](original-bench.json) 和 [merge](merge-bench.json)。同一系统会话各三次，单位为启动至能复制样本内容的毫秒中位数、稳定等待后进程工作集 MiB 中位数。两次采集的模块枚举方法不同，影响采样时刻。不能据此认定性能提升。

| 编辑器 | 原版 ms | 组合版 ms | 原版 MiB | 组合版 MiB |
| --- | ---: | ---: | ---: | ---: |
| Writer | 2129 | 2098 | 375.0 | 353.0 |
| Spreadsheet | 1760 | 1766 | 236.0 | 213.3 |
| Presentation | 1528 | 1758 | 271.8 | 248.5 |

### 轮换冷启动

封存经过验证的恢复盘 acceptance，从该盘另建 prepared，重新执行 apply 并关机封存。tests/cold.ps1 以两者为父盘各生成三份一次性差分盘，每轮从相同的编辑后文件副本启动。每个编辑器在每个新系统会话中只开一次，启动前没有观察到同一用户安装目录内的 WPS 进程。首位包括系统和共享资源冷启动，后两位可能复用系统缓存。下表单位为 ms，三轮中位数混合了不同顺位，不能当作三次完全冷启动的中位数。[全部 18 个样本](cold.json)

| 编辑器 | 原版首位 | 组合版首位 | 原版三轮中位数 | 组合版三轮中位数 |
| --- | ---: | ---: | ---: | ---: |
| Writer | 4307 | 4780 | 2746 | 2595 |
| Spreadsheet | 3321 | 3272 | 1797 | 1802 |
| Presentation | 3928 | 4235 | 2177 | 2179 |

临时联网的全新 QEMU 进程各运行 tests/online.ps1 一次。打开表单等待 14 秒、关闭等待 15 秒。审核事件 5156 共 97 → 55 条，不含探针。原版的云进程 35、更新程序 5、浏览器宿主 5、ksomisc 6、wpscenter 1 在组合版窗口内均未观察到。wps.exe 由 45 变为 55。退出后原版有后台进程，组合版本次未观察到安装路径内的进程。此时旧版 verify 只校验主目录、关联、任务及备份，返回 trimmed。所有网络放行仅限临时实验，未变更宿主机网络策略。

### 联网后插件漂移

从同一 prepared 父盘派生 offlinecheck（始终离线）和 names（短暂联网，然后隔离重启）。后者重复上述测试。用 tests/names.py 依据客体源端口、目标地址与端口匹配 5156 和 QEMU 被动采集的 TLS ClientHello。59 条 wps.exe 连接中，50 条指向 wdl1.pcfg.cache.wpscdn.com，另见[域名计数](network.json)。未解密，不把域名等同于具体请求或传输量。

在两个盘中分别运行 files.ps1 isolated 和 files.ps1 final。后者已完成联网、关闭、表格筛选测试并离线重启。ProgramData 和服务副本字节数同原版。Roaming 含日志、文档备份及缓存，两个时间点的全部差额不能直接归因于下载。

| Roaming 下 Kingsoft | 文件数 | 逻辑 B | 分配 B |
| --- | ---: | ---: | ---: |
| 持续离线 | 107 | 191885076 | 191934872 |
| 曾联网 | 637 | 358113875 | 359017224 |
| 其中新增的 wps/addons/pool | 489 | 165017082 | 165839248 |

该目录在离线盘不存在。联网盘有 23 组插件，包含 22 个 DLL 和 kversionswitchdaemon.exe。267 个文件与主目录已有内容同哈希，不能把全部 165 MB 当成网络流量。未见 97 个文件回到主目录，四个任务仍禁用，手动服务停止。详见[清单](pool.json)。

再次离线启动 names，通过关联打开 form.docx。32 位 PowerShell 运行 modules.ps1 pool，确认 wps 从该目录加载 kaccountsdk.dll（12.9.0.23226）、kqingdlg.dll、ksmartspellcheck.dll 和 officespace.dll。wpscenter 加载 kdocreminder.dll，关闭文档 18 秒后仍驻留。见[进程与模块](pool-loads.json)。未观察到版本切换程序执行，也未证明主程序已升级。新增插件占用已超过主目录节省量。

关闭并再启动 names 后，restore 因主目录 kdcsdk.dll 内容变化而拒绝，未覆盖未知文件。用 files.ps1 drift 复测，主目录变为 3899 项。kdcsdk.dll 从 23196 变为 23206，SHA-256 与先前插件池 upkdcsdk 包内的 DLL 完全相同。setup.cfg 和 installfilelist.dat 有变化，新增 repsvrsecurity.dat 及原 DLL 的 diffbase 备份。**确认发生组件级自动更新。** 初次联网后的安装树核验成功无法证明固定版本有效。

复查可从 prepared 派生新的专用盘，联网盘使用 scripts/lab.ps1 boot 新编号 prepared -Online -Observe，传入最新版 tests/online.ps1 和 scripts/trim.ps1，经 desktop.ps1 启动 online.ps1。关机后用默认隔离模式重新引导，再收回 online.csv 并与本地 pcap 同名存放。用 uv run tests/names.py dist/新编号.pcap 汇总域名。按上述三个标签收回 CSV 后运行 uv run --no-project python tests/pool.py。网络内容会随时间变化。

## 独立复现

acceptance 从 clean 重新派生，无 original 或 merge 父盘。用 scripts/stage.ps1 传入原包及脚本，断网安装返回 0。tests/state.ps1 fresh 执行只读 plan（97 文件、4 任务），第一次 apply 101 项，第二次 0 项。正常关机再启动，settled 报告 97 文件隔离、4 任务禁用。通过客体 Explorer 双击表单启动 Writer，未登录。

在 acceptance 重放界面、旧格式测试和 PDF 验证。control、merge 和 acceptance 三份 checks.json 一致。可执行 task test -- dist/acceptance 复查。证据索引见[原版断言值](original-checks.json)、[状态和结果散列](state.json)。以下范围只代表所列操作。

| ID | 输入、判定与实际证据 | 状态 |
| --- | --- | --- |
| W01 | 可见 Writer 新建 new.docx，输入中英文、加粗、表格、图片，重开后逐项断言，legacy.log | PASS |
| W02 | form.docx 写入验收值，另存 filled.docx 并重开，原模板哈希、页眉页脚、表格、图片和两页渲染相符 | PASS |
| W03 | old.doc 重开后修改表格并保存，重开验证修改值、粗体、图片 | PASS |
| E01 | items.xlsx 中 B3 填入 5，重开后 A1:C1 合并、填充色及数值正确 | PASS |
| E02 | 另一工作表写入复核，公式结果 35 和 63，筛选范围 A2:C4、验证范围 B3:B4 和 1–99 限制保持。offlinecheck 在精简及恢复后分别用 tests/filter.ps1 筛选 Blue、清除筛选，核对隐藏行，验证 0 无效、5 有效 | PASS（未测非法输入弹窗） |
| E03 | old.xls 写入中文并加粗，重开填入 42、另存 edited.xls，重开核验 | PASS |
| P01 | review.pptx 编辑、保存、播放翻页、重开，验证图片与文字，另新建 PPTX 并另存老格式、编辑、保存、重开、放映 | PASS |
| I01 | Explorer 中双击 form.docx、直接启动三编辑器，Ctrl+O 本地选择恢复副本，检查标题和画面 | PASS |
| I02 | 客体中英文剪贴板、撤销重做、关闭；从 Roaming 下 WPS 自动备份取回 review.pptx 的修改前版本，哈希与原始样本一致，Ctrl+O 重开可见原始标题 Local review 和图片 | PASS（本地版本恢复） |
| R01 | 三界面预览，实际打印为 2、1、2 页，核对关键文字、方向、纸张及 PyMuPDF 页面渲染 | PASS |
| R02 | Writer 以 Common PDF 导出两页，原版和两份精简结果渲染一致 | PASS（Writer） |
| O01 | 空白账户、无外网打开及保存，首次须接受隐私政策，有默认应用提示，同原版 | PASS |
| O02 | 联网打开本地表单产生出站请求，出现额外插件及其它版本的可执行文件 | FAIL |
| O03 | 持续离线重启及重复打开关闭通过。联网后再断网重启，加载外部插件、退出后仍有 wpscenter、kdcsdk.dll 被替换 | FAIL（曾联网路径） |
| S01 | 独立干净盘安装、重复应用、恢复、模拟占用及故障恢复，详见下文 | PASS |

未注入进程崩溃。中文走剪贴板及编辑器对象模型，未单独验证拼音输入法。演示备份已核对，其他编辑器的崩溃恢复尚未单独验证。第一次 Explorer 坐标受列表刷新影响打开了 fresh.txt，正常关闭后按实际位置双击表单。测试中的第三方对话框均在专用桌面处理。

## 可逆性

在下述独立恢复测试后，针对联网发现增加插件池预检。新版在 offlinecheck 上 verify 为 trimmed，重复 apply 为 0，restore 为 101。names 的主目录尚未变化时，plan、apply 和 verify 均按预期拒绝非空插件池。后续主目录发生变化时连 restore 也被基线检查阻止。脚本不会将非项目改动回退到原版，此时从未联网父盘创建新差分盘。

已将新版脚本传入未联网的 ready，verify 返回 trimmed、changes=0、removed=97、tasksDisabled=4。正常关机并只读封存，ready → prepared → acceptance → clean → seed 各层 qemu-img info 均为 corrupt=false。参见[本机使用和恢复](../README.md)。

recover 在应用后再次校验通过，恢复 101 项，再次恢复 0 项，结果为 restored。tests/interrupted.ps1 只读持有一个待移除词典文件，导致隔离执行中遇到共享冲突。独立恢复操作补回已移出的 77 项，最终 3994 个路径及哈希全部匹配，任务全部重新启用，97 个文件的属性及创建和修改时间戳无差异。累计隔离和恢复分别 174 次。未覆盖或删除原始磁盘。

## 访问证据

acceptance 的本地导出、恢复副本重开、关闭和旧格式操作期间，客体 wpr -start FileIO -start Registry -filemode，wpr -stop local.etl。用 tracerpt.exe local.etl -of CSV -o trace.csv -summary summary.txt，62 秒处理 5482291 个事件，报告丢失 0。scripts/access.ps1 依该版本 CSV 的进程起止与 PID、文件对象和最近 Create 路径匹配，输出[聚合计数](access.csv)。例如 Writer 在实验目录关联到 122 个读和 163 个写事件。注册表非零结果和未匹配的路径分开统计。路径匹配仅作观测，不能推断所有访问都成功、必需或一定由特定按钮触发。
