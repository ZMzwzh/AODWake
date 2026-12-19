# AODWake 4.0 —— iOS 16 风格锁屏（自定义壁纸 + 粗体大时钟 + 农历 + 小组件）

面向 **iPhone 6 / iOS 12.5.7（rootful，arm64，Amethyst + Sileo）** 的 SpringBoard 插件 + 设置面板入口 + 图标包（Theos 工程，GitHub Actions 云编译）。

> 4.0.0 已按需求**移除全天候显示（AOD）**：不再拦截背光、不再有常亮界面/双击唤醒/超时关闭，插件只专注于锁屏。

## 一、功能清单

| 功能 | 说明 |
| --- | --- |
| 自定义壁纸（多张 + 图库） | 长按锁屏 0.45 秒（或设置 → AODWake →「打开壁纸图库」按钮）进入全屏图库：横向卡片轮播（缩放/淡出聚焦），「＋ 新增壁纸」从相册（`/var/mobile/Media/DCIM`，不弹权限框；也支持 `/var/mobile/Documents/AODWake/`）选图 → 自动裁成 750×1334 并生成缩略图与景深前景层；「删除」移除当前壁纸；右上「完成」退出。无壁纸时锁屏恢复系统原生外观 |
| 景深（近似） | `CIDetector` 人脸检测 → 以「人脸 + 颈部/肩部」椭圆羽化成透明前景层（`_fg.png`）盖在时钟之上，形成人像在时间之前的 iOS 16 景深效果；未检测到可与人像重叠的人脸时开关置灰 |
| iOS 16 风格时间 | 按实测文字宽度自动适配字号、铺满锁屏宽度的**粗体大时钟**（默认 `system-heavy`，可用「时钟大小」滑块调 0.70–1.35 倍）；默认字体改为系统 Heavy 粗体，字体列表共 19 种（粗体家族为主，保留 3 个细体备选），每个字体块用该字体直接渲染「12:30」预览；旧壁纸的默认细体会自动升级为粗体（`styleVersion: 2` 迁移） |
| 日期 + 农历 | 中文日期行格式为「**4月1日周三 · 丙午年二月十四**」（日期 + 星期 + 农历，内置 1900–2100 农历算法含闰月，已对照参考图校验）；可在面板切换「含农历 / 仅日期 / 隐藏」 |
| 小组件 | 时钟下方三个胶囊：`电量 82%`、`12月19日 周六`、`☀ 12°`；电池/日历离线可用，天气通过 `ipwho.is` + `open-meteo`（无 key，30 分钟刷新，失败自动隐藏）；面板与设置里均可开关 |
| 自定锁屏面板 | 字体 / 颜色（13 种预设）/ 时钟大小 / 时钟位置（−90~+90）/ 壁纸压暗 / 日期三档 / 小组件开关 / 景深开关；图库卡片即实时预览 |
| 动画 | 切换壁纸：新壁纸 0.35s 淡入 + 时钟样式 CrossDissolve；图库：选卡片缩放聚焦、退出整体缩小淡出；**开屏动画**：按电源键点亮锁屏时，黑幕淡出露出壁纸，时钟从下方 8.5% 屏高处滑上来并放大，日期与小组件依次渐显 |
| 设置入口 | PreferenceBundle `AODWakePrefs`：设置 → **AODWake 锁屏壁纸**。顶部「打开壁纸图库（添加 / 切换 / 自定）」按钮（Darwin 通知 `com.qwenwork.aodwake.opengallery` 让 SpringBoard 弹图库并自动退出设置）、锁屏总开关、长按图库开关、三个小组件开关、「注销 SpringBoard」、诊断日志 |
| iOS27 图标包 | 55 枚原创重绘图标（31 系统 App + 24 主流第三方），渐变底 + 玻璃高光 + 白色字形的「Liquid Glass / Aurora」风格，安装为 `/Library/Themes/AODWake iOS27 Icons.theme/IconBundles/<bundleid>.png`（180×180） |

旧 WallX 的 `lock.jpg` 与偏好会在首次加载时自动迁移为第一张壁纸；`control` 已写 `Conflicts / Replaces / Provides: com.qwenwork.wallx`。

## 二、使用方式

1. 安装 deb（`postinst` 自动注销 SpringBoard）。
2. 长按锁屏空白处 0.45 秒（或 设置 → AODWake →「打开壁纸图库」）。
3. 「＋ 新增壁纸」选照片 → 自动裁切 + 检测人脸/生成景深 → 新卡片加入并立即应用。
4. 「自定锁屏」调字体/颜色/大小/位置/压暗/日期/小组件/景深；「删除」删除当前壁纸；「完成」退出。
5. 锁屏时钟以原系统时钟中心为锚点并自动避让状态栏，可用「时钟位置」上下微调。

图标包启用：Sileo 安装 SnowBoard（或 Anemone）→ 主题里勾选 **AODWake iOS27 Icons** → 应用（插件本身不 hook 图标缓存，避免影响 SpringBoard 稳定性）。第三方图标按常见 bundle id 匹配，未命中的 App 自动保持原图标。

## 三、目录结构

