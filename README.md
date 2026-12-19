# AODWake 3.0 —— iOS 16 风格锁屏 + 仿 iPhone 14 Pro 全天候显示 + 图标包

面向 **iPhone 6 / iOS 12.5.7（rootful，arm64，Amethyst + Sileo）** 的 SpringBoard 插件 + 设置面板（Theos 工程，GitHub Actions 云编译）。3.0.0 在 2.0.0（合并 WallX）的基础上按新需求升级。

## 一、3.0.0 新增 / 改动

| 需求 | 实现 |
| --- | --- |
| 息屏时双击或单击灵敏一点 | AOD 画面下任意触摸**按下瞬间**即唤醒（`UILongPressGestureRecognizer` 0 秒触发 + 单击手势双保险），不再等双击判定延时；进入 AOD 最初 0.25 秒忽略残留触摸 |
| 开屏时有移动的过渡动画（时间移动 → 变成 iOS 16 样式粗体） | `-[AWLockContentView playWakeTransition]`：黑幕淡出露出壁纸；时钟从 AOD 位置（更靠下、0.86 倍大小）用弹簧动画**滑上来并放大**到锁屏位置；日期与小组件随后依次渐显。AOD 唤醒、真正熄屏后点亮都会触发 |
| iOS 16 参考图样式：铺满宽度的粗体大时钟 + 农历日期行 | 时钟按实测文字宽度自动适配字号（默认占可用宽度 88%，可在面板调 0.70–1.35 倍）；默认字体改为 `system-heavy`（系统 Heavy 粗体），字体列表全部换成粗体家族并保留 3 个细体备选；日期行中文格式为「**4月1日周三 · 丙午年二月十四**」（内置 1900–2100 农历算法，含闰月；已对照参考图 2024-05-01 / 2026-03-03 / 2026-04-01 校验）。旧壁纸的默认细体会自动升级为粗体（`styleVersion: 2` 迁移） |
| 自定义壁纸 + 景深 | 保留并强化 2.0 的壁纸图库（长按锁屏 / 设置面板按钮进入）：相册选择 → 裁切 750×1334 → `CIDetector` 人脸检测 → 椭圆羽化前景层盖在时钟上方；每个壁纸独立保存字体/颜色/大小/位置/日期/压暗/景深 |
| AOD 显示壁纸（仿 iPhone 14 Pro 全天候显示） | AOD 窗口内容改用同一套 `AWLockContentView`（`aodMode`）：压暗的壁纸（压暗 ≥62%）+ 粗体大时钟（0.60 倍宽、62% 亮度）+ 农历日期行 + 小组件胶囊（58% 亮度）+ 底部「轻触屏幕唤醒」提示；背光仍是极低环境亮度（0.035/0.06/0.10 三档） |
| 长时间不用自动关闭 AOD（暂时关闭，下次按电源键还会出现） | 新设置「无操作后自动关闭 AOD」：30 秒 / **1 分钟（默认）** / 3 分钟 / 5 分钟 / 不自动关闭。到点后真正熄屏（背光 0、退出 AOD）；之后按电源键点亮 → 正常锁屏（带开屏动画）→ 再次熄屏时重新进入 AOD |
| 设置里有本插件的功能入口 | 新增 PreferenceBundle `AODWakePrefs`：设置 → **AODWake 锁屏与全天候**。顶部「**打开壁纸图库（添加 / 切换 / 自定）**」按钮通过 Darwin 通知 `com.qwenwork.aodwake.opengallery` 让 SpringBoard 弹出图库并自动退出设置；另有全部开关/列表项与「注销 SpringBoard」按钮 |
| iOS27 图标包，替换主流与系统图标 | 55 枚原创重绘图标（31 个系统 App + 24 个主流第三方 App），风格为「Liquid Glass / Aurora」：渐变底 + 玻璃高光 + 白色字形 + 玻璃描边；以 SnowBoard / Anemone 主题格式安装在 `/Library/Themes/AODWake iOS27 Icons.theme/IconBundles/<bundleid>.png`（180×180） |

原 2.0 功能全部保留：多壁纸图库卡片轮播（缩放/淡出聚焦）、自定面板（字体 19 种 / 颜色 13 种 / 大小位置压暗滑块 / 日期三档 / 小组件开关 / 景深开关）、电池 / 日历 / 天气小组件、切换动画、轻量心跳性能路径、AOD 像素位移防烧屏、低电量自动关闭、仅充电时启用。

