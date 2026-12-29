# 独立后续任务

- 复核 deep 在其他原厂宿主及按需插件场景的覆盖范围。用独立差分盘对照已有插件池和首次联网触发的模块路径，不在未知状态上应用规则。定位剩余数据事件请求的原生设置及后台调用者，分别验收 O02 和 O03。
- 研究 kstartpage 的原厂在线页面注册与离线回退，重点复核首页 WPS AI 加载及新建页模板网络提示。保留本地 Recent、Blank、账户及正常隐私流程。
- 补齐按场景归因的文件与注册表访问证据。用独立原版与精简差分盘分段采集首次启动、预览、打印、备份恢复和关闭的 WPR 跟踪，结合 scripts/access.ps1 与模块清单核对加载来源。

- 长时间稳定性与反复重启。用 task lab -- boot 新编号 clean 及 scripts/stage.ps1 -Deep 按 README 重现本地配置，循环执行 tests/bench.ps1 和正常关机、同编号重启，统计内存增长、任务与文件漂移。
- 额外 Windows 版本兼容性。经授权更换实验系统后，独立运行 scripts/stage.ps1、tests/state.ps1 和 GUI 回归，分开报告基线差异。
- 性能分析与优化。在原版和 deep.json 独立离线差分盘上运行 tests/bench.ps1，配合客体 wpr -start GeneralProfile -filemode 与 wpr -stop bench.etl，定位 CPU、磁盘和加载延迟瓶颈。逐项优化后复测文档、打印、启动延迟及工作集。
