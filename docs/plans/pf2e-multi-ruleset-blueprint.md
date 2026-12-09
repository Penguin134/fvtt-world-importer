# PF2e 与多规则集源数据预留及跨规则隔离演进蓝图（规划中 · 未开工）

> **文档状态**：设计已对齐，**尚未开工实施**（Phase 1 与 Phase 2 均留待后续排期安排）。

## 1. 背景与现存根因

在 `v0.4.0` 中导入 Pathfinder 2e（`pf2e`）合集包后，实际桌面体验暴露出以下三处跨层边界缺口：

1. **左键不显示、右键「角色卡」静默新建空白 D&D 卡**：
   - `fvtt-world-importer` 对 `pf2e` 正确跳过了 D&D 角色卡与怪物图鉴组件，但 FUS 主菜单导入（`FUS/scenes/session/plugins/import_bridge.gd`）当前默认开启全部内置模块（包含旧版 D&D 角色卡模块）。
   - 左键点击 PF2e 预放置棋子时，因无绑定卡且无怪物组件，左下角 HUD 与右下角面板保持空置；右键点击「角色卡」后，旧版角色卡模块会无视规则集直接调用 `create_or_bind_card_for_entity()` 新建并绑定一张空白 D&D 5e PC 卡，导致之后左键点击变为「选中角色」。
2. **新版 L2 `fus-dnd5e` 水合器缺少 `system_id` 守卫**：
   - `fus-dnd5e/external_modules/dnd5e/bridge/dnd5e_save_hydrator.gd` 会在打开存档时自动读取 `world.modules["fvtt_world_importer"]` 并把棋子水合到 L1 内核，但目前未检查 `world.system` / `actor.system_id`，若开着 `fus-dnd5e` 打开 PF2e 存档会把 PF2e 怪物错误水合为 D&D 5e 怪物。
3. **PF2e 与非 D&D 规则原始数据在导入阶段丢失**：
   - 当前 `world.modules["fvtt_world_importer"]` 的 `actors` 档案仅保留了偏 D&D 5e 的摘要（六维、`ac`/`hp`、37 键 D&D `statblock`），PF2e 原生的三豁免（强韧/反射/意志）、Traits 特征与稀有度、打击与 1/2/3 动作、施法传统、装备与 Rule Elements，以及单棋子 `token.delta` 覆盖在归一化后均已丢弃，未来 `fus-pf2e` 无法从已导入存档中直接还原完整数据卡。

## 2. 已对齐的核心架构决策

1. **严格按规则集解耦**：不把 PF2e 数据强行映射到 D&D 5e 数据卡；导入器面向未来 `fus-pf2e` / `fus-coc7e` 等 L2 规则插件保持规则中立。
2. **运行时 L2 按需水合（Pull 模式）**：
   - 导入器（L3）只负责解包、通用地图/墙/光/棋子/气泡落地，以及保存可无损溯源的源数据档案；
   - 规则专属数据卡与 L1 实体由对应激活的 L2 模块（`fus-dnd5e`、未来 `fus-pf2e` 等）在打开或启用模块时按需拉取水合（现存 D&D 5e 导入期直写仅作 Pre-L1 兼容保留）。
   - 该模式天然解决主菜单新建导入时无已激活 L2 模块的时序问题，也支持“今天先导包、未来装上 `fus-pf2e` 直接复活旧存档”。
3. **L1 C# 内核 0 改动**：L1 继续保持 100% 领域无关；`v2.2` 已补齐 PF2e 所需算子（`ThresholdRank`、不对称折叠等），不向 L1 引入导入器或规则集专用接口。
4. **两层跨规则防护 + 保留手动建卡自由**：
   - ①（Phase 2 宿主侧）非 D&D 世界新建导入时默认不开启 D&D 专属模块；
   - ②（Phase 1 插件侧）`fus-dnd5e` 水合器严格校验 `system_id`，绝不自动水合非 `dnd5e` 档案；
   - ③ 若 DM 刻意手动开启 D&D 模块并右键点击「角色卡」，仍允许自由新建空白 D&D 角色卡（不增设拦截弹窗，兼顾“借 PF2e 地图跑 D&D 5e”的场景）。
