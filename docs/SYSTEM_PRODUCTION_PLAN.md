# NewfoundExile 遊戲系統製作流程規劃（Multi-Phase Plan）

本計畫依據 [NewfoundExile_遊戲系統企劃書_最終版.md](file:///D:/dev/NewfoundExile/NewfoundExile_遊戲系統企劃書_最終版.md)（同步鏡像於 [GAME_SPEC_FINAL.md](file:///D:/dev/NewfoundExile/main_project/docs/GAME_SPEC_FINAL.md)）與現行 Godot 4.7.2 程式碼基線制定。本文件只規劃流程與驗收門檻，不包含實作程式碼。所有階段在負責人明確下達執行指令後才開始實作。

## 目標與架構變更總覽

本計畫將現行 `NewfoundExile`（原 `CoreKeeperGodot`）轉型為企劃書最終版規格，包含六項系統重構：

1. 移除挖牆採礦、鎬子工具、工作台合成與牆面地板火把放置，保留既有的星環原野、六座教官村莊（119 張實裝美術與 7 份格網 JSON）、單手劍與圓盾素材庫、地下城與天空之城場景樣板。
2. 建立集中化 JSON 設定表、大數安全運算與 Account Save v3（單帳號 3 角色欄位＋共用倉庫＋舊檔遷移備份）。
3. 切換操控為滑鼠移動加方向鍵輔助，釋放 `Q/W/E/R` 技能槽與 `S/O/M/I/F/P` 熱鍵並支援自訂改鍵，同時加入登入選角與創角流程。
4. 導入純函式統一屬性計算器與 PoE 式攻防公式（物理減傷、純比值命中迴避、暴擊抵抗溢出、四元素 90% 上限、等差 ±10%），升級至 Lv.150 與六職業四階轉職（10、30、60、100 級）。
5. 實作全部位 7 格裝備快照、七品質與 18 種可重複潛能詞綴、50G 商店放大鏡鑑定、熱鍵 `O` 三分頁鍛造（100% 強化、鎖詞重鑄、批量分解）、資料驅動技能引擎、六職 26 招與 Lv.150 六職 AI 隊友。
6. 補齊 30 秒個別掉落物清理、玩家自動戰鬥掛機與品質過濾、星環城中央主城、熱鍵 `M` 大地圖、六區 18 張野外圖與 6 位紅圈機制野外 BOSS、終局隨機輿圖副本與 100 組 seed 連通驗證。

### 實測基線（2026-12-06，Godot 4.7.2 無頭模式，隔離 APPDATA，經 `tools/run_all_checks.ps1 -Suite all` 驗證）

以下數值皆為 `PR-01` 完成後於現行專案實際執行測得，作為後續每個 PR 的回歸與效能門檻基準。

| 驗證腳本 | 檢查數 | 失敗數 | 實測耗時 | 狀態 |
|---|---:|---:|---:|---|
| `tools/verify_onboarding_assets.gd` | 23 | 0 | 398 ms | PASS |
| `tools/verify_asset_integration.gd` | 192 | 0 | 2,610 ms | PASS |
| `tools/verify_onboarding.gd` | 160 | 0 | 17,071 ms | PASS |
| `tools/verify_bots.gd` | 93 | 0 | 23,940 ms | PASS |
| `tools/verify_base_regression.gd` | 111 | 0 | 7,246 ms | PASS |
| `tools/bench_baseline.gd`（5 輪取樣） | errors=0 | 0 | 16,907 ms | PASS |
| 合計 | 579 | 0 | 68,202 ms | PASS |

效能探針基線（5 輪正式取樣，1 次暖身，確認工作量 `dungeon_enemies=42`、`dungeon_bots=5`、`dungeon_bosses=1`、`moved_entities=28`）：

- `dungeon_physics_step_ms`：中位數 `2.719 ms`（區間 `1.983` 至 `4.565 ms`），失敗門檻 `> 8.0 ms` 或較基線退化超 20%。
- `scene_switch_ms`（地下城往返天空之城）：中位數 `131.281 ms`（區間 `122.977` 至 `359.940 ms`，天空 `33.823 ms`、地下城 `97.458 ms`），失敗門檻 `> 164.1 ms`（基線 +25%）。
- `village_switch_ms`（鐵誓營地加星塔村完整切場）：中位數 `49.638 ms`（區間 `46.661` 至 `51.314 ms`，鐵誓 `24.907 ms`、星塔 `23.922 ms`），失敗門檻 `> 62.0 ms`（基線 +25%）。

現況與額外落地紀錄：專案目錄 `D:\dev\NewfoundExile\main_project` 已於 `PR-04` 階段完成 Git 初始化（`origin` 指向 `EthanZhung/NewfoundExile.git`），並依順序推進每個 PR 與進度紀錄。另於 `PR-08` 後完成兩項計畫外里程碑：`ART-B1B2`（匯入 66 張 V2 裝備、基礎道具、26 招技能圖示與 2 隻召喚物精靈）以及 `UX-6JOBS`（`fcd0b82`，匯入六職業 2,304 張八向精靈、移除轉職祭壇改由各村教官單職一轉、地下城傳送 NPC 與返回傳送點、動態按鍵提示）。

## 落地順序（Landing Order）

共 21 個獨立可驗證單元，依 Phase 0 至 Phase 6 順序落地：

1. `PR-01`（Phase 0，`AUD-001`、`AUD-002`、`V2-001`）：基線鎖定、統一驗證腳本與效能探針。
2. `PR-02`（Phase 1，`DEC-303`）：減法清理，移除挖礦、鎬子、工作台合成與建築放置（人工審查門檻）。
3. `PR-03`（Phase 1，`CORE-001`）：集中化 JSON 設定載入器與安全數值模組（可與 `PR-02` 平行）。
4. `PR-04`（Phase 1，`CORE-002`）：實例 ID 生成器與 Account Save v3 遷移（人工審查門檻）。
5. `PR-05`（Phase 1，`CORE-003`、`DEC-302`）：滑鼠移動、方向鍵輔助與 `Q/W/E/R/S/O/M/I/F/P` 可重綁定輸入（人工審查門檻）。
6. `PR-06`（Phase 1，`LOGIN-001`）：3 角色欄位登入選角、創角頁、Lv.0 新手武器與共用倉庫介面（人工審查門檻）。
7. `PR-07`（Phase 2，`STAT-001`、`DEC-306`）：純函式統一屬性計算器與 PoE 式攻防結算器（可於 `PR-03` 後與 `PR-04`～`PR-06` 平行）。
8. `PR-08`（Phase 2，`STAT-002`、`STAT-003`、`LV-150`）：Lv.150 等級上限、每級 5 點配點與 `S` 能力值表（人工審查門檻）。
9. `PR-09`（Phase 2，`WP-001`、`JOB-001`、`JOB-002`、`DEC-304`）：六職業資料表、10/30/60/100 四階轉職與六村教官互動（人工審查門檻）。
10. `PR-10`（Phase 3，`EQ-001`～`004`）：7 部位裝備等級快照、七品質與 `I` 背包穿脫及古代特效減量（人工審查門檻）。
11. `PR-11`（Phase 3，`ENH-001`～`003`、`DEC-305`）：強化石掉落、`O` 鍛造 `[強化]`（100% 成功）與 `[分解]`（1～64 顆雙石）分頁（人工審查門檻）。
12. `PR-12`（Phase 3，`AFX-001`～`003`、`DEC-305`）：18 種潛能池、50G 商店放大鏡鑑定與 `O` 鍛造 `[潛能重鑄]` 鎖詞分頁（人工審查門檻）。
13. `PR-13`（Phase 4，`SK-CORE-01`～`06`）：資料驅動技能引擎、狀態與召喚生命週期及 `Q/W/E/R` 四槽技能列（人工審查門檻）。
14. `PR-14`（Phase 4，`SK-WAR-01..04`、`SK-NIN-01..04`、`SK-LAN-01..04`）：近戰三職業 12 招技能（人工審查門檻）。
15. `PR-15`（Phase 4，`SK-MEC-01..04`、`SK-DRU-01..05`、`SK-MAG-01..05`）：遠程與法系三職業 14 招技能含 0 轉普攻技（可與 `PR-14` 平行，人工審查門檻）。
16. `PR-16`（Phase 4，`SK-AI-01`、`DEC-308`）：AI 玩家隊友升級至 Lv.150 與六職業技能協戰。
17. `PR-17`（Phase 5，`LOOT-001`、`AUTO-001`～`004`）：30 秒個別掉落物清理與玩家自動戰鬥掛機及品質過濾（可於 `PR-10` 與 `PR-13` 後與 `PR-14`～`PR-16` 平行，人工審查門檻）。
18. `PR-18`（Phase 5，`WORLD-001`～`003`）：中央主城「星環城」、`M` 全島大地圖與一城六村放射動線（人工審查門檻）。
19. `PR-19`（Phase 5，`WILD-001`～`006`、`DEC-307`）：六區 18 張野外圖、白藍黃三階怪物變異與 6 位紅圈機制野外 BOSS（人工審查門檻）。
20. `PR-20`（Phase 6，`DUN-001`～`004`）：輿圖掉落與原子消耗、100 組 seed 程序化地城與開啟等級快照鎖定（人工審查門檻）。
21. `PR-21`（Phase 6，`QA-001`、`QA-002`、`SK-QA-01`、`QA-003` 程式驗收）：全流程跨系統回歸、10 萬次抽樣與溢位審計、效能比對與 Forward+ 實機擷圖驗收（人工審查門檻）。

## 相依關係圖與檔案邊界

### 平行與序列關係

- 獨立起點（自現行基線分支）：`PR-01`。
- `PR-01` 後可平行分支：`PR-02`（減法清理）與 `PR-03`（JSON 設定與安全數值），兩者修改檔案不重疊。
- `PR-03` 後可平行分支：`PR-07`（純函式屬性與戰鬥計算器）獨立於 `PR-04`、`PR-05`、`PR-06`，可在 Phase 1 同步實作並測試。
- `PR-13` 後可平行分支：`PR-14`（戰士、忍者、槍騎兵 12 招）、`PR-15`（機械師、德魯伊、魔法師 14 招）與 `PR-17`（30 秒掉落清理與自動戰鬥）分屬不同新檔，僅在收斂階段由 `PR-16` 與 `PR-21` 整合。
- `PR-06` 與 `PR-09` 後可平行分支：`PR-18`（星環城與 `M` 大地圖）可與 Phase 3 的 `PR-11`、`PR-12` 同步推進。

```text
PR-01 (Baseline & Bench)
 ├── PR-02 (Subtract Mining/Craft) ──┬── PR-04 (Save v3) ── PR-05 (Inputs) ── PR-06 (Login/Create)
 └── PR-03 (Config & SafeMath) ──────┘         │                  │                    │
       │                                       └────────┬─────────┘                    │
       └── PR-07 (Pure Stat/Combat) ────────────────────┴── PR-08 (Lv150 & S UI)       │
                                                                 │                     │
                                                            PR-09 (6 Jobs / 4 Tiers) ──┼── PR-18 (Hub & M Map)
                                                                 │                     │        │
                                                            PR-10 (7-Slot Equip) ──────┤        │
                                                                 ├── PR-11 (Forge O: Enh/Dismantle) ── PR-12 (Appraise/Reforge)
                                                                 └── PR-13 (Skill Core & QWER) ─────────┬── PR-19 (18 Wild Maps & 6 Bosses) ── PR-20 (Atlas Dungeons)
                                                                           ├── PR-14 (Melee 12) ──┐     │
                                                                           ├── PR-15 (Ranged 14) ─┴── PR-16 (AI Bots Lv150)
                                                                           └── PR-17 (30s Loot & Auto-Battle)
                                                                                                         │
                                                            PR-12 + PR-16 + PR-17 + PR-20 ──────────► PR-21 (Full E2E QA & Perf)
```

### 各 PR 允許修改的檔案範圍

為避免 `scripts/player.gd`（1,573 行）、`scripts/world.gd`（2,294 行）與 `scripts/hud.gd`（2,373 行）持續膨脹，新系統邏輯一律拆入子目錄純模組，舊腳本只作薄接線層。

| PR ID | 新增或修改檔案 | 審查門檻 |
|---|---|---|
| `PR-01` | `tools/run_all_checks.ps1`, `tools/bench_baseline.gd`, `tools/verify_base_regression.gd`, `docs/PROGRESS_LOG.md`, `docs/TASK_BOARD.md` | 否 |
| `PR-02` | `project.godot`, `scripts/item_db.gd`, `scripts/player.gd`, `scripts/world.gd`, `scripts/hud.gd`, `tools/verify_onboarding.gd`, `tools/verify_asset_integration.gd` | 是 |
| `PR-03` | `project.godot`, `scripts/core/game_config.gd`, `scripts/core/safe_math.gd`, `data/config/*.json`, `tools/verify_core_config.gd` | 否 |
| `PR-04` | `scripts/core/id_generator.gd`, `scripts/core/account_save.gd`, `scripts/save_manager.gd`, `tools/verify_save_v3.gd` | 是 |
| `PR-05` | `project.godot`, `scripts/core/input_config.gd`, `scripts/player.gd`, `scripts/main.gd`, `scripts/hud.gd`, `tools/verify_input_bindings.gd` | 是 |
| `PR-06` | `scenes/login_screen.tscn`, `scripts/ui/login_screen.gd`, `scripts/ui/stash_panel.gd`, `scripts/main.gd`, `scripts/player.gd`, `tools/verify_login_flow.gd` | 是 |
| `PR-07` | `scripts/combat/stat_calculator.gd`, `scripts/combat/combat_resolver.gd`, `tools/verify_combat_math.gd` | 否 |
| `PR-08` | `scripts/player.gd`, `scripts/slime.gd`, `scripts/slime_king.gd`, `scripts/hud.gd`, `scripts/ui/stat_panel.gd`, `tools/verify_stats_and_lv150.gd` | 是 |
| `PR-09` | `scripts/core/job_system.gd`, `scripts/item_db.gd`, `scripts/player.gd`, `scripts/world.gd`, `scripts/hud.gd`, `scripts/pixel_art.gd`, `tools/verify_jobs_four_tiers.gd` | 是 |
| `PR-10` | `scripts/equipment/equipment_instance.gd`, `scripts/equipment/equipment_generator.gd`, `scripts/ui/equipment_tooltip.gd`, `scripts/player.gd`, `scripts/hud.gd`, `scripts/item_db.gd`, `tools/verify_equipment_7slots.gd` | 是 |
| `PR-11` | `scripts/equipment/forge_service.gd`, `scripts/ui/forge_panel.gd`, `scripts/item_db.gd`, `scripts/slime.gd`, `scripts/slime_king.gd`, `scripts/hud.gd`, `tools/verify_forge_enhance_dismantle.gd` | 是 |
| `PR-12` | `scripts/equipment/potential_service.gd`, `scripts/equipment/forge_service.gd`, `scripts/ui/forge_panel.gd`, `scripts/ui/equipment_tooltip.gd`, `scripts/combat/stat_calculator.gd`, `scripts/item_db.gd`, `scripts/hud.gd`, `tools/verify_appraisal_and_reforge.gd` | 是 |
| `PR-13` | `scripts/skills/skill_engine.gd`, `scripts/skills/status_system.gd`, `scripts/skills/cast_controller.gd`, `scripts/skills/summon_manager.gd`, `scripts/skills/summon_unit.gd`, `scripts/ui/skill_bar.gd`, `scripts/player.gd`, `scripts/hud.gd`, `tools/verify_skill_core.gd` | 是 |
| `PR-14` | `data/config/skills_config.json`, `scripts/skills/behaviors_melee.gd`, `scripts/skills/skill_engine.gd`, `tools/verify_skills_melee.gd` | 是 |
| `PR-15` | `data/config/skills_config.json`, `scripts/skills/behaviors_ranged.gd`, `scripts/skills/skill_engine.gd`, `tools/verify_skills_ranged.gd` | 是 |
| `PR-16` | `scripts/bot_roster.gd`, `scripts/bot_adventurer.gd`, `scripts/main.gd`, `tools/verify_bots.gd` | 否 |
| `PR-17` | `scripts/loot_drop.gd`, `scripts/combat/auto_battle_controller.gd`, `scripts/ui/auto_battle_panel.gd`, `scripts/player.gd`, `scripts/hud.gd`, `tools/verify_loot_and_auto.gd` | 是 |
| `PR-18` | `scripts/world_registry.gd`, `scripts/world.gd`, `scripts/main.gd`, `scripts/hud.gd`, `scripts/ui/world_map_panel.gd`, `data/config/world_config.json`, `tools/verify_world_map_and_hub.gd` | 是 |
| `PR-19` | `data/config/enemies_config.json`, `scripts/enemies/wild_enemy.gd`, `scripts/enemies/wild_boss.gd`, `scripts/enemies/telegraph_overlay.gd`, `scripts/world_registry.gd`, `scripts/world.gd`, `scripts/main.gd`, `tools/verify_wild_regions_and_bosses.gd` | 是 |
| `PR-20` | `scripts/dungeon/atlas_generator.gd`, `scripts/dungeon/atlas_instance.gd`, `scripts/world.gd`, `scripts/main.gd`, `scripts/item_db.gd`, `tools/verify_atlas_dungeons.gd` | 是 |
| `PR-21` | `tools/verify_full_e2e.gd`, `tools/verify_distribution_and_perf.gd`, `tools/capture_v2_evidence.gd`, `docs/TASK_BOARD.md`, `docs/PROGRESS_LOG.md` | 是 |

---

## 逐項 PR 執行與驗收清單

### PR-01｜Phase 0 基線鎖定、統一驗證腳本與效能探針（`AUD-001`、`AUD-002`、`V2-001`）

- [x] **Depends on**：無（自現行專案起點開始）。
- [x] **Files**：`tools/run_all_checks.ps1`、`tools/bench_baseline.gd`、`tools/verify_base_regression.gd`、`docs/PROGRESS_LOG.md`、`docs/TASK_BOARD.md`。
- [x] **Change**：建立一鍵隔離 `APPDATA` 執行全部 Godot 無頭測試的 PowerShell 工具與效能基準探針；逐項驗證 `BASE-01` 至 `BASE-11` 並將 `AUD-001`、`AUD-002`、`V2-001` 的實測結果寫回文件。
- [x] **Observable result**：執行 `powershell -ExecutionPolicy Bypass -File tools/run_all_checks.ps1 -Suite all` 輸出全部 6 支腳本耗時、579 項檢查總數與效能基線 JSON；未修改任何既有玩法或存檔。
- [x] **Unit**：`tools/verify_base_regression.gd`（111 項）與現行四套測試共 579 項全數 0 失敗，Exit 0。
- [x] **Live**：以 Vulkan Forward+ 視窗（RTX 4060 Laptop GPU）啟動 `res://scenes/main.tscn` 走訪星環原野、鐵誓營地與地下城，擷取 3 張 1541×866 實機圖目視確認 0 腳本錯誤與 0 破圖（Exit 0）。
- [x] **Perf**：以 `tools/bench_baseline.gd` 測得 5 輪基線並鎖定門檻：`dungeon_physics_step_ms` 中位數 2.719 ms（區間 1.983～4.565 ms）、`scene_switch_ms` 中位數 131.281 ms（區間 122.977～359.940 ms）、`village_switch_ms` 中位數 49.638 ms（區間 46.661～51.314 ms）、5 套單元測試總耗時 51,265 ms（`errors=0`、`moved_entities=28`）。
- [x] **Devlog**：同步更新 `DEVLOG.md` 與 `../開發日誌/115-12-06_開發日誌.md`。

### PR-02｜Phase 1 減法清理：移除挖礦、鎬子、工作台與建築放置（`DEC-303`）

- [x] **Depends on**：`PR-01`。
- [x] **Files**：`project.godot`、`scripts/item_db.gd`、`scripts/save_manager.gd`、`scripts/player.gd`、`scripts/world.gd`、`scripts/hud.gd`、`scripts/main.gd`、`scripts/slime.gd`、`scripts/slime_king.gd`、`scripts/loot_drop.gd`、`tools/verify_onboarding.gd`、`tools/verify_bots.gd`、`tools/verify_base_regression.gd`（未觸及 `assets/weapons/swordsman/`）。
- [x] **Change**：移除 `wood_pickaxe`、`copper_pickaxe`、`iron_pickaxe`、`workbench`、`torch`、`dirt`、`stone`、`wood_floor`、`wood_wall`、`copper_ore`、`iron_ore`、牆面挖掘邏輯、`RECIPES` 合成配方與熱鍵 `C` 合成介面；於 `save_manager.gd` 加入舊檔移除物品清洗以防既有存檔損毀。保留 `assets/weapons/swordsman/` 單手武器與圓盾素材、地下城裝飾光源火把、補給商人買賣與星環原野／六村導覽。
- [x] **Observable result**：開局不再給予木鎬，點擊牆壁不再挖掘，按 `C` 不再開出工作台合成視窗；商店商品移除火把與礦石並保持買賣功能正常。
- [x] **Unit**：`tools/run_all_checks.ps1 -Suite all` 全數 0 失敗（602 checks：`verify_onboarding_assets` 23、`verify_asset_integration` 192、`verify_onboarding` 163、`verify_bots` 91、`verify_base_regression` 133 含 `BASE-12` 22 項減法契約）。
- [x] **Live**：以 Forward+（Vulkan 1.4.357 / RTX 4060）實機啟動遊戲，在地下城確認左鍵點岩壁無破壞掉落、右鍵空地無放置、按 `C` 無合成視窗、商店買賣小型生命藥水正常，2 張 1541×866 實機圖目視檢核通過（`PR02_LIVE_SMOKE PASS`, Exit 0）。
- [x] **Perf**：正常頻率複測（2026-12-07 09:57，65,119 ms 全套 Exit 0、`errors=0`、`dungeon_enemies=39`、`moved_entities=27`）：`dungeon_physics_step_ms` p50 `3.417 ms`（區間 `2.439`～`3.817 ms`，低於 8.0 ms 門檻）、`scene_switch_ms` p50 `102.268 ms`（較 `PR-01` 基線 `131.281 ms` 快 22%）、`village_switch_ms` p50 `38.443 ms`（較基線 `49.638 ms` 快 22.6%）、`verify_onboarding.gd` `16,680 ms`（快於基線 `17,071 ms`）。
- [x] **Devlog**：同步更新 `DEVLOG.md` 與 `../開發日誌/115-12-07_開發日誌.md`。
- [x] **Review gate**：負責人確認並授權續推 `PR-03`（2026-12-07）。

### PR-03｜Phase 1 集中化 JSON 設定載入器與安全數值模組（`CORE-001`）

- [x] **Depends on**：`PR-01`（可與 `PR-02` 平行）。
- [x] **Files**：`project.godot`、`scripts/core/game_config.gd`、`scripts/core/safe_math.gd`、`data/config/combat_config.json`、`data/config/jobs_config.json`、`data/config/equipment_config.json`、`data/config/skills_config.json`、`data/config/world_config.json`、`data/config/loot_config.json`、`tools/verify_core_config.gd`、`tools/run_all_checks.ps1`。
- [x] **Change**：建立邊界驗證式 JSON 設定載入器 `GameConfig`（讀取失敗或數值越界時記錄錯誤並安全回退），並建立 `SafeMath` 封裝大數乘方、強化成本 `2^k` 封頂與非負整數保護，將企劃書全部原型建議參數集中到 `data/config/*.json`（註：企劃書第 5.3 節 18 列展開四元素獨立抗性實為 21 種潛能詞綴，完整保留）。
- [x] **Observable result**：遊戲啟動即載入 6 份設定 JSON，任何非法機率（負值、總和為 0、NaN）或極端強化成本計算都不會拋出溢位或崩潰。
- [x] **Unit**：`tools/verify_core_config.gd` 66/66 PASS，接入 `tools/run_all_checks.ps1 -Suite all` 全套 7 支腳本共 668 checks、0 failures（Exit 0）。
- [x] **Live**：以 Forward+（Vulkan 1.4.357 / RTX 4060）啟動 `res://scenes/main.tscn` 於執行期讀取 `GameConfig` 全 6 域鍵值，動態注入損毀 JSON 確認紀錄 `push_warning` 且安全回退續跑 10 幀不當機並正常還原（`PR03_LIVE_SMOKE PASS`, Exit 0）。
- [x] **Perf**：指標 `config_load_ms`（全 6 份 JSON 載入與驗證耗時，100 次平均），實測 `2.3002 ms`／次（失敗門檻 `> 5.0 ms`／次）。
- [x] **Devlog**：同步更新 `DEVLOG.md`、`docs/PROGRESS_LOG.md` 與 `../開發日誌/115-12-07_開發日誌.md`。

### PR-04｜Phase 1 實例 ID 與 Account Save v3（3 角色＋共用倉庫＋舊檔保護）（`CORE-002`）

- [x] **Depends on**：`PR-02`、`PR-03`。
- [x] **Files**：`scripts/core/id_generator.gd`、`scripts/core/account_save.gd`、`scripts/save_manager.gd`、`tools/verify_save_v3.gd`、`tools/run_all_checks.ps1`。
- [x] **Change**：建立 `IdGenerator` 產生唯一裝備、掉落、副本、角色與交易實例 ID；建立 `AccountSave` v3 結構（`account_version: 3`、共用倉庫物品陣列、按鍵與減特效設定、3 角色槽位、128 筆 `processed_tx_ids` 防重放交易）。擴充 `save_manager.gd` 保留既有 v1／v2 介面不破既有回歸，新增 v3 原子讀寫與 `migrate_legacy_save_to_v3`（自動備份 `.v1v2.bak`、`swordsman/scout/wind_mage` 映射 `warrior/ninja/mage`、已移除採礦物品折算金幣、遷移失敗不覆蓋原檔）。
- [x] **Observable result**：同一帳號檔案可持久化 3 位獨立角色與 1 份共用倉庫；重跑遷移兩次結果一致且不會複製物品或遺失舊備份。
- [x] **Unit**：`tools/verify_save_v3.gd` 52/52 PASS（10,000 次 ID 零碰撞、v1／v2 遷移與補償、損毀舊檔不寫入、主檔損毀由 `.bak` 回復、同 `tx_id` 存倉／取倉重試冪等、滿包原子拒取），全套 9 支腳本 807/807 PASS。
- [x] **Live**：Forward+ 實機視窗於隔離 `APPDATA` 放入 v2 舊檔完成遷移產生 `.v1v2.bak`、驗證 `swordsman→warrior` 與金幣補償、物品存倉重載不遺失（`PR04_PR07_LIVE_SMOKE PASS`, Exit 0）。
- [x] **Perf**：10 輪完整 3 角色滿 32 格加 64 格共用倉庫實測：純序列化／解析／驗證 `cpu_p50_ms=2.7295 ms`（區間 `2.292`～`4.365 ms`）、完整磁碟往返 `disk_p50_ms=17.7010 ms`（區間 `14.872`～`23.214 ms` `<= 25.0 ms`；系統瓶頸為 Windows Defender 對 `%TEMP%` 新寫入檔案之同步掃描）。
- [x] **Devlog**：同步更新 `DEVLOG.md`、`docs/PROGRESS_LOG.md` 與 `../開發日誌/115-12-07_開發日誌.md`。
- [x] **Review gate**：負責人於 2026-12-07 核准 `DEC-310`（直接轉換不留 `.v1v2.bak`，成功寫入 v3 後移除舊檔）並授權續推至 Phase 1 完成。

### PR-05｜Phase 1 滑鼠移動、方向鍵輔助與全系統熱鍵重綁定（`CORE-003`、`DEC-302`）

- [x] **Depends on**：`PR-02`、`PR-04`。
- [x] **Files**：`project.godot`、`scripts/core/input_config.gd`、`scripts/player.gd`、`scripts/main.gd`、`scripts/hud.gd`、`tools/verify_input_bindings.gd`、`tools/run_all_checks.ps1`。
- [x] **Change**：移除 `WASD` 移動綁定，保留方向鍵輔助移動並實作滑鼠左鍵點地移動／拖移／鎖定怪物自動追擊普攻。新增 `InputConfig` 管理 `Q/W/E/R`（四轉技能）、`S`（能力值）、`O`（強化）、`M`（大地圖）、`I/B`（背包）、`F`/右鍵（互動，移除原本 `F` 切換性別）、`P`（組隊）、`Space`（跳躍）、`Shift`（衝刺），支援保留鍵與衝突偵測、系統選單按鍵設定頁改鍵保存至 Account Save v3，並在模態視窗或文字輸入聚焦時封鎖技能與面板觸發。
- [x] **Observable result**：左鍵點地平滑移動、點怪自動走近普攻、方向鍵即時覆寫移動；按 `W/A/S/D` 不再誤移動角色；改鍵後重開遊戲維持自訂鍵位。
- [x] **Unit**：`tools/verify_input_bindings.gd` 49/49 PASS（預設動作鍵碼、滑鼠移動與鎖怪追擊、衝突偵測與保留鍵拒絕、模態與 `LineEdit` 聚焦阻擋 `Q/W/E/R/S/O/M/I`、重載 Account Save v3 鍵位一致），全套 10 支腳本 856/856 PASS（Exit 0）。
- [x] **Live**：Forward+ 實機視窗（Vulkan 1.4.357 / RTX 4060）實測左鍵點地移動、點擊地下城史萊姆追擊普攻、按 `F` 互動星環引導者不切換性別、開啟按鍵設定視窗驗證衝突拒絕（`O→Q`）與重綁（`O→K`）重載保留（`PR05_LIVE_SMOKE PASS` 11/11，按鍵面板截圖目視全 12 列無裁切）。
- [x] **Perf**：同主機狀態 A/B 配對實測（`tools/bench_baseline.gd`，5 輪取樣）：`65f58ca` 基線 `step_p50=11.566 ms`、`village_p50=187.794 ms`；`PR-05` `step_p50=10.543 ms`（複測 `11.327 ms`，優於基線 2.1%～8.8%）、`village_p50=182.919 ms`（-2.6%），無物理幀退化。
- [x] **Devlog**：同步更新 `DEVLOG.md`、`docs/PROGRESS_LOG.md`（`LOG-010`）與 `../開發日誌/115-12-07_開發日誌.md`。
- [x] **Review gate**：依負責人 2026-12-07 授權直通 Phase 1 完成，本 PR 驗收通過並提交 Git。

### PR-06｜Phase 1 登入選角（3 角色欄）、創角與 Lv.0 新手武器（`LOGIN-001`）

- [x] **Depends on**：`PR-04`、`PR-05`。
- [x] **Files**：`scenes/login_screen.tscn`、`scripts/ui/login_screen.gd`、`scripts/ui/stash_panel.gd`、`scripts/item_db.gd`、`scripts/main.gd`、`scripts/player.gd`、`scripts/hud.gd`、`scripts/world.gd`、`project.godot`、`tools/verify_login_flow.gd`、`tools/run_all_checks.ps1`。
- [x] **Change**：建立啟動入口 `scenes/login_screen.tscn`（`project.godot` `run/main_scene`），完整實作 0/3（進入灰、刪除灰、建立綠）、1～2/3（三鍵皆綠）、3/3（進入綠、刪除綠、建立灰）狀態機與二次確認刪除。創角頁支援命名、男／女 V2 初心者即時動畫與立繪預覽、6 職 Lv.0 新手武器（`starter_warrior`～`starter_mage`，轉職後禁穿並提示「與目前職業不相符」）；另建共用倉庫介面 `StashPanel` 支援 3 角色跨槽存取並由 `Main` 統一主導首場景載入與共用 `TileSet` 快取。
- [x] **Observable result**：無角色時只能點建立；建滿 3 角後建立按鈕變灰禁用；確認刪除 1 角後恢復可建立；角色 1 存入共用倉庫之銅劍可由角色 3 登入領出，滿包原子拒取。
- [x] **Unit**：`tools/verify_login_flow.gd` 62/62 PASS（0/3～3/3 按鈕禁用與色系、確認刪除重載保留、6 把 Lv.0 新手武器數值與轉職禁穿、跨角色共用倉庫轉移、滿包原子拒取、舊版 v2 自動遷移），全套 11 支腳本 918/918 PASS（Exit 0）。
- [x] **Live**：Forward+ 實機視窗（Vulkan 1.4.357 / RTX 4060）走完 0/3 空大廳→創角 1（女／新手魔法書進星環原野）→存銅劍入共用倉庫→建第 2、3 角確認 3/3 建立變灰→角色 3 領出銅劍→刪除角色 2 後重開檢核無殘留（`PR06_LIVE_SMOKE PASS` 16/16，4 張實機圖目視通過）。
- [x] **Perf**：指標 `login_to_world_ms`（點擊進入遊戲到主場景首幀就緒）：無頭 `verify_login_flow.gd` 實測 **244.14 ms**、Forward+ 實機視窗實測 **417.23 ms**（均低於 `600 ms` 門檻；並因共用 `TileSet` 快取與消除雙重載圖使 `verify_base_regression.gd` 總耗時由 19.6s 縮短至 16.1s）。
- [x] **Devlog**：同步更新 `DEVLOG.md`、`docs/PROGRESS_LOG.md`（`LOG-011`）與 `../開發日誌/115-12-07_開發日誌.md`。
- [x] **Review gate**：依負責人 2026-12-07 授權直通 Phase 1 完成，本 PR 驗收通過並提交 Git，Phase 1 全數結案。

### PR-07｜Phase 2 純函式統一屬性計算器與 PoE 式攻防結算器（`STAT-001`、`DEC-306`）

- [x] **Depends on**：`PR-03`（可與 `PR-04`～`PR-06` 平行）。
- [x] **Files**：`scripts/combat/stat_calculator.gd`、`scripts/combat/combat_resolver.gd`、`tools/verify_combat_math.gd`、`tools/run_all_checks.ps1`。
- [x] **Change**：建立不依賴節點樹的純函式模組 `StatCalculator` 與 `CombatResolver`（含強型別 `CombatParams` 單一路徑結算）。前者統一計算 12 項屬性與全部上限（暴率／暴抗／吸血 100%、四元素抗性各 90%、移速軟上限 160%、最大 HP 變動只做 `[0, max_hp]` 截斷不回滿）；後者實作物理減傷 `DEF/(DEF+10*AtkLv+50)`、純比值命中 `clamp(HIT/(HIT+EVA*0.25), 0.05, 1.00)`、暴抗溢出扣減暴傷（底限 100%）、四元素傷害、有效傷害吸血與等差 ±10% 壓制。
- [x] **Observable result**：給定角色與怪物快照即可算出確定性最終屬性與單次攻擊結果，UI 與戰鬥邏輯直接共用同一回傳結構。
- [x] **Unit**：`tools/verify_combat_math.gd` 87/87 PASS（覆蓋全部 12 屬性上限、命中迴避相等 80%、暴抗溢出底限 100%、必暴對無敵 0 傷 0 吸血、過量擊殺只依有效扣血吸血、等差 ±10% 不動元素抗性與 1,000 次對戰模擬），全套 9 支腳本 807/807 PASS。
- [x] **Live**：Forward+ 實機視窗載入即時 `GameConfig` 驅動 `StatCalculator` 與 `CombatResolver` 模擬 1,000 次實戰對戰，確認等命中迴避命中 813 次且傷害與吸血與純函式預期一致（`PR04_PR07_LIVE_SMOKE PASS`, Exit 0）。
- [x] **Perf**：指標 `resolve_10k_hits_ms`（5 輪各 10,000 次完整 `resolve_hit` 結算），實測 p50 `46.8380 ms`（區間 `45.970`～`52.559 ms`，單次約 `4.68 us`），通過 `<= 50.0 ms` 門檻。
- [x] **Devlog**：同步更新 `DEVLOG.md`、`docs/PROGRESS_LOG.md` 與 `../開發日誌/115-12-07_開發日誌.md`。

### PR-08｜Phase 2 Lv.150 上限、每級 5 點配點與 `S` 能力值表（`STAT-002`、`STAT-003`、`LV-150`）

- [x] **Depends on**：`PR-04`、`PR-05`、`PR-07`。
- [x] **Files**：`scripts/player.gd`、`scripts/slime.gd`、`scripts/slime_king.gd`、`scripts/wind_projectile.gd`、`scripts/hud.gd`、`scripts/main.gd`、`scripts/save_manager.gd`、`scripts/core/account_save.gd`、`scripts/ui/stat_panel.gd`、`tools/verify_stats_and_lv150.gd`、`tools/verify_base_regression.gd`、`tools/verify_input_bindings.gd`、`tools/verify_bots.gd`、`tools/run_all_checks.ps1`。
- [x] **Change**：角色等級上限提升至 Lv.150（滿級顯示 `MAX` 並停止新經驗與新點數）；每次升 `N` 級發放 `5 * N` 自由能力點（Lv.150 累計 745 點），可分配 `ATK +1`、`DEF +1`、`MaxHP +10`、`HIT +5`、`EVA +5`（加 MaxHP 不自動補滿 HP）。將玩家與怪物實戰傷害接入 `StatCalculator` 與 `CombatResolver`（含等差 ±10%），實作熱鍵 `S` 角色能力值面板 `StatPanel` 顯示全部 12 項屬性與剩餘點數，並持久化至 Account Save v3。
- [x] **Observable result**：按 `S` 開啟能力值表，升級取得 5 點並即時加點生效；升至 Lv.150 後經驗條鎖定顯示 `EXP MAX`，實戰中打高等怪與低等怪正確套用等差 ±10%。
- [x] **Unit**：`tools/verify_stats_and_lv150.gd` 52/52 PASS，全套 12 支腳本 `tools/run_all_checks.ps1 -Suite all` 共 **1,070 checks, 0 failures**（Exit 0）。
- [x] **Live**：Forward+ 實機（Vulkan 1.4.357 / RTX 4060）按 `S` 開啟 590×520 `StatPanel`（不遮擋血條）、配點 `+5 MaxHP/+5 ATK/+5 HIT` 驗證受傷 HP 維持 60/150 不回滿、攻擊 Lv.2 綠史萊姆精確造成 15 點等差減傷傷害、Lv.150 顯示 `EXP MAX`（`PR08_LIVE_SMOKE` 13/13 PASS，3 張實機圖目視通過）。
- [x] **Perf**：`tools/bench_baseline.gd`（5 輪取樣，`errors=0`）：正常頻率實測 `step_p50=3.464 ms`（`2.825`～`3.878 ms`，低於 `8.0 ms` 門檻，且修復史萊姆追擊後 `moved_entities=194` 零退化）、`switch_p50=103.400 ms`（快於 `PR-01` 基線 21.2%）、`village_p50=36.784 ms`（快於基線 25.9%）。
- [x] **Devlog**：同步更新 `DEVLOG.md`、`docs/PROGRESS_LOG.md`（`LOG-013`）、`docs/TASK_BOARD.md` 與 `../開發日誌/115-12-07_開發日誌.md`。
- [x] **Review gate**：負責人於 2026-12-08 確認並授權推進至 `PR-09`。

### PR-09｜Phase 2 六職業資料、四階轉職（10/30/60/100）與六村教官流程（`WP-001`、`JOB-001`、`JOB-002`、`DEC-304`）

- [x] **Depends on**：`PR-08`。
- [x] **Files**：`scripts/core/job_system.gd`、`scripts/item_db.gd`、`scripts/player.gd`、`scripts/hud.gd`、`scripts/core/account_save.gd`、`tools/verify_jobs_four_tiers.gd`、`tools/run_all_checks.ps1`（六職業八向精靈、`job_shrine` 移除與單職一轉基礎已由 `fcd0b82` 提前落地）。
- [x] **Change**：建立 `JobSystem` 獨立管理 `level`、`job_id`（`novice` 與 `warrior/ninja/lancer/mechanist/druid/mage`）、`job_tier`（0～4）與 `unlocked_skill_ids`；嚴格禁止跳轉、重複領取或轉職刪舊技能。將六職業資料與武器分類收斂至 `GameConfig`（`jobs_config.json`）單一來源（`bot_roster.gd` 仍維持舊三職相容直到 `PR-16` 切換）。擴充六村教官對話卡支援一至四轉（Lv.10/30/60/100）與技能解鎖預覽；一轉完成後卸下並鎖定 Lv.0 新手武器，點擊提示「與目前職業不相符」。
- [x] **Observable result**：初心者可在任一村莊 Lv.10 一轉確立職業，後續達 30／60／100 級回對應村莊教官解鎖二至四轉；舊新手武器轉職後無法再裝上。
- [x] **Unit**：`tools/verify_jobs_four_tiers.gd`（137/137 PASS）驗證六職業四階順序解鎖、9 級禁一轉、跳轉被拒、跨職教官被拒、轉職後保留低階技能、Lv.0 新手武器一轉後穿戴遭拒並回傳正確訊息、Account Save v3 存讀無偏差；全套 13 支單元腳本合計 1,155 checks, 0 failures（Exit 0）。
- [x] **Live**：Forward+ 實機（Vulkan 1.4.357 / RTX 4060）於鐵誓營地完成 Lv.10 一轉並驗證 `starter_warrior` 禁穿、星塔村跨職拒轉、鐵誓營地二至四轉與重讀持久化（`PR09_LIVE_SMOKE PASS` 11/11，3 張實機截圖目視通過）。
- [x] **Perf**：`tools/bench_baseline.gd`（5 輪取樣，`errors=0`、`moved_entities=209`～`210`）：本輪筆電降頻（`verify_onboarding.gd` 為 `PR-01` 基線 2.57 倍）下測得全套 `switch_p50=369.593 ms`、`village_p50=122.231 ms`、`step_p50=13.912 ms`；單跑 `-Suite bench` 測得 `step_p50=8.804 ms`、`switch_p50=397.889 ms`、`village_p50=130.442 ms`。
- [x] **Devlog**：同步更新 `DEVLOG.md`、`docs/PROGRESS_LOG.md`（`LOG-015`）與 `docs/開發日誌/115-12-08_開發日誌.md`（並鏡像至 `../開發日誌/115-12-08_開發日誌.md`）。
- [ ] **Review gate**：轉職互動與六職切換流程，合併前等待負責人檢視。

### PR-10｜Phase 3 7 部位裝備快照、七品質與 `I` 背包穿脫及古代特效（`EQ-001`～`004`）

- [x] **Depends on**：`PR-08`、`PR-09`。
- [x] **Files**：`scripts/equipment/equipment_instance.gd`、`scripts/equipment/equipment_generator.gd`、`scripts/ui/equipment_tooltip.gd`、`scripts/player.gd`、`scripts/hud.gd`、`scripts/item_db.gd`、`scripts/core/account_save.gd`、`scripts/loot_drop.gd`、`scripts/world.gd`、`scripts/slime.gd`、`scripts/slime_king.gd`、`scripts/main.gd`、`scripts/ui/stash_panel.gd`、`tools/verify_equipment_7slots.gd`、`tools/run_all_checks.ps1`。
- [x] **Change**：建立 7 部位裝備快照模型 `EquipmentInstance` 與預編譯權重生成器 `EquipmentGenerator`（武器限職業；衣服、褲子、鞋子、手套、耳環、戒指全職業通用），掉落瞬間鎖定玩家等級並依 `SafeMath.equipment_scaled_stat` 一次取整計算基礎值；依定案機率（55/25/12/5/2/0.8/0.2%）與倍率（1.0x～4.0x）生成七品質與對應詞綴槽位（1/2/3/4/5/6/6）。更新 `I`/`B` 背包加入 7 格裝備欄、結構化提示卡 `EquipmentTooltip`、非色彩品質符號徽章、古代彩色漸層與系統選單「減少特效靜態模式」（持久化至 `AccountSave.settings.reduced_ancient_vfx`），並接入 14 件六職業 V2 武器與 6 件防具／飾品實裝圖示。
- [x] **Observable result**：角色 10 級打到的裝備升級到 50 級後仍維持 Lv.10 與原快照數值；背包、裝備欄、共用倉庫與地面掉落同步顯示非色彩品質徽章與色碼；穿脫任一部位即時更新 `S` 能力值表與實戰戰鬥結算。
- [x] **Unit**：`tools/verify_equipment_7slots.gd`（90/90 PASS）驗證 14 把 V2 武器與 6 件通用防具／飾品基礎公式、跨職與新手武器禁穿、全職通用防具飾品穿戴、Lv.10 裝備升至 Lv.50 不變級、交換／整理／丟棄重拾／入倉取倉／Account Save v3 讀檔快照不變、滿包原子拒卸、舊圓盾相容與七品質邊界／50,000 次抽樣覆蓋；全套 14 支單元腳本合計 1,265 checks, 0 failures（Exit 0）。
- [x] **Live**：Forward+ 實機（Vulkan 1.4.357 / RTX 4060，1541×866）驗證 Lv.25 戰士穿齊 7 部位 7 品質裝備、古代雙手大劍提示卡與卸下按鈕、傳奇忍者匕首跨職紅色警訊、暫停選單切換「減少特效靜態模式：開」、`S` 能力面板數值連動與地面古代裝備標籤（`PR10_LIVE_SMOKE` 21/21 PASS，4 張實機截圖目視通過）。
- [x] **Perf**：`gen_10k_equips_ms` 實測 **55.65 ms**（10,000 件唯一 ID，低於 `120.0 ms` 門檻）；古代漸層特效開啟與靜態模式 5 輪交替每幀耗時差實測 **0.8462 ms**（低於 `1.0 ms` 門檻）；`tools/bench_baseline.gd` 5 輪 `errors=0`（`moved_entities=206`）。
- [x] **Devlog**：同步更新 `DEVLOG.md`、`docs/PROGRESS_LOG.md`（`LOG-016`）、`docs/TASK_BOARD.md` 與 `docs/開發日誌/115-12-11_開發日誌.md`（並鏡像至 `../開發日誌/115-12-11_開發日誌.md`）。
- [ ] **Review gate**：全新 7 格裝備欄、品質 tooltip 與古代靜態模式，合併前等待負責人審視。

### PR-11｜Phase 3 強化石掉落與 `O` 鍛造 `[強化]`／`[分解]` 分頁（`ENH-001`～`003`、`DEC-305`）

- [ ] **Depends on**：`PR-10`。
- [ ] **Files**：`scripts/equipment/forge_service.gd`、`scripts/ui/forge_panel.gd`、`scripts/item_db.gd`、`scripts/slime.gd`、`scripts/slime_king.gd`、`scripts/hud.gd`、`tools/verify_forge_enhance_dismantle.gd`。
- [ ] **Change**：接入已註冊圖示的 `enhancement_stone` 與暫代圖 `reforge_stone`，怪物擊殺依設定 15% 掉落 1～3 顆強化石。建立純原子服務 `ForgeService` 實作全部位 100% 成功強化（每 10 級消耗翻倍：`2^k` 石與 `100 * 2^k` 金，增幅 +5%/+6%/+8%/+10% 每級，大數安全防護）與批量分解（僅限背包未穿戴且未鎖定裝備，產出雙石各 `2^(品質階級-1)` 顆）。建立熱鍵 `O` 鍛造視窗的 `[強化]` 與 `[分解]` 分頁並加防連點鎖。
- [ ] **Observable result**：按 `O` 可選任意部位裝備查看強化前後數值與消耗，確認後 100% 升級並即時反映至戰鬥；分解分頁可依品質一鍵勾選批量分解並同時取得強化石與重鑄石。
- [ ] **Unit**：`tools/verify_forge_enhance_dismantle.gd` 驗證 `+9→+10`、`+10→+11`、`+19→+20`、`+20→+21`、`+30→+31`、`+40→+41` 成本與增幅、資源不足零扣款、極大等級（+60）安全不溢位、已裝備或鎖定裝備不可分解、七品質分解產出精確為 1/2/4/8/16/32/64 雙石。
- [ ] **Live**：Forward+ 實機按 `O` 連續強化一件武器至 +11、再切 `[分解]` 勾選一般與特殊品質批量分解，重開遊戲確認強化等級與石頭數量一致。
- [ ] **Perf**：指標 `batch_dismantle_200_ms`（一次分解 200 件裝備含存檔序列化耗時），探針 `tools/verify_forge_enhance_dismantle.gd`。失敗門檻 > 20.0 ms。
- [ ] **Devlog**：同步更新 `DEVLOG.md`、`docs/PROGRESS_LOG.md` 與當日 `../開發日誌/<民國年-月-日>_開發日誌.md`。
- [ ] **Review gate**：新增 `O` 鍛造視窗雙分頁與二次確認回饋，合併前等待負責人確認。

### PR-12｜Phase 3 18 種潛能池、50G 放大鏡鑑定與 `O` 鍛造 `[潛能重鑄]`（`AFX-001`～`003`、`DEC-305`）

- [ ] **Depends on**：`PR-11`。
- [ ] **Files**：`scripts/equipment/potential_service.gd`、`scripts/equipment/forge_service.gd`、`scripts/ui/forge_panel.gd`、`scripts/ui/equipment_tooltip.gd`、`scripts/combat/stat_calculator.gd`、`scripts/item_db.gd`、`scripts/hud.gd`、`tools/verify_appraisal_and_reforge.gd`。
- [ ] **Change**：建立 `PotentialService` 管理依品質未鑑定機率（10%～100%）、未鑑定裝備僅生效基礎值、商店常駐 50G 販售加怪物 3% 掉落 `appraisal_magnifier`（已註冊 `item_appraisal_magnifier`）。實作背包放大鏡原子鑑定（永久鎖定 1～6 條可重複 18 種詞綴，僅 `+#` 依當下角色等級 +8%/級縮放，`+#%` 維持固定區間）與 `[潛能重鑄]` 分頁（最多鎖 `總條數 - 1` 條，鎖 0～5 條消耗 1/2/6/18/54/162 顆重鑄石）。
- [ ] **Observable result**：未鑑定裝備在背包顯示鎖定潛能標記；用放大鏡鑑定後永久顯露詞綴並套用至 `S` 面板與實戰；進 `O` 的 `[潛能重鑄]` 可勾選鎖詞並只重抽未鎖詞條。
- [ ] **Unit**：`tools/verify_appraisal_and_reforge.gd` 驗證未鑑定穿戴不生效隱藏詞綴、鑑定消耗精確 1 放大鏡且已鑑定與不足不扣、重讀存檔與進出倉庫絕不重擲、18 種詞綴皆可抽中且允許重複、`+#` 依洗鍊時等級成長而 `+#%` 不成長、鎖 0～5 條消耗精確為 1/2/6/18/54/162、全鎖遭拒、全部 18 種詞綴實戰數值正確生效。
- [ ] **Live**：Forward+ 實機向商人買放大鏡 → 鑑定一件傳奇裝備（6 條詞綴）→ 開 `O` 鎖定 2 條重鑄（扣 6 顆重鑄石）→ 確認鎖定條不變、其餘 4 條更新並即時反映在 `S` 面板。
- [ ] **Perf**：指標 `reforge_10k_rolls_ms`（10,000 次 6 條潛能重鑄耗時），探針 `tools/verify_appraisal_and_reforge.gd`。失敗門檻 > 80.0 ms。
- [ ] **Devlog**：同步更新 `DEVLOG.md`、`docs/PROGRESS_LOG.md` 與當日 `../開發日誌/<民國年-月-日>_開發日誌.md`。
- [ ] **Review gate**：鑑定流程與鎖詞重鑄 UI 互動，合併前等待負責人確認。

### PR-13｜Phase 4 資料驅動技能引擎、狀態／召喚系統與 `Q/W/E/R` 四槽列（`SK-CORE-01`～`06`）

- [ ] **Depends on**：`PR-09`、`PR-10`。
- [ ] **Files**：`scripts/skills/skill_engine.gd`、`scripts/skills/status_system.gd`、`scripts/skills/cast_controller.gd`、`scripts/skills/summon_manager.gd`、`scripts/skills/summon_unit.gd`、`scripts/ui/skill_bar.gd`、`scripts/player.gd`、`scripts/hud.gd`、`tools/verify_skill_core.gd`。
- [ ] **Change**：建立資料驅動技能引擎（解鎖／武器／冷卻／目標校驗、多段獨立命中、AoE／扇形／直線、投射物與最多 1 次不重複連鎖）、狀態系統（固定 tick DoT、冰凍／束縛／無敵／影分身、BOSS 控場減半或改緩速、死亡與切場清理）、施法控制器（有效落點不穿牆位移、1 秒自動集氣與打斷不進 CD、長按連發與放開／死亡／切場停止）與召喚物管理器（屬性快照、主從敵我、全死才起算 CD）。實作 `SkillBar` 顯示 `Q/W/E/R` 四槽冷卻、集氣條與召喚存活狀態，並於本階段一併將 `fcd0b82` 先行加入的六職臨時 Q 技遷移至 `SkillEngine` 單一路徑（同步清除 `player.gd` 舊臨時分支）。
- [ ] **Observable result**：HUD 底部顯示 `Q/W/E/R` 四個技能槽，隨一至四轉依序亮起；測試技能可完整驗證多段、一次連鎖、DoT、集氣、長按與召喚物全死才 CD。
- [ ] **Unit**：`tools/verify_skill_core.gd` 覆蓋六項核心契約：未解鎖／錯武器拒施、連鎖最多跳 1 次且不重擊同怪、10 秒 DoT 精確結算 10 次、集氣被打斷不進 CD、長按死亡立即停火、2 隻召喚物第 1 隻死亡不起算 CD 且第 2 隻死亡後僅起算一次 CD。
- [ ] **Live**：Forward+ 實機確認 `Q/W/E/R` 四槽顯示、滑鼠點擊與鍵盤施放一致、切圖後殘留 DoT 與召喚物安全清理不報空指標錯。
- [ ] **Perf**：指標 `active_status_200_step_ms`（場上 50 隻怪物同時掛 4 層 DoT 加 6 隻召喚物跑 300 物理幀平均耗時），探針 `tools/verify_skill_core.gd`。對照 `PR-01` 基線，失敗門檻 > 8.0 ms／幀。
- [ ] **Devlog**：同步更新 `DEVLOG.md`、`docs/PROGRESS_LOG.md` 與當日 `../開發日誌/<民國年-月-日>_開發日誌.md`。
- [ ] **Review gate**：四槽技能 HUD 與施法中斷手感，合併前等待負責人確認。

### PR-14｜Phase 4 近戰三職業 12 招技能（戰士、忍者、槍騎兵）（`SK-WAR-01..04`、`SK-NIN-01..04`、`SK-LAN-01..04`）

- [ ] **Depends on**：`PR-13`。
- [ ] **Files**：`data/config/skills_config.json`、`scripts/skills/behaviors_melee.gd`、`scripts/skills/skill_engine.gd`、`tools/verify_skills_melee.gd`。
- [ ] **Change**：依企劃書第 4.2 節填入並實作近戰三職全部 12 招（皆配暫代清晰特效標示實際判定範圍）：戰士旋風斬、180° 橫掃（不打背後）、躍擊（合法落點不穿牆）、震地；忍者雙重打擊（兩段獨立命中）、分身斬（背後 50% 傷害持續 300 秒、重施刷新）、連鎖手里劍（最多連鎖 1 次）、閃現打擊（必暴）；槍騎兵突刺、霸王槍（1 秒集氣必暴、被控打斷不進 CD）、龍捲風（追蹤 10 秒每 0.5 秒結算共 20 次、CD 11 秒）、槍連擊（按住每 0.18 秒刺擊最長 5 秒、放開後 CD 6 秒）。
- [ ] **Observable result**：戰士、忍者、槍騎兵達 10/30/60/100 級後皆可施放各自全 4 招並呈現對應判定與暫代視覺。
- [ ] **Unit**：`tools/verify_skills_melee.gd` 逐招測試 12 招規格（含橫掃不擊背後、躍擊牆邊不穿牆、分身 300 秒與 50% 傷、龍捲風精確 20 tick 與施放起算 CD 11 秒、槍連擊放開立即停）。
- [ ] **Live**：Forward+ 實機切換三職業於地下城依序施放 12 招，目視確認碰撞範圍與暫代特效對齊且無卡牆。
- [ ] **Perf**：指標 `tornado_and_clone_step_ms`（場上同時 3 龍捲風加分身連擊 300 物理幀），探針 `tools/verify_skills_melee.gd`。失敗門檻 > 8.0 ms／幀。
- [ ] **Devlog**：同步更新 `DEVLOG.md`、`docs/PROGRESS_LOG.md` 與當日 `../開發日誌/<民國年-月-日>_開發日誌.md`。
- [ ] **Review gate**：12 招近戰位移、集氣與長按手感，合併前等待負責人試玩確認。

### PR-15｜Phase 4 遠程與法系三職業 14 招技能含 0 轉普攻技（機械師、德魯伊、魔法師）（`SK-MEC-01..04`、`SK-DRU-01..05`、`SK-MAG-01..05`）

- [ ] **Depends on**：`PR-13`（可與 `PR-14` 平行）。
- [ ] **Files**：`data/config/skills_config.json`、`scripts/skills/behaviors_ranged.gd`、`scripts/skills/skill_engine.gd`、`tools/verify_skills_ranged.gd`。
- [ ] **Change**：依企劃書第 4.2 節填入並實作 14 招：機械師雙重射擊、手榴彈（CD 2s）、小型機器人（2 隻各 50% 攻血施放雙重射擊、全死才 CD 20s）、呼叫支援轟炸（0.5s 紅圈預警後 3 段轟炸、CD 30s）；德魯伊 0 轉普攻魔法彈、治療術（回血 = 玩家攻擊力不超上限不補敵）、神聖守護（友軍無敵 3s、CD 20s）、天使長（120% HP／80% 攻、死後 CD 20s）、神聖之光（CD 5s）；魔法師 0 轉普攻冰霜彈（10% 冰凍 2s，對 BOSS 減半或改緩速）、連鎖閃電（最多連鎖 1 次）、蔓藤地獄（束縛 10s 每秒 0.5x 攻共 10 次、不影響後進入者、CD 12s）、三重攻擊（初擊＋燒傷 5s＋中毒 5s＋冰凍 5s、CD 10s）、火隕石（CD 5s）。
- [ ] **Observable result**：德魯伊與魔法師滑鼠左鍵普攻直接發射魔法彈／冰霜彈，不佔 `Q/W/E/R`；三職業四轉全 14 招皆可正常施放並正確判定敵我與召喚冷卻。
- [ ] **Unit**：`tools/verify_skills_ranged.gd` 逐招驗證 14 招（含固定 RNG 測冰霜彈 10% 冰凍、蔓藤不抓後入怪、三重攻擊 10 次獨立 DoT、雙機器人第 1 隻死不 CD 第 2 隻死才 CD 20s、治療術與神聖守護僅影響友軍）。
- [ ] **Live**：Forward+ 實機切換機械師、德魯伊、魔法師依序施放普攻與四槽技能，實測呼叫轟炸紅圈預警與大天使／機器人協戰。
- [ ] **Perf**：指標 `ranged_summons_and_dots_step_ms`（場上 2 機器人＋1 天使長＋蔓藤＋三重攻擊 DoT 跑 300 幀），探針 `tools/verify_skills_ranged.gd`。失敗門檻 > 8.0 ms／幀。
- [ ] **Devlog**：同步更新 `DEVLOG.md`、`docs/PROGRESS_LOG.md` 與當日 `../開發日誌/<民國年-月-日>_開發日誌.md`。
- [ ] **Review gate**：遠程投射、召喚物與隊友輔助技能手感，合併前等待負責人確認。

### PR-16｜Phase 4 AI 玩家隊友升級 Lv.150 與六職業技能協戰（`SK-AI-01`、`DEC-308`）

- [ ] **Depends on**：`PR-14`、`PR-15`。
- [ ] **Files**：`scripts/bot_roster.gd`、`scripts/bot_adventurer.gd`、`scripts/main.gd`、`tools/verify_bots.gd`。
- [ ] **Change**：將 `BotRoster` 等級上限由 30 升至 150，22 位候選冒險者平均分布於新六職業（`warrior/ninja/lancer/mechanist/druid/mage`），達 10/30/60/100 級自動解鎖對應技能並經 `SkillEngine` 施放（嚴格遵守冷卻與敵我規則）。確保玩家德魯伊的治療術與神聖守護可作用於入隊 AI 隊友，反之亦然。
- [ ] **Observable result**：地圖內出現新六職業 AI 冒險者，邀請入隊後使用新技能協戰，可成長至 Lv.150 並正確存檔。
- [ ] **Unit**：更新後的 `tools/verify_bots.gd`（涵蓋六職業分布、Lv.150 封頂、AI 技能冷卻守約、組隊互相治療與 Account Save v3 存讀）全數 0 失敗。
- [ ] **Live**：Forward+ 實機按 `P` 邀請 4 位不同職業 AI 隊友打怪與打史萊姆王，確認無搶未組隊 BOSS、不卡牆、隊友血條與狀態正常。
- [ ] **Perf**：指標 `tools/verify_bots.gd` 耗時與 5 隻六職 AI 同時施放技能時的 `avg_step_ms`。對照 `PR-01` 基線（`verify_bots.gd` 23,740 ms），失敗門檻為退化 > 15% 或 `avg_step_ms` > 8.0 ms。
- [ ] **Devlog**：同步更新 `DEVLOG.md`、`docs/PROGRESS_LOG.md` 與當日 `../開發日誌/<民國年-月-日>_開發日誌.md`。

### PR-17｜Phase 5 個別 30 秒掉落物清理與玩家自動戰鬥掛機（`LOOT-001`、`AUTO-001`～`004`）

- [ ] **Depends on**：`PR-10`、`PR-13`（可與 `PR-14`～`PR-16` 平行）。
- [ ] **Files**：`scripts/loot_drop.gd`、`scripts/combat/auto_battle_controller.gd`、`scripts/ui/auto_battle_panel.gd`、`scripts/player.gd`、`scripts/hud.gd`、`tools/verify_loot_and_auto.gd`。
- [ ] **Change**：`loot_drop.gd` 依個別實例生成時間起算滿 30 秒自動清除，以單一交易旗標裁定同幀拾取與到期（絕不重複拾取、絕不刪除已入包物品或任務持久物件）。建立獨立於 AI 隊友的 `AutoBattleController`（預設關閉、切圖自動關閉、手動點擊移動或觸發 `_has_pending_interact` 遠距尋路互動時立即接管打斷、嚴守技能冷卻與藥水消耗）與設定面板，提供四項獨立開關：自動喝水（預設 HP 40%）、錨點範圍內自動索敵（無怪原地不動不跨區追擊）、自動拾取（滿包跳過不死循環）與七品質＋六種非裝備（金幣／藥水／強化石／重鑄石／放大鏡／輿圖）過濾。
- [ ] **Observable result**：地上掉落物各自精準於第 30 秒消失；開啟自動掛機後只打錨點附近怪、低血喝水並依勾選品質撿裝，手動點地即立刻讓出控制權。
- [ ] **Unit**：`tools/verify_loot_and_auto.gd` 驗證錯開 5 秒的兩件掉落各別於 30 秒移除、同幀拾取與到期零重複、自動喝水無藥／滿血不扣、錨點外遠怪不追、七品質與六非裝備過濾逐項生效、滿包不卡死、切圖自動關閉、設定存入 Account Save v3 且不干擾 AI 隊友。
- [ ] **Live**：Forward+ 實機開啟自動掛機於怪區觀察 40 秒，驗證喝水、打怪、品質過濾拾取、未撿掉落 30 秒消失與手動點地即時打斷。
- [ ] **Perf**：指標 `loot_200_drops_step_ms`（地面同時存在 200 件掉落物並開啟自動拾取篩選跑 300 物理幀），探針 `tools/verify_loot_and_auto.gd`。失敗門檻 > 8.0 ms／幀。
- [ ] **Devlog**：同步更新 `DEVLOG.md`、`docs/PROGRESS_LOG.md` 與當日 `../開發日誌/<民國年-月-日>_開發日誌.md`。
- [ ] **Review gate**：掛機面板 UI、錨點索敵距離與手動優先體驗，合併前等待負責人試玩確認。

### PR-18｜Phase 5 中央主城「星環城」、`M` 大地圖與一城六村動線（`WORLD-001`～`003`）

- [ ] **Depends on**：`PR-06`、`PR-09`。
- [ ] **Files**：`scripts/world_registry.gd`、`scripts/world.gd`、`scripts/main.gd`、`scripts/hud.gd`、`scripts/ui/world_map_panel.gd`、`data/config/world_config.json`、`tools/verify_world_map_and_hub.gd`。
- [ ] **Change**：新增中央主城場景 `star_ring_city`（設隨機輿圖副本中央傳送門占位、帳號共用倉庫 NPC、補給買賣 NPC、社交廣場與通往六座村莊的 6 道放射傳送門；美術未交付前使用可辨識暫代地形登錄 `A-WLD-01`）。實作熱鍵 `M` 全島大地圖面板 `WorldMapPanel`（既有 `M` 鍵舊切場已於 `fcd0b82` 停用，此處顯示主城、六村、18 張野外圖位置與玩家即時定位，不自動傳送、不影響小地圖）。更新六座村莊傳送門及 `fcd0b82` 新增的 `portal_to_hub` 目的地，雙向連通星環城、野外 1 與星環原野。
- [ ] **Observable result**：按 `M` 打開星環大陸放射狀大地圖並標出目前所在區域；玩家可從星環城經傳送門抵達全部六村，再往返共用倉庫與補給商人。
- [ ] **Unit**：`tools/verify_world_map_and_hub.gd` 驗證主城與六村雙向傳送可達、主城所有 NPC 與傳送門 BFS 連通、按 `M` 開關不影響小地圖與不觸發自動傳送、星環原野既有的 160 項教學回歸持續通過。
- [ ] **Live**：Forward+ 實機走訪星環城廣場、開啟共用倉庫與商店、按 `M` 檢視全島定位並經傳送門進入六座村莊。
- [ ] **Perf**：指標 `world_map_open_ms` 與 `scene_switch_ms`（主城切換至六村平均耗時），探針 `tools/verify_world_map_and_hub.gd`。失敗門檻為開圖 > 16.0 ms 或切場超過 `PR-01` 基線 +25%。
- [ ] **Devlog**：同步更新 `DEVLOG.md`、`docs/PROGRESS_LOG.md` 與當日 `../開發日誌/<民國年-月-日>_開發日誌.md`。
- [ ] **Review gate**：星環城廣場配置與 `M` 全島大地圖介面，合併前等待負責人審視。

### PR-19｜Phase 5 六區 18 張野外圖、白藍黃變異怪與 6 位紅圈機制野外 BOSS（`WILD-001`～`006`、`DEC-307`）

- [ ] **Depends on**：`PR-18`、`PR-13`。
- [ ] **Files**：`data/config/enemies_config.json`、`scripts/enemies/wild_enemy.gd`、`scripts/enemies/wild_boss.gd`、`scripts/enemies/telegraph_overlay.gd`、`scripts/world_registry.gd`、`scripts/world.gd`、`scripts/main.gd`、`tools/verify_wild_regions_and_bosses.gd`。
- [ ] **Change**：為六大區域各建立 3 張野外場景（`wild_<region>_1`、`wild_<region>_2`、`wild_<region>_boss`，共 18 張，蒼風草原野外三圖採竹林／武道高地配置，缺圖先用可辨識暫代地磚登錄 `A-WLD-02`～`07`）。實作 `WildEnemy`（依公式 `初始 HP * (1 + (Lv-1)*0.15) * 1.03^Lv` 與每級 +8%～10% 攻防成長；白 1.0x、藍 1.2x、黃 1.4x 體型與全能力變異；11 種區域怪物）。建立共用地面紅圈預警 `TelegraphOverlay`（詠唱結束即消失）與 `WildBoss` 完整實作 6 位野外 BOSS 必殺技：巨大肌肉黑猩猩（3s 蓄力大紅圈震盪大地，CD 20s）、不死的骷髏魔法師（召 5 隻學徒、CD 30s、上限 15 隻、滿 15 再召先讓最早 5 隻閃爍 2s 自爆再召新 5 隻）、受污染的狂暴巨熊（2s 吼叫減速 50% 持續 5s＋自身 0.5s 普攻加速 3s，CD 30s）、不受控的多功能大型機器人（召 5 機＋10 發隨機紅圈飛彈，CD 15s）、可怕的山賊頭目（吼叫攻+30%/速-30% 7s → 2s 後 4s 陀螺斬 → 2s 防-30% 虛弱喘息，CD 15s）、持妖刀的蒙面刀客（2s 收刀鎖定原座標不追蹤、紅圈瞬移居合斬，CD 10s）。
- [ ] **Observable result**：玩家可自任一村莊步入野外 1 → 野外 2 → 野外 BOSS 領地，遭遇白／藍／黃變異怪與具清晰紅圈預警的 6 位專屬野外 BOSS。
- [ ] **Unit**：`tools/verify_wild_regions_and_bosses.gd` 驗證 18 張野外圖連通與出生點合法、11 種怪與白藍黃三倍率公式精確、全部 6 位 BOSS 必殺技時序（含骷髏魔法師第 4 次召喚達 15 隻上限時最早 5 隻 2s 自爆、刀客鎖原座標離開即不受傷、山賊頭目結束必進 2s 虛弱防-30%、所有紅圈詠唱結束必清除）。
- [ ] **Live**：Forward+ 實機於 6 張野外 BOSS 領地各觀察至少 1 輪必殺技完整演出，確認紅圈清晰、閃避判定公平且無殘留節點。
- [ ] **Perf**：指標 `skeleton_boss_15_minions_step_ms`（不死骷髏魔法師召喚滿 15 隻學徒並觸發 5 隻自爆期間 300 物理幀平均耗時），探針 `tools/verify_wild_regions_and_bosses.gd`。失敗門檻 > 8.0 ms／幀。
- [ ] **Devlog**：同步更新 `DEVLOG.md`、`docs/PROGRESS_LOG.md` 與當日 `../開發日誌/<民國年-月-日>_開發日誌.md`。
- [ ] **Review gate**：6 位野外 BOSS 紅圈可讀性與閃避節奏，合併前等待負責人試玩確認。

### PR-20｜Phase 6 終局隨機「輿圖」地城副本與 100 組 Seed 連通驗證（`DUN-001`～`004`）

- [ ] **Depends on**：`PR-18`、`PR-19`。
- [ ] **Files**：`scripts/dungeon/atlas_generator.gd`、`scripts/dungeon/atlas_instance.gd`、`scripts/world.gd`、`scripts/main.gd`、`scripts/item_db.gd`、`tools/verify_atlas_dungeons.gd`。
- [ ] **Change**：加入堆疊道具 `dungeon_atlas`（已註冊 `item_dungeon_atlas`，合格怪預設 2% 掉落）。建立程序化地城生成器 `AtlasGenerator`（復用既有地下城與天空之城美術樣板作為主題池，依唯一 `instance_id` 與確定性 `seed` 生成房間、走道、入口、出口、白藍黃怪群與副本 BOSS；BFS 驗證入口→怪區→BOSS 區→出口 100% 連通與合法出生點，有限次重試失敗則安全中止）。星環城中央傳送門在副本建立成功後才原子扣除 1 張輿圖，並於開啟瞬間快照鎖定玩家等級至所有現存與後續生成怪物及 BOSS（途經升級不改變該場地城等級）。
- [ ] **Observable result**：在星環城中央傳送門消耗 1 張輿圖進入隨機地形地城；同 seed 重現同地形、不同 seed 地形不同；玩家在副本內由 Lv.10 升至 Lv.11 時副本怪與 BOSS 仍維持 Lv.10，下張新圖才套用 Lv.11。
- [ ] **Unit**：`tools/verify_atlas_dungeons.gd` 驗證連續 100 組不同 seed 100% 通過連通性／出生點／出口／BOSS 區檢查、同 seed 可完全重現、建立失敗不扣輿圖、連點開啟不重扣、Lv.10 開圖升 Lv.11 等級鎖定不漂移、退出後主世界成長不受影響。
- [ ] **Live**：Forward+ 實機於星環城開 2 張不同 seed 輿圖，實際走通入口到 BOSS 區擊殺並經出口返回主城，確認輿圖僅扣 2 張。
- [ ] **Perf**：指標 `atlas_gen_100_seeds_avg_ms`（100 組 seed 生成含 BFS 連通驗證平均耗時），探針 `tools/verify_atlas_dungeons.gd`。失敗門檻 > 40.0 ms／張（最差單張 > 120 ms）。
- [ ] **Devlog**：同步更新 `DEVLOG.md`、`docs/PROGRESS_LOG.md` 與當日 `../開發日誌/<民國年-月-日>_開發日誌.md`。
- [ ] **Review gate**：終局輿圖傳送門操作、死亡與退出回復流程，合併前等待負責人確認。

### PR-21｜Phase 6 跨系統端到端回歸、10 萬次抽樣審計與 Forward+ 總驗收（`QA-001`、`QA-002`、`SK-QA-01`、`QA-003` 程式門檻）

- [ ] **Depends on**：`PR-12`、`PR-16`、`PR-17`、`PR-20`。
- [ ] **Files**：`tools/verify_full_e2e.gd`、`tools/verify_distribution_and_perf.gd`、`tools/capture_v2_evidence.gd`、`docs/TASK_BOARD.md`、`docs/PROGRESS_LOG.md`。
- [ ] **Change**：建立端到端全系統回歸腳本 `verify_full_e2e.gd` 串連登入選角 → 創角 → 星環原野教學 → 教官村莊 → 四階轉職 → Lv.150 滿級 → 7 部位掉落／鑑定／強化／重鑄／分解 → 全 26 招技能 → AI 六職組隊 → 30 秒清理與自動掛機 → 星環城與 `M` 大地圖 → 6 位野外 BOSS → 輿圖隨機地城等級鎖定 → Account Save v3 與共用倉庫重載。另建立 100,000 次固定 seed 抽樣與大數安全審計腳本及 Forward+ 視覺擷圖回歸。更新 `docs/TASK_BOARD.md` 與 `docs/PROGRESS_LOG.md`。
- [ ] **Observable result**：一鍵跑完所有程式與數值回歸並產出實測報告與全系統實機擷圖，無未紀錄缺口。
- [ ] **Unit**：`tools/run_all_checks.ps1`（含全部 21 個 PR 測試腳本與 `verify_full_e2e.gd`）0 失敗；10 萬次抽樣七品質分布誤差在 99.9% 信賴區間內，Lv.150 與強化 +50 零溢位。
- [ ] **Live**：`tools/capture_v2_evidence.gd` 於 Forward+ 1280×720 與 1920×1080 擷取登入頁、`S` 面板、`O` 三分頁、`I` 裝備與古代靜態模式、`Q/W/E/R` 技能戰、星環城、`M` 大地圖、野外 BOSS 紅圈與隨機輿圖地城全組實機圖並目視複檢。
- [ ] **Perf**：全套效能比對報告對照 `PR-01` 實測基線，確認所有戰鬥與地城場景平均幀耗時 <= 8.0 ms（60 FPS 餘裕 >= 50%）、切圖耗時 <= 基線 +25%、存檔讀寫 <= 25.0 ms。
- [ ] **Devlog**：同步更新 `DEVLOG.md`、`docs/PROGRESS_LOG.md` 與當日 `../開發日誌/<民國年-月-日>_開發日誌.md`。
- [ ] **Review gate**：全系統最終驗收，等待負責人核准並決定正式美術批次（`A-SYS-01`、`A-SK-01`～`06`、`A-WP-01`、`A-WLD-01`～`07`）替換排程。

---

## 並行美術需求對接（不阻塞程式開發）

程式依 `docs/ART_PIPELINE.md` 原則先以清楚標示的 `PLACEHOLDER` 暫代素材推進，素材到位後依鍵值於 `PixelArt` 無痛替換，不重寫遊戲邏輯：

1. `A-SYS-01`（對接 `PR-10`～`PR-12`）：潛能重鑄石圖示、4 件防具與 2 件飾品基礎圖示、七品質外框。
2. `A-SK-01`～`A-SK-06`（對接 `PR-14`～`PR-15`）：六職業 26 招技能圖示、關鍵 VFX 與召喚物（小型機器人、天使長、影子分身）。
3. `A-WP-01`（對接 `PR-09`～`PR-10`）：六職業專屬分類武器圖示與握點（雙手大劍／大斧／大錘、匕首／飛鏢、長槍／長矛、手槍／火炮／衝鋒槍、魔法杖、魔法書／魔法球）。
4. `A-WLD-01`～`A-WLD-07`（對接 `PR-18`～`PR-19`）：星環城主城素材、`M` 大地圖底圖、六區野外地磚（含蒼風竹林）、11 種野外怪物與 6 位野外 BOSS。

## 尚未驗證與待拍板項目

以下事項不阻塞立即啟動 `PR-01`～`PR-03`，但須在對應 PR 合併前確認或驗證：

1. **Git 版本控制狀態（已解決）**：已於 `PR-04` 階段完成 `main_project` Git 初始化並推送 `origin`（`ETHANZhung/NewfoundExile.git`）。
2. **舊版 v1／v2 存檔遷移映射（已由 `DEC-310` 解決）**：已於 `PR-04`～`PR-05` 完成，將 `swordsman`/`scout`/`wind_mage` 轉為 `warrior`/`ninja`/`mage`、舊採礦／建築物品折算金幣，並於驗證寫入 v3 成功後直接移除舊 `savegame.json`。
3. **18 張野外圖推薦等級區間與 Lv.31～150 經驗曲線（影響 `PR-08`、`PR-19`）**：企劃書已定案 Lv.150 上限與怪物 HP 公式，但未指定各區野外 1／野外 2／BOSS 領地的建議等級帶與高階升級經驗公式；原型將先集中寫於 `data/config/world_config.json` 與 `data/config/combat_config.json`，後續再依試玩微調。
4. **輿圖副本死亡、重入與 AI 隊友規則（`DEC-209`，影響 `PR-20`）**：原型預設為單人或攜帶目前 AI 隊友進場，玩家死亡後返回星環城並關閉該次副本實例；若需改為可重入或限制隊友，請於 `PR-20` 前確認。
5. **正式美術視覺品質（`ART-002`～`004`、`ART-SK-01..02`）**：程式驗收完成前均為暫代圖，最終畫面品質待 ChatGPT 各批次美術交付並完成替換後再做最終視覺驗收。
