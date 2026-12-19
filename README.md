# AODWake — 全天候显示（AOD）+ 双击屏幕唤醒

面向 **iPhone 6 / iOS 12.5.7 / Amethyst（rootful 越狱，iphoneos-arm，arm64）** 的 SpringBoard 插件（Theos 工程）。

- 锁屏熄屏时不再真正黑屏，而是以**极低背光**保持显示：大号细体时钟、日期、电量图标与百分比（黑底，模仿 iOS 16 全天候显示布局）。
- 在 AOD 画面上**双击屏幕任意位置**即恢复到正常亮度的锁屏；之后用 Touch ID / 密码解锁。
- 纯 plist 设置面板：系统「设置 → 全天候显示与双击唤醒」，可调亮度、仅充电启用、低电量自动关闭、显示项、诊断日志等。

> 本工程是完整源码 + GitHub Actions 自动打包配置。**当前环境（Windows，无 macOS / Theos / 真机）没有编译出 `.deb`，也无法上机验证**，请按下面步骤用 GitHub Actions 编译后安装，并先阅读「硬件限制与风险」。

---

## 一、先看这里：iPhone 6 的硬件限制与实现原理

| 需求 | iPhone 6 的真实情况 | 本插件的做法 |
| --- | --- | --- |
| 全天候显示 | iPhone 6 是 **LCD 屏**，没有 iPhone 14 Pro 之后 OLED 的「1Hz 低功耗常显」硬件 | 在系统请求熄屏时**接管背光**：不把背光降到 0，而是改为极低系数（默认 0.035，可在设置中调为 0.06 / 0.10），并用一个全屏黑色 `UIWindow` 盖在锁屏上方显示时钟/日期/电量。系统仍认为屏幕已熄灭，设备保持锁屏状态 |
| 双击屏幕唤醒 | 黑屏熄屏时 iPhone 6 的触控芯片不工作，**不存在**类似 iPhone X 之后的「黑屏双击唤醒」 | 双击唤醒作用在 **AOD 常亮画面**上：双击 → 调用 `SBBacklightController` 的唤醒接口恢复到正常亮度锁屏。黑屏状态下仍用 Home / 电源键唤醒（系统原生行为） |

**代价（务必知晓）**

- 这是「假 AOD / 环境屏」：屏幕背光一直亮着，只是很暗。iPhone 6 电池 1810 mAh，长时间常亮会比正常熄屏**明显更耗电**（预计每小时多消耗可观电量，具体取决于电池健康度与亮度档位；建议先用「仅充电时启用」观察一晚）。
- LCD 长期低亮显示静态画面可能有轻微残影/背光老化，建议使用「极暗」档并避免长期插电常亮；插件默认开启「电量低于 20% 且未充电时自动关闭 AOD」。
- **依赖 SpringBoard 私有方法**（`SBBacklightController` 的 `_animateBacklightToFactor:duration:source:silently:completion:`、`setBacklightFactor:source:`、`turnOnScreenFullyWithBacklightSource:`，以及 `SBLockScreenManager` 的 `isUILocked`）。这些接口按 iOS 12 的公开逆向资料编写，但**未在本机编译、未上真机验证**；如果某个入口在 12.5.7 上名称或行为不同，表现可能是「AOD 不触发」或「双击无反应」，而不是崩溃；极端情况下若 SpringBoard 异常，处理方式见「常见问题」。

---

## 二、目录结构

```
AODWake/
├── .github/workflows/build.yml      # GitHub Actions：推送后自动编译出 .deb
├── Makefile                         # Theos 配置：arm64 / 最低 iOS 12.0 / ARC
├── control                          # deb 元信息（包名 com.qwenwork.aodwake）
├── Tweak.x                          # Logos Hook：SBBacklightController 三个入口
├── AODWakeManager.h / .m            # 状态机 + AOD 界面（时钟/日期/电量/提示）+ 双击手势
├── AODWake.plist                    # 注入过滤：仅 SpringBoard（Theos 打包时自动装到 /Library/MobileSubstrate/DynamicLibraries/）
├── layout/
│   └── Library/PreferenceLoader/Preferences/AODWake.plist       # 设置面板（纯 plist）
├── .gitignore
└── README.md
```

## 三、用 GitHub Actions 编译（不需要 Mac）