## 二、图标包怎么启用

图标包是标准 SnowBoard / Anemone 主题目录，插件本身不 hook 图标缓存（避免影响 SpringBoard 稳定性）：

1. Sileo 安装 SnowBoard（或 Anemone）。
2. 安装本 deb 后，`/Library/Themes/AODWake iOS27 Icons.theme` 即出现。
3. 打开 SnowBoard → 主题（Themes）→ 勾选 **AODWake iOS27 Icons** → 应用（Apply），注销后生效。
4. 想恢复原生图标：在 SnowBoard 里取消勾选即可。

包含的系统 App（bundle id）：mobilephone、MobileSMS、mobilesafari、camera、mobileslideshow、mobiletimer、weather、mobilecal、mobilenotes、reminders、calculator、Preferences、mobilemail、Music、videos、Maps、DocumentsApp、Health、Passbook、AppStore、iBooks、news、stocks、podcasts、Home、compass、VoiceMemos、MobileAddressBook、FindMy、tips、facetime。
包含的第三方 App：微信（com.tencent.xin）、QQ（com.tencent.mqq）、支付宝、淘宝、京东、拼多多、抖音、微博、哔哩哔哩、小红书、网易云音乐、QQ 音乐、腾讯视频、爱奇艺、优酷、高德地图、百度地图、美团、知乎、钉钉、WPS、王者荣耀、和平精英、快手。第三方 App 的 bundle id 因版本/区服可能略有差异，未命中的会自动保持原图标。

## 三、使用方式

- **首次安装**：没有壁纸时锁屏是系统原生；长按锁屏 0.45 秒（或设置面板按钮）打开图库 →「＋ 新增壁纸」选图 → 自动裁切 + 生成景深前景层 → 新壁纸立即应用，时钟自动变为铺满宽度的粗体大字 + 农历日期行。
- **图库**：左右滑动卡片切换；「自定锁屏」面板实时预览：字体（粗体 · iOS 16 默认）、颜色、时钟大小、时钟位置、壁纸压暗、日期（含农历 / 仅日期 / 隐藏）、小组件、景深；「删除」移除当前壁纸；右上「完成」退出。
- **AOD**：熄屏后自动进入（受总开关、亮度、仅充电、低电量、自动关闭时间约束）；轻触屏幕任意位置立即亮屏并播放开屏动画。
- **锁屏**：时钟位置以原系统时钟中心为锚点（自动避免压到状态栏），可用「时钟位置」滑块上下微调。

## 四、目录结构

```
AODWake/
├── .github/workflows/build.yml      # GitHub Actions：推送后自动编译出 .deb
├── Makefile                         # Theos：tweak AODWake + bundle AODWakePrefs
├── control                          # com.qwenwork.aodwake 3.0.0（替代 com.qwenwork.wallx）
├── Tweak.x                          # Hook：SBBacklightController 三入口 + SBFLockScreenDateView 布局通知
├── AODWakeManager.h / .m            # AOD：熄屏拦截、仿 14 Pro 全天候内容、轻触唤醒、超时关闭、防烧屏位移
├── AWPrefs.h / .m                   # 偏好、颜色、粗体字体 token、日期/农历（1900–2100）、电池
├── AWTheme.h / .m                   # 单张壁纸主题（字体/颜色/大小/位置/日期/压暗/景深/styleVersion 迁移）
├── AWImageUtil.h / .m               # ImageIO 解码缓存、裁切、人脸检测、景深前景生成
├── AWWallpaperStore.h / .m          # 多壁纸存储 + 旧 WallX 迁移
├── AWWeather.h / .m                 # 天气小组件（ipwho.is + open-meteo）
├── AWLockContentView.h / .m         # 内容视图：壁纸/压暗/自动字号粗体时钟/农历日期/小组件/景深/AOD 模式/开屏动画
├── AWLockScreenPresenter.h / .m     # 挂载锁屏、轻量心跳、长按手势、开屏动画触发、Darwin 打开图库
├── AWGalleryViewController.h / .m   # 壁纸图库
├── AWEditorSheetView.h / .m         # 「自定锁屏」面板
├── AWPhotoPickerController.h / .m   # 相册选择器（DCIM）
├── AODWakePrefs.m                   # 设置面板控制器（打开图库 / 注销 / 开关）
├── AODWakePrefs/Info.plist, Root.plist
├── AODWake.plist                    # 注入过滤：仅 SpringBoard
├── layout/
│   ├── DEBIAN/postinst              # 安装后自动注销 SpringBoard
│   ├── Library/PreferenceLoader/Preferences/AODWake.plist        # 设置入口（指向 AODWakePrefs）
│   └── Library/Themes/AODWake iOS27 Icons.theme/IconBundles/*.png  # 55 枚图标
├── .gitignore
└── README.md
```

