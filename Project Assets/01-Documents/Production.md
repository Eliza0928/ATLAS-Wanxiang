# ATLAS · 万象居所 | v1.0.2 制作记录

## 2026-12-13 · 三间居所的视觉更新

在已有 v1.0.1 完整发布工程继续制作，保留原 Windows 包和源码包。房间布局、驾驶舱朝向、动作键位、任务和存档协议保持原样。入口的水平视角向左转约 13°，能源灯初始位置移到舱体左边，右墙增加一枚不带碰撞的星轨图案。花园右侧花瓣外移约 1 米，碰撞与网格同步。查看[同机位实机对照](../../Previews/Atmosphere/Compare.html)。

### 用肉眼看懂本轮调整

- 观星站先看亮暗。参考 [NASA 的空间站极光摄影](https://science.nasa.gov/earth/earth-observatory/purple-haze-aurora/)，用程序生成两层缓慢流动的青紫色光带。按 L 关灯可检查窗外轮廓。参考照片没有打包进游戏，颜色强度是艺术选择。
- 深海先看层次。[《ABZÛ》美术创作讲座](https://www.gdcvault.com/play/1024409/Creating-the-Art-of-ABZ)讨论了水下光照与大气效果。这里让鲸和前景灯串保持明暗差异，调整了上方光束、水纹和床头暖光。按 G 可对照注水与排水。
- 花园先看遮挡。让右边花瓣框住书桌，让树影落在左墙。枝头花簇使用单个 MultiMesh，在流畅模式关闭。按 Caps Lock 检查天气，按 F8 检查画质。可从 [Godot 环境与后期](https://docs.godotengine.org/en/stable/tutorials/3d/environment_and_post_processing.html)了解天空光、色调映射、环境光遮蔽和辉光。
- [《万相回旋》](https://github.com/SherwinJing/wanxiang-gallery#readme)里反复出现的蓝兔提供了跨场景的线索。ATLAS 沿用自有的沙漏轮廓、青色光环和星轨图案，未使用对方的模型、音乐或贴图。

### 验证

Windows x64，Godot 4.7.2，Forward+ / D3D12，Intel Arc，Python 3.12.14。25 项无窗口检查和单独的驾驶舱图形测试通过。运行包在隔离的临时存档环境中启动。固定时间步实机截图只用于检查画面，未测量长期帧率。没有测试其他平台。跨平台重导入仍需要下方提到的原始美术文件。

用 Godot 运行 `--path "Godot Project/atlas-glitch" --windowed --resolution 1440x810 --fixed-fps 60 --audio-driver Dummy --disable-vsync --script res://tests/capture_atmosphere.gd -- <输出目录>` 可复拍。同一脚本加 `detail` 参数可复核熄灯、窗外与重力翻转。制作过程仅使用本地模型、脚本、程序材质和已有资源，没有付费生成。

## v1.0.1 归档记录

2026-12-13 · Windows x64 本地试玩版

## 版本和范围

开发基线为 [v1.0.0](https://github.com/Parker-7/Atlas-Glitch/releases/tag/v1.0.0) 的独立源码附件和 Windows x64 安装包。Git 标签本身只有说明。初始的 ATLAS-Team-v003(1) 保留在原位。此分支没有合入该目录中另行迭代的深海样板和未交付原始模型。

| 文件 | SHA-256 |
| --- | --- |
| Atlas-Glitch-Source-v1.0.0.zip | 44e3ee34dd20599867a475675669b1b910912c7354bd2d53a659acceb7a4c516 |
| Atlas-Glitch-Windows-x64-v1.0.0-Setup.exe | e2514c0f1512597f87cd58f33ccf2cfb8b2399b9da4f42f88d0f9a66f00dbdeb |
| Windows 试玩包内 ATLAS.pck | 43084795fb843bd15dff7151c0bb0cb2ac02ebc09f9f5477d75511401b0607a9 |

原始 ZIP 缺失的美术和声音来自同版安装包，保存在 release_assets.pck。保留原署名 Credits.txt、源码的 UID 和导入资源映射。三张选房预览取自同一工程的实机画面，新增星环由 Godot 生成。没有调用付费服务。源码交接包包含运行资源包，常规 Git 跟踪排除大体积 PCK、构建产物和本地缓存。ASSET-REGISTRY.csv 只盘点目录中可直接读取的工程资产，不替代美术团队主库存档。

## 本轮体验目标

参赛版中，各房间已经有玩法，但离开驾驶舱、兑换星图、摆好茶杯之后，玩家需要自己猜测下一站。这一轮以能否独立完成三个小目标、回到居所看到变化为判断依据。没有收到评委反馈，无法据此推断比赛结果。

| 房间 | 动作 | 读取的进度 |
| --- | --- | --- |
| 深海共生舱 | 腕端定位后到投喂点喂鱼 | 观察记录、已换的居民星图，或旧日常图鉴中的狮子鱼记录 |
| 轨道观星站 | 进入驾驶舱、关舱，清理一颗陨石 | 累计清理数 |
| 云端花园 | 将免费茶杯或其他藏品放在书桌 | 当前陈列物 |

三项顺序不限。三枚印记集齐后，选房界面点亮三境纪念章，三只沙漏上方出现带彩色轨珠的星环。进度直接读取已有房间存档，兑换、切房和重启不会重复发放。存档目录为 %APPDATA%\Godot\app_userdata\Atlas Glitch，与参赛版共用。记忆灯和合照保持为会话内的可选互动，复位或退出后重来。未增加强制开门、线上交易或正式剧情。

## 验收和边界

- Windows，Intel Arc，Godot 4.7.2.stable.official.ed1daf0bf，D3D12 Forward+，Jolt。清单使用 Python 3.12.14。核对了 Blender 5.2.0 LTS，未重做模型。
- 发布源码的主场景由加载页启动。Godot 首次导入、Windows 程序无窗口启动、D3D12 三房初始化和 25 个测试脚本通过。见 [测试记录](Checks.txt)。实机场景检查采用 1280 × 720，另检查 960 × 640 的选房界面。
- 2,000 个航线采样点中，飞船按 1.8 米半径估算，距地球表面最近约 1.48 米，距月球表面约 4.18 米。合照验证覆盖首次翻面、重复输入、换房返回、再次翻回与位置复原。
- 仅测试 Windows。首次运行需要编译着色器。运行包不能替代原始 GLB、可编辑贴图或 Blender 源文件。继续重做房间和跨平台导出前，请恢复团队美术原件。
- 下一轮可邀请首次接触项目的玩家不看说明独立游玩，记录能否发现长按 Tab、进入驾驶舱、理解纪念章奖励，再决定先改哪段引导。
