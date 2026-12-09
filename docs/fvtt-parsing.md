# FVTT 输入源解析、数据库解码与规范化契约

本文档说明 `src/fvtt_source.gd`、`src/fvtt_leveldb.gd`、`src/snappy.gd`、`src/fvtt_nedb.gd` 与 `src/fvtt_normalizer.gd` 的实现细节与中间数据契约。

## 1. 输入源与归档抽象（`src/fvtt_source.gd`）

### 1.1 支持输入形态与清单探测

1. **目录清单文件（`.json`）**：仅接受 `world.json` 或 `module.json`（不区分大小写）；其他 `.json`（如 `gateway.json`）立即拒绝并返回明确中文提示。以其父目录作为虚拟根（`source_kind = "dir"`）。
2. **ZIP 归档（`.zip`）**：使用纯 GDScript Central Directory 与 raw DEFLATE 解析器（不依赖 Godot `ZIPReader`）：
   - 支持 Stored（`0`）与 DEFLATE（`8`），执行 CRC-32 校验、非 UTF-8 文件名回退解码、ZIP64/分卷拒绝以及膨胀比守卫（上限 `1032x`，防止 ZIP 炸弹）。
   - 过滤目录条目、`__MACOSX` 段、`.DS_Store` 及 `._*` AppleDouble 噪声条目，并建立大小写兼容索引（`exact_entries` / `lower_to_exact`）。
   - 清单根路径仅允许深度 0 或深度 1，优先级严格为：`depth0_world > depth1_world > depth0_module > depth1_module`；同优先级出现多个候选直接拒绝。
3. **多格式压缩包（`.7z` / `.rar` / `.tar` / `.gz`）与单表（`.db`）**：在宿主提供系统归档解包或目录解压输入时统一归一化进入只读源抽象。
4. **清单元信息提取**：剥离 UTF-8 BOM 后解析 JSON；系统标识依次读取 `relationships.systems`、`systems`、`packs[].system` 与顶层 `system`；`core_version` 依次检查 `coreVersion` → `compatibility.verified` → `compatibility.minimum` → `compatibleCoreVersion`，仅在 `manifest_kind != "module"` 时回退顶层 `version`（防止将模组版本号误判为 FVTT 内核版本）。

### 1.2 资产引用解析（`resolve_asset_ref()`）

- 对本地引用先去前导 `/` 并执行 percent-decode（如 `%20` → 空格）。
- 依次尝试剥离 `worlds/<world_id>/` 与 `worlds/<root_name>/`；当 `manifest_kind != "world"`（Adventure 模组）时，额外不区分大小写剥离 `modules/<package_id>/` 与 `modules/<root_name>/`。
- `http://` / `https://` 归类为 `kind = "remote"`；无法命中且属于 `assets/`、`systems/`、`icons/` 或外部 `modules/` 前缀时归类为 `kind = "system"`（缺失系统/外部模组引用）。

## 2. 数据库探测与解码

### 2.1 读取优先级与 Adventure `packs/` 提取

- 常规世界集合（`data/<coll>`）：若 `fvtt_leveldb.has_collection(source, coll)` 为真，优先读取 LevelDB；仅在无有效 LevelDB 目录（或 `coreVersion < 11` 回退）时读取 NeDB `data/<coll>.db`。
- Adventure 模组回退（`entry.gd:_read_all_collections()`）：当 `data/scenes` 与 `data/actors` 均不存在时：
  - 若清单显式声明 `packs: []`，直接返回 `missing_required_collections`，不做隐式目录扫描；
  - 否则筛选 `packs` 中 `type == "Adventure"` 的路径（未声明 `packs` 键时探测 `packs/adventures`、`packs/adventures.db` 及 `packs/*`），读取 LevelDB `sublevels["adventures"]` / 普通 `docs` 或 NeDB `.db`，展开并合并去重内嵌的 `scenes`、`actors`、`folders`（含多 Adventure 跨包 `_id` 去重）。
  - 压缩包损坏、SSTable 格式错误或 Snappy 解压错误等硬错误立即向上传播，不静默吞错。

### 2.2 纯 GDScript LevelDB 与 Snappy（`fvtt_leveldb.gd` / `snappy.gd`）

- **`CURRENT` 与 `MANIFEST-*`**：按 32 KiB WAL 分块重组 `VersionEdit`（解析 `kComparator`、`kLogNumber`、`kNextFileNumber`、`kLastSequence`、`kCompactPointer`、`kDeletedFile`、`kNewFile`、`kPrevLogNumber`）；缺失或截断时安全回退按文件名顺序扫描全部 `*.ldb` 与 `*.log`。
- **`.ldb` SSTable**：校验末尾 48 字节 Footer 魔数 `0xdb4775248b80fb57`；支持未压缩（`ctype = 0`）与 Snappy（`ctype = 1`）块解压；解析 Restart Array、前缀压缩键与 `InternalKey`（`user_key = key[:-8]`、`value_type = tag & 0xFF`、`sequence = tag >> 8`）。
- **Snappy（`snappy.gd`）**：解析 `varint32` 输出长度（默认上限 `64 MiB`）、Literal 与 1/2/4 字节偏移拷贝；强制逐字节循环处理 `offset < length` 的重叠 RLE 自拷贝。
- **`.log` WAL**：按 32768 字节物理分帧重组 `Full`/`First`/`Middle`/`Last` 记录并解析 `WriteBatch`；尾部截断安全终止并记录警告。
- **合并与命名空间**：按 `user_key` 保留最大 `sequence` 并应用 `value_type == 0` 墓碑删除；识别 `!scenes!*`、`!scenes.{levels,walls,lights,tiles,tokens,tokens.delta,notes,drawings}!*`、`!actors!*`、`!actors.items!*`、`!folders!*` 与 `!adventures!*`。

