# Baby in Arms

记录爸妈抱着宝宝哄睡的时间。手机放进裤子前兜，锁屏就行。

中文名暂定“在怀中”。

## 原则

- **记录辛苦，不鼓励加量。** 没有目标、圆环、连续天数和排行榜。
- **时长是主角。** 步数和深蹲是补充，热量放最后，并且都写“约”。
- **不吵醒宝宝。** 记录时全黑、无声、不震动。
- **数据只在手机里。** 不联网，没有账号。

## 运行

需要 Xcode 26 或更新版本，以及 iOS 26 或更新版本的 iPhone。

1. 打开 `BabyInArms.xcodeproj`。
2. 在 BabyInArms target 的 Signing & Capabilities 里选择你的 Team。
3. 选择你的 iPhone 并运行。模拟器没有运动传感器，只能看界面。

只测核心逻辑：`swift test --package-path BabyInArmsCore`

## 结构

| 位置 | 内容 |
|---|---|
| `BabyInArmsCore/` | 深蹲计数、时长、热量估算，以及测试。不依赖 iOS |
| `BabyInArms/` | iPhone app（SwiftUI） |
| `Config/` | 权限说明和 entitlements |
| `tools/` | 用 Python 回放传感器记录、调阈值 |

## 用真实数据调深蹲

1. 用 Debug 版本，在设置里打开“录制传感器数据”。
2. 记录一次，自己默数深蹲次数。
3. 在总结页导出 CSV，然后运行 `python3 tools/squat_detector.py 文件.csv`。

改阈值时，`SquatDetector.swift` 和 `squat_detector.py` 要一起改。CSV 已被 git 忽略，不要提交。

## 已知问题

- 深蹲阈值目前只用模拟信号验证过，没有真实记录。
- 慢速爬楼梯（约每分钟 60 步以下）会被算成深蹲。
- 1.8 秒以内的快速深蹲基本数不到。

## 上架前

- [ ] 真机确认：锁屏放兜里 30 分钟，深蹲仍在计数
- [ ] 用至少 10 段真实记录确定阈值
- [ ] 决定是否把记录写入“健康”，并确认这种后台用法能过审
- [ ] 在 App Store Connect 占用名字，正式查一次商标
- [ ] 隐私政策网页
- [x] 英文界面（设置里可切换：跟随系统 / 中文 / English）
- [ ] 磅（lb）
- [ ] Apple Developer Program

## 授权

暂未授予开源许可，保留所有权利。代码公开供阅读。
