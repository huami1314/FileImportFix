// FileImportFix: 自签名 App 里选择器选不了文件、分享文件导入没反应的通用补丁。
// 文档选择器一律走拷贝模式；别的 App 分享进来的文件先拿安全域授权拷进本 App 的 tmp，再把副本交给 App。

#import <UIKit/UIKit.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <objc/runtime.h>

#pragma clang diagnostic ignored "-Wdeprecated-declarations"

static const void *kCopiedURLKey = &kCopiedURLKey;

static NSURL *FIFCopyIntoSandbox(NSURL *url) {
    if (!url.isFileURL) return url;
    NSString *home = NSHomeDirectory().stringByResolvingSymlinksInPath;
    if ([url.path.stringByResolvingSymlinksInPath hasPrefix:home]) return url;

    BOOL accessed = [url startAccessingSecurityScopedResource];
    NSString *dir = [NSTemporaryDirectory() stringByAppendingPathComponent:
                     [@"FileImportFix" stringByAppendingPathComponent:NSUUID.UUID.UUIDString]];
    NSURL *dest = [NSURL fileURLWithPath:[dir stringByAppendingPathComponent:url.lastPathComponent]];
    __block NSURL *result = url;

    NSFileManager *fm = NSFileManager.defaultManager;
    [fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    [[NSFileCoordinator new] coordinateReadingItemAtURL:url options:NSFileCoordinatorReadingWithoutChanges
                                                  error:nil byAccessor:^(NSURL *readURL) {
        if ([fm copyItemAtURL:readURL toURL:dest error:nil]) result = dest;
    }];
    if (accessed) [url stopAccessingSecurityScopedResource];
    NSLog(@"[FileImportFix] %@ -> %@", url.path, result.path);
    return result;
}

// 场景式 App（含 SwiftUI 的 onOpenURL）从 UIOpenURLContext.URL 取地址
static NSURL *(*orig_contextURL)(id, SEL);
static NSURL *hook_contextURL(id self, SEL _cmd) {
    NSURL *copied = objc_getAssociatedObject(self, kCopiedURLKey);
    if (copied) return copied;
    copied = FIFCopyIntoSandbox(orig_contextURL(self, _cmd));
    if (copied) objc_setAssociatedObject(self, kCopiedURLKey, copied, OBJC_ASSOCIATION_RETAIN);
    return copied;
}

// 没有场景的老式 App 走 application:openURL:options:，等 delegate 设上再换它那个类的实现
static NSMutableDictionary<NSString *, NSValue *> *gOrigOpenURL;
static BOOL hook_openURL(id self, SEL _cmd, UIApplication *app, NSURL *url, NSDictionary *options) {
    Class cls = object_getClass(self);
    IMP orig = NULL;
    while (cls && !orig) {
        orig = [gOrigOpenURL[NSStringFromClass(cls)] pointerValue];
        cls = class_getSuperclass(cls);
    }
    return orig ? ((BOOL (*)(id, SEL, UIApplication *, NSURL *, NSDictionary *))orig)(self, _cmd, app, FIFCopyIntoSandbox(url), options) : NO;
}

static void (*orig_setDelegate)(id, SEL, id);
static void hook_setDelegate(id self, SEL _cmd, id delegate) {
    SEL sel = @selector(application:openURL:options:);
    Class cls = [delegate class];
    Method m = class_getInstanceMethod(cls, sel);
    if (m && method_getImplementation(m) != (IMP)hook_openURL) {
        // 方法可能继承自父类，先在本类加一份再替换，不动父类
        class_addMethod(cls, sel, method_getImplementation(m), method_getTypeEncoding(m));
        IMP orig = method_setImplementation(class_getInstanceMethod(cls, sel), (IMP)hook_openURL);
        gOrigOpenURL[NSStringFromClass(cls)] = [NSValue valueWithPointer:orig];
    }
    orig_setDelegate(self, _cmd, delegate);
}

// SwiftUI 的 fileImporter 底层也是这个初始化方法，asCopy 为 NO
static id (*orig_initOpening)(id, SEL, NSArray<UTType *> *, BOOL);
static id hook_initOpening(id self, SEL _cmd, NSArray<UTType *> *types, BOOL asCopy) {
    return orig_initOpening(self, _cmd, types, YES);
}

static id (*orig_initWithDocumentTypes)(id, SEL, NSArray<NSString *> *, UIDocumentPickerMode);
static id hook_initWithDocumentTypes(id self, SEL _cmd, NSArray<NSString *> *types, UIDocumentPickerMode mode) {
    if (mode == UIDocumentPickerModeOpen) mode = UIDocumentPickerModeImport;
    return orig_initWithDocumentTypes(self, _cmd, types, mode);
}

static void FIFHook(Class cls, SEL sel, IMP imp, IMP *orig) {
    Method m = class_getInstanceMethod(cls, sel);
    if (m) *orig = method_setImplementation(m, imp);
}

__attribute__((constructor)) static void FileImportFixInit(void) {
    // 全局装时只管第三方 App 进程
    NSString *bundleID = NSBundle.mainBundle.bundleIdentifier;
    if (!bundleID || [bundleID hasPrefix:@"com.apple."]) return;
    if (![NSBundle.mainBundle.bundlePath hasSuffix:@".app"]) return;

    gOrigOpenURL = [NSMutableDictionary new];
    FIFHook(UIOpenURLContext.class, @selector(URL), (IMP)hook_contextURL, (IMP *)&orig_contextURL);
    FIFHook(UIApplication.class, @selector(setDelegate:), (IMP)hook_setDelegate, (IMP *)&orig_setDelegate);
    FIFHook(UIDocumentPickerViewController.class, @selector(initForOpeningContentTypes:asCopy:),
           (IMP)hook_initOpening, (IMP *)&orig_initOpening);
    FIFHook(UIDocumentPickerViewController.class, @selector(initWithDocumentTypes:inMode:),
           (IMP)hook_initWithDocumentTypes, (IMP *)&orig_initWithDocumentTypes);
}
