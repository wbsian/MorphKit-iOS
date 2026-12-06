# MorphKit-iOS

适用于 **iOS 15–16 Rootless 越狱（Dopamine / palera1n + ElleKit）** 的应用级设备身份与系统参数伪装插件（当前版本 **v1.3.4**），由 **sian** 维护。

## 特性

- **单应用独立配置**：按 `Bundle ID` 为每个 App 单独绑定不同机型模板或自定义字段，未启用应用零 Hook
- **全链路一致性伪装**：同步覆盖 `UIDevice`、`NSProcessInfo`（含物理内存与 CPU 核心数）、`UIScreen`、`NSLocale`（含 `preferredLanguages` 与 `CFLocaleCopyCurrent`）、`NSTimeZone`（含 `defaultTimeZone`）、`CTCarrier` 运营商、`uname`、`sysctl`（MIB 整数接口）、`sysctlbyname` 与 `MGCopyAnswer`
- **防闪退安全 Hook**：
  - 自动解析 `MGCopyAnswer` 短跳板并安全 Hook 内部函数，且对所有内联 Hook 执行 ARM64 指令长度校验，避免触发 ElleKit `brk #1` 异常 Hook 与 KSCrash / Sentry / Bugly 等崩溃收集组件冲突
  - `NSProcessInfo.operatingSystemVersion` 与 `kern.osproductversion` 自动防越界抬高，避免在 iOS 15–16 设备上破坏 `@available` / `#available` 判定引发启动闪退
  - 底层 C Hook 全程零 Objective-C 调用；按需预加载 `AdSupport` / `CoreTelephony` 框架确保延迟加载场景下 IDFA 与运营商伪装稳定生效
- **双标识隐私伪装**：基于 `SHA-256` 派生稳定的 RFC 4122 UUIDv4，支持按应用独立伪装并一键随机刷新 `IDFV` 与 `IDFA`
- **恢复 App 首次启动状态**：在应用详情页选择「恢复首次启动状态」。MorphKit 会尝试关闭目标 App，清除并复查独立容器中的文件、缓存和偏好。操作保留 App 安装和 MorphKit 配置，完成后可直接打开 App。钥匙串、共享容器和云端数据仍可能恢复登录状态
- **多模板与全量备份**：内置 10 套常用苹果机型模板，支持在应用详情页「另存为新模板」（自动清理旧覆盖项以继承后续模板编辑）、模板 JSON 导入导出以及整份配置的剪贴板一键备份/恢复
- **原生设置页**：通过 PreferenceLoader 在 iOS「设置 → MorphKit」内配置。界面沿用 MorphKit WebUI 的钴蓝配色与「状态 / 应用 / 模板 / 设置」导航，应用列表支持状态筛选、搜索与下拉刷新，无需安装 AppList / AltList
- **GitHub Actions 云端自动编译**：推送代码即可通过 macOS Runner + Theos 自动产出 Rootless `.deb`

## 安装与使用

1. 在 [Packages](https://github.com/users/wbsian/packages?repo_name=MorphKit-iOS) 页面下载最新的 `com.sian.morphkit_*_iphoneos-arm64.deb` 安装包。
2. 在手机 **Sileo / Zebra** 中安装该 `.deb`（需已安装 `PreferenceLoader`）并注销（Respring）。
3. 打开 iOS **设置 → MorphKit → 应用**，选择目标应用（新装/卸载应用可下拉刷新列表）。进入「手动配置」可直接编辑机型、系统版本等参数，也可以绑定机型模板。
4. 划掉并重新打开目标 App 即可生效（如目标 App 带越狱检测，建议在 Choicy 中对该 App 仅放行 `MorphKit`）。

在底部「模板」页或应用的「绑定机型模板」页点「新建自定义模板」，可以从已有模板填充参数，再调整设备、硬件、地区、时区和运营商设置。模板名称和机型标识必填。保存后，在绑定列表的「自定义模板」中选择它。在底部「模板」页点现有自定义模板可原地编辑，已绑定的 App 会在下次启动时使用更新后的模板。点内置模板可以用它新建一份自定义模板。

## 近期更新

- **v1.3.4**：按需预加载 `AdSupport` / `CoreTelephony` 框架；补全 `+[NSTimeZone defaultTimeZone]` Hook；`CFLocaleCopyCurrent` 改为纯 `CFRetain`；清理 JSON 备份顶层 `null`；应用列表支持下拉刷新
- **v1.3.3**：自动解析并 Hook `MGCopyAnswer_internal`，并为所有 `MSHookFunction` 增加 ARM64 短函数安全校验，修复美团等集成 KSCrash 的 App 在 ElleKit 下触发 `brk #1` 启动闪退的问题
- **v1.3.2**：保护运行时 `@available` 版本判定不高于真实系统版本；底层 C Hook 改为静态纯 C 缓冲；IDFV/IDFA 改用 `SHA-256` 派生；修复「另存为新模板」覆盖遮蔽、开关动画重绘与 iPad Popover 锚点问题

## 许可

以 **GPL-3.0-or-later** 开源发布，Copyright (c) 2026 sian。
