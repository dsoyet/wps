# M8　International 23196 配置读取与分发

## 原版与 M7

只读对照 [原版清单](../profiles/files.csv)、M4 首启及 [M5](m5.md) ETW。m8read 从封存的 m7clean 派生，未联网。读取主目录副本、注册表和 Kernel-Registry，未修改 WPS 配置。RVA 均相对本版 x86 PE 的加载基址，使用 pefile 解析 IAT，Capstone 交叉引用字符串地址并跟踪调用。原版与离线目录的 cfgs/oem.ini 同为 798 B（SHA-256 前缀 7F5E1F83）。只有 default、setup、四对非明文键值和长尾注释。没有可直接编辑的 support 模板。krt.dll 47E43 引用 cfgs\oem.ini，48291、482BE 用 GetPrivateProfileStringW 探测 Support，包括 ciphertextversion。没有证据证明追加明文条目可覆盖产品配置，保留文件及校验。setup.cfg 另有构建和更新地址，未改。product.dat、product_new.dat 和账户数据未改。

M7 树有 66 INI、37 CFG、23 JSON、560 XML。包含本地化、皮肤、编辑器格式和插件 run.ini、meta.json 等。setupplugincfg/setupplugin.plg 为 XML，按 host、mode、type、api_namespace 分发，manual 包含 AI、校对和运营。用户插件池优先加载同名新实现已见 M5。此优先关系不能推广到 OEM。

## 候选矩阵

以下布尔为实验客体 SysWOW64 PowerShell 在独立进程调用原厂 krt!krt::kcmc::support(char const*) 所得。未知对照 UnknownLabKey 也返回 true。该值仅表示此上下文的查询结果，不能证明键存在、编辑器已调用或覆盖来源。原厂 [首次界面与加载](m6.md) 和注册表跟踪另列。

| 历史候选 | 实际证据 | 决定 |
|---|---|---|
| support/IntranetVersion=true | false，kshell 186137 作为反向条件，ksolite、kstartpage、kaccountsdk 等亦引用。IntranetDrive 查询 false | 有分支，未找到可合法切换的用户配置。不能由此认定插件下载会停止 |
| EnableAccount=false | true，kshell 的 WpsEnableAccountCall 为表达式名称，首页也有可见性逻辑 | 登录入口实际存在，未确认同名配置读取 |
| EnableCloudDocs=false | true，WpsEnableCloudDocs/WithLang 和多个菜单资源引用 | 不能据此认定关闭共享库或同步 |
| Update=false | true，setup.cfg 更新服务器及大量同名字符串 | 未定位唯一 OEM 读取及插件联动 |
| OnlineWithoutCloudDoc=false | true，kshell 186110 按顺序判断此项且 WpsAssistOnlineTemplate 且非 IntranetVersion，第二项实测 false | 模板复合条件，非独立下载开关 |
| setup/IsCreateNewFile=1 | kshell 5F4A32 压入键名和 setup，经 C5A2B4 调 _kso_Get_NormalOEMValue 后按返回码分支 | 默认值和修改支持未知，不覆盖首次流程 |
| AppComponentMode | HKCU Software\Kingsoft\Office\6.0\wpsoffice\Application Settings 的 32 位 REG_SZ 为 prome_fushion，HKLM 同视图未查到。krt 41757、420D4 引用路径，m8read 的 wps PID 1444 QueryValueKey 成功 | 沿用整合关联。历史 prome_independ 方向见 M4，多组件仍有下载 |

## 运行路径与差分

~~~text
关联 wps.exe /prometheus /wps → 外层工作区 → /from_prome 编辑器
  ├─ 首次 kgdpragreement，Home → kstartpage → kcefwebview / CEF
  └─ ksolite KPluginManagerPrivate::init
       ├─ KPluginsSettings / kpluginmgr / forBiddenHost 命中 → forbidden mgr
       └─ 正常初始化 → runner、本地清单、在线索引和分发
            ├─ distributerEnableV3 → doLoadDistributer
            └─ plgindex → plgpack.plgx → 分宿主 plugin.plg → pool
                 → upkdcsdk 替换主目录 DLL，重开可加载池中 officespace
~~~

图为静态分支和 [M5 运行时序](m5.md) 的合并，分发器并非索引必经路径。ksolite 19DDED 的一个请求分支要求 PluginDownloadRquestForPlg 且 (GlobalInfoCollect 或 IntranetPluginsVersion)，再查询 PluginPlgxMode/AppsBlockPluginMgr。独立探针前三者依次 true、true、false。1A0156 检查 PluginsPlatformV1，1A042D 检查 OnlinePlugin（均 true）。CheckUpdateIntervalSec 为 0 时取 7200，不能当禁止开关。未修改验证设置。

m8read ETW 中 PID 1444 打开 6.0\plugins\kpluginmgr 返回 C0000034。安装后 HKCU 32 位快照有 plugins 父键，无该子键。两次从 m7clean 分别创建该子键，只加一个 REG_SZ。执行 tests/cycle.ps1，两次打开各等 14 秒，关闭等 15 秒，均有探针 5156、编辑保存和重开读回。原始结果见 reports/m8*，verify 使用原 M7 清单，注册表另查。

- m8dist 的 distributerEnableV3=false。19D980 默认字符串 true，19DA6F 区分大小写比较，1A0A4E 缓存，1A073D 控制 doLoadDistributer。未直接采到该函数执行，不能断言分发器已关闭。wps 79 条放行，池 389 → 532，plgindex 出现，DLL 变 BA28E2…，officespace 回来。拒绝部署。
- m8host 的 [forBiddenHost](../profiles/native.json)。19D510 读取该值，默认 ksomisc，按分号拆分并区分大小写查找 QCoreApplication::applicationName。1A568B 缓存结果，1A553C 控制初始化。使用配置中完整列表，保留默认宿主。wps 14 条放行，池与索引未发现，三份文件散列不变，未见驻留。与原版及 M7 不同，edit.csv、reboot.csv 未见 runner、Copilot 入口及 libcef。正常关机断网重启后读回且全树 verify 通过。只确认此窗口，不代表没有网络请求。
- 再点 Home 可显示，hostai.csv 此时已有 kstartpage、kcefwebview 和浏览器宿主。点击 Writer 的 WPS AI 出现空白功能区。原生开关确实有作用，但单用会破坏界面。native.json 仅为研究中间层，不单独部署。配置要求全新子键，绑定规则 SHA-256、原始状态和隔离备份，拒绝未知值，恢复只移除本规则创建的完整匹配键。最终结论以合并验收为准。

### 原版复核

从 original 独立派生断网 m8control，传入 [oem.ps1](../tests/oem.ps1)，在 Lab 下用 SysWOW64\WindowsPowerShell\v1.0\powershell.exe -NoProfile -File oem.ps1 读取。krt 散列锁定，13 个返回值与 m8read 全部一致，kpluginmgr 子键不存在，oem.ini 的 SHA-256 为 7F5E1F832ECBBAAFDAAB3025F67D4B631713304C3DA0BCE1AAC748E35F3BC766。未测试向 OEM 追加任何明文配置。原版复核盘正常关机。最终 trim.ps1 只允许通过 deep.json 引用 native.json。