### 2.3 NeDB JSONL（`fvtt_nedb.gd`）

- 剥离 UTF-8 BOM 后按行解析 JSON 对象，支持 `$$deleted` 墓碑行（布尔/数值变体）、同 `_id` 覆盖更新、`$indexCreated` 控制行及坏行跳过计数与告警。

## 3. 系统感知规范化细则（`src/fvtt_normalizer.gd`）

规范化不按 `coreVersion` 做僵硬版本分支，而是逐字段按「新版本结构 → 旧版本结构 → 安全默认值」回退。

### 3.1 场景与子元素

- **背景与前景**：依次回退 `!scenes.levels!<sid>.<initialLevel>` → `scene.background.src`/`foreground` → v9 `scene.img`。
- **网格与坐标**：兼容 v12–v14 `scene.grid` 与 v9–v11 扁平字段（`grid_type`: `0` 无网格、`1` 方格、`2..5` 六角格）。画布偏移按如下公式计算：

$$\text{pad}_w = \begin{cases} \lceil (W \cdot \text{padding}) / G \rceil \cdot G, & \text{padding} > 0 \land G > 0 \\ \text{round}(W \cdot \text{padding}), & \text{otherwise} \end{cases}$$

$$\text{scene\_x} = \text{pad}_w + \text{shiftX}, \quad \text{scene\_y} = \text{pad}_h + \text{shiftY}$$

- **墙体、光源、瓦片与标注**：不裁剪 padding 留白区光源；光源角度 `<= 0` 或 `>= 360` 归一为 `360.0°`；保留图钉（`notes`）与矢量绘图（`drawings`）元数据。
- **棋子生命/AC 覆写（`_resolve_token_vitals()`）**：对非链接棋子（`not actor_link`），依次合并内联 `token.delta`、LevelDB `!scenes.tokens.delta!` 与 v9 `token.actorData` 的 HP/AC 覆写：
  - `ac.value` 覆写严格门控 `system_id == "pf2e"`（防止 D&D 5e token `delta` 中的残余字段误伤精确计算的 AC）；
  - `loot` 演员短路 `has_hp = false`；默认兜底 AC 在 `pf2e` 下为 `0`，其余系统为 `10`。

### 3.2 演员与内嵌物品

- **类型归类**：归一为 `character`、`npc`、`hazard`、`loot`（`vehicle` 如炼狱战车归入 `npc`）。`loot` 强制 `has_hp = false` 且排除出怪物/单位统计。
- **PF2e 专有处理**：
  - AC 仅读取 `attributes.ac.override` / `attributes.ac.value`（无效归 `0`，不套用 D&D 基础 `10`）。
  - PC / `familiar` 若缺少 `hp.max`，结合种族/职业/体质与等级推导或回退 `hp.value`，避免有血量角色丢失气泡。
  - 支持从 `abilities.<k>.mod` 反推 `10 + mod * 2`，解析 `details.level.value`、`attributes.speed.{value, otherSpeeds}` 与 `perception.{mod, senses}`。
- **D&D 5e 专有处理**：
  - 5 步精确 AC 算法（`ac.override` → `ac.calc`/`calcs` 门控 `ac.flat` → 已装备护甲 + `dex_cap` + 盾牌 → `custom` 公式纯整数求值）。
  - 完整保留 `items`（兼容 `dnd5e 4.x` `activities` 与 `damage.base`）、`skills`（怪物技能正确叠加 `ab_mod`）、`currency`、`traits`、`details_ext`、`spell_slots`（含 `pact`）、`hp_formula` 与 `hp_temp`。
  - `_parse_int64_str()` 拦截超出 64 位有符号整数范围的数字字符串，避免 GDScript `int()` 溢出。

## 4. 规范化中间模型契约（`fvtt_normalizer.gd` → `fuvtt_mapper.gd`）

| 顶层键 | 类型 | 核心结构 |
| :--- | :--- | :--- |
| `world_meta` | `Dictionary` | `{id, title, core_version, system, system_version, source_kind, manifest_kind, background_ref}` |
| `scenes` | `Array[Dictionary]` | 每项含 `{id, name, width, height, padding, shift_x, shift_y, scene_x, scene_y, grid_size, grid_type, grid_distance, grid_units, background_ref, foreground_ref, hidden, active, tiles, walls, lights, tokens, notes, drawings}` |
| `actors` | `Array[Dictionary]` | 每项含 `{id, name, actor_type, raw_type, sub_type, system_id, folder_name, img_ref, token_img_ref, token_width, token_height, token_scale, disposition, actor_link, ac, has_ac, hp_value, hp_max, hp_temp, hp_formula, has_hp, cr_or_level, abilities, skills, currency, traits, details_ext, spell_slots, items, speed, senses, biography, statblock, backpack_items, pc_extra, raw_summary}` |
| `scenes[i].tokens` | `Array[Dictionary]` | 每项含 `{id, name, actor_id, actor_type, actor_missing, img_ref, x, y, width, height, scale, rotation, hidden, disposition, actor_link, sight_enabled, sight_range, sight_angle, hp_value, hp_max, hp_temp, ac, has_hp, has_ac}` |
| `assets` | `Dictionary` | `logical_ref -> {kind, source_kind, resolved_path_or_url, external_or_missing, ext, unsafe, unsupported_ext}` |
| `warnings` | `Array[String]` | 归一化阶段累积的非致命告警列表 |
