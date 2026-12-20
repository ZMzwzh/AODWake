# AODWake 5.11 —— 仅锁屏显示时钟（事件驱动即时隐藏）+ 热门 App 优化 + 图标引擎（87 图标）

面向 **iPhone 6 / iOS 12.5.7（rootful，arm64，Amethyst + Sileo）** 的 SpringBoard 插件套件（Theos 工程，GitHub Actions 云编译）。

> **5.11 变更**
> - **除锁屏外任何地方都不显示时钟**：hook `SBLockScreenViewController(Base) -viewWillDisappear:/viewWillAppear:`，解锁动画一开始立即隐藏并置 `_suppressed`，直到锁屏再次出现（`viewWillAppear` / 状态轮询 0→1）才解除；`isLocked == NO` 时一律不显示。
> - **进入桌面极速消失**：淡出时长 0.06s，随后 `aw_hideRestoreNative` 立即复位隐藏。
> - **图标更圆**：遮罩圆角系数 0.275 → 0.33。
>
> **5.10 变更**
> - **解锁瞬间淡出（0.12s）**：20Hz 轮询 `SBLockScreenManager isLocked`，锁定→未锁定即触发淡化并隐藏，进入桌面时已完全透明不遮挡；`aw_tick` 中 `isLocked == NO` 一律视为不在锁屏。
> - **出现即刻淡入**：未锁定→锁定（锁屏拉下/点亮）立刻挂载内容并以 0.30s 透明度 0→1 渐变出现，配合开屏动画。
> - **图标圆角加大**：`AWIcons.x` 遮罩系数 0.2237 → 0.275，桌面图标更圆。
>
> **5.9 变更**
> - **移除顶部「刘海/灵动岛」锁标动画**：删除 `AWLockGlyphView` 胶囊锁标全部代码。
> - **时钟固定显示、解锁立即消失**：去掉 CADisplayLink 逐帧跟随平移；时钟固定在锁屏原位，只随锁屏整体淡出；解锁/离开锁屏时立即隐藏自定义层并复位 transform/alpha，不残留、不遮挡桌面。
> - **按名称替换图标**：从 `C:\Users\ZM\Desktop\新建文件夹` 的 34 张 PNG 按应用名映射到 iOS bundle id 并裁成 180×180 覆盖：Safari、信息、邮件、电话/拨号、通讯录、日历、时钟、计算器、设置、相机、相册、地图、天气、健康、钱包、音乐、电视、播客、图书、家庭、指南针、便签→备忘录、文件管理→文件、查找iPhone、watch→Watch、FaceTime通话、iTunes Store、App Store、Filza，以及微信、QQ、抖音、哔哩哔哩、汽水音乐；图标总数 87 个（另保留 App Store 官方图标 53 个）。
>
> **5.8 变更**
> - **时钟逐帧跟随滑动**：`CADisplayLink` 60fps 读取系统日期视图相对父容器的位置偏移与有效透明度，同步平移/淡出 `AWLockContentView`；解锁/关闭锁屏时不再瞬间消失——先播 0.36s 解锁动画（锁梁打开 + 胶囊拉长 + 整体放大淡出）再隐藏。
> - **顶部“刘海/灵动岛”锁标**：`AWLockContentView` 新增矢量锁图标 + 黑色胶囊：锁屏出现时胶囊由短变长（scaleX 0.28→1 spring）+ 锁图标弹入；解锁时锁梁打开、胶囊横向拉长 1.42 倍并淡出；再次锁屏恢复闭合。
> - **热门 App 优化**：新增 `AODWakeAppBoost.dylib`（过滤：抖音 `com.ss.iphone.ugc.Aweme`、B站 `tv.danmaku.bilianime`/`tv.danmaku.bili`、QQ `com.tencent.mqq`、微信 `com.tencent.xin`、汽水音乐 `com.soda.music`），把应用内常规 UIView 动画时长 ×0.72、主线程优先级提到 0.9，降低动画帧占用使操作更跟手；不修改应用数据、不绕风控；开关「热门 App 优化」默认开。
> - **图标引擎升级**：桌面图标统一裁成 iOS 17 风格圆角（半径 = 边长 22.37%）；从你提供的 `iOS26图标包_1_cn.sealili.icons` APK 中解析 `resources.arsc` + `appfilter.xml`，按 Android 包名 → iOS bundle id 映射提取并替换了 37 个应用图标（微信/QQ/抖音/B站/腾讯视频/爱奇艺/优酷/支付宝/淘宝/京东/拼多多/快手/小红书/微博/高德/百度地图/钉钉/网易云/QQ音乐/酷狗/美团/饿了么/滴滴/闲鱼/知乎/头条/剪映/腾讯会议/百度/百度网盘/夸克/豆瓣/携程/12306/王者荣耀/微信读书/芒果TV），另补汽水音乐 `com.soda.music` 官方图标；图标总数 58。
>
> **5.7 变更**
> - **移除壁纸功能**：锁屏不再绘制自定义壁纸/景深，背景始终透出系统壁纸；长按锁屏进入「锁屏时钟」，只剩「自定时钟」（字体/大小/颜色/位置/日期/小组件），无壁纸时自动创建只存样式的主题；`AWHomeWallpaper.x` 已删除。
> - **电池外观默认生效**：`StatusBarStyleEnabled` 改回默认开启（电池内显百分比 + 圆角信号条），改动后注销 SpringBoard。
> - **滑动锁屏时钟跟随**：自定义时钟改挂在日期视图所在的动作容器（`_dateView` 的、位于窗口根视图下的那一层容器）里，上滑时与原生时钟一起被系统移动/淡出。
> - **图标引擎（不依赖 SnowBoard）**：新增 `AWIcons.x`，hook `SBIconImageView`，在桌面图标上叠加 `IconBundles/<bundleId>.png`；图标从 24 个扩充到 56 个（原有 24 个 + 新增 32 个：京东/百度地图/哔哩哔哩动画/酷狗/饿了么/滴滴/闲鱼/今日头条/剪映/腾讯会议/百度/百度网盘/夸克/豆瓣/携程/12306/王者荣耀/微信读书/飞书/得物/番茄小说/芒果TV + Apple 官方 iMovie/GarageBand/Pages/Keynote/Numbers/Apple TV/快捷指令/Apple Store/TestFlight/Podcasts，均来自 App Store 官方图标）；设置里新增「iOS 27 图标引擎」开关默认开。
>
> **5.6 新增**：iOS 27 风格弹性动画（默认开，`IOS27AnimationsEnabled`）——hook `UIView` 三个常规动画入口，把 0.05~1.2s 的普通动画替换为 Liquid Glass 式 spring 动画（damping 0.78、无初始速度、保留 BeginFromCurrentState / AllowUserInteraction 等 options），应用打开/关闭、文件夹、控制中心、锁屏开屏、通知等 SpringBoard 过渡统一变弹；流畅模式开启时优先走流畅模式；安全启动时自动跳过；可在设置里关闭。
>
> **5.5 变更（修复 5.4 反馈）**：① Dock 改为 5.0 已验证可见的实现——只透明化类名含 Background 的原生子视图 + 去 Dock 自身投影 + 底层毛玻璃，不再隐藏其它 chrome 子视图（5.4 的 Dock 消失即此引起）；② 桌面壁纸同步改为实验开关默认关（5.4 的文件夹纯色/动画消失疑似主屏层级被插层影响）；③ 横屏 / 状态栏仍默认关；④ 锁屏滑动时壁纸与时钟被顶掉属系统上滑时锁屏视图整体离窗，暂未彻底解决，其余时候显示正常。
>
> **5.4 变更**
> - **桌面壁纸同步（新增，默认开）**：`AWHomeWallpaper.x` hook `SBIconScrollView`，在主屏根视图里插一层 `UIImageView`（位于壁纸类子视图之后、图标列表之前），把图库当前选中的壁纸也铺到主屏幕图标后面；纯叠加视图，不改系统壁纸数据库，可在设置「桌面壁纸同步为所选壁纸」关闭。
> - **滑动锁屏时时间与壁纸保持**：沿用 5.1 的“锁屏容器仍在窗口就保持挂载”逻辑（默认开，非实验开关）；上滑解锁/滑向密码界面时自定义时钟与壁纸随锁屏一起保留，不再瞬间消失。
> - **新版本自动清空旧安全启动状态**：`AWBootGuardBegin` 增加版本标记 `marker`，升级到 5.4.0 首次启动会清掉旧版本留下的 `safeboot/bootstate/bootfails`，避免被旧状态误降级。
> - 横屏旋转 / iOS 16 状态栏重绘仍为实验开关（默认关）。

