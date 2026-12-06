# MorphKit-iOS

适用于 **iOS 15–16 Rootless 越狱（Dopamine / palera1n + ElleKit）** 的单应用级设备身份与系统参数伪装插件，由 **sian** 维护。

[![Release](https://img.shields.io/github/v/release/wbsian/MorphKit-iOS?logo=github&label=Release)](https://github.com/wbsian/MorphKit-iOS/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/wbsian/MorphKit-iOS/total?logo=github&color=2b5ea7&label=Downloads)](https://github.com/wbsian/MorphKit-iOS/releases)
[![Platform](https://img.shields.io/badge/iOS-15%E2%80%9316%20Rootless-2b5ea7?logo=apple)](https://github.com/wbsian/MorphKit-iOS/releases)
[![Build](https://img.shields.io/github/actions/workflow/status/wbsian/MorphKit-iOS/build.yml?branch=main&logo=githubactions&label=Build)](https://github.com/wbsian/MorphKit-iOS/actions/workflows/build.yml)
[![License](https://img.shields.io/github/license/wbsian/MorphKit-iOS?color=green)](LICENSE)

> 同系列 Android 版本：[**MorphKit**](https://github.com/wbsian/MorphKit)（基于 Zygisk / Rust / COW 引擎与 Material 3 WebUI）

## 特性

- **单应用精准隔离**：按 `Bundle ID` 独立绑定机型模板或覆写字段；未启用的应用在构造函数阶段直接退出，实现**零 Hook 驻留**
- **全链路一致性伪装**：同步覆写 Objective-C、CoreFoundation、POSIX `uname`/`sysctl` 与 MobileGestalt (`MGCopyAnswer`) 多个层级
- **ElleKit / KSCrash 防闪退保护**：
  - 自动解析 `MGCopyAnswer` 8 字节短跳板并直接 Hook 内部长函数 `_MGCopyAnswer_internal`，同时对所有 `MSHookFunction` 目标做 ARM64 指令长度安全校验，避免触发 ElleKit `brk #1` 异常 Hook 与 KSCrash / Bugly / Sentry 等崩溃收集组件冲突
  - 自动保护 `NSProcessInfo.operatingSystemVersion` 与 `kern.osproductversion` 不高于宿主机真实系统版本，防止在 iOS 15–16 上触发 `@available(iOS 17/18, *)` 引发启动闪退
  - 底层 C Hook 全程零 Objective-C 调用；按需预加载 `AdSupport` / `CoreTelephony` 框架确保延迟加载场景下伪装依然生效
- **双标识隐私伪装**：基于 `SHA-256` 派生稳定的 RFC 4122 UUIDv4，支持按应用独立伪装并一键随机刷新 `IDFV` 与 `IDFA`
- **多模板与全量备份**：内置 10 套常用苹果机型模板（iPhone 11 – iPhone 16 Pro Max、iPad Pro M4），支持创建/原地编辑自定义模板、应用详情页「另存为新模板」、模板 JSON 导入导出以及整份配置的一键剪贴板备份/恢复
- **恢复 App 首次启动状态**：支持安全关闭目标应用并清空其独立数据容器内的文件、缓存和偏好，保留应用安装与 MorphKit 配置
- **原生设置界面**：通过 PreferenceLoader 集成到 iOS「设置 → MorphKit」，内置「状态 / 应用 / 模板 / 设置」4 Tab 界面与浅/深色钴蓝主题，应用列表支持状态筛选、搜索与下拉刷新，**无需安装 AppList / AltList**

## 伪装覆盖范围

| 层级 | 拦截接口 | 覆盖参数 |
| :--- | :--- | :--- |
| **UIKit / Foundation** | `UIDevice` | `model`、`localizedModel`、`systemVersion`、`name`、`identifierForVendor` (IDFV) |
| **系统进程信息** | `NSProcessInfo` | `operatingSystemVersionString`、`operatingSystemVersion`（防越界）、`physicalMemory`、`processorCount`、`activeProcessorCount` |
| **屏幕与广告** | `UIScreen`、`ASIdentifierManager` | `scale`、`nativeScale`、`advertisingIdentifier` (IDFA) |
| **地区与时区** | `NSLocale`、`CFLocaleCopyCurrent`、`NSTimeZone` | `currentLocale`、`autoupdatingCurrentLocale`、`preferredLanguages`、`localTimeZone`、`systemTimeZone`、`defaultTimeZone` |
| **运营商** | `CTCarrier` | `carrierName`、`mobileCountryCode`、`mobileNetworkCode`、`isoCountryCode`（内置移动/联通/电信/AT&T 预设） |
| **底层 C / 内核接口** | `uname`、`sysctl`、`sysctlbyname` | `hw.machine`、`hw.model`、`hw.targettype`、`hw.memsize`、`hw.memsize_usable`、`hw.ncpu`、`hw.activecpu`、`hw.physicalcpu`、`hw.logicalcpu`、`kern.osversion`、`kern.osproductversion`（防越界） |
| **MobileGestalt** | `MGCopyAnswer` / `_MGCopyAnswer_internal` | `ProductType`、`HardwareModel`、`ProductName`、`ProductVersion`、`BuildVersion`、`DeviceName`、`UserAssignedDeviceName`、`MarketingProductName` |

## 安装与使用

### 1. 下载与安装

1. 前往本仓库 [**Releases**](https://github.com/wbsian/MorphKit-iOS/releases/latest) 页面下载最新的 `com.sian.morphkit_*_iphoneos-arm64.deb` 安装包（开发中的构建产物也可在 [Actions](https://github.com/wbsian/MorphKit-iOS/actions/workflows/build.yml) 获取）。
2. 在手机 **Sileo / Zebra** 中安装该 `.deb`（需已安装 `PreferenceLoader`）并注销（Respring）。
3. 打开 iOS **设置 → MorphKit** 开始配置。

### 2. 配置目标应用

1. 切换到 **应用** 标签页，通过搜索框或顶部状态筛选找到目标 App（安装或卸载新应用后可下拉刷新列表）。
2. 点进应用详情页，打开「为该应用启用伪装」，选择「绑定机型模板」或进入「手动配置」单独修改机型、系统版本、内存、CPU 核心数、屏幕缩放比、地区、时区、运营商及 IDFV/IDFA。
3. 划掉后台并重新打开目标 App 即可生效（无需注销或重启设备）。
4. 如目标 App 带有越狱检测，建议在 **Choicy** 中对该 App 开启自定义注入配置并仅放行 `MorphKit`。

### 3. 模板管理与备份

- 在底部 **模板** 页或应用的「绑定机型模板」页点击「新建自定义模板」，可先从已有模板一键填充参数，再微调设备、硬件、地区、时区和运营商（模板名称和机型标识为必填）。
- 在 **模板** 页点击已有自定义模板可原地编辑，已绑定的 App 下次启动即生效；点击内置模板会以其为基础新建自定义模板；左滑自定义模板可删除（如仍被应用使用，会提示选择替换模板）。
- 在应用详情页点击「将当前配置另存为新模板」，会自动合并当前覆写参数生成新模板并绑定该 App。
- 配置文件存储在 Rootless 路径 `ROOT_PATH(/var/mobile/Library/Preferences/com.sian.morphkit.plist)`，支持在 **设置** 页一键备份/恢复全量 JSON 配置。

### 4. 恢复 App 首次启动状态

在应用详情页底部点击「恢复首次启动状态」：
- MorphKit 会尝试终止目标 App，并清空其独立数据容器中的文件、缓存和偏好设置，保留系统容器元数据与标准目录结构，完成后支持一键重新打开 App。
- 该操作不会卸载 App，也不会清除 MorphKit 对该 App 的伪装配置；但钥匙串（Keychain）、App Group 共享容器或云端同步数据仍可能恢复登录状态。

## 常见问题

- **为什么在 iOS 15/16 设备上绑定 iOS 18 模板不会导致 `@available` 崩溃？**
  MorphKit 在注入初始化时会记录设备真实系统版本，`NSProcessInfo.operatingSystemVersion` 与 `sysctlbyname("kern.osproductversion")` 不会向上超过真实系统版本，从而避免触发高版本独有 API；若个别老旧 App 直接解析 `UIDevice.systemVersion` 做逻辑分支，可在该 App 的「手动配置」中把系统版本填为当前真实系统版本。
- **为什么修改配置后没有立刻变化？**
  配置在目标 App 启动时读取并缓存，修改配置后需从多任务界面彻底划掉目标 App 再重新打开。

## 近期更新

- **v1.3.4**：按需预加载 `AdSupport` / `CoreTelephony` 框架；补全 `+[NSTimeZone defaultTimeZone]` Hook；`CFLocaleCopyCurrent` 改为纯 `CFRetain`；清理 JSON 备份顶层 `null`；应用列表支持下拉刷新
- **v1.3.3**：自动解析并 Hook `_MGCopyAnswer_internal`，并为所有 `MSHookFunction` 增加 ARM64 短函数安全校验，修复美团等集成 KSCrash 的 App 在 ElleKit 下触发 `brk #1` 启动闪退的问题
- **v1.3.2**：保护运行时 `@available` 版本判定不高于真实系统版本；底层 C Hook 改为静态纯 C 缓冲；IDFV/IDFA 改用 `SHA-256` 派生；修复「另存为新模板」覆盖遮蔽、开关动画重绘与 iPad Popover 锚点问题

## 许可

本项目以 **GPL-3.0-or-later** 开源发布，Copyright (c) 2026 sian。完整条款见 [LICENSE](LICENSE)。
