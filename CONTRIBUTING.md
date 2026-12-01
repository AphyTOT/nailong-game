# 协作指南

## Git 工作流

### 分支策略

| 分支 | 用途 |
|------|------|
| `main` | 可运行的稳定版本，只通过 PR 合入 |
| `dev` | 日常开发集成分支，功能完成后合入 main |
| `feat/xxx` | 新功能分支，如 `feat/survival-system` |
| `fix/xxx` | 修 bug |
| `art/xxx` | 美术资源提交 |

### 流程

1. 拉最新 dev：`git checkout dev && git pull`
2. 建分支：`git checkout -b feat/你的功能`
3. 开发，频繁小提交
4. 推送：`git push origin feat/你的功能`
5. 在平台上发 PR → dev，@对方 review
6. review 通过 → 合并 → 删分支

### 提交信息规范

```
feat: 新增精力系统
fix: 修复碎片拾取范围判定
art: 添加奶龙四方向行走动画
config: 调整碎片掉率参数
docs: 更新架构说明
```

## 分工建议

### 方案 A：按系统层次分（推荐）

| 人 | 负责范围 | 对应架构层 |
|----|----------|-----------|
| **底层位** | 核心框架 + 生存/时间/世界生成 + 存档 + 寻路 | Core Framework + 生存/时间/世界生成 |
| **业务位** | 经营/采集制作/解谜/剧情/UI + 配置数据 | 其余 Game Systems + 表现层 |

两人通过事件总线对接，互不直接引用代码。

### 方案 B：按内容分

| 人 | 负责 |
|----|------|
| A | 引擎搭建 + 程序化地图 + 生存机制 + 存档 |
| B | 玩法系统 + UI + 配置数据 + 剧情 |

### 美术

- 美术资源放 `assets/` 对应子目录
- 命名规范：`nailong_walk_down_01.png`（角色_动作_方向_帧号）
- 提交时走 `art/xxx` 分支
- 美术不影响代码合并，可并行进行

## 配置数据规范

所有数值/Buff/配方/事件都在 `config/*.json` 里，**代码只读取不硬编码**。

改数值流程：
1. 直接改 `config/xxx.json`
2. 提交，信息写 `config: 调整xxx`
3. 不需要改代码，重启游戏即生效

## 代码规范

- GDScript，snake_case 命名
- 系统间通信走事件总线（EventBus），不直接引用
- 新增系统时在 `src/scripts/autoload/` 注册
- 解谜小游戏实现 `PuzzleInterface`，新增类型零侵入

## 依赖

- 两人都装 Godot 4.x（版本对齐，建议 4.2+）
- Git + 一个 Git 平台账号（Gitee / CNB / GitHub）
