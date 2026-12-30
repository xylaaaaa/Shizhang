# 拾账 · Shizhang

一个用 SwiftUI 和 Swift Charts 编写的中文 iOS 记账原型。支持按日期和分类记录人民币收支、搜索备注、修改或删除账单，并按月查看结余和分类占比。

账单保存在 App 本地的 `Documents/shizhang-ledger.json` 中，金额以整数分存储。无需登录，未接入云同步。

## 运行

用 Xcode 打开 `Shizhang.xcodeproj`，选择 `MyApp` 和 iOS 17 或更高版本的 iPhone 模拟器，按 ⌘R。项目最初使用 Xcode 27.1 构建。

## 检查账本逻辑

在装有 Swift 工具链的 Mac 上，从仓库根目录运行 `./verify.sh`。检查使用临时目录，覆盖金额解析、月度汇总、分类统计、编辑、删除、重新加载和文件异常处理。