> **5.3「稳定优先」**：由于 5.1/5.2 在这台机器上仍会进安全模式，而 CrashReporter 里没有 SpringBoard 崩溃报告（只有内存压力下的 Jetsam 日志，SpringBoard 未被 jetsam 杀），判定为 5.1 新增的私有视图操作导致启动异常。5.3 把三个 5.1 新增项分级：**锁屏修复（原生时钟同步隐藏、滑动不消失）保留默认开启**；**Dock 去阴影保留默认开启但改为纯隐藏+零投影（彻底移除 `sendSubviewToBack`/层级调整/重复背景设置）**；**横屏旋转、iOS 16 状态栏重绘改为「实验开关」默认关闭**，可在设置里单独打开逐项验证。安全启动守护继续保留：启动后 6 秒内崩溃/被杀，下次自动降级到 5.0 行为，并在 `/var/mobile/Library/AODWake/diag.log` 记录 `boot begin / dock style on / statusbar battery style on / lock overlay attached / boot stable`，方便定位。
>
> 5.2 内容：新增启动守护与安全启动（自动降级）、Dock 防重入、`diag.log` 诊断日志。
>
> 5.1 内容：① Dock 去阴影 ② 主屏/锁屏可横屏 ③ 锁屏原生时间彻底隐藏、滑动不再消失 ④ 设置 App 直接出现 AODWake（不再依赖 PreferenceLoader）⑤ iOS 16 风格状态栏（电池内显百分比 + 圆角信号条）。

