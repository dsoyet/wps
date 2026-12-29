# 独立后续任务

- 复核 compact、minimal-local 和 minimal-local-v2 在其他原厂宿主及按需插件场景的覆盖范围。用独立差分盘对照已有插件池和首次联网触发的模块路径，不在未知状态上应用规则。对照 KPluginCDNSlave 域配置与真实插件下载，核对其它宿主的启动事件及开关回写，分别验收 O02 和 O03。
- 查找 kprometheus 外层标签条可用的原厂配置，追踪 M17 的产品分支是否存在可用的本地模式，处理 v2 的首页图标及 + New 网页入口，复测最后一份文档关闭、空工作区和所有原生本地新建入口。
- 补齐按场景归因的文件与注册表访问证据。用独立原版与精简差分盘分段采集首次启动、预览、打印、备份恢复和关闭的 WPR 跟踪，结合 scripts/access.ps1 与模块清单核对加载来源。

- 长时间稳定性与反复重启。用 task lab -- boot 新编号 clean 及 scripts/stage.ps1 -MinimalLocalV2 按 README 重现本地配置，循环执行 tests/bench.ps1 和正常关机、同编号重启，统计内存增长、任务与文件漂移。
- 额外 Windows 版本兼容性。经授权更换实验系统后，独立运行 scripts/stage.ps1、tests/state.ps1 和 GUI 回归，分开报告基线差异。
- 性能分析与优化。在原版、compact.json、minimal-local.json 和 minimal-local-v2.json 独立离线差分盘上运行 tests/bench.ps1，配合客体 wpr -start GeneralProfile -filemode 与 wpr -stop bench.etl，定位 CPU、磁盘和加载延迟瓶颈。逐项优化后复测文档、打印、启动延迟及工作集。
- 在独立差分盘覆盖 175% 缩放、双屏、GPU 加速和不同界面语言的回退资源，复测 CEF 图形组件、语言切换、输入法、公式编辑及本地拼写建议。未验证前使用 deep 对照。
- 在 minimal-local 和 v2 独立盘验证不同 Windows 默认 PDF、图片提供者及 Explorer 缓存状态下的拒绝与还原，检查剩余增值命令。
