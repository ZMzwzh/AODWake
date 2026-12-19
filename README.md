# AODWake 2.0 —— iOS 16 风格锁屏 + AOD 常亮（已合并 WallX）

面向 **iPhone 6 / iOS 12.5.7（rootful，arm64，Amethyst + Sileo）** 的 SpringBoard 插件（Theos 工程，GitHub Actions 云编译）。

2.0.0 把原来的 **AODWake**（模拟全天候显示 + 双击唤醒）和 **WallX**（锁屏壁纸 / 时钟自定义）合并成一个插件，并按 iOS 16 锁屏的思路重写：

- 多张锁屏壁纸 + 壁纸图库（长按锁屏进入）
- 每张壁纸独立保存自己的时钟字体、颜色、大小、位置、日期样式、压暗、景深开关
- 时钟下方小组件：电池、日历、天气
- 人像景深（近似）：人脸区域前景层盖在时间之上
- 切换壁纸 / 进入图库 / 退出图库都带过渡动画
- 完全重写性能路径：不再每 0.25 秒遍历整棵视图树，改为「0.5 秒轻量心跳 + 事件驱动重扫」
- AOD 增加防烧屏像素位移，并沿用当前壁纸的时钟字体与颜色

---

## 一、功能清单（对照 iOS 16 锁屏）

| iOS 16 特性 | 本插件实现 | 说明 |
| --- | --- | --- |
| 多个锁定屏幕、轻松切换 | ✅ 壁纸图库（横向卡片）+ 长按锁屏打开 | 左右滑动卡片切换，选中即生效；卡片有缩放 / 透明度聚焦动效 |
| 从相册添加壁纸 | ✅「＋ 新增壁纸」 | 自带相册选择器，直接读取 `/var/mobile/Media/DCIM`（以及 `/var/mobile/Documents/AODWake/`），不弹相册权限框；选中后自动裁成 750×1334 |
| 删除壁纸 | ✅「删除」按钮（带确认） | 删除最后一张后锁屏恢复系统原生外观（等于临时关闭壁纸覆盖） |
| 自定字体样式 | ✅ 17 种内置字体（细体 / 超细 / 苹方 / 几何 / 衬线 / 古典 / 手写 / 花体…） | 每个字体块直接用该字体渲染「12:30」预览，点一下即换 |
| 自定颜色 | ✅ 13 种预设色（白 / 银 / 暖白 / 黄 / 橙 / 粉 / 紫 / 天蓝 / 蓝 / 薄荷 / 绿 / 红 / 墨黑） | 颜色同时作用于时间、日期与文字阴影 |
| 时钟大小 / 位置 / 壁纸压暗 | ✅ 面板内三条滑块 | 位置以 375 宽度为基准，范围 −90 ~ +90 |
| 日期样式 | ✅ 日期 · 星期 / 仅日期 / 隐藏 | 中文环境显示「12月19日 星期六」等，自动跟随系统 12/24 小时制 |
| 小组件（电池、日历、天气） | ✅ 时钟下方三个胶囊：`电量 82%`、`12月19日 周六`、`☀ 12°` | 电池/日历离线可用；天气通过 `ipwho.is`（IP 定位）+ `open-meteo`（当前气温）获取，30 分钟刷新一次，无网络或失败时自动隐藏；面板与「设置」里都能开关 |
| 照片主体置于时间之前（景深） | ⚠️ **近似实现** | 添加壁纸时用 `CIDetector` 检测人脸，把「人脸 + 颈部/肩部」的椭圆区域羽化成透明前景层（`_fg.png`），盖在时钟之上，形成人像在时间前面的效果；未检测到可与人脸重叠的人像时开关置灰。真正像素级抠发丝的景深需要 A12 及以上神经引擎，iPhone 6 做不到 |
| 通知出现在锁定屏幕底部 / 列表 / 叠放 / 计数视图 | ❌ 未改动，保持 iOS 12 原生通知 | 重排系统通知中心风险高，本版本刻意不碰；时钟位置默认对齐原系统时钟区域，尽量避免与通知重叠（可用「时钟位置」滑块微调） |
| 切换 / 退出动画 | ✅ 新壁纸 0.35s 淡入 + 时钟样式 CrossDissolve；图库卡片随滚动缩放淡出；退出图库时整体缩小淡出并交叉淡入新壁纸 | 全部用 UIView / CALayer 动画，无额外渲染负担 |

原 AODWake 功能全部保留：

- 熄屏拦截（`SBBacklightController`）→ 极低背光 + 黑底 AOD 时钟（AOD 亮度三档、仅充电时启用、低于 20% 且未充电自动关闭）
- 双击 AOD 画面任意位置唤醒回正常亮度锁屏
- AOD 时钟沿用当前壁纸的字体和颜色（变暗显示）
- **新增防烧屏**：AOD 每 60 秒整体平移 3–4 像素（8 个位置循环），可在设置中关闭

---

## 二、使用方式