## 一、功能清单

**锁屏（iOS 16 风格）**

- 多壁纸图库：长按锁屏 0.45 秒进入，＋新增（相册/`/var/mobile/Documents/AODWake/`，自动裁 750×1334 + 缩略图 + 景深前景）、删除、切换；无壁纸时也显示大时钟（背景透出系统壁纸）。
- 圆润粗体大时钟：按实测宽度铺满锁屏，默认 `system-rounded`（Arial Rounded MT Bold），20 种字体可选、可调大小/位置/压暗。
- **原生时间彻底隐藏（5.1）**：`SBFLockScreenDateView` 在 `layoutSubviews` / `didMoveToWindow` 里同步整体隐藏，并 hook `setHidden:` 拦住系统重新显示——点亮屏幕第一帧就是自定义时钟，不再先露系统时间；解锁完成、锁屏视图离开窗口后才恢复。
- **滑动不消失（5.1）**：判断“是否在锁屏”改为看原生日期容器是否仍在窗口层级，而不是看它是否还在屏幕内——上滑解锁/滑向密码界面时日期视图虽然上移出屏，自定义时钟仍随锁屏一起滑动，不再突然消失。
- 日期 + 农历：`4月1日周三 · 丙午年二月十四`（1900–2100 农历含闰月），三档显示。
- 小组件：电量 / 日历 / 天气（ipwho.is + open-meteo，30 分钟刷新，失败隐藏）。
- 动画：壁纸淡入 + 时钟 CrossDissolve；开屏黑幕淡出、时钟上滑放大、日期与小组件渐显。
- 景深（近似）：人脸椭圆羽化前景层盖在时钟上方。

**主屏 Dock 与横屏（5.1）**

- **无阴影 iPad 风格大 Dock**：不再只改 alpha，而是把 Dock 里所有背景/阴影/模糊/遮罩/反射类子视图全部 `hidden=YES`，同时把 `SBDockView` 自身 `layer.shadowOpacity=0 / shadowRadius=0 / shadowPath=nil`、背景清空；只保留图标列表，再在底层放自绘圆角毛玻璃（可开关，关闭时完整恢复系统 Dock）。
- **主屏与锁屏横屏**：hook `SBHomeScreenViewController`、`SBLockScreenViewController(Base)` 的 `shouldAutorotate` 与 `supportedInterfaceOrientations`，返回 `AllButUpsideDown`，让 iPhone 6 主屏/锁屏可以随重力旋转；Dock 在横屏时自动铺满宽度。可开关（`LandscapeEnabled`，默认开）。

**状态栏（5.1，`StatusBarStyleEnabled` 默认开）**

- **电池**：自绘 iOS 16 风格圆角电池 + 右侧正极 + 电池**内部百分比数字**（自动缩字号塞进电池）；普通跟随状态栏前景色，充电绿色、≤20% 红色、低电量模式黄色；屏蔽原生电池绘制。
- **信号**：iOS 16 风格圆角四格信号条（亮/暗两种透明度）；信号格数优先从原生视图/`SBStatusBarStateAggregator` 读取，取不到就保留原生图标，不会瞎画。
- **Wi-Fi**：iOS 12 原生 WiFi 图标本身已是圆弧风格，保持原生未重绘。
- 每 2 秒刷新电量/充电/信号状态；颜色自动跟随状态栏前景色（浅色背景下变深色）。

**界面与性能（5.0 新增）**

- **微信 iPad 模式**：仅注入微信进程，把 `UIDevice.userInterfaceIdiom` 报成 Pad、`UITraitCollection` 横/纵 SizeClass 报成 Regular。**默认关闭**；微信对非官方 iPad 登录有风控，**有封号风险**，建议只在小号测试，开启后需重启微信。
- **流畅模式**：SpringBoard 内常规 `UIView` 动画时长 ×0.65、锁屏心跳 0.3s→0.6s、图库刷新 1s→2s、天气刷新 30→120 分钟。

**设置 App 入口（5.1 重做）**

