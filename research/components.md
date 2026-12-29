# 23196 加载链与候选边界

7-Zip 26.06 的 l 命令识别外层 NSIS；以离线安装后的文件树为准。主目录 355 个 PE，346 个 x86、9 个 x64。原包身份和文件元数据分别见 profiles/installer.json、files.csv。服务目录副本独立计量。

客体使用 uv 管理的 CPython 3.15.3、pefile 2024.8.26 和 scripts/pe.py，校验 base-local.csv 中的散列后解析导入、延迟导入及 165485 个导出。本地 dist/pe.json 保存完整符号。运行 scripts/modules.ps1 须用 SysWOW64 下 Windows PowerShell。用 17 份 runtime-N.csv 快照和原版 PE 信息执行 uv run --no-project python scripts/graph.py。图有 6727 条边，124 个主目录 PE 在快照中出现。

- profiles/edges.jsonl 每行是来源、关系、目标、符号数、同名候选路径。IMPORT 代表导入表对模块名的加载要求，DELAY_IMPORT 为延迟依赖，不能据同名路径断言实际解析位置。LOADED 为进程和快照编号对应的实测路径，不证明某项功能离不开它。无本地匹配的系统模块也保留导入边。
- profiles/components.csv 按文件给出推测分组、决策、导出数、静态消费者和实测进程。仅有功能推测的分组不授予删除权限。转换、排版与打印尚不能独立归属的共享对象按 unknown 保留。

## 实测

原版初次打开 DOCX 前执行 wpr -start GeneralProfile -start FileIO -start Registry -start Network -filemode，隐私对话框出现后 wpr -stop first.etl。700448768 字节 ETL 留在 control。进程父子关系来自 Win32_Process。Shell 关联启动 wps /prometheus /wps，子进程 wps /wps /from_prome 再以 EntryPoint 调用 addons/kcef/jsapibrowser.dll，派生 promecefpluginhost 子进程。直接入口 wps、et、wpp 加文件路径均能绕开首页打开编辑器。未登录即可操作。

- runtime-2 同时出现 wpscore、kwpsaigc、libcef；jscefservice 延迟导入 libcef。浏览器消费者还包括不打开文档时由 WpsExternal 拉起的 /wpscloudlaunch 和 jsapibrowser。不能仅删除浏览器文件后假设其它消费者已禁用。
- runtime-5、8、11、12 出现 etcore。14、15 中 wppcore 与 kaiwpp 同时加载。三个编辑器的直接启动都不能证明 AI 模块可直接删除。
- 17 次采样中 wpscloudsvr 均加载 qingbangong。3、6、9 观察到 wpsupdate。cfgs 的 UpdateSvr 配置定义更新地址；任务禁用可能不足以消除更新执行。
- addons/kpluginconfigcenter/run.ini 声明 kpluginconfigentry 入口且含签名检查标志。未发现足以作为统一卸载接口的已验证开关，不改签名及校验。dicts/spellcheck/de_DE/dict.conf 声明德语（德国），词典和同义词索引是可独立隔离的本地数据候选。保留英文以及系统中文字体。

快照不能替代逐场景读写追踪。尚未逐事件归因首次跟踪或覆盖所有恢复和打印路径。无充分证据的对象不按未观测删除。
