# Fu VTT 映射规则与资产管线

本文档说明 `src/fuvtt_mapper.gd`、`src/fvtt_dnd_sheet_builder.gd` 与 `src/fuvtt_assets.gd` 的两阶段导入不变量、元素映射规则、体积预算控制与图片发布流程。

## 1. 两阶段导入顺序（强不变量）

为了配合宿主 `ObstacleShapes.prepare_import()` 与 `ImportBridge` 实时进度/预览协议，`entry.gd` 与 `fuvtt_mapper.gd` 严格按两阶段执行：

1. **阶段 A（世界骨架与几何预览闭合）**：
   - 计算全局基准 `world_source_units_per_cell`（首个方格场景的 `grid_size`，无方格时默认 `150.0`），调用 `builder.setup()` 与 `builder.begin_bounds_preview()`。
   - 通过 `fu_sdk` 配置 `Scene >> Floor >> Layer`：有场景时用 `configure_entry_scene()` 复用 `floors[0]`，第 `2..64` 个场景调用 `add_scene()`，第 `65..512` 个场景告警后通过 `add_floor_to_scene()` 归入入口场景，超出 `512` 截断。
   - 仅写入全部墙体、门、窗等几何障碍物并立即调用 **`builder.finish_geometry_preview()`**。
2. **阶段 B（资产预检、实体/组件与模块落盘）**：
   - 调用 `assets_helper.prevalidate_local_refs()` 通过 `WorkerThreadPool` 批量预检全部去重本地图片引用。
   - 依次写入 `map` 图层底图/瓦片、`entity` 图层 `loot` 装饰物件与 `unit` 战斗单位（含组件、视野、光源、图钉与标注），并调用 `builder.sync_preview_total()` 同步实际预览总数。
   - 恢复活动楼层与入口/活动场景，按预算写入 `world.modules`（`fus.l1_kernel`、角色卡、`grid_alignment`、`drag_movement`、`simple_fog`、`fvtt_world_importer`）。
   - 执行四门控 `entity-library` 注册，最后由 `entry.gd` 调用 `builder.build_result()`。

## 2. 场景、几何与环境映射

| FVTT 源要素 | Fu VTT 目标映射 | 关键规则与约束 |
| :--- | :--- | :--- |
| **Scene** | `Scene`（`<= 64`）+ `Floor`（`<= 512`）+ 默认 `map`/`entity`/`obstacle` 3 层（总图层 `<= 4096`） | 名称清洗至 `1..96` 字符；多网格统一缩放：`scene_scale = 1.0`（无网格），否则 `world_source_units_per_cell / scene_grid`。 |
| **Background / Tiles** | `builder.add_map_tile(...)`（`map` 图层，`selectable = false`） | 底图强制拉伸至 `Vector2(width, height) * scene_scale`，中心 `(scene_x + w/2, scene_y + h/2) * scene_scale`；瓦片按 `z`/`sort` 排序并转换弧度旋转，受 `include_hidden` 控制。 |
| **Walls / Doors / Windows** | `add_wall` / `add_door` / `add_window`（`obstacle` 图层） | 跳过 `door==0 && move<=0 && sight<=0 && light<=0` 的虚灵墙与 `< 0.5 px` 退化线段；按 `half_w = maxf(4.0, scene_grid * 0.06 * scene_scale)` 挤出 4 顶点闭环矩形；`door in [1, 2]` 映射为门（`ds == 1` 为开，`door == 2` 为暗门）；`door==0 && sight==0 && move>0` 映射为窗；其余（含 PF2e 距离受限墙 `sight=30`）映射为墙。 |
| **Lights** | 透明 `add_object_sprite` + `attach_simple_light` | 不裁剪 padding 区光源；`radius_world = (maxf(bright, dim) / maxf(0.01, grid_distance)) * 64.0`；`enabled = not light.hidden`。 |
| **Grid / Movement / Fog** | `world.modules`: `grid_alignment`、`drag_movement`、`simple_fog` | `grid_alignment` 严格 8 键（`cell_size = 64.0`、`snap_enabled` 取决于是否含方格场景）；`drag_movement` v2；`simple_fog` v2（根据场景探索开关配置 `history_enabled`）。 |

## 3. 单位、角色卡、怪物面板、气泡与归档

### 3.1 棋子与通用组件