```
AODWake/
├── .github/workflows/build.yml      # GitHub Actions：推送后自动编译出 .deb
├── Makefile                         # Theos：tweak AODWake + bundle AODWakePrefs
├── control                          # com.qwenwork.aodwake 4.0.0
├── Tweak.x                          # 仅 Hook SBFLockScreenDateView -layoutSubviews + 启动呈现器
├── AWPrefs.h / .m                   # 偏好、颜色、粗体字体 token、日期/农历（1900–2100）、电池
├── AWTheme.h / .m                   # 单张壁纸主题（字体/颜色/大小/位置/日期/压暗/景深/styleVersion 迁移）
├── AWImageUtil.h / .m               # ImageIO 解码缓存、裁切、人脸检测、景深前景生成
├── AWWallpaperStore.h / .m          # 多壁纸存储（wallpapers.plist + walls/）+ 旧 WallX 迁移
├── AWWeather.h / .m                 # 天气小组件（ipwho.is + open-meteo）
├── AWLockContentView.h / .m         # 内容视图：壁纸/压暗/自动字号粗体时钟/农历日期/小组件/景深/开屏动画
├── AWLockScreenPresenter.h / .m     # 挂载锁屏、轻量心跳（0.5s）、长按手势、开屏动画、Darwin 打开图库
├── AWGalleryViewController.h / .m   # 壁纸图库
├── AWEditorSheetView.h / .m         # 「自定锁屏」面板
├── AWPhotoPickerController.h / .m   # 相册选择器（DCIM）
├── AODWakePrefs.m                   # 设置面板控制器（打开图库 / 注销 / 开关）
├── AODWakePrefs/Info.plist, Root.plist
├── AODWake.plist                    # 注入过滤：仅 SpringBoard（Theos 打包时自动装到 DynamicLibraries）
├── layout/
│   ├── DEBIAN/postinst              # 安装后自动注销 SpringBoard
│   ├── Library/PreferenceLoader/Preferences/AODWake.plist        # 设置入口（指向 AODWakePrefs）
│   └── Library/Themes/AODWake iOS27 Icons.theme/IconBundles/*.png  # 55 枚图标
├── .gitignore
└── README.md
```

数据目录：`/var/mobile/Library/Application Support/AODWake/`（`wallpapers.plist`、`walls/`、`weather.plist`）。

## 四、编译与安装

- 仓库：https://github.com/ZMzwzh/AODWake （`main`）。推送或 Actions 页 `Run workflow` 触发 `Build AODWake`：Theos 检出 → `brew install make xz ldid` → `chmod 755 layout/DEBIAN/postinst` → `gmake clean package FINALPACKAGE=1` → 上传 `packages/*.deb` 为产物 `AODWake-deb`。
- 本地有 Theos：`export THEOS=~/theos && make clean package FINALPACKAGE=1`，产物 `packages/com.qwenwork.aodwake_4.0.0_iphoneos-arm.deb`。
- 安装：Filza 点开 deb → Install；或 `dpkg -i` 后 `killall -9 SpringBoard`。依赖只有 `mobilesubstrate`；设置入口需要 PreferenceLoader（没有也不影响锁屏/图库功能，长按锁屏即可进入全部自定）。

## 五、性能与稳定性

- 0.5 秒轻量心跳：只做弱引用读取、字符串比较与少量 `objc_msgSend`；扫描 `SBFLockScreenDateView` 只在锁屏重新布局（Hook `-layoutSubviews`）或引用失效时进行（最短 1.5 秒间隔）。
- 时钟字号只在文字/宽度/字体变化时重算；图片全部 ImageIO 后台按需解码 + `NSCache`（56 MB 上限）；裁切、人脸检测、景深 PNG 生成在串行后台队列；锁屏不可见时直接跳过刷新，无 AOD 常亮逻辑后熄屏即零开销。
- 所有系统视图引用 `__weak`；`objc_msgSend` 前先 `respondsToSelector:`；UI 更新全部回主线程。

## 六、已知限制与排查

- **未上真机验证**：只完成编译、链接、打包与解包校验。若 12.5.7 锁屏层级与预期不同，症状是时钟不对齐/重叠 → 调「时钟位置」或在设置关闭「启用锁屏壁纸与自定义时钟」恢复原生；开「输出诊断日志」查看 `[AODWake]` 记录（`lock scan:`、`gallery presented` 等）。
- **景深是近似**：基于人脸椭圆的羽化前景层，非像素级抠图；无人像或人像不在时钟附近时该开关置灰。
- **通知**：仍是 iOS 12 原生位置（未改成 iOS 16 底部/叠放/计数，避免动通知中心导致不稳定）；大时钟较高时第一条通知可能与小组件行接近，可用「时钟位置」上移或压小字号/隐藏日期。
- **图标包**：第三方品牌图标为原创重绘（非官方素材），仅供个人美化；需要 SnowBoard / Anemone 才会生效。
- **从 3.x 升级**：不再有 AOD 相关设置项，旧偏好键（`Enabled`、`AmbientLevel`、`AODTimeoutSeconds`、`BurnInShift`、`DoubleTapToWake` 等）残留在 plist 中无影响。
- **恢复原生 / 卸载**：设置里关闭「启用锁屏壁纸与自定义时钟」；卸载用 Sileo/Filza 或 `dpkg -r com.qwenwork.aodwake`，图标主题随包移除（SnowBoard 里若仍勾选需手动取消）。