数据目录：`/var/mobile/Library/Application Support/AODWake/`（`wallpapers.plist`、`walls/`、`weather.plist`）。

## 五、编译与安装

- 仓库：https://github.com/ZMzwzh/AODWake （`main`）。推送或 Actions 页 `Run workflow` 触发 `Build AODWake`：Theos 检出 → `brew install make xz ldid` → `chmod 755 layout/DEBIAN/postinst` → `gmake clean package FINALPACKAGE=1` → 上传 `packages/*.deb` 为产物 `AODWake-deb`。
- 本地有 Theos：`export THEOS=~/theos && make clean package FINALPACKAGE=1`，产物 `packages/com.qwenwork.aodwake_3.0.0_iphoneos-arm.deb`。
- 安装：Filza 点开 deb → Install；或 `dpkg -i` 后 `killall -9 SpringBoard`。依赖只有 `mobilesubstrate`；设置入口需要 PreferenceLoader（没有也不影响锁屏/图库/AOD 功能，只是设置里不显示入口）。

## 六、性能与稳定性

- 0.5 秒轻量心跳：只做弱引用读取、字符串比较与少量 `objc_msgSend`；扫描 `SBFLockScreenDateView` 只在锁屏重新布局（Hook `-layoutSubviews`）或引用失效时进行（最短 1.5 秒间隔）。
- 时钟字号只在文字/宽度/字体变化时重算；图片全部 ImageIO 后台按需解码 + `NSCache`（56 MB 上限）；裁切、人脸检测、景深 PNG 生成在串行后台队列；熄屏 / AOD 期间锁屏层直接跳过更新。
- 所有系统视图引用 `__weak`；`objc_msgSend` 前先 `respondsToSelector:`；UI 更新全部回主线程。
- 设置面板的「打开壁纸图库」跨进程只发 Darwin 通知，不常驻；退出设置后由图库接管。

## 七、已知限制与排查

- **未上真机验证**：只完成编译、链接、打包与解包校验。若 12.5.7 的锁屏层级与预期不同，症状是时钟不对齐/重叠 → 调「时钟位置」或在设置中关闭「启用锁屏壁纸与自定义时钟」恢复原生；开「输出诊断日志」查看 `[AODWake]` 记录（`lock scan:`、`AOD entered ... timeout=60s`、`AOD wake gesture (touch-down)`、`gallery presented` 等）。
- **iPhone 6 是 LCD 屏**：AOD 是「极低背光 + 压暗壁纸」模拟，比真正熄屏耗电，默认 1 分钟无操作自动关闭；不存在 OLED 烧屏，防烧屏位移用于减少 LCD 残影/背光老化。
- **AOD 自动关闭后是真正黑屏**：此时触控芯片不工作，需按 Home / 电源键点亮；点亮后回到正常锁屏（带开屏动画），再次熄屏会重新进入 AOD。
- **景深是近似**：基于人脸椭圆的羽化前景层，非像素级抠图；无人像或人像不在时钟附近时该开关置灰。
- **通知**：仍是 iOS 12 原生位置（未改成 iOS 16 底部/叠放/计数，避免动通知中心导致不稳定）；大时钟较高时第一条通知可能与小组件行接近，可用「时钟位置」上移或隐藏日期/压小字号。
- **图标包**：第三方品牌图标为原创重绘（非官方素材），仅供个人美化；需要 SnowBoard / Anemone 才会生效；第三方 bundle id 未命中的 App 保持原图标。
- **恢复原生**：设置里关闭「启用锁屏壁纸与自定义时钟」和「启用全天候显示」；卸载：Sileo/Filza 卸载 `AODWake · 锁屏壁纸与全天候` 或 `dpkg -r com.qwenwork.aodwake`，图标主题随包移除（若 SnowBoard 仍勾选需手动取消）。