5. **分两阶段演进**：先实施 **Phase 1（纯插件侧演进，FUS 宿主零改动）**，再按排期推进 **Phase 2（FUS 宿主轻量演进）**。

---

## 3. Phase 1 规格：纯插件侧演进（待排期 · 优先实施）

> **边界**：零改动 FUS 宿主代码，仅涉及 `mods/fvtt-world-importer/`（及测试）与 `fus-dnd5e/` 水合器守卫。

### 3.1 `world.modules["fvtt_world_importer"]` v2 通用源数据契约

在保持对 v1 消费者 100% 向下兼容的前提下（保留顶层 `world`、`actors` 摘要数组、`entity_links`），扩展以下字段：

```text
world.modules.entries["fvtt_world_importer"].state = {
  "schema_version": 2,
  "world": { ... },                    // 原有世界元信息（含 system）
  "actors": [                          // 原有摘要数组，新增每条 system_id 与 raw_type；非 D&D 不写入 D&D 37 键 statblock
    {
      "id": "...",
      "name": "...",
      "system_id": "pf2e",
      "actor_type": "npc",
      "raw_type": "npc",
      ...
    }
  ],
  "entity_links": { "<eid>": "<aid>" },// 兼容 v1 的实体链接索引
  "raw_archive": {                     // 新增：去噪后的完整规则原始数据 gzip 块
    "encoding": "json+gzip",
    "trim_level": 0,                   // 0 = 完整去噪；1 = 裁剪 HTML 长描述保留数值与 Rule Elements；2 = 省略 raw_archive
    "uncompressed_bytes": 123456,
    "blob": PackedByteArray            // UTF-8 JSON 经 COMPRESSION_GZIP 压缩
  }
}
```

#### `raw_archive.blob` 解压后的 JSON 结构

```json
{
  "schema_version": 2,
  "system_id": "pf2e",
  "actors_by_id": {
    "<actor_id>": {
      "id": "<actor_id>",
      "name": "...",
      "type": "npc",
      "system_id": "pf2e",
      "system": { "...": "剥离内部噪声后的完整 FVTT actor.system" },
      "items": [
        {
          "id": "...",
          "name": "...",
          "type": "melee",
          "system": { "...": "含打击、动作、法术、专长、装备与 rules" },
          "effects": []
        }
      ]
    }
  },
  "entity_sources": {
    "<entity_uid>": {
      "actor_id": "<actor_id>",
      "system_id": "pf2e",
      "token_delta": { "...": "单实例覆写（如有）" }
    }
  }
}
```

#### 关键工程约束

- **宿主存储兼容性**：已核实 FUS `world_module_state.gd` 原生支持 `TYPE_PACKED_BYTE_ARRAY`（按 1 字节/字节计入预算，远优于明文字符串 4x 计费与嵌套字典开销，同时彻底规避 `depth > 32` 嵌套深度限制）。
- **去噪白名单/黑名单**：仅剥离 FVTT 编辑器内部噪声键（`_stats`、`ownership`、`permission`、`flags.core`、`sort`、`_key` 等），完整保留所有规则语义键（PF2e `saves`/`perception`/`skills`/`traits`/`details`/`attributes`/`items[].system.rules` 等，以及 CoC 7e、Daggerheart 等未知规则的全部字段）。
- **三级体积降级（守住 16 MiB 单模块 / 24 MiB 总模块 / 30 MiB 世界预算）**：
  - `L0`：完整去噪 `system` + `items` + `token_delta`（gzip 压缩通常缩小 80%–90%）；
  - `L1`：裁剪 `items[].system.description` 与 `biography` 等富文本 HTML，保留全部数值、标签与 Rule Elements；
  - `L2`：省略 `raw_archive`，仅保留 `actors` 摘要与 `entity_links` 并记录告警。