- **`loot` 物件**：映射为 `add_object_sprite`（`entity_type = "object"`），不挂 `comp_unit`、气泡或怪物面板，也不入全局实体库。
- **战斗单位（`character` / `npc` / `hazard`）**：通过 `add_token` + `attach_unit_marker` 生成；`footprint_radius = clampf(minf(w, h) * 0.5, 0.5, 4096.0)`；PC 或 `actor_link` / 友善单位允许玩家操作，其余默认仅主持操作。
- **通用附加组件**：
  - `comp_stat_bubble.gd`（精确 10 键，挂载于所有 `has_hp == true` 单位）：`hp_cur` `0..99999`（保留如 PF2e 过量生命 `205/185`）、`hp_max` `1..99999`、`shield` `0..9999`、`ac` `0..99`、`show_ac`、`auto_bridge`（**D&D 为 `true`，PF2e 为 `false`**）。
  - `comp_drag_speed`（移动速度像素值）、`comp_backpack`（最多 16 格背包物品）、`comp_character_roster_member`（PC 与关联友军）。
  - 无场景或 `import_scenes == false` 时，将符合条件的演员按网格自动排布到 `"1F"` `entity` 图层。

### 3.2 D&D 5e 专属数据与 PF2e 隔离

- **L1 内核实体（`fus.l1_kernel`，仅 D&D 且命中 L1 探针）**：写入 `schema_version = 2` 的基础属性（HP、速度、等级/CR、熟练加值、六维、豁免熟练修饰器、AC 覆盖修饰器与体型标签）。
- **PC 角色卡（`legacy_dnd_character_sheet` 或 `dnd_character_sheet`，仅 D&D）**：最多 `64` 张（优先保留已放置 PC）；32 位小写 hex `card_id` 与 `entity_uid`；含精确 18 项中文标准技能与中文施法属性映射；单卡执行 `<= 35 KiB` 多人同步预算分级裁剪，整模块超限时二分裁剪尾部卡片或告警省略。
- **怪物图鉴组件（`comp_legacy_monster_statblock.gd` 或 `comp_monster_statblock.gd`，仅 D&D）**：挂载于有 HP 的非 PC、非 `loot`、演员未缺失单位；精确 37 键契约，默认 `hp_locked = true` / `statblock_locked = true`，与 PC 角色卡互斥。
- **PF2e 隔离**：检测到 `pf2e` 时仅发 1 条说明告警，不写 `fus.l1_kernel`、角色卡或怪物图鉴组件。

### 3.3 `fvtt_world_importer` 档案与全局实体库

- **结构化档案（`world.modules.entries["fvtt_world_importer"]`）**：记录 `world` 元信息、`actors` 摘要与 `entity_links`。严格遵守 **单项 `<= 16 MiB` / 模块总计 `<= 24 MiB` / 世界目标 `<= 30 MiB`** 三重预算，按 `trim_level = 0 → 1 → 2` 依次裁剪 `biography`（上限 2048 字符）与扩展属性摘要，仍超限时省略该可选档案并告警。
- **四重门控 `entity-library` 注册**：同时满足 `register_entity_library == true`、`SharedAssetStore.cs` 存在、`host.root`/`host.destination` 合法且未取消时执行；为素材库单位预设同步写入属性气泡（含 PF2e）与 D&D 怪物图鉴组件；采用 `.revision` 链式原子提交，失败或取消时通过 `rollback_entity_library()` 安全回滚。

## 4. 图片资产验证与发布管线（`src/fuvtt_assets.gd`）

1. **魔数与头部前置检验（零 Godot `ERROR:` 日志）**：
   - 先验空文件与 `<= 512 MiB` 上限，再按魔数识别 `PNG` / `JPG` / `WEBP` / `BMP` / `GIF` 与 `<svg`。
   - WebP 解析器显式放行 `ICCP`、`EXIF`、`XMP ` 与 Adobe Photoshop **`PSAI`** 元数据块（解决 AP204 中 75 张图被误判问题）。
   - SVG 在体积 `<= 2 MiB` 且剥离 BOM 后，先检查零 `NUL` 字节且为合法 UTF-8 再解析 `<svg` / `XMLParser`，拦截 `<!ENTITY` / `<!DOCTYPE`。
   - 尺寸强校验：`1 <= w, h <= 32768` 且 `w * h <= 134217728`；绝不把未验证字节或 `.gif` 交给 `Image.load_*_from_buffer()`。
2. **并行预校验与格式转码**：
   - `prevalidate_local_refs()` 按字节降序、每批最多 `512` 项 / `128 MiB` 提交 `WorkerThreadPool.add_group_task()` 并缓存结果至 `_prep_cache`。
   - `.png` / `.jpg` / `.jpeg` / `.webp` 保留原格式；`.bmp` 与 `.svg` 栅格化转为 `.png`；`.gif` 在 `skip_missing_assets == true` 时警告降级为 `""`，`false` 时报错中止。
3. **双通道发布与清理**：
   - 实机宿主走 `SharedAssetStore.Publish`（按内容 SHA-256 跨战役去重），取消或异常时由 `cleanup_published()` 清理本轮新建文件；无头验证回退生成确定性 `asset://<sha256>.<ext>`；远端 URL 在 `download_remote_assets == true` 时走 `session.archive_remote_image(url, proxy)`。
