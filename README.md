# 奶龙：今天也要笑出那口气

2D 生存探索经营游戏。奶龙在城市里生存探索，采集情绪碎片、制作作品、传播善意。

灵感参照：《饥荒》的生存循环 + 奶龙 IP 的温暖立意。

## 技术栈

- **引擎**：Godot 4（GDScript）
- **配置**：JSON 数据驱动
- **版本控制**：Git
- **美术**：手绘 2D（自填）

## 目录结构

```
nailong-game/
├── docs/                # 设计文档（架构图、玩法设计）
│   └── architecture.html
├── prototype/           # Web 可玩原型（验证玩法用）
│   └── demo.html
├── config/              # 数据驱动配置（JSON，策划可独立改）
│   ├── shards.json      # 情绪碎片定义
│   ├── recipes.json     # 作品配方
│   ├── items.json       # 道具
│   ├── events.json      # 每日随机事件
│   ├── phases.json      # 五阶段/季节
│   └── tiles.json       # 地块类型
├── src/                 # Godot 项目源码（agent 生成 / 协作开发）
├── assets/              # 美术 & 音频资源（自己填）
│   ├── sprites/         # 角色精灵、UI 图
│   ├── tilemap/         # 地图瓦片
│   └── audio/           # bgm / sfx
├── tools/               # 开发工具（配置表工具、地图调试器）
├── README.md
├── CONTRIBUTING.md      # 协作指南（必读）
└── .gitignore
```

## 快速开始

1. 安装 [Godot 4.x](https://godotengine.org/)
2. clone 本仓库
3. 用 Godot 打开 `src/project.godot`（待生成）
4. 玩原型：浏览器打开 `prototype/demo.html`

## 协作

详见 [CONTRIBUTING.md](CONTRIBUTING.md)。核心：各自开分支 → 提交 PR → 互相 review → 合并。
