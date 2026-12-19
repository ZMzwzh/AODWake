# AODWake 4.2 —— iOS 16 风格锁屏（自定义壁纸 + 粗体大时钟 + 农历 + 小组件）+ App Store 修复

面向 **iPhone 6 / iOS 12.5.7（rootful，arm64，Amethyst + Sileo）** 的 SpringBoard 插件 + 图标包（Theos 工程，GitHub Actions 云编译）。

> 4.0 已移除全天候显示（AOD）；4.1 新增锁屏图库内的「设置」面板、App Store 版本伪装与一键修复；**4.2 在没有自定义壁纸时也直接显示 iOS 16 风格粗体大时钟（背景透出系统壁纸）**，并给出设置入口/图标包不生效的排查步骤。

## 一、功能清单

| 功能 | 说明 |
| --- | --- |
| 自定义壁纸（多张 + 图库） | 长按锁屏 0.45 秒（或 设置 → AODWake →「打开壁纸图库」）进入图库：横向卡片轮播，「＋ 新增壁纸」从相册（`/var/mobile/Media/DCIM`，也支持 `/var/mobile/Documents/AODWake/`）选图 → 自动裁 750×1334、生成缩略图与景深前景层；「删除」移除当前壁纸；无壁纸时恢复系统原生锁屏 |
| 景深（近似） | CIDetector 人脸检测 → 人脸/颈部/肩部椭圆羽化前景层盖在时钟上方，形成人像在时间之前的效果；未检测到可重叠人像时开关置灰 |
| iOS 16 风格时间 | 按实测文字宽度自动适配、铺满锁屏宽度的**粗体大时钟**（默认系统 Heavy，大小可调 0.70–1.35 倍）；19 种字体（粗体家族为主 + 3 个细体备选）；旧壁纸默认细体自动升级为粗体 |
| 日期 + 农历 | 「**4月1日周三 · 丙午年二月十四**」；内置 1900–2100 农历算法（含闰月），可切换「含农历 / 仅日期 / 隐藏」 |
| 小组件 | 时钟下方：`电量 82%`、`12月19日 周六`、`☀ 12°`；天气走 ipwho.is + open-meteo（30 分钟刷新，失败隐藏）；面板与设置均可开关 |
| 自定锁屏面板 | 字体 / 颜色 13 种 / 时钟大小 / 位置 / 压暗 / 日期三档 / 小组件 / 景深；图库卡片实时预览 |
| 动画 | 切换壁纸淡入 + 时钟 CrossDissolve；图库卡片缩放聚焦；按电源键点亮锁屏时黑幕淡出、时钟从下方滑上来并放大、日期与小组件依次渐显 |
| 锁屏内「设置」面板（新增） | 图库左上角「设置」：锁屏总开关、长按图库、三个小组件、App Store 版本伪装与版本选择、一键修复 App Store、注销 SpringBoard、诊断日志 —— **不依赖 PreferenceLoader**，设置 App 里没有入口也能改全部选项 |
| 设置 App 入口 | 若已装 PreferenceLoader：设置 → **AODWake 锁屏壁纸**（打开图库 / 全部开关 / App Store 修复 / 注销） |
| App Store 修复（新增） | ① 版本伪装：只注入 `com.apple.AppStore`、`appstored`、`itunesstored`、`storeassetd`，把 `UIDevice.systemVersion`、`NSProcessInfo.operatingSystemVersion` / `isOperatingSystemAtLeastVersion:` 报成设定版本（默认 **18.0**，可选 16.7 / 17.5 / 18.0），**不修改真实系统、不影响其他 App**；② 一键修复：清理 App Store / appstored / itunesstored / storeassetd / storekitagent 缓存并重启相关服务（保留账号偏好，不会把你退出登录） |
| iOS27 图标包 | 55 枚原创重绘图标（31 系统 + 24 主流第三方），SnowBoard / Anemone 主题格式 `/Library/Themes/AODWake iOS27 Icons.theme/IconBundles/*.png` |

## 二、设置里没有插件入口怎么办（本次已内置解决）

原因是 iOS 的设置 App 只会读取 `/Library/PreferenceLoader/Preferences` 里的入口，需要 **PreferenceLoader**；你的源里没有它，所以入口不显示。现在有三条路，任选：

1. **锁屏内设置（最省事，推荐）**：锁屏长按 0.45 秒进入图库 → 左上角「**设置**」。所有开关、App Store 伪装/修复、注销 SpringBoard 都在这里，不再依赖设置 App。
2. **装 PreferenceLoader**：把随包提供的 `preferenceloader_3.0.3_iphoneos-arm.deb`（在交付目录里）用 Filza 点开安装，注销后 设置 → AODWake 锁屏壁纸 就会出现。
3. 也可以在「设置 → AODWake 锁屏壁纸」里点「打开壁纸图库」按钮，效果与长按锁屏一致。

