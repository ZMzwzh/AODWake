# AODWake 5.0 —— iOS 16 风格锁屏 + iPad 风格 Dock + 微信 iPad 模式 + 流畅模式

面向 **iPhone 6 / iOS 12.5.7（rootful，arm64，Amethyst + Sileo）** 的 SpringBoard 插件套件（Theos 工程，GitHub Actions 云编译）。

> 5.0 在 4.3 基础上新增：底部 **iPad 风格大 Dock**、**仅微信可用的 iPad 模式**（默认关闭，风控风险已注明）、**流畅模式**开关（SpringBoard 动画 ×0.65 + 插件降频）。

## 一、功能清单

**锁屏（iOS 16 风格）**

- 多壁纸图库：长按锁屏 0.45 秒进入，＋新增（相册/`/var/mobile/Documents/AODWake/`，自动裁 750×1334 + 缩略图 + 景深前景）、删除、切换；无壁纸时也显示大时钟（背景透出系统壁纸）。
- 圆润粗体大时钟：按实测宽度铺满锁屏，默认 `system-rounded`（Arial Rounded MT Bold），20 种字体可选、可调大小/位置/压暗。
- 日期 + 农历：`4月1日周三 · 丙午年二月十四`（1900–2100 农历含闰月），三档显示。
- 小组件：电量 / 日历 / 天气（ipwho.is + open-meteo，30 分钟刷新，失败隐藏）。
- 动画：壁纸淡入 + 时钟 CrossDissolve；开屏黑幕淡出、时钟上滑放大、日期与小组件渐显；原生时钟即时隐藏，不再闪原时间。
- 景深（近似）：人脸椭圆羽化前景层盖在时钟上方。

**界面与性能（5.0 新增）**

- **iPad 风格大 Dock**：底部 Dock 背景换成更大的圆角毛玻璃 + 细描边（自动隐藏系统原背景，可开关）。受 iOS 12 iPhone 限制，Dock 仍是 4 个图标、主屏不旋转（iPhone 6 主屏不支持横屏，横屏时不会出现 Dock）。
- **微信 iPad 模式**：仅注入微信进程，把 `UIDevice.userInterfaceIdiom` 报成 Pad、`UITraitCollection` 的横/纵 SizeClass 报成 Regular，让微信尝试以 iPad 形态运行/登录。**默认关闭**；微信对非官方 iPad 登录有风控，**有封号风险**，建议只在小号上测试，开启后需重启微信。
- **流畅模式**：SpringBoard 内常规 `UIView` 动画时长 ×0.65、锁屏心跳 0.3s→0.6s、图库刷新 1s→2s、天气刷新 30→120 分钟；可随时关闭。
- 锁屏内「设置」：全部开关、App Store 伪装/修复/登录修复、环境自检、重启设置 App、注销 SpringBoard。

**App Store 修复**

- 版本伪装只注入 `com.apple.AppStore`、`appstored`、`itunesstored`、`storeassetd`（附爱思候选 bundle id），默认 18.0，可选 16.7/17.5，不改真实系统。
- 一键修复：清缓存 + 重启商店服务；**登录修复模式**：先关伪装再修复（伪装开启时登录可能卡在密码后无响应）。
- 爱思极速版要求 iOS 14+ 且走自己的安装校验，仍可能提示“系统不支持”；需要的话把爱思的 `CFBundleIdentifier` 发我加进注入列表。

**图标主题**

- 24 个主流第三方 App 使用 **App Store 官方图标**（iTunes Lookup 512px → 180×180），不再自绘；系统 App 保持原图标（Apple 未公开 iOS 27 系统图标 PNG，官方只提供需 Mac 的 Sketch 模板）。
- 需要 SnowBoard / Anemone：设置 → SnowBoard → 主题勾选 **AODWake iOS27 Icons** → Apply → 注销。

## 二、设置入口

设置 App 需要可用的 PreferenceLoader（随包提供 `preferenceloader_3.0.3_iphoneos-arm.deb`，装完**必须注销**）。

