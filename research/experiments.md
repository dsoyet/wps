# 隔离实验

共同基线为 profiles/installer.json、files.csv，恢复点 original → clean → seed。各次实验均在断网差分盘进行。实验先检查原版散列，通过 ZIP 隔离到运行树外，核对归档条目再移除原文件。probe 本地 experiments.txt 共记录 112 次隔离和 112 次文件恢复及四次任务禁用。下面只列实际证据。可用 uv run --no-project python scripts/rules.py 从本地安装快照重新生成候选集；不能把试验集用作最终授权清单。

| 试验 | 改变与范围 | 观察与结论 |
| --- | --- | --- |
| T01 | 预检确认四项任务的名称、路径和参数，禁用并重启 | 禁用前 WpsExternal 在登录后拉起 wpscloudsvr、jsapibrowser 和两个浏览器子进程，首次隔离被进程检查拒绝。禁用后无编辑器占用，可进行文件实验。 |
| B01 | 单独隔离 addons/cef 下 15 文件 152985570 B | Shell 打开 form.docx 触发 Loading the core support library，取消后 Loading Error，异常等待，失败。退出、重启后恢复 15 项并验证哈希。恢复后重开无此错误。必须保留。 |
| U01 | 单独隔离 wpsupdate.exe 1741816 B | 首次打开 form.docx、接受隐私政策、末尾粘贴 Test update、撤销、退出放弃本次输入。未重建 EXE，恢复 1 项。仅为快速回归。 |
| C01 | 单独隔离用户目录 wpscloudsvr.exe 和 wpscloudlaunch.exe 共 1364976 B | 原版默认应用提示关闭后，可写入并另存 cloud.docx，独立解析读回 Signed by: Cloud test。首页仍有登录与云端入口。退出后两个 EXE 未重建，恢复 2 项。 |
| D01 | 隔离 spellcheck、thesaurus 中非英语数据 94 项 64970395 B | 保留 20 个英语文件。Writer 另存 dict.docx 后解析读回 Signed by: 中文 English。恢复 94 项。明确放弃这些语言的本地校对及同义词能力。 |

T01 在多次切换实验及恢复更新程序后重新核对，WpsUpdateTask 已启用且参数由 -from=task 变为 -from=task -source=task。脚本按预期拒绝覆盖变化后的任务。废弃 probe 并从 original 另建 merge 进行组合实验。不将仅禁用计划任务视为更新已解决。

原始失败截图 cef-error.png 的 SHA-256 为 C4962B74ACF7EC0B05B1C5EBB979D1FA215C19A2AF46DA3FF7B2C8240F320126。u-edit.png 为 E0C5548336D819311EC98DED9B8391C5FE9228C812627FBDE0D1F7C26B42E08B。截图及具体命令日志 gui.log 留在本地 dist。

## 合并回归

merge 独立派生于 original。首次 apply 返回 changes=101、removed=97、tasksDisabled=4。结果清单为 profiles/files.csv 扣除 profiles/minimal.json 的三个固定文件集合，路径和散列逐项定义。97 个文件移入本地 ZIP（17,586,835 B），备份不计入运行树。另有四个任务只禁用不删除。未修改 OS 更新或防火墙，未修改 WPS 二进制或授权。

重放 Writer、表格、演示交互与 legacy.ps1。原版与组合版 tests/check.py 输出均为 12 项断言组通过，两个 checks.json SHA-256 同为 C4F0D03A58B30FDCBD4361CCCFFE6D7CE7D168DF9621712177254B045EB86BE2。页面渲染逐像素相同。正常关机，临时联网冷启动并打开原表单，审核 55 条 wps.exe 443 放行事件，无更新及云进程事件。关闭后 15 秒无安装树进程，verify 返回 trimmed、removed=97、tasksDisabled=4。未声称 wps.exe 的流量均有必要。已正常关机，后续使用 restrict=on。

## M4 追加反例

- N01 从 prepared 派生 names，复测合并规则对插件下载的作用。以 offlinecheck 为离线对照。首次联网时主目录未变，后续在断网重启的盘上发现动态加载及 kdcsdk.dll 自动替换。详见[联网和重启证据](../reports/acceptance.md)。保留异常盘，不将其作为父盘。
- N02 从相同的 prepared 派生 notifytest。离线运行 ksomisc.exe 的 Advanced。实测本版六个选项卡未显示独立更新模式。Customize Features 仅有文件预览选项，Privacy Settings 的匿名统计及内容分析选项未改动。Others 提供 Multi-Component Mode。选中并等待切换结束，确认 DOCX 命令从 /prometheus /wps 变成 wps.exe 直接接收路径。截图 others.png SHA-256 为 A955220613610D548ACC362CD77C764843D2F561820063EF445648AEEBEE2205。正常关机，临时联网重启，执行 tests/online.ps1。Writer 正常打开 form.docx，5156 事件中 wps.exe 40 条、ksomisc.exe 2 条。退出后插件池 384 文件 157578788 B，包含 kdcsdk.dll 和 kversionswitchdaemon.exe。未能消除下载，另会改变文件关联，不合入。正常关机，恢复点仍为未改动的 prepared。

检查本版配置文本和 Kingsoft 注册值名称，未找到可验证的插件下载总开关。kdownload.dll 有 34 个导入或延迟导入消费者，含 kshell、kprometheus 和 KUninstallUI。kpluginconfigcenter 和 kpluginrunner 在三个编辑器均有加载，配置涉及签名验证。没有证据支持移除整个加载和下载链且维持卸载、恢复及必要检查。未修改校验、机器码、系统防火墙或宿主机网络。该负面结果限制了联网场景交付。