1. 在 GitHub 新建一个仓库（公开/私有均可）。
2. 把本目录**全部内容**推到仓库根目录（注意 `.github` 是隐藏目录，要一起上传）。
   - 用网页上传时如果 `.github` 传不上去：在仓库页 `Add file → Create new file`，文件名填 `.github/workflows/build.yml`，粘贴本目录同名文件内容后提交即可。
   - 或者用 GitHub Desktop / 命令行：
     ```bash
     cd AODWake
     git init
     git add -A
     git commit -m "init AODWake"
     git branch -M main
     git remote add origin https://github.com/<你的用户名>/<仓库名>.git
     git push -u origin main
     ```
3. 打开仓库的 **Actions** 标签页，等待 `Build AODWake` 运行完成（也可点 `Run workflow` 手动触发）。
4. 进入本次运行记录，在页面底部 **Artifacts** 下载 `AODWake-deb`，解压得到：
   `com.qwenwork.aodwake_1.0.0_iphoneos-arm.deb`

CI 流程：克隆 `theos/theos` 与 `theos/sdks`（稀疏检出 `iPhoneOS14.5.sdk`）→ `brew install make xz ldid` → `gmake clean package FINALPACKAGE=1` → 上传 `packages/*.deb`。

> 若 `theos/sdks` 稀疏检出失败：把 `build.yml` 里 `sparse-checkout: iPhoneOS14.5.sdk` 一行删掉改成全量检出，或换成 `iPhoneOS16.5.sdk`。
> 若 `macos-latest` 镜像变化导致 `brew install` 报错：把 `brew install make xz ldid` 改成分别执行或删掉已预装的包。

本地有 Theos 时（macOS / Linux / WSL）：

```bash
export THEOS=~/theos
cd AODWake
make clean package FINALPACKAGE=1
# 产物：packages/com.qwenwork.aodwake_1.0.0_iphoneos-arm.deb
```

## 四、安装到手机

任选其一（与之前 HelloTweak 相同）：

- **Filza**：把 `.deb` 传到手机，在 Filza 中点击 `.deb` → Install。
- **Sileo / Zebra**：把 `.deb` 放到 `/var/mobile/Documents/` 后用 Sileo 打开安装（需已安装 `PreferenceLoader`，Sileo 里搜一下即可）。
- **SSH**：
  ```bash
  scp com.qwenwork.aodwake_1.0.0_iphoneos-arm.deb root@<手机IP>:/var/mobile/Documents/
  # 手机上：
  dpkg -i /var/mobile/Documents/com.qwenwork.aodwake_1.0.0_iphoneos-arm.deb
  killall -9 SpringBoard
  ```

安装后文件位置：

- `/Library/MobileSubstrate/DynamicLibraries/AODWake.dylib` 及 `AODWake.plist`
- `/Library/PreferenceLoader/Preferences/AODWake.plist`

如安装后没有自动注销，请手动重启 SpringBoard（`killall -9 SpringBoard` 或重新越狱/重启）。

## 五、使用与验证

1. 安装并注销后，点亮手机、解锁再按电源键锁屏（或等它自动锁屏）。
2. 正常熄屏流程被接管：屏幕不会全黑，而是变成**黑底大字时钟 + 日期 + 底部电量 + 小字「双击屏幕唤醒」**。
3. 在 AOD 画面上**双击屏幕**：恢复到正常亮度的锁屏，随后 Touch ID / 密码解锁。
4. 在 AOD 画面按 **Home 键 / 电源键**：同样回到正常锁屏（系统原生唤醒，插件会自动撤下 AOD 画面）。
5. 打开「设置 → 全天候显示与双击唤醒」，可实时调整（下一次熄屏 / 约 10 秒内生效，无需注销）：

| 设置项 | 默认 | 说明 |
| --- | --- | --- |
| 启用全天候显示 | 开 | 总开关。关闭后熄屏恢复为系统原生黑屏 |
| AOD 屏幕亮度 | 极暗（0.035） | 可选 较暗（0.06）/ 微亮（0.10） |
| 仅充电时启用 AOD | 关 | 打开后只有插电时才进入 AOD，最省电 |
| 电量低于 20% 且未充电时关闭 AOD | 开 | 触发时直接真正熄屏 |
| 显示日期 / 显示电量 | 开 / 开 | 控制 AOD 画面元素 |
| 双击 AOD 屏幕唤醒 | 开 | 关闭后 AOD 下双击无效，只能用 Home / 电源键唤醒 |
| 显示「双击屏幕唤醒」提示文字 | 开 | AOD 底部那行小字 |
| 输出诊断日志 | 关 | 打开后在系统日志输出 `[AODWake]` 前缀信息（Mac 的 Console.app 或 `idevicesyslog` 查看） |

