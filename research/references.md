# 历史案例与国际版映射

2026-12-30 仅查公开文字，未下载第三方包，未复用第三方代码、注册或授权处理。下列访问等级区分可直接阅读的正文、检索结果中的公开摘录和仅有 SPEC 线索的项目。版本名沿用原作者命名。

| 资料与可见范围 | 可核查线索 | 12.2.0.23196 对照 |
| --- | --- | --- |
| C2Y [2019 个人版 11.1.0.15319](https://bbs.wuyou.net/forum.php?mod=viewthread&tid=427633)，直接访问失败，[检索摘录](https://bbs.wuyou.net/forum.php?extra=page%3D9%26filter%3Dreply%26orderby%3Dviews&mobile=no&mod=viewthread&page=1&tid=427633) | 保留三编辑器，去掉网络和独立 PDF。作者提到 plgindex 写权限关联视频、流程图等在线下载，并有表格打印选项崩溃修复记录。 | 同名 HKCU 索引确实存在，联网实测指向版本化 plgx，见 [M5](m5.md)。未更改 ACL，未推断用户操作触发的下载与启动更新完全相同。保留本地 PDF 导出和打印。 |
| C2Y [2024 个人版 12.1.0.17158](https://bbs.wuyou.net/forum.php?mod=viewthread&tid=437470)，[第 18 页检索摘录](https://bbs.wuyou.net/forum.php?mod=viewthread&page=18&tid=437470) | 讨论涉及 plgindex.ini 和按架构、版本、宿主分层的 plugin.plg，回复提及的是 16729，不能当成 17158 的确定规则。 | 23196 上观察到 win-i386 下按宿主生成的清单。未仿制只读或空索引，配置与安全验证不动。 |
| C2Y [2023 专业版 12.8.2.21177](https://bbs.wuyou.net/forum.php?mod=viewthread&tid=429396)，检索摘录 | 维护记录区分三件套、PDF 和历史无 CEF 变体，提到 11813 及页面预览修复。无法确认 21177 的具体初始化方法。 | 23196 首启整组移除曾报错。本轮区分 Home 消费者、文档直接入口和区域资源，见 [M6](m6.md)。 |
| mefcl [2019/2023 二次整理](https://www.mefcl.com/wps-office-2019-gr.html)，原页要求验证码，[检索摘录](https://www.mefcl.com/wps-office-2019-gr.html/comment-page-6) | 基于 C2Y 的无 CEF 方案，提到 VBA、Access 引擎及补回 COM 和预览的维护记录，不算独立佐证。 | 不引入外挂包，保留现有 COM 和运行库，逐组试验。 |
| kkocdko [2016 个人版 10.1.0.7698 作者原文](https://kkocdko.site/post/201910051129) 可读，[论坛](https://wuyou.net/forum.php?extra=&mod=viewthread&tid=421714) 未能直接访问 | 提及 VC2010 和媒体解码器，并记录表格插入、图表编辑、字号、分页及清单缺失导致的缩放问题。 | 不套用旧运行库结论或体积目标。保留版本、清单和共享排版模块，回归检查表格、格式、公式、分页与 PDF 页面。图表编辑和多 DPI 未单测。 |

旧版入口是否能迁移、分发包具体删项均未确认。各项实测以本项目客体为准，最终部署和回归见 [M7](../reports/m7.md)。

## 第三轮资料复核（2026-12-30）

链接及原始候选见 [SPEC §13.2](../SPEC.md#132-新发现的参考资料与配置线索m8-开始前必读)，映射见 [M8](oem.md)。只读公开网页，未取第三方包、附件、许可信息或代码。

- c2y 的 [11.1.0.15319](https://bbs.wuyou.net/forum.php?extra=page%3D9%26filter%3Dreply%26orderby%3Dviews&mobile=no&mod=viewthread&page=1&tid=427633) 第一页可读部分，2021-11-02 发帖，2024-06-17 编辑。三编辑器及索引权限影响按需功能的提示与 M5 对照。内网取值部分沿用规范摘要。政府版 11.8.6.9023 和 2023 专业版 21555 讨论本次未能直接复核，作者、配置与无 CEF 线索据规范，原帖日期未核实。
- mefcl 11.8.2.8053 评论和 2019/2023 说明遇验证或无法读取，日期未知。support 候选来自规范摘录。
- [kkocdko 2016 精简记录](https://kkocdko.site/post/201910051129)（链接日期 2019-10-05）正文可读。旧版压缩尺寸与回归修复记录仅作历史对照。[gndown 二手条目](https://www.gndown.com/6748.html)（2025-08-15，个人署名未核）网页可读，21555 v8 的 196.7 MB 是软件包口径。
