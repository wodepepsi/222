# 基于 HarmonyOS 特性融合的计算机考研答题系统

## 项目简介
这是一个基于 HarmonyOS 的 `408` 选择题答题系统项目。项目已完成第一阶段本地答题主线，当前进入二阶段增强：重点从“演示型答题 App”升级为“完整 408 考研答题训练系统”。

当前已完成主线：
- 题库导入
- 昵称进入
- 单选答题
- 自动判分
- 结果详情
- 历史记录
- 本地排行榜
- 首页使用偏好设置
- HarmonyOS 服务卡片亮点展示

二阶段计划增强：
- 408 科目、年份、难度、知识点等字段展示
- 题目序号列表
- 提前交卷
- 组卷 / 训练模式
- 成绩分析复盘
- 电脑端后端与数据库
- App 从电脑端后端同步题库
- 更真实的 408 题库导入

当前主线目标是保证“本地可运行、可演示、可交付”，优先确保模拟器侧稳定，再进入真机验收阶段。

## 当前状态
当前已完成并验证：
- HarmonyOS 工程可正常打开
- `assembleHap` 编译通过
- 模拟器主线流程可运行
- 服务卡片可添加到桌面并可进行快捷跳转
- 首页悬浮导航支持左手 / 右手切换与隐藏 / 显示
- 代码与文档可整理为阶段性交付包

当前未正式完成验证：
- 真机正式签名安装
- 甲方 `Mate 60 Pro` 完整验收
- 华为账号一键登录
- 联网排行榜或跨设备同步

## 快速开始
### 1. 打开工程
使用 DevEco Studio 打开目录：
`F:\ai_work\cxpp2`

### 2. 启动模拟器
在 Device Manager 中启动可用手机模拟器。

### 3. 运行工程
选择 `entry` 模块对应的 Application 运行配置后直接运行。

### 4. 推荐验证流程
1. 首页输入昵称
2. 进入题库管理页
3. 使用系统示例题库、选择 JSON 文件或粘贴 JSON 导入题库
4. 返回首页开始答题
5. 提交后查看结果、作答记录、成绩排行榜
6. 回首页测试悬浮导航偏好
7. 回桌面测试服务卡片添加与跳转

## 题库导入方式
当前支持四种方式：
1. 从电脑端后端同步题库
2. 系统示例题库导入
3. 设备 JSON 文件导入
4. 粘贴 JSON 内容导入

说明：
- “从电脑端后端同步题库”用于体现后端与 SQLite 数据库能力
- “设备 JSON 文件导入”是正式入口
- “粘贴 JSON 内容导入”是当前最稳的兜底方式

## 后端同步
后端目录位于：
`F:\ai_work\cxpp2\backend`

启动后端：

```powershell
cd F:\ai_work\cxpp2\backend
nvm use 22
npm start
```

App 端进入“训练数据同步”页面，填写后端地址并点击“从后端同步题库”。真机访问电脑后端时，通常需要填写电脑局域网 IP，例如 `http://192.168.1.10:4080`。

## HarmonyOS 亮点
当前已落地的 HarmonyOS 展示点包括：
- 首页悬浮导航支持左手 / 右手切换
- 首页悬浮导航支持隐藏 / 显示
- 2x2 桌面服务卡片
  - 展示题库题量
  - 展示最近成绩
  - 快捷进入开始答题 / 作答记录等页面

说明：
- 服务卡片当前已验证“可添加、可显示、可跳转”
- 卡片数据的主动刷新策略未作为本轮主线验收重点

## 主要代码位置
- 首页：[entry/src/main/ets/pages/Index.ets](/F:/ai_work/cxpp2/entry/src/main/ets/pages/Index.ets)
- 题库管理页：[entry/src/main/ets/pages/Import.ets](/F:/ai_work/cxpp2/entry/src/main/ets/pages/Import.ets)
- 答题页：[entry/src/main/ets/pages/Quiz.ets](/F:/ai_work/cxpp2/entry/src/main/ets/pages/Quiz.ets)
- 结果页：[entry/src/main/ets/pages/Result.ets](/F:/ai_work/cxpp2/entry/src/main/ets/pages/Result.ets)
- 排行页：[entry/src/main/ets/pages/Ranking.ets](/F:/ai_work/cxpp2/entry/src/main/ets/pages/Ranking.ets)
- 历史页：[entry/src/main/ets/pages/History.ets](/F:/ai_work/cxpp2/entry/src/main/ets/pages/History.ets)
- 本地存储：[entry/src/main/ets/services/LocalDatabaseService.ets](/F:/ai_work/cxpp2/entry/src/main/ets/services/LocalDatabaseService.ets)
- 服务卡片入口：[entry/src/main/ets/entryformability/EntryFormAbility.ets](/F:/ai_work/cxpp2/entry/src/main/ets/entryformability/EntryFormAbility.ets)
- 服务卡片页面：[entry/src/main/ets/widget/pages/WidgetCard.ets](/F:/ai_work/cxpp2/entry/src/main/ets/widget/pages/WidgetCard.ets)

## 主要文档
- [二阶段功能增强计划.md](/F:/ai_work/cxpp2/docs/二阶段功能增强计划.md)
- [后端接口设计.md](/F:/ai_work/cxpp2/docs/后端接口设计.md)
- [后端运行与自测说明.md](/F:/ai_work/cxpp2/docs/后端运行与自测说明.md)
- [408题库字段说明.md](/F:/ai_work/cxpp2/docs/408题库字段说明.md)
- [文档整理说明.md](/F:/ai_work/cxpp2/docs/文档整理说明.md)
- [项目设计文档.md](/F:/ai_work/cxpp2/项目设计文档.md)
- [第一阶段实施清单.md](/F:/ai_work/cxpp2/第一阶段实施清单.md)
- [运行说明.md](/F:/ai_work/cxpp2/运行说明.md)
- [签名说明.md](/F:/ai_work/cxpp2/签名说明.md)
- [甲方真机签名前置教程.md](/F:/ai_work/cxpp2/甲方真机签名前置教程.md)
- [真机验收清单.md](/F:/ai_work/cxpp2/真机验收清单.md)
- [交付清单.md](/F:/ai_work/cxpp2/交付清单.md)
- [仓库目录说明.md](/F:/ai_work/cxpp2/仓库目录说明.md)
- [HarmonyOS服务卡片亮点方案.md](/F:/ai_work/cxpp2/HarmonyOS服务卡片亮点方案.md)
- [HarmonyOS服务卡片实现清单.md](/F:/ai_work/cxpp2/HarmonyOS服务卡片实现清单.md)
- [压缩题库扩展功能技术说明（答辩版）.md](/F:/ai_work/cxpp2/压缩题库扩展功能技术说明（答辩版）.md)
- [开题报告.md](/F:/ai_work/cxpp2/开题报告.md)

## 当前已知说明
- 当前剩余构建 warning 主要与签名配置有关，不影响模拟器编译与运行
- 当前正式包名建议为 `com.yantitong.quiz408`，真机正式验收前仍建议先确认 `bundleName` 与签名配置
- 当前本地还保留两个未入库过程附件：`报错.png`、`甲方真机型号与系统版本截图.jpg`

## 分支说明
当前正式交付主线分支：
- `main`
