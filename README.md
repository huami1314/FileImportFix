# FileImportFix

修复自签名 App 里文件选择器点了文件没反应、选不进去的问题。

## 原理

自签名安装的 App 中，SwiftUI 的 `fileImporter` 点击文件没有反应。改用 UIKit 的 `UIDocumentPickerViewController(forOpeningContentTypes:asCopy:)`，`asCopy` 传 `true`，即可正常选择。

分享导入同样会失效。App 侧有两种解决方式：关闭 `LSSupportsOpeningDocumentsInPlace`，或在运行时获取 App Group 实现 Share Extension。

插件的处理：

- hook `UIDocumentPickerViewController` 的初始化方法，`asCopy` 统一改为 `true`（旧接口的 Open 模式改为 Import）。`fileImporter` 底层同样调用它，因此 App 无需修改代码。
- 外部传入的文件不在 App 沙盒内时，先复制到 `tmp/FileImportFix/`，再将副本交给 App，`onOpenURL` 和 `application:openURL:options:` 均已覆盖。

`LSSupportsOpeningDocumentsInPlace` 在安装时由系统登记，插件无法修改。遇到收不到分享的 App，需要在签名时修改其 Info.plist。

## 使用

用签名工具把 `FileImportFix.dylib` 注入目标 App。dylib 不依赖 Substrate。

排查时在 Console 里过滤 `[FileImportFix]`，每次拷贝都有一条日志。

## 编译

需要 [Theos](https://theos.dev)。

```sh
make FINALPACKAGE=1
```

产物在 `.theos/obj/FileImportFix.dylib`。

## 协议

MIT