- **消费端解压安全**：L2 模块读取 `raw_archive.blob` 时须使用带字节上限的 `decompress_dynamic(max_bytes, FileAccess.COMPRESSION_GZIP)` 防止畸形存档导致内存溢出。

### 3.2 `fus-dnd5e` 水合器 `system_id` 守卫

- 修改 `fus-dnd5e/external_modules/dnd5e/bridge/dnd5e_save_hydrator.gd`：
  - 解析 `fvtt_world_importer` 时按 `entity_sources[eid].system_id` → `actor.system_id` → `world.system` 判定源规则集；
  - 仅当 `system_id` 属于 `""` / `"dnd5e"` / `"dnd5e_legacy"` / `"5e"` 时允许自动水合；遇到 `"pf2e"` 等其他系统一律跳过，且不回退按英文名撞库误匹配 D&D 图鉴。

### 3.3 Phase 1 验收清单（开工后核对）

- [ ] AP204 `.7z` 导入后，`world.modules["fvtt_world_importer"]` 为 `schema_version == 2`，单模块体积远低于 16 MiB，解压 `raw_archive.blob` 可完整读出 PF2e 生物三豁免、Traits、打击/动作、法术与 `token_delta`。
- [ ] `bgdia.zip`（D&D 5e）回归零破坏，v1 字段（`world` / `actors` / `entity_links`）保持兼容。
- [ ] 在 `fus-dnd5e` 启用状态下打开 PF2e 导入存档，0 个 PF2e 棋子被误水合进 `fus.l1_kernel`；同时手动右键新建空白 D&D 卡功能不受影响。
- [ ] FUS 现有 5 项消费者测试与 `fuvtt-forge` / `mods/fvtt-world-importer/tests/` 全量通过。

---

## 4. Phase 2 TODO：FUS 宿主轻量演进（后续排期）

> 以下条目暂不实施，留待宿主侧独立版本周期统一规划。

- [ ] **模块清单增补可选 `"ruleset"` 标签**：
  - 在 `FUS/scenes/extension/desktop_feature_catalog.gd` 为 `legacy_dnd_character_sheet` 与 `legacy_monster_compendium` 标注 `"ruleset": "dnd5e"`；
  - 在外部世界插件清单规范（`fus.plugin.v2` / `fus.desktop-module.v1`）支持可选 `"ruleset"` 字段（如 `fus-dnd5e` 声明 `"dnd5e"`，未来 `fus-pf2e` 声明 `"pf2e"`；通用桌面模块不填或为空串）。
- [ ] **主菜单新建导入按规则集过滤默认模块**：
  - `fvtt-world-importer` 的 `prepare_import()` 返回可选 `"detected_ruleset"`（如 `"pf2e"` / `"dnd5e"` / `""`）；
  - `FUS/scenes/session/plugins/import_bridge.gd` 在新建世界写入 `metadata.module_choices` 时，由当前硬编码 `_default_all_module_choices()` 升级为：默认开启全部通用模块 + 仅开启 `ruleset == detected_ruleset` 的规则模块（导入 PF2e 时不再默认误开 D&D 模块；若本地已安装 `fus-pf2e`，则自动勾选启用）。
- [ ] **局内场景盒子合并修复（`FUS/modules/scene_box/ingame_package_importer.gd`）**：
  - 合并 `world.modules.entries["fvtt_world_importer"]` 时，通过 `eid_map` 将导入包内 `entity_links` 与 `raw_archive.entity_sources` 的旧实体 ID 重映射到新实体 ID；
  - 支持同一战役局内多次导入不同 FVTT 包时合并 `actors` 与多包 `raw_archive`（按 `import_id` / `actor_id` 去重归档，避免后导入包被先导入包遮蔽或覆盖 `world.system`）。
