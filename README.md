# FileImportFix

修复自签名 App 里的两个文件问题：

- 文件选择器点了文件没反应，选不进去
- 从别的 App 分享或「用 xx 打开」进来的文件，导入没反应

越狱装 deb 全局生效，免越狱把 dylib 注入进需要的 App 就行。

## 原理

自签名之后，SwiftUI 的 `fileImporter` 给的是指向原文件的安全作用域 URL，App 拿不到授权，选了等于没选。换成 UIKit 的 `UIDocumentPickerViewController` 并且 `asCopy: true`，系统先把文件拷进 App 自己的沙盒再交出来，就不依赖授权了。

分享进来的文件同理：App 开了 `LSSupportsOpeningDocumentsInPlace`，系统直接给别的 App 容器里的原路径，自签名下读不到。开发者自己能做的是关掉这个键，或者在 runtime 取 App Group 做 Share Extension。

这个插件在 runtime 做了等价的事：

- `UIDocumentPickerViewController` 的 `initForOpeningContentTypes:asCopy:` 一律改成 `asCopy: YES`，`initWithDocumentTypes:inMode:` 的 Open 模式改成 Import。`fileImporter` 底层用的也是它，所以没改代码的 App 同样生效。
- 分享进来的文件 URL 如果不在本 App 沙盒里，先拿授权拷到 `tmp/FileImportFix/` 下，再把副本交给 App。场景式 App（包括 SwiftUI 的 `onOpenURL`）走 `UIOpenURLContext.URL`，老式 App 走 `application:openURL:options:`，两条都处理了。

`LSSupportsOpeningDocumentsInPlace` 是装包时由系统登记的，插件改不了。如果某个 App 因为这个键压根收不到分享，只能在签名时改它的 Info.plist。

## 安装

越狱（rootless）：装 Release 里的 deb。只对第三方 App 生效，`com.apple.*` 会跳过。

免越狱：用签名工具把 `FileImportFix.dylib` 注入目标 App。dylib 不依赖 Substrate。

排查时在 Console 里过滤 `[FileImportFix]`，每次拷贝都有一条日志。

## 编译

需要 [Theos](https://theos.dev)。

```sh
make package FINALPACKAGE=1
```

deb 在 `packages/`，dylib 在 `.theos/obj/FileImportFix.dylib`。

## 协议

MIT