- 新增 `AODWakePrefsInject.dylib`（仅注入 `com.apple.Preferences`）：hook 根列表 `RootListController -specifiers`，在列表末尾追加一行 **「AODWake 锁屏 · Dock · 状态栏」**，点进去即 `AODWakePrefs.bundle` 里的 `AODWakePrefsController`（显式 bundle 路径加载 Root.plist）。**不再需要 PreferenceLoader**；旧版 `/Library/PreferenceLoader/Preferences/AODWake.plist` 保留，有 PreferenceLoader 的环境照常可用。
- 锁屏长按 → 图库左上「设置」：与设置 App 内完全相同的全部开关，外加 App Store 修复 / 登录修复 / 环境自检（7 项）/ 重启设置 App / 注销 SpringBoard。

**App Store 修复**

- 版本伪装只注入 `com.apple.AppStore`、`appstored`、`itunesstored`、`storeassetd`（附爱思候选 bundle id），默认 18.0，可选 16.7/17.5，不改真实系统。
- 一键修复：清缓存 + 重启商店服务；**登录修复模式**：先关伪装再修复。

**图标主题**

- 24 个主流第三方 App 使用 App Store 官方图标（iTunes Lookup 512px → 180×180）；系统 App 保持原图标。
- 需要 SnowBoard / Anemone：设置 → SnowBoard → 主题勾选 **AODWake iOS27 Icons** → Apply → 注销。

## 二、使用与注意

1. 安装 deb（postinst 自动注销 SpringBoard）。装完直接打开系统「设置」，列表最底部就是 **AODWake 锁屏 · Dock · 状态栏**。
2. 若设置里暂时没出现：锁屏长按 → 图库左上「设置」→「环境检查」看 `设置入口注入` 是否 ✓；✓ 还看不到就点「重启设置 App」。
3. **微信 iPad 模式**：只在小号测试；异常立即关闭并重启微信。
4. **横屏**：主屏横屏是放开系统限制实现的，部分图标布局/壁纸可能是系统近似排布；不想要可在设置里关掉「主屏与锁屏支持横屏旋转」。
5. **状态栏**：电池百分比画在电池内，100% 时字号最小；不想要可在设置里关掉「iOS 16 风格图标」恢复原生。

## 三、目录结构

```
AODWake/
├── .github/workflows/build.yml
├── Makefile                         # AODWake + StoreFix + WeChatPad + PrefsInject + AODWakePrefs
├── control                          # com.qwenwork.aodwake 5.1.0
├── Tweak.x                          # 锁屏 Hook（原生时钟同步隐藏）+ 流畅模式
├── AWDockStyle.x                    # 无阴影 iPad Dock + 主屏/锁屏横屏
├── AWStatusBar.x                    # iOS 16 风格电池（内显百分比）+ 圆角信号条
├── AODWakePrefsInject.x / .plist    # 设置 App 入口注入（com.apple.Preferences）
├── AWStoreFix.x / AODWakeStoreFix.plist     # App Store 版本伪装
├── AWWeChatPad.x / AODWakeWeChatPad.plist   # 微信 iPad 模式
├── AWPrefs.h / .m                   # 偏好/字体/农历/电池/进程与 App Store 修复
├── AWTheme.h / .m / AWImageUtil.h / .m / AWWallpaperStore.h / .m / AWWeather.h / .m
├── AWLockContentView.h / .m         # 壁纸/时钟/日期/小组件/景深/开屏动画
├── AWLockScreenPresenter.h / .m     # 挂载、0.3s 心跳、滑动保持、长按、开屏动画
├── AWGalleryViewController.h / .m / AWEditorSheetView.h / .m
├── AWSettingsSheetView.h / .m       # 锁屏内设置
├── AWPhotoPickerController.h / .m
├── AODWakePrefs.m / AODWakePrefs/   # 设置面板 bundle（含 Root.plist）
├── AODWake.plist                    # 主插件过滤：仅 SpringBoard
├── layout/DEBIAN/postinst
├── layout/Library/PreferenceLoader/Preferences/AODWake.plist（兼容保留）
└── layout/Library/Themes/AODWake iOS27 Icons.theme/IconBundles/*.png（24）
```

## 四、编译与安装

- 仓库：https://github.com/ZMzwzh/AODWake （`main`）。Theos → `chmod 755 layout/DEBIAN/postinst` → `gmake clean package FINALPACKAGE=1`。
- 安装：Filza 点开 deb → Install；依赖只有 `mobilesubstrate`。

## 五、已知限制

- 未上真机验证（编译/打包/解包校验）；状态栏重绘依赖 SpringBoard 私有视图类名，若某版系统类不存在会自动跳过（保留原生）。Wi-Fi 图标未重绘；主屏横屏为放开系统限制，布局由系统决定。
- 微信 iPad 模式只做系统层伪装，不绕过风控，封号风险自负。
- 景深为近似；通知保持 iOS 12 原生位置；图标仅覆盖 24 个第三方 App；Dock 图标数量仍为 4。