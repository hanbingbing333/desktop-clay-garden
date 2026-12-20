# 桌面陶土花园 · Desktop Clay Garden

> A clay-style desktop companion for macOS — water tiny potted plants, watch them grow over 70 days, and pet the cats while you work.

把陶土手作感带到电脑桌面：四盆植物从空盆种子开始，浇水破土、每 7 天长一阶、70 天长成成熟盆栽；两只小猫可以摸、可以拖、会眯眼冒爱心，也会自己睡着。桌面不只是放文件的地方，也可以养一点慢慢生长的东西。

![封面](docs/images/cover.png)

## 在线体验

网页互动版（直接打开就能玩）：https://muse.ai/s/zhuo-mian-tao-tu-hua-yuan-qh6xxxccwxwbeg/YWbYdysBlUc8D_cTMaa2-FvRYQJw_tWyafjWzN2-gZk

## 主角们

- **四盆植物**：两棵小松树、禄根、龟背竹、粉色彩叶芋
- **两只小猫**：孟加拉猫和蓝猫，可摸、可拖动、会睡觉

![植物浇水](docs/images/plants-watering.png)
![小猫](docs/images/cats.png)

## 70 天成长

从种子到成熟盆栽，每 7 天一个新阶段，共十阶段：

![七十天成长图谱](docs/images/growth-70days.png)

更长线的 180 天版本：

![180天成长](docs/images/growth-180days.png)

## 功能（macOS 原生版 v2.0.2）

- 37 款内置收藏（植物与摆件），植物库搜索、勾选显示、透明 PNG 导入
- 浇水与 70 天成长系统，养护记录本地持久化
- 拖动、盆器碰撞推挤、松手下落，40%–300% 桌面大小缩放
- 专注计时（5/15/25/45 分钟）、枯山水耙沙、操作音效
- 菜单栏应用（macOS 13+），位置与记录保存在本机
- 注：v1.7 起植物动画已关闭（静态显示），v2.0.2 移除了破碎效果

## 构建（macOS）

需要 Apple Command Line Tools（`xcode-select --install`）：

```bash
bash build.sh
```

产物在 `dist/陶土桌面花园.app`，通用架构（arm64 + x86_64），本地临时签名（ad-hoc），未做 Apple 公证，首次打开可能需要在系统设置中允许。

### 素材说明（重要）

原生版运行需要 `Assets/` 下 39 张 PNG（`plant-0.png` … `plant-36.png`、`drop.png`、`parts.png`）和 3 个 WAV 音效（`tap.wav`、`land.wav`、`sand.wav`）。**这批素材二进制尚未随仓库发布**，目前仓库里只有素材清单 `Assets/manifest.json`（含每张图的 SHA-256 与字节数）和音效设计说明 `AudioDesign.md`。素材补齐前，`build.sh` 无法打出完整可运行的 App；网页版可直接体验完整玩法。App 图标（.icns）也尚未定义。

## AI 与人工分工

- **AI**：生成全部陶土风素材与 70 天成长图谱，辅助编写 Swift 代码
- **人工（作者）**：创意、美术方向、植物与小猫造型、逐张筛选核对素材一致性、成长与互动规则设计、代码落地与调试

方法是：AI 生成素材、设计师控制审美、代码赋予生命。

## 仓库结构

```
Sources/        Swift 源码（AppKit，无第三方依赖）
Info.plist      应用配置
build.sh        构建脚本
AudioDesign.md  音效设计说明
Assets/         素材清单（manifest.json，二进制待补齐）
docs/images/    展示图与成长图谱
docs/原版README.md  开发过程原始记录
```

## 作者

谢涵冰（Hanbing Xie）——集成设计背景，纽约学习 8 年，现从事跨境电商视觉设计。创意来自自己养的两棵小松树。
