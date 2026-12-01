# 代码生成指令（喂给 agent 用）

本文件是给 AI agent 的代码生成 brief。复制本文件内容 + docs/architecture.html + config/*.json 一起喂给 agent，让它生成 Godot 4 项目骨架。

## 任务

基于设计文档和配置数据，生成 Godot 4 (GDScript) 项目骨架，实现六层架构。

## 必须实现

### 核心框架层（autoload 单例）
- `EventBus.gd`：全局信号总线，系统间松耦合通信
- `GameState.gd`：全局状态（精力/情绪/人气/天数/时段）
- `SaveManager.gd`：双层存档（单局存档 + Meta 成长存档），版本化
- `ConfigLoader.gd`：启动时加载 config/*.json，热重载支持
- `ResourceManager.gd`：按阶段懒加载资源

### 游戏系统层（src/scripts/systems/）
- `SurvivalSystem.gd`：精力/情绪增减、耗尽传送回家、状态档位
- `TimeSystem.gd`：昼夜循环 + 季节推进，发时段切换信号
- `WorldGenerator.gd`：读 tiles.json + 噪声种子生成 TileMap + 放置建筑/碎片/敌人
- `GatherCraftSystem.gd`：碎片充能时机判定、拾取、库存、配方制作
- `BusinessSystem.gd`：日终结算、阶段推进、人气阈值
- `BuffSystem.gd`：限时Buff获取/叠加/过期
- `EnemySystem.gd`：焦虑云游荡AI、追击、碰撞、笑驱散
- `PuzzleSystem.gd`：解谜小游戏统一接口（PuzzleInterface.gd）
- `StorySystem.gd`：五阶段主线脚本驱动

### 表现层（src/scenes/）
- `Player.tscn`：奶龙角色，四方向行走动画，状态表情
- `World.tscn`：主场景，TileMap + 实体层 + UI 层
- `HUD.tscn`：精力/情绪/人气条、天数事件、库存道具栏
- `CraftPanel.tscn`：创作面板（作品/道具两tab）
- `Enemy.tscn`：焦虑云

### 数据驱动
- 所有数值从 config/*.json 读取，代码不硬编码
- ConfigLoader 提供 get_shard(id) / get_recipe(id) 等接口
- 改 JSON 重启即生效

### 接口约定
- 系统间走 EventBus 信号，不直接引用
- 解谜小游戏实现 PuzzleInterface：`get_score() -> int` + `get_buff() -> String`
- 世界生成存噪声种子，可复现/分享

## 不做
- 美术资源（用户自填，用占位色块）
- 音效（用户自填）
- 远程后端（后期再加）

## 参考
- 架构设计：docs/architecture.html
- 玩法原型：prototype/demo.html（Web 版，逻辑可参考）
- 配置数据：config/*.json
