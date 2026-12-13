# ATLAS · 万象居所  v1.0.2 视觉更新

观星站新增动态极光与舱体徽记，深海调整了水纹和灯光，花园加入枝头花簇和随天气变化的日光。三间房均沿用已有操作与存档。[实机对照与参考资料](Previews/Atmosphere/Compare.html) 可在完整交接包或本地工程中直接打开。

![观星站的青紫色极光与舱内照明](Previews/Atmosphere/After/orbit.png)

本版基于 [v1.0.0 参赛发布页](https://github.com/Parker-7/Atlas-Glitch/releases/tag/v1.0.0) 的源码附件和 Windows 运行资源。**从 Git 克隆后，请先恢复运行资源再打开 Godot。** 将团队 v1.0.2 工程交接包里的 `release_assets.pck` 放到 `Godot Project/atlas-glitch/`，或按下方命令从原版安装包中提取。

## 试玩

Windows 包请完整解压，双击 ATLAS.exe。[按键和路线](Play.txt) 包含三房操作。长按 Tab 选择目的地，按 Esc 暂停。首次进入时可以按 G 在观星站体验重力翻转。

每间房任选一次指定的行动。投喂鱼群、清理一颗陨石、摆放一件花园藏品，顺序不限。集齐后，选房界面会点亮三境纪念章，沙漏上方会出现星环。存档和参赛版共用，详见 [制作记录](<Project Assets/01-Documents/Production.md>)。

## 继续开发

1. 用 Godot 4.7.2 打开 [project.godot](<Godot Project/atlas-glitch/project.godot>)，完成首次导入后按 F5。加载页负责进入原有的 habitats.tscn。
2. 本地工程和源码交接压缩包都附有 release_assets.pck。Godot 启动时由 ReleaseAssets 挂载运行资源。脚本、着色器和场景可以继续编辑。编辑器单独打开依赖 GLB 的旧场景可能显示缺少源文件，请勿在缺件状态下覆盖保存。要重新导入美术资产或使用常规导出预设，需要向团队取回原始素材目录。
3. 仅从 Git 获取脚本时，使用原版 Windows 安装包重建运行资源。下面第一条命令只用 7-Zip 解压文件。工程已有 release_assets.pck 时跳过该命令。在仓库根目录运行，按本机位置替换路径。Windows 使用 Godot 的 console 版本。

```powershell
python Tools/Utilities/release_pack.py --setup "Atlas-Glitch-Windows-x64-v1.0.0-Setup.exe" --seven-zip "7z.exe"
godot --headless --path "Godot Project/atlas-glitch" --import
python Tools/Utilities/check_release.py --godot "Godot_v4.7.2-stable_win64_console.exe" --display
python Tools/Utilities/asset_registry.py
python Tools/Utilities/release_pack.py --template "windows_release_x86_64.exe"
```

最后一条命令使用 Godot 4.7.2 官方导出模板，写入 Build/ATLAS-v1.0.2。运行资源封装工具只适配本版的资源类型。新增原始资产时需同步调整打包范围。Python 需要 3.11 或以上。检查工具对每项测试使用独立的临时存档，省略 --display 会跳过需要鼠标捕获的测试。

[版本变更](CHANGELOG.md) · [测试记录](<Project Assets/01-Documents/Checks.txt>) · [素材署名](Credits.txt)
