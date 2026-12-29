# 独立后续任务

- 排查联网时的插件自动更新。用独立 prepared 差分盘和 tests/online.ps1 复现，定位插件池写入与 upkdcsdk 替换的发起方，验证原生按组件关闭的方法。按 reports/acceptance.md 复测 O02、O03 及恢复，保留签名、授权和安全检查。
- 补齐按场景归因的文件与注册表访问证据。用独立原版与精简差分盘分段采集首次启动、预览、打印、备份恢复和关闭的 WPR 跟踪，结合 scripts/access.ps1 与模块清单核对加载来源。

- 长时间稳定性与反复重启。用 task lab -- boot 新编号 original 创建单个独立差分盘，在客体应用规则，循环执行 tests/bench.ps1 和正常关机、同编号重启，统计内存增长、任务与文件漂移。
- 额外 Windows 版本兼容性。经授权更换实验系统后，独立运行 scripts/stage.ps1、tests/state.ps1 和 GUI 回归，分开报告基线差异。
- 深度性能分析。独立运行 tests/bench.ps1，配合客体 wpr -start GeneralProfile -filemode 与 wpr -stop bench.etl，分析 CPU、磁盘及加载延迟分布。