装完仍没有：锁屏长按 → 图库左上「设置」→「环境检查」看 `PreferenceLoader（设置入口依赖）` 是否 ✓；✗ 表示没装进 `/Library/MobileSubstrate/DynamicLibraries/PreferenceLoader.dylib`。点「重启设置 App」刷新；锁屏内「设置」功能与设置 App 完全一致。

## 三、使用与注意

1. 安装 deb（postinst 自动注销）。
2. 长按锁屏 → 图库；「自定锁屏」调字体/颜色/大小/位置/日期/小组件/景深。
3. 图库左上「设置」：打开 iPad Dock / 微信 iPad 模式 / 流畅模式 / App Store 修复。
4. **微信 iPad 模式风险**：微信会检测非官方 iPad 登录环境，可能限制或封号；请只在小号测试，出现异常立即关闭并重启微信。
5. **横屏**：iPhone 6 主屏不支持横屏（iOS 12 仅 Plus 机型支持），因此 Dock 横屏/侧边形态在本机不会出现；锁屏也不旋转。

## 四、目录结构

```
AODWake/
├── .github/workflows/build.yml
├── Makefile                         # AODWake + AODWakeStoreFix + AODWakeWeChatPad + AODWakePrefs
├── control                          # com.qwenwork.aodwake 5.0.0
├── Tweak.x                          # 锁屏 Hook + 流畅模式（UIView 动画 ×0.65）
├── AWDockStyle.x                    # iPad 风格大 Dock（SBDockView）
├── AWStoreFix.x / AODWakeStoreFix.plist     # App Store 版本伪装
├── AWWeChatPad.x / AODWakeWeChatPad.plist   # 微信 iPad 模式
├── AWPrefs.h / .m                   # 偏好/字体/农历/电池/进程与 App Store 修复
├── AWTheme.h / .m                   # 主题（styleVersion 3，默认圆润粗体）
├── AWImageUtil.h / .m               # 解码缓存、裁切、人脸检测、景深
├── AWWallpaperStore.h / .m          # 多壁纸存储 + 旧 WallX 迁移
├── AWWeather.h / .m                 # 天气小组件
├── AWLockContentView.h / .m         # 壁纸/时钟/日期/小组件/景深/开屏动画
├── AWLockScreenPresenter.h / .m     # 挂载、0.3s 心跳、即时扫描、长按、开屏动画
├── AWGalleryViewController.h / .m   # 图库（含设置入口）
├── AWEditorSheetView.h / .m         # 自定锁屏
├── AWSettingsSheetView.h / .m       # 设置（含环境自检 / 登录修复 / 新开关）
├── AWPhotoPickerController.h / .m   # 相册选择器
├── AODWakePrefs.m / AODWakePrefs/   # 设置 App 入口
├── AODWake.plist                    # 主插件过滤：仅 SpringBoard
├── layout/
│   ├── DEBIAN/postinst
│   ├── Library/PreferenceLoader/Preferences/AODWake.plist
│   └── Library/Themes/AODWake iOS27 Icons.theme/IconBundles/*.png（24）
└── README.md
```

## 五、编译与安装

- 仓库：https://github.com/ZMzwzh/AODWake （`main`）。推送或 Actions `Run workflow`：Theos → `brew install make xz ldid` → `chmod 755 layout/DEBIAN/postinst` → `gmake clean package FINALPACKAGE=1` → 产物 `AODWake-deb`。
- 安装：Filza 点开 deb → Install；依赖只有 `mobilesubstrate`。

## 六、已知限制

- 未上真机验证（编译/打包/解包校验）；锁屏层级差异时先调「时钟位置」或关总开关。
- iPhone 6 主屏不支持横屏，Dock 横屏形态不可见；Dock 图标数量仍为 4。
- 微信 iPad 模式属于系统层伪装，不绕过微信风控，封号风险自负。
- 景深为近似；通知保持 iOS 12 原生位置；图标仅覆盖 24 个第三方 App。