> 已确认本插件包里包含 `Library/PreferenceBundles/AODWakePrefs.bundle` 与 `Library/PreferenceLoader/Preferences/AODWake.plist`；入口不显示不是包的问题，而是缺少 PreferenceLoader 这个前置。

## 三、App Store 不能登录 / 下载怎么修

按顺序试（第 1、2 步在「图库 → 设置」或设置 App 的 AODWake 页）：

1. 打开「版本伪装（仅 App Store 生效）」，版本选 **18.0**；然后点「**一键修复 App Store**」（清缓存 + 重启 appstored / itunesstored / AppStore）。
2. 打开 App Store 重试登录/下载；若仍提示无法登录：**设置 → Apple ID → 退出登录，再重新登录**（或重启手机后再登）。
3. 若你之前装过 **LowerInstall** 或其它「伪装系统版本」插件，请先在它们的设置里关闭或卸载 —— 两个插件同时改 `UIDevice.systemVersion` 会互相覆盖，是 App Store 登录异常最常见的原因。
4. 确认「设置 → 通用 → 日期与时间」为自动；时间错误会导致 App Store 证书校验失败。
5. 仍失败时，从「设置 → 通用 → iPhone 储存空间」里删掉 App Store 的更新缓存，或重启后再试。

> 说明：伪装只作用于 App Store 相关进程，用于让商店按较高系统版本返回可下载内容；**不会**把整台手机伪装成 iOS 18（系统级伪装会让系统 App/插件误判 API 可用而崩溃）。如果某个 App 本身要求 iOS 15+ 的真实 API，下载后仍可能闪退——这是 App 自身限制，不是登录问题。

## 四、使用方式

1. 安装 deb（postinst 自动注销 SpringBoard）。
2. 长按锁屏 → 图库 →「＋ 新增壁纸」选照片 → 自动裁切 + 景深 → 立即应用。
3. 「自定锁屏」调字体/颜色/大小/位置/压暗/日期/小组件/景深；「删除」删除当前壁纸；「完成」退出。
4. 左上「设置」= 全部开关 + App Store 修复 + 注销。

图标包：Sileo 装 SnowBoard（或 Anemone）→ 主题勾选 **AODWake iOS27 Icons** → 应用。第三方图标按常见 bundle id 匹配，未命中的保持原图标。

## 五、目录结构

```
AODWake/
├── .github/workflows/build.yml      # GitHub Actions：推送后自动编译出 .deb
├── Makefile                         # Theos：tweak AODWake + tweak AODWakeStoreFix + bundle AODWakePrefs
├── control                          # com.qwenwork.aodwake 4.1.0
├── Tweak.x                          # 仅 Hook SBFLockScreenDateView -layoutSubviews + 启动呈现器
├── AWStoreFix.m                     # App Store 版本伪装（注入 AppStore / appstored / itunesstored / storeassetd）
├── AODWakeStoreFix.plist            # 上面的注入过滤
├── AWPrefs.h / .m                   # 偏好、颜色、粗体字体、日期/农历、电池、进程/App Store 修复
├── AWTheme.h / .m                   # 单壁纸主题 + styleVersion 迁移
├── AWImageUtil.h / .m               # ImageIO 解码缓存、裁切、人脸检测、景深前景
├── AWWallpaperStore.h / .m          # 多壁纸存储 + 旧 WallX 迁移
├── AWWeather.h / .m                 # 天气小组件
├── AWLockContentView.h / .m         # 壁纸/压暗/自动字号粗体时钟/农历日期/小组件/景深/开屏动画
├── AWLockScreenPresenter.h / .m     # 挂载锁屏、0.5s 心跳、长按手势、开屏动画、Darwin 打开图库
├── AWGalleryViewController.h / .m   # 图库（含左上「设置」入口）
├── AWEditorSheetView.h / .m         # 「自定锁屏」面板
├── AWSettingsSheetView.h / .m       # 锁屏内「设置」面板（含 App Store 修复）
├── AWPhotoPickerController.h / .m   # 相册选择器
├── AODWakePrefs.m                   # 设置 App 入口控制器
├── AODWakePrefs/Info.plist, Root.plist
├── AODWake.plist                    # 主插件注入过滤：仅 SpringBoard
├── layout/
│   ├── DEBIAN/postinst
│   ├── Library/PreferenceLoader/Preferences/AODWake.plist
│   └── Library/Themes/AODWake iOS27 Icons.theme/IconBundles/*.png
├── .gitignore
└── README.md
```