1. 安装 deb（见第五节），SpringBoard 会自动注销重载。
2. **首次安装**：还没有任何壁纸 → 锁屏与系统原生一致。长按锁屏空白处 0.45 秒 → 打开壁纸图库。
3. 图库里：
   - **左右滑动**卡片切换壁纸（松开停稳即选中并保存）；卡片下方标注「壁纸 N · 当前」。
   - **＋ 新增壁纸**：进入照片选择器（最新照片在最前），点一张 → 自动裁切、生成缩略图、检测人脸/生成景深前景层 → 新卡片加入并选中。
   - **自定锁屏**：底部弹出面板，顶部卡片就是实时预览；点「完成」或点面板外收起并保存。
   - **删除**：确认后删除当前卡片（包括图片、缩略图、景深前景文件）。
   - 右上角**完成**退出图库。
4. 设置 → **全天候显示与双击唤醒**：AOD 开关/亮度、双击唤醒、提示文字、锁屏壁纸总开关、长按图库开关、三个小组件开关、AOD 像素位移防烧屏、诊断日志。

> 老用户：如果之前装过 WallX 1.0.0，它的 `lock.jpg` 和旧偏好会在首次加载时自动迁移为第一张壁纸；`control` 里已写 `Conflicts / Replaces / Provides: com.qwenwork.wallx`，用 Sileo/Filza 覆盖安装会替换旧 WallX。若用 `dpkg -i` 手动装，请先卸掉旧 WallX，避免两个插件同时绘制锁屏。

---

## 三、目录结构

```
AODWake/
├── .github/workflows/build.yml      # GitHub Actions：推送后自动编译出 .deb
├── Makefile                         # Theos：arm64 / 最低 iOS 12.0 / ARC
├── control                          # 包元信息（com.qwenwork.aodwake 2.0.0，替代 com.qwenwork.wallx）
├── Tweak.x                          # Logos Hook：SBBacklightController 三入口 + SBFLockScreenDateView 布局通知
├── AODWakeManager.h / .m            # AOD 状态机：熄屏拦截、AOD 窗口、双击唤醒、防烧屏位移
├── AWPrefs.h / .m                   # 偏好读写、颜色/字体、日期格式、电池、路径工具
├── AWTheme.h / .m                   # 单张壁纸的主题模型（字体/颜色/大小/位置/日期/压暗/景深）+ 可选字体与颜色
├── AWImageUtil.h / .m               # ImageIO 解码缓存、裁切缩放、人脸检测、景深前景生成
├── AWWallpaperStore.h / .m          # 多壁纸存储（wallpapers.plist + walls/）+ 旧 WallX 迁移
├── AWWeather.h / .m                 # 天气小组件数据源（ipwho.is + open-meteo）
├── AWLockContentView.h / .m         # 可复用锁屏内容视图：壁纸/压暗/时钟/日期/胶囊小组件/景深/动画/AOD 模式
├── AWLockScreenPresenter.h / .m     # 挂载到锁屏、轻量心跳、长按手势、原生时钟隐藏与对齐
├── AWGalleryViewController.h / .m   # 壁纸图库（卡片轮播、缩放聚焦、新增/删除/自定入口、HUD/Toast）
├── AWEditorSheetView.h / .m         # 「自定锁屏」底部面板
├── AWPhotoPickerController.h / .m   # 相册选择器（DCIM 网格）
├── AODWake.plist                    # 注入过滤：仅 SpringBoard（Theos 打包时自动装到 DynamicLibraries）
├── layout/
│   ├── DEBIAN/postinst              # 安装后自动注销 SpringBoard
│   └── Library/PreferenceLoader/Preferences/AODWake.plist   # 设置面板（纯 plist）
├── .gitignore
└── README.md
```

数据目录（设备上）：`/var/mobile/Library/Application Support/AODWake/`

- `wallpapers.plist`：`{ version, current, items: [ {identifier, file, font, color, scale, offsetY, dim, dateStyle, depth, depthAvailable, createdAt}, … ] }`
- `walls/<uuid>.jpg`（750×1334 主图）、`<uuid>_thumb.jpg`（360×640 缩略图）、`<uuid>_fg.png` / `<uuid>_fg_thumb.png`（景深前景层）
- `weather.plist`：天气缓存

---

## 四、编译（本机无 macOS，用 GitHub Actions）

仓库：https://github.com/ZMzwzh/AODWake （`main` 分支）。

- 推送 / Actions 页点 `Run workflow` 即触发 `Build AODWake`：
  克隆 `theos/theos` 与 `theos/sdks`（稀疏检出 `iPhoneOS14.5.sdk`）→ `brew install make xz ldid` → `chmod 755 layout/DEBIAN/postinst` → `gmake clean package FINALPACKAGE=1` → 上传 `packages/*.deb` 为产物 `AODWake-deb`。
- 本地有 Theos（macOS / Linux / WSL）时：