## 六、常见问题 / 排错

| 现象 | 排查 |
| --- | --- |
| 设置里找不到「全天候显示与双击唤醒」 | 确认 Sileo 已装 `PreferenceLoader`；确认 `/Library/PreferenceLoader/Preferences/AODWake.plist` 存在；杀掉设置 App 重开 |
| 锁屏熄屏后还是黑屏，没有 AOD | 确认 Sileo 已安装 `AOD Wake`；确认 `/Library/MobileSubstrate/DynamicLibraries/AODWake.dylib` 在；设置里开关为开（ChargingOnly 时需插电；电量 <20% 且未充电会被自动关闭）；重启 SpringBoard 再试 |
| 想确认卡在哪一步 | 先在设置里打开「输出诊断日志」，锁屏一次后看日志：`[AODWake] intercept backlight-off request ...` 出现说明熄屏被接管；`AOD entered` 说明界面已弹出；若一条都没有，说明 12.5.7 的熄屏入口与预期不同，把日志发给开发者调整 Hook |
| AOD 亮了但双击没反应 | 确认「双击 AOD 屏幕唤醒」为开；看日志是否有 `double tap detected -> waking`；可先试 Home 键是否能正常亮屏 |
| 双击后只恢复了一瞬间又变暗 | 说明原生唤醒接口未生效、走了后备设置亮度；看日志 `wake fallback`，把日志发给开发者 |
| 耗电太快 | 改用「极暗」档、打开「仅充电时启用 AOD」、或不用时关闭总开关 |
| 卸载 | Sileo 中卸载 `AOD Wake`，或 `dpkg -r com.qwenwork.aodwake` 后 `killall -9 SpringBoard`；或 Filza 删除上述两个 dylib 文件 + 设置 plist 后重启 |

**如果安装后出现持续注销 / 白苹果 / 无法进桌面**：长按电源 + Home 强制重启；用 Amethyst 重新越狱时选择不加载插件（或借助 SSH / Filza）删除 `/Library/MobileSubstrate/DynamicLibraries/AODWake.dylib` 与 `AODWake.plist`，再重启即可恢复。

---

## 七、实现说明（给想继续改的人）

- `Tweak.x` Hook `SBBacklightController`：
  - `-_animateBacklightToFactor:duration:source:silently:completion:` 与 `-setBacklightFactor:source:`：当请求的 `factor <= 0.02`（熄屏）且满足条件（总开关开、设备处于锁屏 `isUILocked`、电量/充电条件满足）时，把 `factor` 换成环境亮度系数并异步进入 AOD；否则原样透传，并记录正常亮度（用于后备唤醒）。
  - `-turnOnScreenFullyWithBacklightSource:`：系统/硬件唤醒入口，通知管理器撤下 AOD。
  - 插件自己发起的背光调用通过 `insideHijackedCall` 标记透传，避免递归接管；`suppressHijack` 用于退出 AOD 时真正熄屏或唤醒。
- `AODWakeManager`：
  - AOD 界面窗口层级 `UIWindowLevelAlert + 100`，全屏黑色，不抢 key window；`UITapGestureRecognizer`（2 击）触发 `aw_wakeFromAOD` → 调用 `turnOnScreenFullyWithBacklightSource:0`，1.2 秒后若背光仍 <0.03 则用记录的亮度强制恢复。
  - 0.5 秒定时器刷新时间（仅在文本变化时写 label）、约每 10 秒刷新电量并复查条件；进入 3 秒后若发现 `backlightFactor` 明显高于环境亮度（系统通过未 Hook 到的路径点亮了屏幕），自动退出 AOD。
  - 界面全部代码绘制（含电池图标 `CoreGraphics`），无图片资源，避免 @2x/@3x 适配问题。
- 偏好域 `com.qwenwork.aodwake`，用 `CFPreferences` 读取，与 PreferenceLoader plist 中的 `defaults` 一致。

## 八、可扩展方向

- 想在 AOD 上显示通知图标/未读数量、充电闪电动画、整点冒号闪烁：在 `AODOverlayView` 里扩展即可。
- 想要横屏 AOD：`AODOverlayViewController` 已允许旋转，`AODOverlayView -layoutSubviews` 按 `bounds` 自适应。
- 如果日志显示熄屏入口不是这两个方法：把日志里的调用栈/方法名补进 `Tweak.x` 的 `%hook SBBacklightController` 即可。