数据目录：`/var/mobile/Library/Application Support/AODWake/`（`wallpapers.plist`、`walls/`、`weather.plist`）。

## 六、编译与安装

- 仓库：https://github.com/ZMzwzh/AODWake （`main`）。推送或 Actions 页 `Run workflow` 触发 `Build AODWake`：Theos 检出 → `brew install make xz ldid` → `chmod 755 layout/DEBIAN/postinst` → `gmake clean package FINALPACKAGE=1` → 上传 `packages/*.deb` 为产物 `AODWake-deb`。
- 本地 Theos：`export THEOS=~/theos && make clean package FINALPACKAGE=1`。
- 安装：Filza 点开 deb → Install；或 `dpkg -i` 后 `killall -9 SpringBoard`。依赖只有 `mobilesubstrate`。


## 七、三个常见问题（对应实际反馈）

### 1）设置里没有「AODWake 锁屏壁纸」入口

iOS 设置 App 只显示 /Library/PreferenceLoader/Preferences 的条目，**必须有 PreferenceLoader**。你的机器（截图确认）没有装它，所以连 SnowBoard 的设置入口也没有。解决：

1. 用 Filza 点开随包提供的 preferenceloader_3.0.3_iphoneos-arm.deb → Install；
2. 重启/注销 SpringBoard；
3. 设置里会出现「AODWake 锁屏壁纸」与「SnowBoard」。

即使暂时不装 PreferenceLoader，4.2 也可以在**锁屏长按 → 图库左上角「设置」**里改全部开关（含 App Store 修复），不依赖设置 App。

### 2）图标包不生效

图标主题要靠 SnowBoard / Anemone 启用，而 SnowBoard 1.4.20 的设置面板同样需要一个可用的 PreferenceLoader。按顺序检查：

1. 确认已安装 AODWake 4.2 deb（Sileo → 已安装 里搜 AODWake；或 Filza 看 /Library/MobileSubstrate/DynamicLibraries/AODWake.dylib 是否存在）；
2. 确认主题文件在：/Library/Themes/AODWake iOS27 Icons.theme/IconBundles/ 里应有 **55 个 png**（Filza 可直接看）；
3. 安装上面的 preferenceloader_3.0.3 deb → 注销；
4. 设置 → **SnowBoard** → 主题 / Themes → 勾选 **AODWake iOS27 Icons** → Apply（应用）→ 注销；
5. 回桌面看图标是否变化。若 SnowBoard 列表里没有该主题：把主题文件夹改名去掉中文/空格再试（如 AODWakeiOS27.theme），或卸载重装 AODWake。

### 3）锁屏时钟不是 iOS 16 风格

4.2 起**没有壁纸也会显示**：粗体大时钟（铺满宽度）+「4月1日周三 · 丙午年二月十四」+ 三个小组件，背景透出系统壁纸。若仍是原样：

1. 确认装的是 4.2，并已注销（killall -9 SpringBoard）；
2. 长按锁屏 0.45 秒，能弹出图库就说明插件已生效；进「自定锁屏」可再调字体（默认「粗体 · iOS 16」）、大小与位置；
3. 长按没反应：设置/图库设置里确认「启用锁屏壁纸与自定义时钟」「长按锁屏打开壁纸图库」为开；打开「输出诊断日志」，用 Console/idevicesyslog 看 [AODWake] lock scan:；
4. 如果装过 WallX 1.0.0，请先卸载（两个插件会同时画锁屏，且 WallX 的细体时钟会盖住新样式）；
5. 仍然不行时，关闭再打开「启用锁屏壁纸与自定义时钟」或注销一次，让呈现层重新挂载。
## 八、已知限制与排查

- **未上真机验证**：完成编译/打包/解包校验。时钟不对齐 → 调「时钟位置」或关闭「启用锁屏壁纸与自定义时钟」；开「输出诊断日志」看 `[AODWake]`（`lock scan:`、`gallery presented`、`settings toggle ...` 等）。
- **景深是近似**，非像素级抠图；无人像或人像不在时钟附近时置灰。
- **通知**保留 iOS 12 原生位置（未改底部/叠放/计数）；大时钟较高时第一条通知可能接近小组件行，可用「时钟位置」微调。
- **App Store 伪装**只覆盖 App Store 相关进程的版本号读取；若 App 本身需要新系统 API，下载后仍可能闪退。系统级伪装成 iOS 18 会让系统 App/插件误判 API 而崩溃，因此没有做。
- **图标包**需 SnowBoard / Anemone 才会生效；第三方品牌图标为原创重绘（非官方素材）。
- 从 3.x/4.0 升级：旧 AOD 相关偏好键残留无影响。