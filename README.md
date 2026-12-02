# FileImportFix

修复自签名 App 里文件选择器点了文件没反应、选不进去的问题。

## 原理

自签名环境下，SwiftUI 的 `fileImporter` 选文件怎么点都没反应，换成 UIKit 的 `UIDocumentPickerViewController`，`asCopy` 设为 `true` 就好了。

分享文件导入没反应也是自签名的问题，App 自己能改的有两种：关掉 `LSSupportsOpeningDocumentsInPlace`，或者 runtime 取 App Group 做 Share Extension。

插件做的事：

- 所有 `UIDocumentPickerViewController` 强制 `asCopy: YES`，老接口的 Open 模式改成 Import。`fileImporter` 底层也是它，所以 App 不用改代码。
- 分享进来的文件不在 App 沙盒里时，先拷到 `tmp/FileImportFix/`，再把副本给 App。`onOpenURL` 和 `application:openURL:options:` 都管。

`LSSupportsOpeningDocumentsInPlace` 是装包时登记的，插件改不了，碰到收不到分享的 App 还是得签名时改 Info.plist。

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