```bash
export THEOS=~/theos
cd AODWake
make clean package FINALPACKAGE=1
# 产物：packages/com.qwenwork.aodwake_2.0.0_iphoneos-arm.deb
```

---

## 五、安装

- **Filza**：把 `.deb` 传到手机，点开 → Install。
- **Sileo / Zebra**：把 `.deb` 放到 `/var/mobile/Documents/` 用 Sileo 打开安装。
- **SSH**：

```bash
scp com.qwenwork.aodwake_2.0.0_iphoneos-arm.deb root@<手机IP>:/var/mobile/Documents/
# 手机上：
dpkg -i /var/mobile/Documents/com.qwenwork.aodwake_2.0.0_iphoneos-arm.deb
killall -9 SpringBoard
```

依赖只有 `mobilesubstrate`；设置面板需要 PreferenceLoader（没有面板不影响锁屏功能，长按图库与所有自定都在锁屏内完成）。

卸载：Sileo/Filza 卸载 `AOD Wake · WallX 锁屏壁纸`，或 `dpkg -r com.qwenwork.aodwake`。数据目录不会自动删除，如需彻底清理可手动删 `/var/mobile/Library/Application Support/AODWake`。

---

## 六、性能与稳定性设计（针对之前「卡顿」的整改）

| 旧 WallX 的做法 | 2.0.0 的做法 |
| --- | --- |
| 0.25s 定时器每 tick 递归遍历所有窗口的全部子视图找 `SBFLockScreenDateView` | 只在「首次 / 锁屏重新布局（Hook `SBFLockScreenDateView -layoutSubviews`）/ 引用失效」时扫描，其余 tick 只读弱引用；扫描最短间隔 1.5s |
| 每 tick 都 `sizeToFit`、改约束、`addSubview`/`bringSubviewToFront`、重设图片 | 文本变了才改 label；只有主题变化（`store.revision` 变化）才重新应用主题与图片；层级只在必要时调整（每 5 秒对账一次） |
| 每 tick 重读全部偏好并重建 `NSDateFormatter` | 偏好只在用到时读取；`NSDateFormatter` 全局缓存复用 |
| 每 tick `[UIImage imageWithContentsOfFile:]`（主线程同步解码） | ImageIO 后台按需解码 + `NSCache` 缓存（主图 ≤1400px、缩略图 ≤520px、相册缩略图 220px、上限 56MB）；裁切/人脸检测/景深生成全在串行后台队列 |
| 无壁纸 / 无锁屏时也全速空转 | 真正熄屏（`isDisplayAsleep`）或 AOD 运行时锁屏层直接 `return`；锁屏不可见时每 tick 只做一次可见性判断 |
| — | 图库打开时禁用自动锁屏（`idleTimerDisabled`），退出恢复；图片全部限制尺寸，避免 Jetsam |

其它稳定性措施：所有系统视图引用均为 `__weak`；所有 `objc_msgSend` 调用前先 `respondsToSelector:`；所有 UI 更新切回主线程；对系统视图只隐藏/恢复原生时钟与日期标签，不删除不改约束。

---

## 七、已知限制与排查

- **未在真机验证**：当前只在 GitHub Actions 上完成编译、链接、打包与解包校验；锁屏私有视图（`SBFLockScreenDateView` 及其内部 `SBUILegibilityLabel`）在 12.5.7 上的实际层级/位置若与 12.4 有差异，表现可能是「时钟没对齐」或「自定义时钟重叠/重复」→ 先把「时钟位置」调回 0，或关闭「启用锁屏壁纸」恢复原生；打开诊断日志看 `[AODWake] lock scan:` 与 `gallery presented` 记录。
- **AOD 是 LCD 模拟**：背光常亮会明显更耗电，默认开「低电量自动关闭」，建议先用「仅充电时启用」。iPhone 6 是 LCD，不存在 OLED 烧屏；「像素位移」用于减少 LCD 残影/背光老化。
- **黑屏双击唤醒不存在**：双击唤醒只在 AOD 常亮画面上有效；完全黑屏时仍靠 Home / 电源键。
- **景深是近似**：人脸椭圆羽化前景，不是像素级分割；只对正脸/清晰人像效果较好；可在面板中关闭。
- **天气**：需要外网访问 `ipwho.is` 与 `api.open-meteo.com`，按 IP 定位（不弹定位权限）；离线时沿用上次缓存，从未成功则隐藏该胶囊。
- **性能**：A8 上首次生成壁纸（裁切 + 人脸检测 + 景深 PNG）大约需要零点几到 1 秒，此时有「正在生成壁纸…」提示；若长时间卡在该提示，说明图片过大或内存紧张，可换小一点的图片重试。
- **恢复方法**：设置里关掉「启用锁屏壁纸与自定义时钟」即可立刻回到系统原生锁屏；卸插件或删 `/Library/MobileSubstrate/DynamicLibraries/AODWake.dylib` 后 `killall -9 SpringBoard` 可彻底恢复。
