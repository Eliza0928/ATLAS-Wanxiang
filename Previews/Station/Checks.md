# 星舱与桂雨 · 打包验证

在隔离存档下加载 ATLAS-Station/ATLAS.pck，运行包内 922 项通过校验。38 组测试均通过。

## 新增模型与直接调用结果

| 模型 | 三角面 | 原文件 SHA-256 前 16 位 |
|---|---:|---|
| 便携能源灯 | 43998 | dd097ee1325b552e |
| 深海可颂 | 43990 | a08665294ee58fde |
| 桂雨青瓷壶 | 43996 | a330055bc273a427 |
| 桂雨茶杯 | 44000 | 347d3d97348b06ac |
| 接雨叶泉 | 44000 | bf6d243a5ca4e3cc |
| 珠母贝单瓣 | 44000 | 288f30e75026ac6b |
| 轨道地板模块 | 5744 | c16271ce932d3493 |
| 轨道右墙模块 | 10682 | 16620a515b0dc627 |

## 游戏包散列

```text
d34d36f3be1a6c49c56525ae86469b92e4f417ddf0b43cf00dd80c385c4b0562  ATLAS-Station/ATLAS.exe
e6043ca20859baa309c8eee32120fd279eefe3bb990d09e7fb95490037f67945  ATLAS-Station/ATLAS.pck
8c5497081ea91cf76e3da4acbc234e4505c8c3755b26eb2379f7032c9f2a72cc  ATLAS-Station/Credits.txt
1de45cfbc4215ecd5dcdeca8665a0e78079c61b73a0356a565d8196a463e3e33  ATLAS-Station/Play.txt
a92794c98ca9a15a2a0505125353230430d23a842900d498f0effcf1da38e270  ATLAS-Station-Windows-x64.zip
```

## 六轮固定机位 GPU 采样

| 面板状态 | 帧中位数（毫秒） | 第 90 百分位（毫秒） |
|---|---:|---:|
| 原版 | 71.18 | 73.53 |
| 新版 | 72.81 | 80.93 |
| 新版 | 75.43 | 79.77 |
| 原版 | 71.04 | 75.10 |
| 新版 | 74.18 | 87.32 |
| 原版 | 67.57 | 71.12 |

## 测试脚本

| 脚本 | 结果 |
|---|---|
| [check_abyss_curios.gd](<../../Godot Project/atlas-glitch/tests/check_abyss_curios.gd>) | 通过 |
| [check_abyss_marine_visitors.gd](<../../Godot Project/atlas-glitch/tests/check_abyss_marine_visitors.gd>) | 通过 |
| [check_abyss_merge.gd](<../../Godot Project/atlas-glitch/tests/check_abyss_merge.gd>) | 通过 |
| [check_abyss_sync.gd](<../../Godot Project/atlas-glitch/tests/check_abyss_sync.gd>) | 通过 |
| [check_aquarium_fish.gd](<../../Godot Project/atlas-glitch/tests/check_aquarium_fish.gd>) | 通过 |
| [check_atlas_ledger.gd](<../../Godot Project/atlas-glitch/tests/check_atlas_ledger.gd>) | 通过 |
| [check_atlas_play.gd](<../../Godot Project/atlas-glitch/tests/check_atlas_play.gd>) | 通过 |
| [check_atlas_residents.gd](<../../Godot Project/atlas-glitch/tests/check_atlas_residents.gd>) | 通过 |
| [check_atlas_surfaces.gd](<../../Godot Project/atlas-glitch/tests/check_atlas_surfaces.gd>) | 通过 |
| [check_atmosphere.gd](<../../Godot Project/atlas-glitch/tests/check_atmosphere.gd>) | 通过 |
| [check_cockpit.gd](<../../Godot Project/atlas-glitch/tests/check_cockpit.gd>) | 通过 |
| [check_eden_merge.gd](<../../Godot Project/atlas-glitch/tests/check_eden_merge.gd>) | 通过 |
| [check_garden_market.gd](<../../Godot Project/atlas-glitch/tests/check_garden_market.gd>) | 通过 |
| [check_habitats.gd](<../../Godot Project/atlas-glitch/tests/check_habitats.gd>) | 通过 |
| [check_home_journey.gd](<../../Godot Project/atlas-glitch/tests/check_home_journey.gd>) | 通过 |
| [check_home_moments.gd](<../../Godot Project/atlas-glitch/tests/check_home_moments.gd>) | 通过 |
| [check_hourglasses.gd](<../../Godot Project/atlas-glitch/tests/check_hourglasses.gd>) | 通过 |
| [check_memory.gd](<../../Godot Project/atlas-glitch/tests/check_memory.gd>) | 通过 |
| [check_orbit_chairs.gd](<../../Godot Project/atlas-glitch/tests/check_orbit_chairs.gd>) | 通过 |
| [check_orbit_cleanup.gd](<../../Godot Project/atlas-glitch/tests/check_orbit_cleanup.gd>) | 通过 |
| [check_orbit_flight.gd](<../../Godot Project/atlas-glitch/tests/check_orbit_flight.gd>) | 通过 |
| [check_orbit_fx.gd](<../../Godot Project/atlas-glitch/tests/check_orbit_fx.gd>) | 通过 |
| [check_orbit_kitchen.gd](<../../Godot Project/atlas-glitch/tests/check_orbit_kitchen.gd>) | 通过 |
| [check_orbit_listening_corner.gd](<../../Godot Project/atlas-glitch/tests/check_orbit_listening_corner.gd>) | 通过 |
| [check_orbit_magnetic_surfaces.gd](<../../Godot Project/atlas-glitch/tests/check_orbit_magnetic_surfaces.gd>) | 通过 |
| [check_orbit_robot.gd](<../../Godot Project/atlas-glitch/tests/check_orbit_robot.gd>) | 通过 |
| [check_orbit_robot_idle.gd](<../../Godot Project/atlas-glitch/tests/check_orbit_robot_idle.gd>) | 通过 |
| [check_orbit_sync.gd](<../../Godot Project/atlas-glitch/tests/check_orbit_sync.gd>) | 通过 |
| [check_pause_menu.gd](<../../Godot Project/atlas-glitch/tests/check_pause_menu.gd>) | 通过 |
| [check_player_jump.gd](<../../Godot Project/atlas-glitch/tests/check_player_jump.gd>) | 通过 |
| [check_resident_curios.gd](<../../Godot Project/atlas-glitch/tests/check_resident_curios.gd>) | 通过 |
| [check_robot_follow.gd](<../../Godot Project/atlas-glitch/tests/check_robot_follow.gd>) | 通过 |
| [check_room.gd](<../../Godot Project/atlas-glitch/tests/check_room.gd>) | 通过 |
| [check_shared_controls.gd](<../../Godot Project/atlas-glitch/tests/check_shared_controls.gd>) | 通过 |
| [check_sleep_pod.gd](<../../Godot Project/atlas-glitch/tests/check_sleep_pod.gd>) | 通过 |
| [check_station_props.gd](<../../Godot Project/atlas-glitch/tests/check_station_props.gd>) | 通过 |
| [check_station_tiles.gd](<../../Godot Project/atlas-glitch/tests/check_station_tiles.gd>) | 通过 |
| [check_wrist_terminal.gd](<../../Godot Project/atlas-glitch/tests/check_wrist_terminal.gd>) | 通过 |
