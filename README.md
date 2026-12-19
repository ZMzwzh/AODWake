# AODWake 4.3 —— iOS 16 风格锁屏（自定义壁纸 + 圆润粗体大时钟 + 农历 + 小组件）

面向 **iPhone 6 / iOS 12.5.7（rootful，arm64，Amethyst + Sileo）** 的 SpringBoard 插件 + App Store 修复组件 + 图标主题（Theos 工程，GitHub Actions 云编译）。

> 4.0 移除全天候显示；4.1 加入锁屏内设置面板与 App Store 伪装/修复；4.2 无壁纸也显示大时钟；**4.3 修复“开屏先闪原时间/滑动时时钟消失”、默认字体改为圆润粗体、图标改用 App Store 官方素材、加入环境自检与登录修复模式**。

## 一、功能清单

| 功能 | 说明 |
| --- | --- |
| 自定义壁纸（多张 + 图库） | 长按锁屏 0.45 秒（或设置入口）进入图库：横向卡片轮播，「＋ 新增壁纸」从相册（`/var/mobile/Media/DCIM`，也支持 `/var/mobile/Documents/AODWake/`）选图 → 裁 750×1334、生成缩略图与景深前景；「删除」移除当前壁纸；无壁纸时用默认主题（大时钟 + 农历日期 + 小组件，背景透出系统壁纸） |
| 景深（近似） | CIDetector 人脸检测 → 人脸/颈部/肩部椭圆羽化前景层盖在时钟之上；无人像时开关置灰 |
| iOS 16 风格时间 | 按实测宽度自动适配、铺满锁屏宽度；**默认字体改为 `system-rounded`（Arial Rounded MT Bold，圆润粗体）**，仍可在「自定锁屏」里选 20 种字体并调大小/位置 |
| 日期 + 农历 | 「4月1日周三 · 丙午年二月十四」，内置 1900–2100 农历算法（含闰月），可切换含农历/仅日期/隐藏 |
| 小组件 | 时钟下方：`电量 82%`、`12月19日 周六`、`☀ 12°`；天气 ipwho.is + open-meteo（30 分钟刷新，失败隐藏） |
| 动画 | 壁纸切换淡入 + 时钟 CrossDissolve；图库卡片缩放聚焦；开屏时黑幕淡出、时钟从下方滑上来放大、日期与小组件渐显 |
| 4.3 开屏/滑动修复 | 锁屏布局/入窗时**立即**跑一次 tick；扫描到系统时钟后立刻隐藏；只有自定义内容确实挂在锁屏上才隐藏系统时钟，被系统移除时立即恢复——不再“先显示原时间几秒”，滑动时也不会出现空白时钟 |
| 锁屏内「设置」 | 图库左上角「设置」：全部开关、App Store 伪装/修复/登录修复、**环境自检**（主插件/StoreFix/PreferenceLoader/设置入口/图标主题是否存在）、重启设置 App、注销 SpringBoard |
| App Store 修复 | 版本伪装只注入 App Store 相关进程（`com.apple.AppStore`、`appstored`、`itunesstored`、`storeassetd`，另附爱思常见 bundle id），默认可选 16.7/17.5/**18.0**，不改真实系统；一键修复清缓存并重启服务；**登录修复模式**会先关闭伪装再修复（伪装开启时 App Store 以为自己是 iOS 18，登录可能卡在输入密码后无响应） |
| 图标主题（4.3 改版） | **24 个主流第三方 App 使用 App Store 官方图标**（通过 Apple iTunes Lookup API 下载 512px 官方素材，缩放到 180×180），不再自绘；**系统 App 图标不做替换**（Apple 未公开 iOS 27 系统图标的 PNG，官方设计资源只提供需要 Mac 的 Sketch 模板；为避免再出现自绘，保持系统原图标） |

## 二、设置入口怎么出现

设置 App 只会读取 `/Library/PreferenceLoader/Preferences`，**必须有可用的 PreferenceLoader**。

1. 用 Filza 安装随包的 `preferenceloader_3.0.3_iphoneos-arm.deb`；
2. **注销 SpringBoard**（装完不注销不会出现）；
3. 设置里会出现「AODWake 锁屏壁纸」与「SnowBoard」。

若装完仍没有：锁屏长按 → 图库左上「设置」→「环境检查」，看 `PreferenceLoader（设置入口依赖）` 是 ✓ 还是 ✗；✗ 说明 PreferenceLoader 没真正装进 `/Library/MobileSubstrate/DynamicLibraries/PreferenceLoader.dylib`（可能装的是别的包或安装失败）。点「重启设置 App」刷新列表；仍然不行时以锁屏内「设置」为准，功能完全一致。

## 三、App Store 登录 / 下载

**症状：账号密码正确后没反应** —— 优先用「登录修复模式」（会关闭版本伪装 + 清缓存 + 重启 appstored/itunesstored）：

1. 图库 → 设置 →「登录修复模式（关闭伪装 + 清缓存，再登录）」；
2. 重新打开 App Store 登录；
3. 登录成功后可再打开「版本伪装」用于下载高版本要求的 App；
4. 仍失败：设置 → Apple ID → 退出登录后重新登录 / 重启手机；检查日期时间为自动；若装过 LowerInstall 等版本伪装插件请先关闭或卸载（会互相覆盖 `UIDevice.systemVersion`，是登录卡住最常见原因）。

**爱思极速版提示“系统不支持”**：爱思移动端本身要求 iOS 14+，且它的下载/安装走自己的逻辑（还叠加 `installd` 的最小系统版本校验）。我们的伪装只对列出的进程生效；如果要让爱思也认为系统是 18.0，请用 Filza 打开爱思的 `.app/Info.plist`，把 `CFBundleIdentifier` 发我，我把它加入注入列表（已预置 `com.i4.aisi` 等若干候选）。注意：即使伪装通过，真正要求 iOS 15+ API 的 App 在 iOS 12 上仍可能装不上或闪退，这是系统能力限制。

## 四、图标主题启用

1. 确认 `/Library/Themes/AODWake iOS27 Icons.theme/IconBundles/` 里有 **24 个 png**（Filza 可看）；
2. 设置 → **SnowBoard** → 主题 / Themes → 勾选 **AODWake iOS27 Icons** → Apply → 注销；
3. 只替换这 24 个 App：微信、QQ、支付宝、淘宝、京东、拼多多、抖音、微博、哔哩哔哩、小红书、网易云音乐、QQ 音乐、腾讯视频、爱奇艺、优酷、高德地图、百度地图、美团、知乎、钉钉、WPS、王者荣耀、和平精英、快手；系统 App 与其他 App 保持原图标。
4. 图标版权归各 App 开发者，仅用于个人美化，不要再分发。

## 五、目录结构

```
AODWake/
├── .github/workflows/build.yml
├── Makefile                         # tweak AODWake + tweak AODWakeStoreFix + bundle AODWakePrefs
├── control                          # com.qwenwork.aodwake 4.3.0
├── Tweak.x                          # Hook SBFLockScreenDateView layoutSubviews / didMoveToWindow
├── AWStoreFix.x                     # App Store 版本伪装（注入 AppStore / appstored / itunesstored / storeassetd）
├── AODWakeStoreFix.plist            # 注入过滤
├── AWPrefs.h / .m                   # 偏好、颜色、字体 token（含 system-rounded）、日期/农历、电池、进程/App Store 修复
├── AWTheme.h / .m                   # 单壁纸主题 + styleVersion 3 迁移（默认圆润粗体）
├── AWImageUtil.h / .m               # 解码缓存、裁切、人脸检测、景深前景
├── AWWallpaperStore.h / .m          # 多壁纸存储 + 旧 WallX 迁移
├── AWWeather.h / .m                 # 天气小组件
├── AWLockContentView.h / .m         # 壁纸/压暗/自动字号/农历日期/小组件/景深/开屏动画
├── AWLockScreenPresenter.h / .m     # 挂载锁屏、0.3s 心跳、即时扫描、长按手势、开屏动画
├── AWGalleryViewController.h / .m   # 图库（含「设置」入口）
├── AWEditorSheetView.h / .m         # 自定锁屏面板
├── AWSettingsSheetView.h / .m       # 设置面板（含环境自检 / 登录修复）
├── AWPhotoPickerController.h / .m   # 相册选择器
├── AODWakePrefs.m / AODWakePrefs/   # 设置 App 入口（Info.plist, Root.plist）
├── AODWake.plist                    # 主插件过滤：仅 SpringBoard
├── layout/
│   ├── DEBIAN/postinst
│   ├── Library/PreferenceLoader/Preferences/AODWake.plist
│   └── Library/Themes/AODWake iOS27 Icons.theme/IconBundles/*.png（24 个官方图标）
└── README.md
```

## 六、编译与安装

- 仓库：https://github.com/ZMzwzh/AODWake （`main`）。推送或 Actions 页 `Run workflow`：Theos → `brew install make xz ldid` → `chmod 755 layout/DEBIAN/postinst` → `gmake clean package FINALPACKAGE=1` → 上传 `packages/*.deb`（产物 `AODWake-deb`）。
- 安装：Filza 点开 deb → Install（postinst 自动注销）；依赖只有 `mobilesubstrate`。

## 七、已知限制

- **未上真机验证**：完成编译/打包/解包校验；锁屏层级若与预期不同，先调「时钟位置」或关总开关，开日志看 `[AODWake] lock scan:`。
- 景深为近似；通知仍为 iOS 12 原生位置（大时钟可能与第一条通知接近，可调时钟位置）。
- 图标只覆盖 24 个第三方 App；系统图标保持原版（原因见上）。
- AOD 已移除；4.x 的旧 AOD 偏好键残留无影响。