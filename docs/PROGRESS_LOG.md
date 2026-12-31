# AI 持續開發進度紀錄

規則：新增紀錄於本檔末端，保留舊紀錄，不改寫歷史。只有具有實際驗收證據的任務可標 DONE。若任務受阻，說明可繼續的其他任務；不虛構程式檔、執行結果、Git commit 或完成百分比。

## 目前狀態｜2026-12-04

| 指標 | 現況 |
|---|---|
| 既有 BASE 回歸 | 11 項保留 REPORTED_DONE，逐項核對由 AUD-002 處理 |
| 專案里程碑 | M1、M2、M3-A/B/C 已有歷史驗收，見 `../DEVLOG.md`；M3-D/E 依原紀錄待拍板 |
| 任務表 | 原有 37 項加 V2 43 項，共 80 項（另有 11 項 BASE 盤點），本輪未新增 DONE |
| 當前 READY | AUD-001 |
| V2 已知阻塞 | SK-EXTRA-01 等待第五招正式解鎖與槽位核准 |
| 最近實測紀錄 | 2026-12-03，四套無頭測試結果見 DEVLOG；本輪未重跑 |
| 版本控制 | 本輪未偵測到 Git 倉庫 |

## 2026-12-03 初始狀態（歷史）

| 指標 | 初始值 |
|---|---|
| 使用者回報既有功能完成 | 11 項（REPORTED_DONE） |
| 已驗證既有功能 | 0/11（尚未盤點） |
| 新增開發任務 | 37 項（含盤點、驗收與美術） |
| 已驗證完成新增任務 | 0/37 |
| 當前 READY | AUD-001 |
| 最近驗收版本 | 尚無 |
| 最近 Git commit | 尚無，待實際專案確認 |

更新方式：以 `TASK_BOARD.md` 當下 ID 及實際狀態重新計算，新增或拆分任務時同步更新分母。不要把 REPORTED_DONE 計入已驗證完成。可另外列出依模組的 DONE/總數，避免不同大小任務被錯誤解讀為工時百分比。

## 紀錄 LOG-000｜2026-12-03｜需求文件建立

- 整理既有 11 項回報完成的功能與新增功能，建立開發規則、任務相依及驗收、美術交接與決策清單。
- 尚未接觸程式專案，未執行任何遊戲、程式修改、測試或素材生成。初始任務及驗收均未宣稱完成。
- 下一步：AUD-001（讀取專案、盤點架構、執行方式、設定、存檔、版本控制及素材規格）。

## 下一輪紀錄（複製模板新增，不覆蓋舊紀錄）

```text
紀錄 ID：LOG-001
日期／時間：
執行者：
任務 ID：
開始狀態 → 結束狀態：
本輪目標及範圍：
已實作／已驗證內容：
修改檔案（實際路徑）：

測試證據：
- 測試名稱／命令：
- 預期：
- 實際結果：PASS / FAIL / NOT_RUN
- 截圖／測試日誌路徑（若有）：
- 回歸與存檔測試：

驗收清單：
- [ ] 正常流程
- [ ] 邊界／失敗流程
- [ ] 既有功能回歸
- [ ] 存檔及重複操作（若適用）

尚未驗證／風險／阻塞：
解除條件或需核准的 DEC ID：
新增／更新的素材 A ID（若有）：
Git commit 或差異位置（如有）：
新任務狀態／解鎖的相依：
下一個建議任務：
```

## 紀錄 LOG-001｜2026-12-04｜V2 文件合併與實作差異核對

- 依原始 `GAME_SPEC_V2_ADDENDUM.md` 更新專案規格、任務表、決策、美術清單與 Antigravity 入口。原有 37 項任務與 11 項 BASE 的 ID、狀態均保留。
- 以本機 `project.godot`、`scripts/player.gd`、`scripts/item_db.gd`、`scripts/bot_roster.gd`、`scripts/main.gd` 及最新開發日誌核對。玩家和機器人目前各有 30 級上限；現行三個進階職業、Q 主動技、W 移動、E 互動及 M 地圖操作列入遷移／回歸。M1、M2、M3-A/B/C 驗收沿用歷史紀錄。
- A-016～018 已從 Google Drive 核對 PNG 檔名與所在資料夾；Godot 中的匯入、顯示及核准待查。新增 26 張圖示及特效、召喚物與武器素材需求。
- 驗證範圍為文件連結、ID／相依、狀態、技能與數值一致性。Godot 執行、玩法與存檔回歸本輪未執行。下一項仍為 AUD-001，完成相依後執行 V2-001。

## 紀錄 LOG-002｜2026-12-04｜角色與道具素材匯入 Godot

- 專案新增 18 張男女立繪、384 張初心者動作影格、3 張道具 PNG 及 2 份初心者 `SpriteFrames` 資源。立繪及道具保留來源 PNG；初心者影格按既有角色畫布匯入為 110 × 99 像素。
- Godot 4.7.2 以無視窗匯入檢查並讀回素材，結果為 `ASSET_IMPORT_PASS textures=405 sprites=2 clips=80`。已核對圖檔尺寸、每組動畫的影格引用、循環與影格時間。
- 新增素材位於 `assets/characters/v2/`、`assets/icons/v2/`。A-016～018 的遊戲呈現、角色選擇介面與動畫切換待接入。既有任務狀態、遊戲腳本、場景及存檔維持現況。

## 紀錄 LOG-003｜2026-12-05｜星環新手教學、引導者與六村傳送

- ONB-000～ONB-005 依序完成。新增 23 張可重生的像素素材、星環原野、六座教官村、五頁引導劇情、六村選單與傳送黑幕。
- 新角色或確認重新冒險時從星環原野開始。保留地下城、天空之城、既有轉職與交易流程。舊存檔未含教學欄位時視為完成。六村只介紹對應職業，轉職仍走既有祭壇。
- 使用隔離存檔執行 Godot 4.7.2。`verify_onboarding_assets.gd` 23 項、`verify_onboarding.gd` 145 項、`verify_bots.gd` 93 項，全部 0 失敗。涵蓋六村與兩種門、存檔重載、v1／v2 的兩座舊地圖、移動鎖定及舊系統回歸。
- 實機使用 Forward+ 擷取星環原野、對話、六村選單、傳送黑幕與星塔村。依畫面驗收調整安全區小地圖與教官位置，避免遮擋。場景、角色與存檔測試使用隔離資料，保留玩家原存檔。

## 紀錄 LOG-004｜2026-12-05｜遊戲素材全面盤點與整合（七張地圖、教學圖示、M3-D 劍士武器、V2 初心者與立繪）

- 盤點 `AI專案/遊戲素材` 與 `CoreKeeperGodot/assets` 的所有落差，完成五項整合：
  1. 七張地圖完整美術（119 張透明 PNG 替換 23 張原型圖並補齊 96 張邊界、燈籠、祭壇、商人、地標、雙傳送門與星塔石橋）與 7 份場景對齊 `格網配置.json` 資料驅動建圖。
  2. 4 張教學移動方向圖示（`tutorial_move_*.png`）接入 `HUD` 教學徽章。
  3. M3-D 劍士第一批 6 件 256×256 裝備與 `weapon_grips.json` 接入（長劍／銅劍／鐵劍換圖、新增可合成彎刀／單手戰斧／副手圓盾 +4 防禦，修正手持與掉落物縮放）。
  4. 已匯入之 V2 初心者男女 40 組動畫（`F` 鍵切換）與 9 職業男女立繪接上 `PixelArt`。
  5. 已匯入之 3 張 V2 道具圖示（`item_enhancement_stone`、`item_appraisal_magnifier`、`item_dungeon_atlas`）於 `PixelArt` 完成鍵值註冊（保留 V2 強化／鑑定／輿圖系統待後續任務實作）。
- 修改檔案：`scripts/pixel_art.gd`、`scripts/world_registry.gd`、`scripts/world.gd`、`scripts/item_db.gd`、`scripts/player.gd`、`scripts/hud.gd`、`scripts/loot_drop.gd`、`scripts/inventory_slot_button.gd`、`tools/verify_onboarding.gd`、新增 `tools/verify_asset_integration.gd`，並同步更新 `DEVLOG.md`、`docs/ART_PIPELINE.md` 與 `../開發日誌/115-12-05_開發日誌.md`。
- 使用隔離 `$env:APPDATA` 執行 Godot 4.7.2 無頭測試與 Vulkan Forward+ 實機擷圖：`verify_onboarding_assets.gd` 23 項、`verify_asset_integration.gd` 192 項、`verify_onboarding.gd` 160 項、`verify_bots.gd` 93 項，共 468 項檢查、0 失敗（全部 Exit 0）。地下城、天空之城、存檔 v1／v2 遷移與既有操作維持正常。
- Forward+ 實機視覺驗收（`tools/capture_visual_evidence.gd`，10 張 1541×866 擷圖存於 `tools/evidence/v20261205/`）檢出並修正 4 項實機問題：暮影聚落商人移位（`[-5, 3]` → `[-2, 1]`）解除道路卡死並補入六村實體 NPC 連通性 BFS 回歸測試、銅輪工坊齒輪地標移至教官後方（`[0, 4]` → `[0, 1]`）、V2 頭像以 `AtlasTexture` 自動裁取上半身、調整 `weapon_grips.json` 手持武器與副手圓盾比例；修正後重拍與 468 項回歸全數通過。
- 實機演示錄影（`tools/record_showcase_20261205.gd`）輸出至 `D:\Gemini\遊戲製作\CoreKeeperGodot_全素材整合實機錄影_20261205.mp4`（1280×720 @ 30 FPS、35.73 秒、1,072 影格），完成 7 張成片影格抽檢無異常。

## 紀錄 LOG-005｜2026-12-06｜整合三份企劃文件並定稿《NewfoundExile》最終版企劃書

- 完整比對 `GAME_SPEC_V2_ADDENDUM.md`、雲端最新版 `NewfoudExile_遊戲系統企劃書_v1.docx`（v1.1）與 `遊戲功能開發待辦.txt`，逐項與專案負責人討論並拍板 9 項關鍵決策（`DEC-301`～`DEC-309`）。
- 產出最終權威規格 `../NewfoundExile_遊戲系統企劃書_最終版.md` 並同步鏡像至 `docs/GAME_SPEC_FINAL.md`，同步更新 `docs/DECISIONS.md` 與 `AGENTS.md`。
- 本輪為規格定稿，未修改遊戲腳本或存檔，先前 468 項無頭測試與 10 張實機圖、35.7 秒實機錄影基線維持不變。後續開發將依 `docs/GAME_SPEC_FINAL.md` 第 8.2 節 Phase 0 → Phase 6 分階段推進。

## 紀錄 LOG-006｜2026-12-06｜PR-01 基線鎖定、BASE-01～11 回歸與效能探針（`AUD-001`、`AUD-002`、`V2-001`）

- 任務 ID：`PR-01`（`AUD-001`、`AUD-002`、`V2-001`、`BASE-01`～`BASE-11`），狀態 `READY/TODO → DONE`。
- 本輪建立三支不改動遊戲玩法的工具腳本與一份總製作流程文件：
  - 新增：`tools/verify_base_regression.gd`、`tools/bench_baseline.gd`、`tools/run_all_checks.ps1`、`docs/SYSTEM_PRODUCTION_PLAN.md`。
  - 更新：`docs/TASK_BOARD.md`、`docs/PROGRESS_LOG.md`。
  - 未修改任何 `scripts/*.gd`、`scenes/*.tscn` 或玩家正式存檔。
- 專案盤點（`AUD-001`）：Godot 4.7.2-stable (official) Forward+，Windows PowerShell 5.1，尚未初始化 `.git` 倉庫；既有 16 支腳本、2 份主場景、9 場景格網與素材、存檔 v1/v2 機制與輸入映射均已完成核對。
- 統一無頭測試證據（命令 `powershell -ExecutionPolicy Bypass -File tools/run_all_checks.ps1 -Suite all`，隔離臨時 `$env:APPDATA` 並自動清理，總耗時 68,202 ms，Exit 0，0 失敗）：
  - `tools/verify_onboarding_assets.gd`：23 checks, 0 failures（398 ms）
  - `tools/verify_asset_integration.gd`：192 checks, 0 failures（2,610 ms）
  - `tools/verify_onboarding.gd`：160 checks, 0 failures（17,071 ms）
  - `tools/verify_bots.gd`：93 checks, 0 failures（23,940 ms）
  - `tools/verify_base_regression.gd`：111 checks, 0 failures（7,246 ms；`BASE-01` 10、`BASE-02` 10、`BASE-03` 7、`BASE-04` 8、`BASE-05` 5、`BASE-06` 14、`BASE-07` 28、`BASE-08` 4、`BASE-09` 11、`BASE-10` 9、`BASE-11` 5 全數 PASS）
  - 合計單元與回歸驗證：**579 checks, 0 failures**（51,265 ms）。
- 效能基線實測（`tools/bench_baseline.gd`，1 次暖身加 5 輪正式取樣，`errors=0`，16,907 ms；確認工作量 `dungeon_enemies=42`、`dungeon_bots=5`、`dungeon_bosses=1`、`moved_entities=28`）：
  - `dungeon_physics_step_ms`（每輪 120 物理幀 CPU 時間）：中位數 **2.719 ms**（區間 1.983～4.565 ms）
  - `scene_switch_ms`（`dungeon` 往返 `sky_city`）：中位數 **131.281 ms**（區間 122.977～359.940 ms；往天空之城 33.823 ms、往地下城 97.458 ms）
  - `village_switch_ms`（`game.switch_scene` 切 `village_warrior` 加 `village_mage`）：中位數 **49.638 ms**（區間 46.661～51.314 ms；鐵誓營地 24.907 ms、星塔村 23.922 ms）
- Forward+ 實機視窗驗收（Vulkan 1.4.357 Forward+ on NVIDIA GeForce RTX 4060 Laptop GPU，隔離臨時存檔）：走訪星環原野、鐵誓營地與地下城並擷取 3 張 1541×866 實機圖目視檢查，0 腳本錯誤、0 破圖（`PR01_LIVE_SMOKE PASS`, Exit 0）。
- 解鎖相依：`CORE-001`、`CORE-003`、`ART-001` 狀態更新為 `READY`；下一個建議任務為 `PR-02`（移除挖礦、鎬子、工作台與建築放置）與 `PR-03`（集中化 JSON 設定與安全數值，可平行）。

## 紀錄 LOG-007｜2026-12-07｜PR-02 減法清理：移除挖礦、鎬子、工作台與建築放置（`DEC-303`，待人工審查）

- 任務 ID：`PR-02`（`DEC-303`），狀態 `IN_PROGRESS → REVIEW`（等待負責人審查核心互動變更後核准）。
- 實作摘要：
  - 移除 `project.godot` 的 `toggle_craft` 輸入動作。
  - `scripts/item_db.gd` 移除 11 項採礦與建築物品（`wood_pickaxe`、`copper_pickaxe`、`iron_pickaxe`、`torch`、`dirt`、`stone`、`wood_floor`、`wood_wall`、`workbench`、`copper_ore`、`iron_ore`）、`RECIPES`、商店火把與礦石、10 件武器殘留採礦 `power` 欄位與過時合成描述；完整保留 `assets/weapons/swordsman/` 6 件單手武器與圓盾。
  - `scripts/save_manager.gd` 加入 `LEGACY_REMOVED_ITEMS` 邊界清洗，讀取既有 v1/v2 存檔時自動清掉已移除物品欄位與待領寶箱掉落，避免舊檔判損毀，同時持續拒絕非法未知 ID。
  - `scripts/player.gd`、`scripts/world.gd`、`scripts/hud.gd`、`scripts/main.gd`、`scripts/slime.gd`、`scripts/slime_king.gd`、`scripts/loot_drop.gd` 移除開局木鎬、挖掘與放置邏輯、方塊游標、`WALL_STATS`/`wall_hp`/`crack_sprites`、工作台節點與 `C` 合成工作坊介面；保留地下城裝飾光源火把、補給商人買賣、六村與星環原野流程。
  - 更新 `tools/verify_onboarding.gd`、`tools/verify_bots.gd`、`tools/verify_base_regression.gd`（新增 `BASE-12` 22 項減法契約驗收）。
- 統一無頭測試證據（命令 `powershell -ExecutionPolicy Bypass -File tools/run_all_checks.ps1 -Suite all`，隔離臨時 `APPDATA`，Exit 0，0 失敗，0 腳本錯誤）：
  - `tools/verify_onboarding_assets.gd`：23 checks, 0 failures
  - `tools/verify_asset_integration.gd`：192 checks, 0 failures
  - `tools/verify_onboarding.gd`：163 checks, 0 failures（含舊版 v2 存檔含木鎬清洗與非法 ID 拒絕測試）
  - `tools/verify_bots.gd`：91 checks, 0 failures
  - `tools/verify_base_regression.gd`：133 checks, 0 failures（`BASE-01`～`BASE-12` 全 PASS）
  - 合計：**602 checks, 0 failures**。
- Forward+ 實機視窗驗收（Vulkan 1.4.357 Forward+ on NVIDIA GeForce RTX 4060 Laptop GPU，隔離存檔）：地下城確認第 2 格無木鎬、廣場無工作台、環境火把正常發光、左鍵點牆無挖掘、右鍵空地無放置、按 `C` 無合成視窗、商店移除火把與礦石且買賣小型生命藥水一致（`PR02_LIVE_SMOKE PASS`, Exit 0，雙張 1541×866 截圖目視通過）。
- 效能實測與環境說明：
  - 同電源狀態實測（2026-12-06 23:51，最終 4 處註解與 10 個未讀 `power` 欄位清理前）：`dungeon_physics_step_ms` p50 `2.658 ms`（區間 `2.364`～`3.894 ms`）、`scene_switch_ms` p50 `104.131 ms`（區間 `100.596`～`106.731 ms`）、`village_switch_ms` p50 `35.529 ms`（區間 `34.968`～`36.973 ms`），全優於 `PR-01` 基線。
  - 審查清理後於 2026-12-07 09:06～09:09 機台喚醒後重跑：功能 602/602 全過且 `bench_baseline.gd` `errors=0`，但主機處於喚醒降頻狀態（未改動的 `verify_asset_integration.gd` 由 2,354 ms 升至 26,369 ms，`step_p50` 9.588 / 17.419 ms），因此清理後的跨時段效能比對標記為環境降頻干擾（inconclusive），待正常供電下重跑 `-Suite bench` 即可複核。
- `no-comments`（`comment-sicko`）審查：刪除 4 處殘留採礦／合成註解、移除 10 個未讀 `power` 欄位並更新 `slime_core` 描述；保留 `world.gd` 的 `indestructible_walls`（地圖迷宮生成仍用於保護聖殿石牆）。
- 下一個建議任務：待負責人確認 `PR-02` 審查後，推進 `PR-03`（集中化 JSON 設定與安全數值模組）。

## 紀錄 LOG-008｜2026-12-07｜PR-02 正常頻率複驗結案與 PR-03 集中化 JSON 設定及安全數值模組（`CORE-001`）

- 任務 ID：`PR-02`（`REVIEW → DONE`）、`PR-03` / `CORE-001`（`READY → DONE`）。
- `PR-02` 正常頻率複驗結案（2026-12-07 09:57，隔離 `APPDATA`，`run_all_checks.ps1 -Suite all`，總耗時 65,119 ms，Exit 0，602 checks 0 failures）：
  - `dungeon_physics_step_ms` p50 `3.417 ms`（區間 `2.439`～`3.817 ms`）、`scene_switch_ms` p50 `102.268 ms`（快於 `PR-01` 基線 22%）、`village_switch_ms` p50 `38.443 ms`（快於基線 22.6%）、`verify_onboarding.gd` `16,680 ms`（快於基線）。`PR-02` 全 8 項核取完成結案。
- `PR-03`（`CORE-001`）實作摘要：
  - 新增 6 份集中設定檔：`data/config/combat_config.json`、`jobs_config.json`、`equipment_config.json`、`skills_config.json`、`world_config.json`、`loot_config.json`（完整對應 `GAME_SPEC_FINAL.md`；其中第 5.3 節 18 列展開四元素獨立抗性後實為 21 種潛能詞綴：5 種固定值成長＋16 種固定百分比，保留全部項目且與 `combat_config.initial_stats` 交叉驗證 0 缺失）。
  - 新增純函式大數保護模組 `scripts/core/safe_math.gd`（`MAX_SAFE_INT = 2^53 - 1`、`pow2_clamped`、`enhance_cost`、`monster_hp_for_level`、`equipment_scaled_stat`、`validate_probability_weights`）。
  - 新增邊界校驗與安全回退載入器 `scripts/core/game_config.gd`，於 `project.godot` 註冊為 Autoload `GameConfig`；缺檔、毀損 JSON 或權重／範圍越界時以 `push_warning` 紀錄並回退至合法預設值。
  - 新增 `tools/verify_core_config.gd`（66 項檢查＋100 次重載效能探針）並接入 `tools/run_all_checks.ps1`。
- `no-comments`（`comment-sicko`）審查：0 註解刪除；刪除 `safe_math.gd` 兩條冗餘 `-1` 分支，收斂 `game_config.gd` 與 `verify_core_config.gd` 為單一 canonical schema（刪除多別名猜測與私有 `_default_domain` 測試呼叫），並將回退預設值對齊企劃書（`normal_base_hp=38.0`、`atlas drop_rate=0.02`、`auto_potion_hp_threshold=0.40`）。
- 驗證結果（審查修正後最終實測，Godot 4.7.2-stable，隔離 `APPDATA`）：
  - `powershell -ExecutionPolicy Bypass -File tools/run_all_checks.ps1 -Suite all`：7 支腳本全數 Exit 0，合計 **668 checks, 0 failures**（`verify_onboarding_assets` 23、`verify_asset_integration` 192、`verify_onboarding` 163、`verify_bots` 91、`verify_base_regression` 133、`verify_core_config` 66、`bench_baseline` `errors=0`）。
  - `PR-03` 專屬效能指標：`VERIFY_CORE_CONFIG_PERF avg_load_ms=2.3002 runs=100`（遠低於 5.0 ms 失敗門檻）。
  - Forward+ 實機視窗驗收（Vulkan 1.4.357 / RTX 4060）：啟動 `res://scenes/main.tscn` 即時讀取六大設定域、動態注入損毀 JSON 驗證 `push_warning` 紀錄與安全回退 10 幀不當機並成功恢復（`PR03_LIVE_SMOKE PASS`, Exit 0）。
- 同步更新 `DEVLOG.md`、`docs/TASK_BOARD.md`、`docs/SYSTEM_PRODUCTION_PLAN.md` 與 `../開發日誌/115-12-07_開發日誌.md`。
- 解鎖相依：`CORE-002`、`EQ-001`、`WORLD-001` 狀態轉為 `READY`；下一個建議任務為 `PR-04`（實例 ID 與 Account Save v3 遷移）或可平行的 `PR-07`（純函式統一屬性計算器與 PoE 攻防結算器）。

## 紀錄 LOG-009｜2026-12-07｜PR-04 實例 ID 與 Account Save v3（待審查）及 PR-07 純函式屬性與 PoE 攻防結算器（已完成）

- 目錄變更記要：專案根目錄已調整為 `D:\Gemini\遊戲製作\NewfoundExile\main_project`（外部日誌位於 `../開發日誌/`）。
- 任務 ID：`PR-04` / `CORE-002`（`READY → REVIEW`，等待負責人確認舊檔遷移審查門檻）、`PR-07` / `STAT-001`（`TODO → DONE`）。
- `PR-04`（`CORE-002`）實作摘要：
  - 新增 `scripts/core/id_generator.gd`（`IdGenerator`，prefix＋微秒＋session salt＋單調序號，10,000 次零碰撞）。
  - 新增 `scripts/core/account_save.gd`（`AccountSave`，`account_version: 3`、3 角色槽位、共用倉庫、設定檔、嚴格驗證與 JSON 整數正規化、`migrate_legacy_v1_v2` 將 `swordsman/scout/wind_mage` 轉為 `warrior/ninja/mage` 並依金幣表補償已移除採礦物品、含 128 筆 `processed_tx_ids` 環形防重放之冪等存倉／取倉交易）。
  - 更新 `scripts/save_manager.gd`：完整保留既有 v1／v2 `save_game`/`load_game` 供舊回歸通過，新增 `account_path`、`save_account`（`.tmp` 寫入加讀回校驗、`.bak` 輪換與原子更名）、`load_account`（主檔損毀自動由 `.bak` 回復）與冪等 `migrate_legacy_save_to_v3`（自動保留 `.v1v2.bak`、損毀舊檔不覆寫原檔）；統一引用 `AccountSave.LEGACY_ITEM_COMPENSATION_GOLD` 消除重複清單。
  - 新增 `tools/verify_save_v3.gd`（52 項檢查＋CPU 序列化／磁碟往返雙效能探針）並接入 `tools/run_all_checks.ps1`。
- `PR-07`（`STAT-001`、`DEC-306`）實作摘要：
  - 新增 `scripts/combat/stat_calculator.gd`（`StatCalculator`，12 項統一屬性、固定值與加算百分比、暴率／暴抗／吸血 100% 上限、四元素抗性各 90% 上限、移速 160% 軟上限、MaxHP 變動只做 `[0, max_hp]` 截斷不回滿）。
  - 新增 `scripts/combat/combat_resolver.gd`（`CombatResolver`，含強型別 `CombatParams` 編譯與單一路徑 `resolve_hit`：物理減傷 `DEF/(DEF+10*AtkLv+50)`、純比值命中 `clamp(HIT/(HIT+EVA*0.25), 0.05, 1.00)`、暴抗溢出減暴傷底限 100%、必暴對無敵目標仍為 0 傷 0 吸血、四元素獨立 90% 上限、僅有效扣血吸血、等差 ±10% 不動元素抗性）。
  - 新增 `tools/verify_combat_math.gd`（87 項邊界與 1,000 次模擬＋5 輪 10,000 次結算 p50 探針）並接入 `tools/run_all_checks.ps1`。
- `no-comments`（`comment-sicko`）審查：0 註解刪除；刪除 `combat_resolver.gd` 151 行重複快路徑與脆弱鍵數猜測，改以強型別 `CombatParams` 維持單一路徑效能；刪除 `save_manager.gd` 靜態 MD5 快取與重複舊物品常數；刪除 `verify_combat_math.gd` 未使用 preload 與冗餘輸入。
- 驗證結果（審查修正後最終實測，Godot 4.7.2-stable，隔離 `APPDATA`）：
  - `powershell -ExecutionPolicy Bypass -File tools/run_all_checks.ps1 -Suite all`：全套 **9 支腳本全數 Exit 0**，合計 **807 checks, 0 failures**（`verify_onboarding_assets` 23、`verify_asset_integration` 192、`verify_onboarding` 163、`verify_bots` 91、`verify_base_regression` 133、`verify_core_config` 66、`verify_save_v3` 52、`verify_combat_math` 87、`bench_baseline` `errors=0`）。
  - `PR-04` 效能（10 輪取樣）：純序列化／校驗 `cpu_p50_ms=2.7295 ms`（區間 `2.292`～`4.365 ms`）、完整磁碟往返 `disk_p50_ms=17.7010 ms`（區間 `14.872`～`23.214 ms` `<= 25.0 ms`；瓶頸為 Windows Defender 對 `%TEMP%` 新檔同步掃描約 15～25 ms）。
  - `PR-07` 效能（5 輪各 10,000 次 `resolve_hit`）：`resolve_10k_p50_ms=46.8380 ms`（區間 `45.970`～`52.559 ms` `<= 50.0 ms`，單次約 `4.68 us`）。
  - Forward+ 實機視窗驗收（Vulkan 1.4.357 / RTX 4060）：驗證 v2 舊檔遷移產生 `.v1v2.bak`、職業與金幣補償正確、共用倉庫存取跨重載保存，以及即時 `GameConfig` 驅動 1,000 次實戰命中 813 次（`PR04_PR07_LIVE_SMOKE PASS`, Exit 0）。
- 下一個建議任務：待負責人確認 `PR-04` 審查後，推進 `PR-05`（滑鼠移動與 `Q/W/E/R/S/O/M/I/F/P` 可重綁定輸入）。

## 紀錄 LOG-010｜2026-12-07｜PR-04 `DEC-310` 結案、Git 基線建庫與 PR-05 滑鼠移動及全系統熱鍵重綁定（`CORE-003`）

- 任務 ID：`PR-04` / `CORE-002`（`REVIEW → DONE`，`DEC-310`）、`PR-05` / `CORE-003`（`READY → DONE`）。
- 決策與版控落地：
  - 依負責人拍板落地 `DEC-310`：舊 v1／v2 存檔直接轉換至 Account Save v3，經 `.tmp` 寫入與讀回驗證後清理舊 `savegame.json`/`.bak`/`.tmp`（不產生 `.v1v2.bak`，損毀舊檔仍保留不覆寫）；`verify_save_v3.gd` 52/52 PASS。
  - 初始化本地 Git 倉庫並建立 `.gitignore` 與基線提交 `65f58ca`（`chore(core): baseline PR-01 through PR-04 (DEC-310) and PR-07`）。
- `PR-05`（`CORE-003`、`DEC-302`）實作摘要：
  - 新增 `scripts/core/input_config.gd`（`InputConfig`）：集中定義 18 組動作規格、12 組可重綁定動作與系統保留鍵清單，實作 `apply_defaults`、跨動作衝突偵測、`rebind_action`（保留滑鼠右鍵並同步 `use_active_skill`）、雙階段無假衝突 `import_keybinds`／`export_keybinds` 與 `is_text_input_focused`。
  - 更新 `project.godot`：移除 `move_*` 之 `W/A/S/D` 綁定僅留方向鍵，`secondary_action` 改為 `F`＋右鍵，新增 `skill_q/w/e/r`、`toggle_stats`（`S`）、`toggle_forge`（`O`）、`toggle_world_map`（`M`）、`jump`（`Space`），調整 `toggle_backpack` 為 `I` 優先兼容 `B`。
  - 更新 `scripts/player.gd`：移除 `KEY_F` 切換性別與按住左鍵空揮；實作左鍵點地移動／拖移、左鍵點擊怪物鎖定目標自動追擊普攻、方向鍵即時覆寫滑鼠移動、動作導向 `_unhandled_input`、`skill_slot_triggered` 訊號與 `latch_primary_release()` 明確介面。
  - 更新 `scripts/hud.gd` 與 `scripts/main.gd`：新增系統選單「按鍵設定」面板（全 12 列單頁無裁切、衝突／保留鍵提示與恢復預設）、即時刷新操作列與按鈕快捷鍵文字、嚴格模態與 `LineEdit` 聚焦封鎖，並於 Account Save v3 `settings.keybinds` 持久化重載。
  - 新增 `tools/verify_input_bindings.gd`（49 項檢查）並接入 `tools/run_all_checks.ps1`（全套達 10 支腳本）。
- `no-comments`（`comment-sicko`）審查：新增檔案 0 註解；依審查刪除 `hud.gd` 4 處陳舊註解並抽出 `player.latch_primary_release()` 取代原本 `ui_modal_open` 切換副作用。
- 驗證結果（Godot 4.7.2-stable，隔離 `APPDATA`）：
  - `powershell -ExecutionPolicy Bypass -File tools/run_all_checks.ps1 -Suite all`：全套 10 支腳本全數 Exit 0，合計 **856 checks, 0 failures**（`verify_input_bindings.gd` 49/49 PASS）。
  - Forward+ 實機視窗驗收（Vulkan 1.4.357 / RTX 4060）：驗證點地移動、點擊史萊姆自動追擊造成傷害、按 `F` 互動星環引導者不切換性別、按鍵面板衝突拒絕（`O→Q`）與有效重綁（`O→K`）於重開主場景後仍維持 `K`（`PR05_LIVE_SMOKE PASS` 11/11，截圖目視全 12 列無裁切）。
  - 同主機 A/B 配對效能基準（`bench_baseline.gd`，5 輪取樣）：`65f58ca` 基線 `step_p50=11.566 ms`／`village_p50=187.794 ms`；`PR-05` `step_p50=10.543 ms`（複測 `11.327 ms`，優於配對基線 2.1%～8.8%）、`village_p50=182.919 ms`（-2.6%），零退化。
- 下一個建議任務：直接續推 Phase 1 壓軸 `PR-06`（3 角色欄登入選角、創角頁與 Lv.0 新手武器、共用倉庫 `StashPanel`）。

## 紀錄 LOG-011｜2026-12-07｜PR-06 登入選角（3 角色欄）、創角、Lv.0 武器與共用倉庫（`LOGIN-001`｜Phase 1 完成）

- 任務 ID：`PR-06` / `LOGIN-001`（`READY → DONE`）；Phase 1（`PR-02`～`PR-06`）全數結案。
- 實作摘要：
  - 新增 `scenes/login_screen.tscn` 與 `scripts/ui/login_screen.gd`（`LoginScreen`）：設定為 `project.godot` `run/main_scene`；完整實作 0/3（進入灰／刪除灰／建立綠）、1～2/3（三鍵皆綠）、3/3（進入綠／刪除綠／建立灰）三鍵狀態機、V2 角色立繪槽位卡片、二次確認刪除、創角頁（命名、男／女切換即時預覽 V2 初心者動畫與立繪、6 職 Lv.0 新手武器選擇）與啟動自動遷移舊版 v1／v2 存檔（`DEC-310`）。
  - 新增 `scripts/ui/stash_panel.gd`（`StashPanel`）：左右雙欄帳號共用倉庫介面，列出共用倉庫與角色背包第 1～31 格（保護第 1 欄職業武器），提供單鍵存入／取出與即時狀態訊息。
  - 更新 `scripts/item_db.gd`：新增 6 把 Lv.0 初心者專用新手武器（`starter_warrior`、`starter_ninja`、`starter_lancer`、`starter_mechanist`、`starter_druid`、`starter_mage`），數值完全對齊 `data/config/jobs_config.json`。
  - 更新 `scripts/player.gd`、`scripts/main.gd`、`scripts/hud.gd`、`scripts/world.gd`：整合 Account Save v3 角色槽讀寫與共用倉庫冪等交易（`IdGenerator.next_tx_id()`）、轉職後自動卸除並鎖定 Lv.0 新手武器（提示「與目前職業不相符」）、由 `Main` 統一主導首場景載入並加入靜態共用 `TileSet` 快取與 `prewarm_tileset`（保留既有直接實例化 `main.tscn` 之所有舊測試相容性）。
  - 新增 `tools/verify_login_flow.gd`（62 項檢查＋`login_to_world_ms` 效能探針）並接入 `tools/run_all_checks.ps1`（全套達 11 支腳本）。
- `no-comments`（`comment-sicko`）審查：PR-06 範圍內 0 註解；依審查清理 `world.gd` 死碼與 `defer_initial_load` 旗標、於 `player.gd` 抽出公開 `apply_inventory_slots()`、去重 `main.gd` 存檔同步方法、於 `hud.gd` 獨立 `_stash_provider` 參考並修正 `stash_panel.gd` 魔術數字與迴圈捕獲。
- 驗證結果（審查修正後最終實測，Godot 4.7.2-stable，隔離 `APPDATA`）：
  - `powershell -ExecutionPolicy Bypass -File tools/run_all_checks.ps1 -Suite all`：全套 **11 支腳本全數 Exit 0**，合計 **918 checks, 0 failures**（`verify_login_flow.gd` 62/62 PASS，`VERIFY_LOGIN_FLOW_PERF login_to_world_ms=244.14`、`bench_baseline.gd` `errors=0`）。
  - Forward+ 實機視窗驗收（Vulkan 1.4.357 / RTX 4060）：驗證 0/3→創角 1（女／新手魔法書進星環原野）→存銅劍入共用倉庫→創角 2、3 達 3/3 建立禁用→角色 3 領出銅劍→確認刪除角色 2 後重開保留 2/3（`PR06_LIVE_SMOKE PASS` 16/16，`PR06_LIVE_PERF login_to_world_ms=417.23 <= 600 ms`；4 張實機畫面目視無異常）。
- 解鎖相依：`STAT-002` 狀態轉為 `READY`；Phase 1 全部完成，下一階段為 Phase 2 `PR-08`（Lv.150 上限、每級 5 點配點與 `S` 能力值表）。

## 紀錄 LOG-012｜2026-12-07｜美術批次 1 與批次 2 驗收匯入（66 張 V2 武器、裝備、道具、技能與召喚物）

- 任務 ID：`ART-002`（`A-010`～`A-015`、`A-SK-01`～`A-SK-06`、`A-SK-08`、`A-SK-09` → `INTEGRATED`）。
- 實作摘要：
  - 驗收 Codex 生成之 66 張透明 RGBA8 像素圖（尺寸／透明四角／非空像素檢查 0 異常，3 張接觸表全數目視通過），匯入 `assets/weapons/v2/`（14 張＋`weapon_grips.json`）、`assets/icons/equipment/`（6 張）、`assets/icons/v2/`（4 張基礎道具）、`assets/icons/skills/`（26 張技能圖示）、`assets/characters/summons/{mechanist_bot,druid_archangel}/`（16 張 64×64 四向精靈）。
  - 更新 `scripts/pixel_art.gd`（註冊 50 筆 `PROP_ASSET_MAP`、合併載入 `v2/weapon_grips.json`、新增 `get_skill_icon()` 與 `get_summon_sprite_frames()` 並移除內建空 `default` 動畫）、`scripts/item_db.gd`（6 把 Lv.0 新手武器改用批次 1 專屬武器圖）、`scripts/player.gd`（修正無握點 256×256 道具手持縮放下限至 `0.05`）、`tools/verify_asset_integration.gd`（擴充至 291 項）。
  - 更新 `docs/ART_PIPELINE.md`、`DEVLOG.md`、`../開發日誌/115-12-07_開發日誌.md`。
- `no-comments`（`comment-sicko`）審查：協助攔截 `SpriteFrames.new()` 內建空 `default` 動畫問題，並清理 8 處相鄰陳舊註解。
- 驗證結果（Godot 4.7.2-stable，隔離 `APPDATA`）：
  - `powershell -ExecutionPolicy Bypass -File tools/run_all_checks.ps1 -Suite all`：全套 **11 支腳本全數 Exit 0**，合計 **1,017 checks, 0 failures**（`verify_asset_integration.gd` 291/291 PASS、`bench_baseline.gd` `errors=0`）。
  - Forward+ 實機視窗驗收（Vulkan 1.4.357 / RTX 4060）：創角頁 6 把新手武器圖示與進場星環原野畫面目視驗收通過，0 腳本錯誤。
- 下一個建議任務：進入 Phase 2 `PR-08`（Lv.150 上限、每級 5 點配點、`S` 鍵能力值表與即時戰鬥接線 `StatCalculator`／`CombatResolver`），同時美術端可續跑批次 3～5。

## 紀錄 LOG-013｜2026-12-07｜PR-08 Lv.150 上限、每級 5 點配點、`S` 能力值表與實戰戰鬥接線（`STAT-002`、`STAT-003`、`LV-150`）

- 任務 ID：`PR-08` / `STAT-002`、`STAT-003`、`LV-150`（`READY/TODO → DONE`）。
- 實作摘要：
  - 新增 `scripts/ui/stat_panel.gd`（`StatPanel`，590×520 置中視窗）：顯示角色等級／`MAX` 標記、剩餘自由能力點、5 項基礎配點列（`+1`／`+5`）與全部其餘戰鬥／抗性／移速／掉落屬性（共完整 12 項），並同步反映 `toggle_stats` 改鍵標籤。
  - 更新 `scripts/player.gd`：`MAX_LEVEL` 升級至 150、Lv.31～150 接入 `SafeMath` 二次經驗曲線、每次升 `N` 級發放 `5 * N` 點（Lv.150 累計 745 點，滿級停止新經驗與新點數）、`recalculate_stats()` 與 `allocate_stat()` 全走 `StatCalculator`（加 MaxHP 不自動補滿當前 HP、空快捷格維持預設／新手武器屬性）、實戰普攻／技能／風刃／受擊接線 `CombatResolver.resolve_hit()`（保留舊 `take_damage` 直接扣血契約供圓盾舊測試相容）、以 `stat_allocated` 獨立觸發存檔防切格誤存。
  - 更新 `scripts/slime.gd`、`scripts/slime_king.gd`、`scripts/wind_projectile.gd`：新增快取式 `get_combat_stats(player_level)` 並套用 `CombatResolver.apply_level_diff_to_monster`（等差 ±10%），修復 `slime.gd` 追擊縮排。
  - 更新 `scripts/hud.gd`、`scripts/main.gd`、`scripts/save_manager.gd`、`scripts/core/account_save.gd`：接入 `S` 鍵開關 `StatPanel`、頂部 `能力 (S) +N` 按鈕、受擊刷新與 Account Save v3／v2 遷移配點保存。
  - 新增 `tools/verify_stats_and_lv150.gd`（52 項檢查）並接入 `tools/run_all_checks.ps1`（全套達 12 支腳本）；同步更新 `verify_base_regression.gd`（`BASE-01` 對齊 Lv.150）、`verify_input_bindings.gd`、`verify_bots.gd`。
- `no-comments`（`comment-sicko`）審查：PR-08 新增程式碼 0 註解；依審查修正 `slime.gd` 追擊縮排、空快捷格武器屬性、`stat_allocated` 存檔防抖、`gain_exp` 重複事件、死碼 `skill_base_dmg`、舊檔遷移保留配點與測試腳本私欄清理。
- 驗證結果（審查修正後最終實測，Godot 4.7.2-stable，隔離 `APPDATA`）：
  - `powershell -ExecutionPolicy Bypass -File tools/run_all_checks.ps1 -Suite all`：全套 **12 支腳本全數 Exit 0**，合計 **1,070 checks, 0 failures**（`verify_stats_and_lv150.gd` 52/52 PASS）。
  - 效能基準（`bench_baseline.gd`，5 輪取樣，`errors=0`）：正常頻率實測 `step_p50=3.464 ms`（`2.825`～`3.878 ms`，修復史萊姆移動後 `moved_entities=194` 仍遠低於 8.0 ms 門檻）、`switch_p50=103.400 ms`（快於 `PR-01` 基線 21.2%）、`village_p50=36.784 ms`（快於基線 25.9%）；後續全套複跑因主機降頻測得 `step_p50=21.823 ms`（同輪 `verify_base_regression` 亦同步放慢 1.87×）。
  - Forward+ 實機視窗驗收（Vulkan 1.4.357 / RTX 4060）：驗證 `StatPanel` 不遮擋血條、配點 `+5 MaxHP/+5 ATK/+5 HIT` 後受傷 HP 維持 60/150 不回滿、實戰攻擊綠史萊姆精確造成 15 點等差減傷傷害、Lv.150 顯示 `EXP MAX`（`PR08_LIVE_SMOKE` 13/13 PASS，3 張實機圖目視通過）。
- 解鎖相依：`WP-001` 與 `JOB-001` 準備推進，下一個任務為 Phase 2 `PR-09`（六職業資料、10/30/60/100 四階轉職與六村教官互動）。

## 紀錄 LOG-014｜2026-12-07｜UX 互動改造、教官限定單職轉職、地下城傳送系統與 V2 六職業八向動畫全面匯入

- 實作摘要：
  - 動態互動提示與去遠端按鈕：全面移除場內與 UI 寫死的 `[E]`、`(X)`、`(B)`，改依 `InputConfig` 動態顯示互動鍵（預設 `[F]` 與右鍵）並於改鍵後即時更新；移除所有遠端傳送、遠端轉職與暫停遠端倉庫按鈕，停用地下城／天空之城／村莊的 `M` 鍵直接切圖，僅保留補給商人共用倉庫入口。
  - 教官限定單職轉職與去祭壇化：移除六座轉職村莊、地下城與天空之城廣場所有 `job_shrine`；改由各職業村莊教官對話視窗提供該職業專屬轉職卡片（Lv.10 解鎖，不可跨職轉職）。
  - 地下城與天空之城區域移動重構：以場內傳送 NPC（`travel_npc`）取代 `portal_to_sky`，並於廣場新增返回傳送點（`portal_to_hub`），透過 `TravelPanel` 提供前往星環原野與六座轉職村莊之選單；支援左鍵直接點擊傳送點與遠距 NPC 自動尋路靠近後互動。
  - V2 六職業男女八向動畫全面匯入：撰寫 `tools/import_v2_jobs.py` 匯入 `warrior`、`ninja`、`lancer`、`mechanist`、`druid`、`mage` 六職業男女各 192 張 `110×99` RGBA8 影格（共 2,304 張 PNG＋12 份 `sprite_frames.tres`，每份 40 組八方向動畫）；`ItemDB`、`PixelArt`、`Player`、`SaveManager` 全面升級為原生六職業與 Account Save v3 持久化，修正 Lv.0 新手武器與無內建武器 V2 職業的手持武器顯示與遠程攻擊判定。
- 驗證結果（Godot 4.7.2-stable，隔離 `APPDATA`）：
  - `powershell -ExecutionPolicy Bypass -File tools/run_all_checks.ps1 -Suite unit -GodotExe "C:\Users\user\Desktop\Downloads\Godot_v4.7.2-stable_win64_console.exe"`：
    - 11 支功能／資產／UX 測試全數 Exit 0，合計 **1,031 checks, 0 failures**（`verify_asset_integration.gd` 309/309 PASS，完整驗證六職男女共 12 組 40 動畫獨立 `SpriteFrames`；`verify_ux_and_six_jobs.gd` 17/17 PASS；`verify_onboarding.gd` 163/163 PASS；`verify_bots.gd` 93/93 PASS；`verify_base_regression.gd` 142/142 PASS；`verify_input_bindings.gd` 52/52 PASS）。
    - `tools/verify_combat_math.gd` 86/87 邏輯項通過，僅 1 項既有主機降頻效能門檻未達標（`resolve_10k_p50_ms=120.1730 ms <= 50.0 ms`，本輪未改動 `combat_resolver.gd`）。

## 紀錄 LOG-015｜2026-12-08｜PR-09 六職業資料收斂、四階轉職（10/30/60/100）與六村教官整合（`WP-001`、`JOB-001`、`JOB-002`、`DEC-304`）

- 任務 ID：`PR-09` / `WP-001`、`JOB-001`、`JOB-002`（`READY/TODO → DONE`）。
- 實作摘要：
  - 新增純函式領域模組 `scripts/core/job_system.gd`（`JobSystem`）：以 `data/config/jobs_config.json` 與 `skills_config.json` 為單一來源，管理 0 轉至 4 轉（Lv.10/30/60/100）順序狀態機、`DEC-304` 0 轉普攻技（`SK-DRU-01`、`SK-MAG-01`）與各階 `Q/W/E/R` 技能累積（嚴格禁止跳轉、重複解鎖、跨職教官轉職與轉職刪舊技能），並提供統一武器裝備相容檢查 `validate_weapon_equip()`。
  - 更新 `scripts/item_db.gd`：收斂 `ADVANCED_JOBS`、`get_class_spec()`、`is_advanced_job()`、`normalize_v2_job()` 至 `JobSystem`，新增 `get_job_weapon_category()` 與 `get_starter_weapon_for_job()`，同時保留 `bot_roster.gd` 舊三職相容至 `PR-16`。
  - 更新 `scripts/player.gd`：新增 `job_tier`、`unlocked_skill_ids` 與 `job_tier_changed` 訊號，接入 `JobSystem` 執行四階轉職與武器裝備檢查，修正 `restore_progress()` 舊職業 ID 同步問題，並於 `Account Save v3` 完整持久化 `job_tier` 與 `unlocked_skill_ids`。
  - 更新 `scripts/core/account_save.gd`：新增 `job_id` 與 `job_tier` 跨欄位驗證，並於舊版 v1／v2 遷移時依 `JobSystem` 自動補齊對應技能。
  - 更新 `scripts/hud.gd`：擴充六村教官對話卡顯示武器分類、範例武器、基礎武器數值、目前轉職階級與下一階解鎖技能預覽，動態控制按鈕啟用狀態與提示文案。
  - 新增 `tools/verify_jobs_four_tiers.gd`（137 項檢查）並納入 `tools/run_all_checks.ps1`（全套達 13 支單元腳本＋`bench_baseline.gd`）。
- `comment-sicko` 審查：PR-09 新增程式碼 0 註解；依審查修正 `JobSystem` 設定載入與狀態清洗去重、`req_lv <= 0` 與 `job_limit`/`weapon_category` 邊界保護、`AccountSave` 跨欄位一致性檢查與舊檔 v2 職業相容、`player.gd` 舊職業同步問題與 `hud.gd` 教官卡重複查詢，並擴充邊界測試至 137 項。
- 驗證結果（審查修正後最終實測，Godot 4.7.2-stable，隔離 `APPDATA`）：
  - `powershell -ExecutionPolicy Bypass -File tools/run_all_checks.ps1 -Suite all`：全套 **14 支腳本全數 Exit 0**，13 支單元與回歸腳本合計 **1,155 checks, 0 failures**（`verify_jobs_four_tiers.gd` 137/137 PASS、`verify_combat_math.gd` 87/87 PASS、`resolve_10k_p50_ms=47.9960 ms`、`verify_ux_and_six_jobs.gd` 17/17 PASS、`verify_base_regression.gd` 142/142 PASS）。
  - 效能基準（`bench_baseline.gd`，5 輪取樣，`errors=0`、`moved_entities=209`～`210`）：受本輪主機省電／降頻影響（同輪 `verify_onboarding.gd` 耗時 43,836 ms、約為 `PR-01` 基線 2.57 倍），全套內測得 `step_p50=13.912 ms`、`switch_p50=369.593 ms`、`village_p50=122.231 ms`；單跑 `-Suite bench` 測得 `step_p50=8.804 ms`、`switch_p50=397.889 ms`（切天空 `82.5 ms`／切地下城 `305.845 ms`）、`village_p50=130.442 ms`（鐵誓營地 `65.309 ms`／星塔村 `69.715 ms`）。
  - Forward+ 實機視窗驗收（Vulkan 1.4.357 / RTX 4060）：驗證鐵誓營地女初心者 Lv.10 一轉戰士（卸除並鎖定 `starter_warrior`）→ 星塔村魔法師教官跨職拒轉 → 鐵誓營地依序完成二至四轉（Lv.30/60/100）並達最高階禁用按鈕 → `Account Save v3` 讀檔保留四轉與 4 招技能（`PR09_LIVE_SMOKE PASS` 11/11，3 張實機截圖目視檢查無裁切、0 腳本錯誤）。
- 解鎖相依：`PR-10`（`EQ-001`～`EQ-004`）與 `PR-18`（`WORLD-001`～`WORLD-003`）已解除 `PR-09` 硬相依，待負責人完成 `PR-09` 人工審查。

## 紀錄 LOG-016｜2026-12-11｜PR-10 7 部位裝備快照、七品質、`I` 背包穿脫與古代特效靜態模式（`EQ-001`～`EQ-004`）

- 任務 ID：`PR-10` / `EQ-001`、`EQ-002`、`EQ-003`、`EQ-004`（`READY/TODO → DONE`，分支 `feat/pr-10-equipment-7slots` 堆疊於 `PR-09` `f99e6b2` 之上，待負責人合併審查）。
- 實作摘要：
  - 新增純函式領域模組 `scripts/equipment/equipment_instance.gd`（`EquipmentInstance`）：定義 7 部位裝備快照標準結構（`instance_id`、`id`、`slot`、`rarity`、`level`、`enhance_level`、`affix_slots`、`appraised`、`locked`、`base_stats`、`affixes`、`count`）、O(1) 快取式 `GameConfig` 查詢、`SafeMath.equipment_scaled_stat` 單次取整計算（武器暴擊率維持模板基準不隨等級倍率膨脹）、7 部位統計聚合 `aggregate_equipped_stats()`、`JobSystem` 委託之武器職業相容檢查 `can_equip()`、邊界清洗／驗證，以及七品質非色彩符號徽章（`◇ [一般]`～`✦ [古代]`）與古代漸層／靜態 `#F4B8FF` 色碼。
  - 新增純函式生成器 `scripts/equipment/equipment_generator.gd`（`EquipmentGenerator`）：以預編譯累積權重表（55/25/12/5/2/0.8/0.2%）與模板快取支援確定性 RNG 抽樣、邊界測試 `roll_rarity_from_unit_roll()`、鎖定掉落當下等級之 `create_instance()`／`generate_random_equipment()`，以及 `create_starter_weapon()`。
  - 新增結構化裝備提示元件 `scripts/ui/equipment_tooltip.gd`（`EquipmentTooltip`）：統一顯示非色彩品質徽章、鎖定等級、部位／職業限制、職業不符警訊、快照基礎數值與潛能槽位，並重用單一 `StyleBoxFlat` 達成零每幀配置之古代邊框更新。
  - 更新 `scripts/item_db.gd`：註冊全部 14 把 V2 六職業專屬武器與 6 件全職業通用防具／飾品（對齊已匯入 `PixelArt` 資產與 `jobs_config.json`／`equipment_config.json`），新增 `get_equipment_templates_for_slot()` 與 `get_sell_price_for_entry()`；完整保留既有裝備、商店與圓盾相容性。
  - 更新 `scripts/player.gd`、`scripts/core/account_save.gd`、`scripts/loot_drop.gd`、`scripts/world.gd`、`scripts/slime.gd`、`scripts/slime_king.gd`：新增 `equipment_changed`、`pickup_item_entry()`、原子 `equip_from_inventory()` 與滿包防呆 `unequip_slot()`、`recalculate_stats()` 7 部位聚合零重複加成、修正 `_transfer()`／`swap_or_merge_slots()`／`quick_move_slot()`／`sort_backpack()`／`drop_slot_item()`／`sell_slot_item()` 保留完整裝備快照、`AccountSave` 整數欄位正規化，以及地面裝備掉落非色彩品質標籤與史萊姆／史萊姆王等級快照掉裝。
  - 更新 `scripts/hud.gd`、`scripts/main.gd`、`scripts/ui/stash_panel.gd`：升級 `I` 背包加入左側 7 部位裝備欄、右側 `EquipmentTooltip` 與穿脫按鈕（含右鍵快速穿脫與每格非色彩品質短標籤）、系統選單新增「減少特效靜態模式」開關並持久化至 `AccountSave.settings.reduced_ancient_vfx`、背包與地面古代漸層僅於可視且非靜態模式原地更新色碼，並讓共用倉庫與商店出售清單顯示裝備品質與等級。
  - 新增 `tools/verify_equipment_7slots.gd`（90 項檢查＋10,000 件生成效能探針）並接入 `tools/run_all_checks.ps1`（全套達 14 支單元腳本＋`bench_baseline.gd`）。
- `comment-sicko` 審查與範圍內精煉：PR-10 全部新增檔案與變更 hunks 為 0 註解、0 抑制、0 阻塞；另於範圍內消除 `EquipmentTooltip` 與 `HUD._apply_ancient_colors()` 每幀新建 `StyleBoxFlat` 配置、`LootDrop` 靜態模式重複覆寫色碼，以及 `EquipmentGenerator` 重複建構路徑與 3 屬性硬編碼上限（淨刪 41 行）。
- 驗證結果（清理後最終實測，Godot 4.7.2-stable，隔離 `APPDATA`）：
  - `powershell -ExecutionPolicy Bypass -File tools/run_all_checks.ps1 -Suite all`：全套 **15 支腳本全數 Exit 0**，14 支單元與回歸腳本合計 **1,265 checks, 0 failures**（`verify_equipment_7slots.gd` 90/90 PASS、`verify_jobs_four_tiers.gd` 137/137 PASS、`verify_combat_math.gd` 87/87 PASS 與 `resolve_10k_p50_ms=46.5260 ms`、`verify_core_config.gd` `avg_load_ms=2.5517 ms`、`verify_login_flow.gd` `login_to_world_ms=365.99 ms`）。
  - `PR-10` 專屬效能指標：
    - `gen_10k_equips_ms`：**55.65 ms**（10,000 件唯一 ID 生成，遠低於 `120.0 ms` 門檻）。
    - `ancient_vfx_frame_delta_ms`（5 輪交替各 120 幀，同步顯示已穿戴古代武器＋背包古代戒指＋古代提示卡）：動態 p50 `0.8464 ms` vs 靜態 p50 `0.0002 ms`，每幀增加 **`0.8462 ms`**（低於 `1.0 ms` 門檻）。
    - `bench_baseline.gd`（5 輪取樣，`errors=0`、`moved_entities=206`）：`step_p50=11.776 ms`、`switch_p50=584.861 ms`、`village_p50=221.127 ms`（同機電池／背景負載狀態下 `verify_onboarding.gd` 為 28,710 ms，約為 `PR-01` 基線 1.68 倍）。
  - Forward+ 實機視窗驗收（Vulkan 1.4.357 / RTX 4060，1541×866）：實測 Lv.25 戰士穿齊七部位七品質裝備、檢視古代雙手大劍提示卡與卸下按鈕、檢視傳奇忍者匕首跨職紅色警訊、切換系統選單「減少特效靜態模式：開」、驗證 `S` 能力值表同步更新（HP 100/307 不自動回滿、ATK 153、DEF 142、HIT 994、EVA 161）與地面古代裝備標籤（`PR10_LIVE_SMOKE` 21/21 PASS，4 張實機截圖目視無裁切、0 腳本錯誤）。
- 解鎖相依：`PR-11`（`ENH-001`～`003`）、`PR-13`（`SK-CORE-01`～`06`）與 `AFX-001`／`DUN-001`／`LOOT-001`／`AUTO-001` 均已解除硬相依；下一個建議任務為 `PR-11`（強化石掉落與 `O` 鍛造 `[強化]`／`[分解]` 分頁）。

## 紀錄 LOG-017｜2026-12-11｜WP-002 武器手持優化：逐格手部錨點與七種握法（`DEC-311` 提議中）

- 任務 ID：`WP-002`（`TODO → REVIEW`，分支 `claude/project-thread-5x6b4n` 堆疊於 `PR-10` `372f3f9` 之上，待負責人實機目視驗收）。
- 問題：V2 六職業＋初心者角色圖皆為空手繪製，武器為疊加圖層；但手部位置只替舊 4 職業（初心者舊圖、劍士、斥候、風術師）量測，V2 職業全部借用初心者數值且每個方向只有一個固定點，走路／攻擊時武器浮在手外；攻擊揮法也全部共用初心者單手揮砍。
- 實作摘要：
  - 新增 `tools/gen_hand_anchors.gd`：從角色臉部取膚色調色盤，於手臂帶找出武器側拳頭（手套／包手角色自動改用輪廓邊緣），再以方向靜止拳位剔除誤判、走路循環做循環中值＋平滑，輸出 `assets/characters/hand_anchors.json`（7 職 × 男女 × 8 向 × idle/walk/attack/jump，共 2,128 格）；`--sheets=` 參數輸出偵測對照圖。
  - 新增 `scripts/equipment/hand_anchors.gd`：讀取錨點並合併 `hand_anchor_overrides.json`（手調覆寫，產生器不會覆蓋），提供逐格＋幀間插值查詢。
  - 新增 `data/config/weapon_hold_styles.json` 與 `scripts/equipment/weapon_hold_styles.gd`：7 種握法（`one_hand`、`heavy`、`thrust`、`caster`、`tome`、`gun`、`throw`），各自定義靜止角度、走路擺動、攻擊時長、身體攻擊動畫速度、關鍵影格（旋轉／前推／抬升／縮放／發光／對準瞄準線），並依武器圖示或握點方向自動選用。
  - 更新 `scripts/player.gd`：`_update_held_tool_pose()` 改為「目前動畫影格的拳頭位置＋握法關鍵影格」；背向時武器畫在身後、西向自動鏡像、側面重武器後拉時藏到身後；`_start_weapon_swing()` 統一普攻與技能的揮動時長；舊職業保留原量測姿勢；盾牌同樣跟隨逐格拳位。
  - 新增 `tools/capture_weapon_poses.gd`（需非 headless 渲染）輸出各職業 8 向 × 走路／待機／攻擊的對照圖；新增 `tools/verify_weapon_hold.gd`（128 項）並接入 `tools/run_all_checks.ps1`。
- 驗證結果（Linux Godot 4.7.2-stable headless，雲端環境）：全部 15 支單元腳本 Exit 0（`verify_weapon_hold.gd` 128/128、`verify_equipment_7slots.gd` 90/90、`verify_ux_and_six_jobs.gd` 17/17、`verify_base_regression.gd` 142/142 等）；`verify_combat_math.gd` 效能門檻受雲端主機負載影響曾出現 1 次 `51.2 ms > 50 ms`（未改動戰鬥程式），重跑通過。llvmpipe OpenGL 渲染對照圖目視檢查 11 組職業／武器。
- 尚未驗證／風險：未於 Windows Forward+ 實機遊玩驗收；`DEC-310` 後舊三職實際不再使用，但相容路徑保留；部分背向（n/ne/nw）與長袍角色的錨點為估計值，可於 `hand_anchor_overrides.json` 微調。外部鏡像 `../開發日誌/` 位於負責人本機，本輪未同步。

## 紀錄 LOG-018｜2026-12-11｜角色移動與動畫流暢度（`SMOOTH-001`、`DEC-312`）

- 任務 ID：`SMOOTH-001`（新增 → `REVIEW`）。負責人於專案對話中提出「優化角色的流暢度」，核准第一版方案並授權開 PR。
- 卡頓原因盤點（master `fcd0b82`）：
  1. 未開物理插值：角色只在 60Hz 物理幀移動，Camera2D 卻在每個畫面平滑跟隨，高刷新率螢幕會一頓一頓。
  2. `velocity = move_dir * speed` 瞬間起步／瞬間停下，無加減速。
  3. `_play_anim()` 只要動畫名稱不同就 `play()`，八向切換時 `walk_*` 從第 0 格重播，步伐跳動。
  4. 八向以角度四捨五入計算、無緩衝區，在 22.5° 邊界附近每幀來回切換。
  5. 按住左鍵移動時目標每幀等於游標，游標貼近角色時方向劇烈翻轉。
- 實作摘要：
  - `project.godot`：新增 `[physics] common/physics_interpolation=true`、`common/physics_jitter_fix=0.0`；`scenes/player.tscn` 與 `player.gd` 後備攝影機改為 `process_callback = PHYSICS`（物理插值的必要設定，否則 Godot 會自動覆寫並輸出警告）。
  - `scripts/player.gd`：新增 `_move_vel`，以 `move_toward` 加速／減速；點擊移動目的地以 `v = sqrt(2·decel·d)` 收速，不超衝；撞牆時移除朝牆分量；`_vec_to_dir8_sticky()` 八向緩衝；`_play_anim()` 在 `walk_*` 之間切換時保留格數與進度；走路動畫播放速度依實際速度縮放（0.6～1.6 倍）；按住滑鼠時游標在 14px 內暫停；新增 `teleport_to()` 統一重設位置、動量、插值與攝影機平滑；死亡、重生、開啟 UI、轉場、讀檔皆清空動量。
  - 傳送與生成點補 `reset_physics_interpolation()`：`main.gd`（切場）、`bot_adventurer.gd`（歸隊／復活）、`slime.gd`、`slime_king.gd`、`loot_drop.gd`、`wind_projectile.gd`。
  - 關閉插值：`world.gd` 以 `_process` 驅動的動態裝飾、`floating_text.gd` 飄字、`player.gd` 揮擊／旋風弧光（皆非物理驅動，開插值會變成 60Hz 階梯）。
  - `data/config/world_config.json` 新增 `player_movement`（加速度 1800、減速度 2400 px/s²、方向緩衝 10°、游標死區 14px、走路動畫倍率 0.6～1.6）。
  - 新增 `tools/verify_movement_smoothness.gd`（19 項）並接入 `tools/run_all_checks.ps1`。
- 驗證結果（Godot 4.7.2-stable Linux 無頭版，雲端環境，獨立 `HOME`）：
  - 修改前 master 基線：12 支單元腳本全數 Exit 0。
  - 修改後：`verify_movement_smoothness.gd` 19/19 PASS（首幀 30 px/s 漸進起步、160px 點擊移動抵達誤差 3.75px 且零超衝、停止後速度歸零、八向緩衝 30°/40° 邊界、`walk_s→walk_se` 保留第 3 格）；其餘 12 支既有腳本全數 Exit 0。
  - 未驗證：Windows Forward+ 實機手感、144Hz 以上螢幕觀感、`bench_baseline.gd` 效能數據。
- 風險：衝刺時走路動畫倍率由固定 1.35 改為依速度約 1.53；加減速參數為建議預設值，需實機微調。PR #1、#2 未改動 `_physics_process` 段落，程式衝突風險低；文件檔（`TASK_BOARD`、`PROGRESS_LOG`、`DEVLOG`）合併時可能需手動解衝突。


## 紀錄 LOG-019｜2026-12-11｜武器浮空修正：拳頭前景層與手持武器圖（`WP-003`、`DEC-313`）

- 任務 ID：`WP-003`（新增 → `REVIEW`）。負責人實測回報「空手角色拿到武器時，武器像浮在手旁邊」（忍者、初心者最明顯），並同意先改程式、再請 Codex 補手持版武器圖。
- 原因：v2 角色為實心握拳空手圖，武器是 256×256 背包圖示縮小後疊在角色**上方**，握柄整段露出且蓋住手指；`hand_anchors.json` 經平滑處理，與實際拳心有 1～3px 偏差。
- 實作摘要：
  - 新增 `scripts/equipment/fist_overlay.gd`：以手部錨點為種子，在當前角色格內找膚色區塊（半徑 6px 內洪水填充）並加上 1px 外框，產生拳頭小圖與拳心座標，依（貼圖、像素）快取。
  - `scripts/player.gd`：新增 `FistFront`（`_sprite` 子節點，相對 z +2）；武器在身前（z 5 > 身體 z 4）時把拳頭疊在武器上方，背向時隱藏；`_get_weapon_hand()` 加上 `_fist_center_correction()`，讓握點對齊實際拳心（上限 3px）；`_refresh_held_tool()` 若有 `_held` 圖則改用原生解析度手持圖。
  - `scripts/equipment/weapon_hold_styles.gd`：新增 `get_held_sprite()`。
  - `data/config/weapon_hold_styles.json`：`follow` 新增 `fist_front_layer`、`fist_center_snap`、`fist_center_max_px`；新增 `held_sprites` 設定區塊（目錄、檔名、縮放 0.84、三種方向握點）。
  - 新增 `tools/verify_fist_overlay.gd`（46 項）並接入 `tools/run_all_checks.ps1`；`tools/verify_weapon_hold.gd` 的錨點跟隨檢查改為包含拳心修正量。
- 驗證結果（Godot 4.7.2-stable Linux，雲端環境）：
  - `verify_fist_overlay.gd` 46/46：七個 v2 角色男女身前 idle/walk 格找到拳頭 29～35/35，外型異常 ≤2 格；忍者、初心者＋新手匕首、戰士面向 s 時拳頭層在武器上方，面向 n 時不顯示。
  - `verify_weapon_hold.gd` 128/128；其餘 15 支既有腳本中 13 支 Exit 0。`verify_combat_math.gd`（p50 75.8ms > 50ms）與 `verify_login_flow.gd`（640ms > 600ms）為效能門檻，於未修改的 master 上同樣失敗（81.8ms、691.8ms），屬雲端主機效能，與本次修改無關。
  - `tools/capture_weapon_poses.gd` 以 llvmpipe 渲染忍者、初心者（新手匕首／新手大劍）、戰士、魔法師修改前後對照圖目視確認：握柄藏進拳頭，匕首不再貼在拳頭旁邊。另以暫時產生的 96×96 `_held` 測試圖驗證載入路徑，測試圖未提交。
- 尚未驗證／風險：未於 Windows 實機遊玩；機械師戴手套，拳頭偵測率較低（男 29/35），偵測不到的格維持原本畫法；攻擊揮砍格未逐格調整；法書／法球也會被拳頭層覆蓋一角，視覺上像手指扣住書本，需負責人確認。外部鏡像 `../開發日誌/` 位於負責人本機，本輪未同步。

## 紀錄 LOG-020｜2026-12-11｜持武器動作組：忍者短劍（`WP-004`、`DEC-314`）

- 任務 ID：`WP-004`（新增 → `REVIEW`）。負責人指出空手角色的動畫是空手揮拳，拿武器時本來就會違和，應另做持武器攻擊動作；並以 Codex 產生忍者短劍待機／走路／跳躍／揮砍四組（男女 × 8 方向 × 6 格，共 384 格）。負責人選定「全用圖內短劍，品質靠特效」。
- 實作摘要：
  - 新增 `tools/import_armed_sets.py`：沿用 `import_v2_jobs.py` 的縮圖（110×99、premultiplied LANCZOS、alpha 收斂），輸出 `assets/characters/v2/<職業>/<性別>_<組名>/` 與 `sprite_frames.tres`；待機為 6 格循環，死亡引用空手版。
  - `data/config/weapon_hold_styles.json` 新增 `armed_sets`；`weapon_hold_styles.gd` 新增 `armed_set_for()`；`pixel_art.gd` 新增 `get_armed_sprite_frames()`。
  - `scripts/player.gd`：`_apply_character_frames()` 依顯示中武器選擇動作組；`_should_show_held_tool()` 在動作組啟用時隱藏浮動武器；基本攻擊播放持劍揮砍並生成揮砍特效，顏色取裝備品質色（`_armed_swing_tint()`）。
  - `tools/verify_fist_overlay.gd` 的執行期案例由忍者改為槍騎兵（忍者短劍已不顯示浮動武器）。
- 驗證結果（Godot 4.7.2-stable Linux，雲端環境）：
  - `verify_armed_sets.gd` 48/48：男女動作組皆含 5 動作 × 8 方向 × 6 格、110×99；忍者預設武器與影刃匕首切換動作組並隱藏浮動武器，飛鏢與戰士維持原樣；選到藥水時切回原動作、切回武器再切回動作組；忍者機器人隊友同樣使用短劍動作組（`bot_adventurer.gd`）。
  - 其餘 17 支腳本 15 支 Exit 0；`verify_combat_math.gd`（p50 76.0ms）與 `verify_login_flow.gd`（650ms）為既有雲端效能門檻失敗。
  - `capture_weapon_poses.gd --only=ninja:` 以 llvmpipe 渲染男女 8 方向走路／待機／揮砍，目視確認短劍握在手中、無浮動武器。
- 尚未驗證／風險：未於 Windows 實機遊玩；外部鏡像 `../開發日誌/` 位於負責人本機，本輪未同步。

## 紀錄 LOG-021｜2026-12-11｜SK-CORE-01 技能共用施放與冷卻＋W/E/R 接上 18 招新技能（`SK-WER-01`、`DEC-315`）

- 任務 ID：`SK-CORE-01`（`READY → DONE`）、`SK-WER-01`（新增 → `REVIEW`）。負責人要求「先做 W、E、R 技能和施放，使用已匯入的 26 招新技能（不是舊的 Q 主動技）」，提交與推送前需先詢問。
- 修改前狀況：`W/E/R` 按下只顯示「需完成對應轉職解鎖」；`skills_config.json` 的 26 招只有資料，沒有任何施放程式；`Q` 為各職業舊版主動技（`ItemDB.get_active_skill`）。
- 實作摘要：
  - 新增 `scripts/skills/skill_data.gd`（`SkillData`）：依職業＋槽位（`Q/W/E/R`→一～四轉）查技能、逐欄驗證資料（數值有限且非負、冷卻觸發方式、行為是否有執行器）、讀取 `runtime` 參數（不合法時安全回退）。
  - 新增 `scripts/skills/skill_caster.gd`（`SkillCaster`，純狀態可單元測試）：固定順序的施放檢查（倒下→介面鎖定→資料→職業→解鎖→武器→集氣／長按中→冷卻→召喚物存活）、三種冷卻觸發（`on_cast`、`on_release`、`on_all_summons_dead` 且只觸發一次）、0.3 秒施放鎖防連點、集氣中斷退還冷卻。
  - 新增 `scripts/skills/skill_executor.gd`（`SkillExecutor`）：22 種技能行為（`W/E/R` 用到其中 18 種），傷害一律經 `Player.resolve_attack_against()`／`apply_attack_result()`，命中、暴擊、防禦、無敵、吸血與飄字和普攻一致；選目標依序為游標下的怪→已鎖定的怪→最接近瞄準方向的怪；無目標或無落點時取消且不扣冷卻。
  - 新增 `scripts/skills/skill_effect.gd`（範圍圈、扇形、直線、投射物、拋物線、預警、龍捲風、區域標記）、`scripts/skills/skill_summon.gd`（機器人／天使長，屬性快照、可被怪物攻擊、擊殺經驗歸主人）、`scripts/skills/enemy_skill_status.gd`（束縛、冰凍、獨立持續傷害）。
  - `data/config/skills_config.json`：新增 `runtime` 區塊（槽位對應、`engine_slots`、施放鎖、選目標半徑、擊退、躍擊／瞬身／投擲／隕石／轟炸／龍捲風時間與速度、影分身、召喚物 AI、BOSS 冰凍倍率、特效顏色）。26 招原有數值未改。
  - `scripts/player.gd`：`W/E/R` 改走新引擎（`try_cast_engine_slot()`、`get_engine_slot_state()`），新增 `engine_skill_cast` 訊號；躍擊／集氣／長按期間鎖定移動與普攻；技能無敵與受傷無敵分開；死亡、開介面、切換地圖會中斷集氣／長按；影分身複製普攻與 `Q` 的 50% 傷害；換角色／轉職第一轉時清空技能冷卻。`Q` 仍維持舊主動技。
  - `scripts/hud.gd`：`Q` 面板右側新增 `W/E/R` 三格（技能圖示、按鍵、名稱、冷卻遮罩與秒數、集氣／連續施放／召喚中狀態、未解鎖時顯示解鎖等級），可點擊施放。
  - `scripts/slime.gd`、`scripts/slime_king.gd`：冰凍時不能移動或攻擊；束縛時不能移動；召喚物算玩家方（會掉落物品），其擊殺經驗轉給主人且不重複計算組隊人數。
  - `scripts/bot_adventurer.gd`：AI 隊友可接受神聖守護無敵與治療。`scripts/main.gd`：切換地圖前通知玩家中斷技能、解散召喚物。
  - 新增 `tools/verify_engine_skills.gd`（155 項）並接入 `tools/run_all_checks.ps1`。
- 驗證結果（Godot 4.7.2-stable Linux 無頭版，雲端環境，獨立 `HOME`）：
  - 修改前 master 基線：17 支腳本中 16 支 Exit 0；`verify_combat_math.gd` 為效能門檻失敗（p50 61.37 ms > 50 ms），未修改程式即失敗，屬雲端主機效能。
  - 修改後：`verify_engine_skills.gd` 155/155；全套 18 支腳本跑了兩輪：第一輪 18 支全數 Exit 0；最終輪 17 支 Exit 0，`verify_combat_math.gd` 86/87，唯一失敗是 10,000 次結算效能門檻（與修改前基線同一項，本次未改戰鬥公式），屬雲端主機負載浮動；`verify_input_bindings.gd` 52/52 確認 `Q/W/E/R` 熱鍵仍觸發四個技能槽。
  - 逐招實測重點：橫掃只打前方半圓（前 1、後 0），傷害 2.0x（72＝36×2）；躍擊落在目標旁 24 px 可走格；震地 170 px 內全中；分身斬 300 秒、普攻 30→影子 15；連鎖手里劍 2 隻各 1 次；閃現打擊必暴；霸王槍 1 秒後必暴、被打斷不進冷卻；龍捲風 10 秒正好 20 次；槍連擊放開即停、按滿 5 秒自動停止（28 次）；手榴彈 88 px；機器人 2 隻（攻 14、HP 60）、兩隻都死才冷卻 20 秒且只一次；轟炸 0.5 秒預警後 3 段；神聖守護 3 秒無敵；天使長 80% 攻／120% HP；神聖之光 165 px；蔓藤地獄 10 次 0.5x、後進入者不受影響、真史萊姆被束縛時位移 0 px（對照組移動 40.7 px）；三重攻擊 3 擊＋燒傷 5＋中毒 5、冰凍 5 秒、BOSS 2.5 秒；火隕石 0.6 秒後落地。
  - 畫面：以 llvmpipe（OpenGL）在鐵誓營地實際施放戰士、忍者、槍騎兵、機械師、德魯伊、魔法師技能並截圖目視，HUD 三格、範圍圈、影分身、龍捲風、機器人、天使長、預警圈均正常顯示（截圖為暫存檔，未提交）。
- 未驗證：Windows Forward+ 實機手感（施放回饋、特效大小與顏色、選目標是否直覺）、與 AI 隊友實際組隊時的治療／無敵（僅以程式介面確認）、`Q` 尚未接新引擎。外部鏡像 `../開發日誌/` 位於負責人本機，本輪未同步。
- 風險：召喚物不受牆壁碰撞（跟隨主人、超出 480 px 會瞬移回身邊）；技能冷卻與召喚物不存檔；所有特效為程式繪製暫代圖（`A-SK-07`、`ART-SK-02`）；暫定規則列於 `DEC-315`。

## 紀錄 LOG-022｜2026-12-11｜補齊 26 招：`Q` 改接新技能引擎＋德魯伊／魔法師基礎普攻技（`SK-QB-01`、`DEC-316`）

- 任務 ID：`SK-QB-01`（新增 → `REVIEW`）。負責人要求「把 26 招新技能裡還沒接上的部分補齊（包含 Q 改接新技能引擎），沿用 W/E/R 的做法」，提交、推送或開 PR 前需先詢問。
- 修改前狀況：26 招中只有 18 招 `W/E/R` 接上引擎；6 招一轉 `Q`（`SK-WAR-01`、`SK-NIN-01`、`SK-LAN-01`、`SK-MEC-01`、`SK-DRU-02`、`SK-MAG-02`）仍由舊 `try_use_active_skill()` 依 `ItemDB.ACTIVE_SKILLS` 寫死施放；2 招 0 轉基礎技（`SK-DRU-01 魔法彈`、`SK-MAG-01 冰霜彈`）未被讀取，普攻用職業規格射程 260／265 px，冰霜彈沒有冰凍效果。
- 實作摘要：
  - `data/config/skills_config.json`：`runtime.engine_slots` 改為 `["Q","W","E","R"]`；`runtime.vfx_colors` 補上 8 招顏色。26 招原有數值未改。
  - `scripts/player.gd`：新增 `uses_engine_q()`（職業有一轉技能時 `Q` 走新引擎，初心者保留舊「鼓舞衝刺」）、`get_basic_attack_skill()`；德魯伊／魔法師用職業武器普攻時，射程與倍率改讀基礎技資料，攻擊間隔仍為職業攻速，冰霜彈命中時交給引擎判定冰凍；影分身協同改依 `shadow_echoes("basic"/"Q")`；`_spawn_wind_projectile()` 回傳投射物，無父節點時釋放避免遺留；`get_engine_slot_state()` 多回傳 `cooldown_sec`。
  - `scripts/skills/skill_executor.gd`：新增 `apply_basic_on_hit()`（冰凍機率、BOSS 減半、「冰凍」飄字）、`shadow_echoes()`／`shadow_sync_slots`（讀 `SK-NIN-02` 的 `sync_slots`）、`roll_override` 測試掛鉤。6 招 `Q` 沿用既有執行器（`circle_self`、`single_target`、`line_pierce`、`ranged_projectile`、`party_heal`、`chain_lightning`），未新增行為。
  - `scripts/wind_projectile.gd`：新增可選 `on_hit` 回呼，只在命中成功（非閃避、非無敵）時呼叫。
  - `scripts/hud.gd`：`Q` 面板有新 `Q` 技能時顯示其名稱、冷卻秒數、冷卻條與就緒狀態；初心者仍顯示舊主動技；點擊 `Q` 面板走同一施放流程。
  - `tools/verify_engine_skills.gd`：由 155 項擴充為 206 項（新增 6 招 `Q` 逐招、`Q` 施放限制、2 招普攻技、初心者舊 `Q`、HUD `Q` 面板、影分身協同引擎 `Q`）。
- 驗證結果（Godot 4.7.2-stable Linux 無頭版，雲端環境，獨立 `HOME`）：
  - `verify_engine_skills.gd` 206/206。逐招重點：旋風斬前後 80 px 各 1 擊、150 px 外 0 擊，傷害 57＝36×1.6，冷卻 4 秒，舊 `skill_cd` 維持 0；雙重打擊 72 px 內單一目標 2 擊、旁邊目標 0、無目標取消不扣冷卻；突刺 130 px 直線上 2 隻各 1、側面與背後 0；雙重射擊 2 發飛行後命中、300 px 外取消；治療術回復 26＝攻擊力、不超過最大 HP；連鎖閃電瞬間命中 2 隻、第 3 隻（距離 290 px）不中；跨職業武器與開介面會擋 `Q`。
  - 普攻技：魔法彈打得到 308 px 處目標（舊 260 px 射程打不到，已用暫時把射程改回 260 的反向測試確認該項會失敗，設定已還原）、345 px 處不中、攻擊間隔 0.28 秒、不會冰凍；冰霜彈擲骰 0.05 冰凍剩 1.98 秒、擲骰 0.10 不冰凍、BOSS 剩 0.98 秒、400 次隨機中 42 次冰凍（約 10%）；戰士沒有普攻技，近戰不變；初心者 `Q` 仍為鼓舞衝刺並使用舊冷卻；HUD `Q` 面板顯示「旋風斬／就緒（按 Q 施放）」與「冷卻中 4.0s」，初心者顯示「鼓舞衝刺」。
  - 全套 18 支腳本：17 支 Exit 0（含 `verify_input_bindings.gd` 52/52 確認 `Q/W/E/R` 熱鍵與介面阻擋、`verify_bots.gd` 93/93、`verify_save_v3.gd` 52/52）；`verify_combat_math.gd` 86/87，唯一失敗為 10,000 次結算效能門檻（p50 50.26 ms > 50 ms），單獨重跑 87/87（p50 49.42 ms），與 LOG-021 基線同一項，屬雲端主機效能浮動。
  - 畫面：以 llvmpipe 截圖目視戰士旋風斬範圍圈、槍騎兵突刺直線、魔法師連鎖閃電兩段雷線、德魯伊治療術、冰霜彈命中後的冰凍圈與「冰凍」飄字，以及 HUD `Q` 面板（截圖為暫存檔，未提交）。
- 回歸與存檔：存檔格式未變（技能冷卻仍不存檔）；舊職業 ID（劍士／斥候／風術師）讀檔時已轉為新職業，`Q` 會改用新技能。
- 未驗證：Windows Forward+ 實機手感（`Q` 與 `W/E/R` 之間 0.3 秒施放鎖是否太長、雙重射擊改為必須有目標是否可接受、冰凍圈與飄字是否清楚）；與 AI 隊友實際組隊時治療術是否治療隊友（僅沿用 LOG-021 已測的介面）。外部鏡像 `../開發日誌/` 位於負責人本機，本輪未同步。
- 合併 master（2026-12-12）：master 已合入 `WP-004` 持武器動作組並使用 `LOG-020`、`DEC-314`，本分支技能紀錄改編為 `LOG-021`／`LOG-022`、`DEC-315`／`DEC-316`（內容不變）。合併後重新匯入素材並跑全套 19 支腳本（含 `verify_armed_sets.gd` 48/48、`verify_engine_skills.gd` 206/206、`verify_combat_math.gd` 87/87），全部 Exit 0；影分身直接沿用本體當前動畫，忍者持短劍時影子也顯示持劍動作。
- 風險：法彈仍可穿透 2 隻（沿用既有行為，規格未寫是否穿透）；冰凍飄字與冰凍圈為程式繪製暫代（`A-SK-07`）；暫定規則列於 `DEC-316`。

## 紀錄 LOG-023｜2026-12-12｜26 招正式戰鬥特效接入（`SK-VFX-01`、`DEC-317`）

- 任務 ID：`SK-VFX-01`（新增 → `REVIEW`）。負責人盤點素材後同意先接 26 招特效；本分支疊在 `claude/loving-ride-w7g2sj`（LOG-021／022）之上。
- 修改前狀況：26 招都能施放，但特效全為程式畫的圓圈、直線與圓點；`遊戲素材/技能/戰鬥特效` 的 488 格正式圖未匯入。
- 實作摘要：
  - 新增 `tools/import_skill_vfx.py`：來源 384×384 圖為 2 倍放大的像素圖，無損還原成 192 後裁切，打包成 39 張圖集，並產生 `data/config/skill_vfx_clips.json`。
  - 新增 `scripts/skills/skill_vfx.gd`（`SkillVfx`）與 `data/config/skill_vfx.json`：每招的定位點、縮放基準、圖層、方向、播放區段與命中格都可調。
  - `scripts/skills/skill_executor.gd`、`skill_effect.gd`、`skill_summon.gd`、`scripts/wind_projectile.gd`、`scripts/player.gd`：施放、飛行、命中、持續、預警、冰凍改播正式圖；轟炸、隕石、神聖之光的爆炸格對齊實際傷害時間；切換職業時先載入該職業圖集。
  - 新增 `tools/verify_skill_vfx.gd`（接入 `run_all_checks.ps1`）與 `tools/capture_skill_vfx.gd`（每職業輸出一張逐時擷圖）。
- 驗證結果：
- `verify_skill_vfx.gd` 16/16；`verify_engine_skills.gd` 206/206（連跑 5 次）。
- 全套 20 支功能測試＋1 支效能基準（Windows 本機，獨立 APPDATA）：21 支中 19 支第一次即通過，另 2 支如下。
- `verify_engine_skills.gd` 第一次有 1 項失敗：測試切換職業後只等一格就讀 HUD 文字，未加特效的版本也會偶發。已改為多等一格，之後連跑 5 次全過。
- `verify_combat_math.gd` 86/87：唯一失敗是 10,000 次結算要在 50 ms 內的效能門檻（第一次 70.8 ms）。該測試不載入本次修改的檔案；有無本次修改交錯重跑，兩邊都落在約 47～60 ms、偶爾更高，屬電腦負載浮動。
- 實際畫面：以正式渲染器擷圖檢查，六職業朝右、朝左逐招看過；朝上看過戰士、槍騎兵、機械師，朝下看過忍者。過程中修正分身斬朝左時沒有鏡射。
- 回歸與存檔：存檔格式、技能數值、冷卻與判定範圍未變。雙重射擊兩發的起飛位置由上下錯開 4 px 改為左右 10 px。
- 未驗證：負責人實機遊玩的觀感；多人同時施放時的畫面雜亂度與低階顯示卡表現；與 AI 隊友組隊時的補血／護盾特效。
- 觀察（未修改）：法彈在貼身距離出生當下就命中時，冰凍判定的回呼可能尚未掛上，貼臉施放冰霜彈可能不會冰凍。此為閱讀程式所見，尚未實測。

## 紀錄 LOG-024｜2026-12-12｜地上掉落 30 秒清理與玩家自動戰鬥（`PR-17`：`LOOT-001`、`AUTO-001`～`004`、`DEC-318`）

- 任務 ID：`LOOT-001`、`AUTO-001`～`AUTO-004`（READY/TODO → `REVIEW`）。負責人於專案對話選定 PR-17；技能部分使用已合併的 QWER 技能引擎（PR #8）。
- 修改前狀況：`loot_drop.gd` 無到期機制，掉落物永久留在地上；`loot_config.json` 已有 `ground_expiry_sec: 30` 與 `auto_battle_defaults`、存檔 v3 已有 `auto_battle` 欄位，但沒有任何程式讀取。
- 實作摘要：
  - `scripts/loot_drop.gd`：每件掉落以自己的生成時間起算，滿 `ground_expiry_sec`（30 秒）自動移除；最後 `ground_expiry_warn_sec`（5 秒）閃爍提示；`ground_expiry_exempt_ids`（遠古核心碎片）不會消失。拾取與到期都經過同一個 `_resolved` 旗標，同一幀只會發生其中一個（不複製、不誤刪）。計時跟隨遊戲時間，暫停時不計。
  - 新增 `scripts/combat/auto_battle_controller.gd`（玩家子節點）：只透過玩家既有指令操作——鎖定攻擊 `command_attack_target`、技能 `try_cast_engine_slot`（施放前先用 `SkillCaster.check_cast` 確認可放，不繞過冷卻／解鎖／武器）、喝水 `use_slot_item`、拾取 `command_move_to` 走到物品旁由原本的吸取規則撿起。
    - 自動喝水：HP 低於門檻（預設 40%）喝背包中最適合的回復道具，每 1 秒最多一瓶；沒藥不回血。
    - 近距索敵：開啟時記錄錨點，只打錨點半徑 260 px 內的怪；範圍內沒怪原地不動；目標跑出半徑＋40 px 即放棄。技能依 R→E→W→Q 順序、各槽可個別關閉；槍騎兵 R（按住持續）最多按住 3 秒或目標死亡即放開。
    - 自動拾取：只走向錨點範圍內、距離 180 px 內、通過篩選的掉落；走過去 4 秒仍未撿起（背包滿）就略過 6 秒，不會無限繞圈。七品質與金幣／藥水／強化石／重鑄石／放大鏡／輿圖／其他道具各自開關；自動戰鬥開啟時，被篩掉的物品也不會被吸取。
    - 停止規則：預設關閉；切換地圖、角色倒下自動關閉；開啟介面時暫停；手動移動、點擊、施放技能會暫停 2 秒，之後以玩家當下位置作為新錨點繼續。
  - 新增 `scripts/ui/auto_battle_panel.gd` 與 `scripts/hud.gd` 接線：左上新增「自動戰鬥：開／關」與「掛機設定」按鈕；設定面板不暫停遊戲。
  - `scripts/player.gd`：建立控制器、手動輸入通知、切換地圖通知、`allows_loot_magnet()`、存讀檔接 `auto_battle` 欄位（`settings_version: 1`；舊檔的全關佔位值視為未設定，改用設定檔預設值；開關一律不從存檔恢復）。
  - `data/config/loot_config.json`：新增到期提示秒數、豁免清單與自動戰鬥各項時間／距離參數；子功能預設改為開（總開關仍預設關）。
- 驗證結果（雲端 Linux，Godot 4.7.2 headless）：
  - 新增 `tools/verify_loot_and_auto.gd`（接入 `run_all_checks.ps1`）68/68。
  - 全套 21 支功能測試全部 Exit 0（含 `verify_engine_skills.gd`、`verify_save_v3.gd`、`verify_bots.gd`、`verify_combat_math.gd`）。
  - 正式渲染器擷圖檢查 HUD 按鈕與設定面板版面。
- 回歸與存檔：存檔欄位沿用 v3 既有 `auto_battle`，僅新增鍵值，驗證規則不變；AI 隊友、手動操作、技能數值未改。
- 未驗證／風險：負責人 Windows 實機遊玩手感；自動戰鬥沒有尋路，牆後的怪仍可能被選為目標（會卡牆直到目標離開範圍或手動接管）；目前沒有藥水冷卻規則，自動喝水用 1 秒間隔代替；強化石／重鑄石／放大鏡／輿圖尚未成為道具，篩選以道具 ID 關鍵字預先對應。
- 外部鏡像 `../開發日誌/` 在雲端環境無法寫入，未同步。

## 紀錄 LOG-025｜2026-12-12｜通用怪物框架、11 種一般怪與 3 隻野外 BOSS（`WILD-MON-01`、`DEC-321`）

- 任務 ID：`WILD-MON-01`（新增 → `REVIEW`）。只完成 `PR-19` 的怪物部分，`PR-19` 在製作計畫中維持未勾選。
- 修改前狀況：遊戲內只有三階史萊姆與兩隻史萊姆王。
- 實作摘要：
  - 新增通用怪物框架：怪物的血量、速度、攻擊、掉落與出現地點都寫在 `data/config/enemies_config.json`，之後加怪不用改程式。
  - 加入 11 種一般怪，其中魔法書、小精靈、機器人會遠程攻擊；白、藍、黃三種變異依規格放大體型與能力。
  - 加入 3 隻野外 BOSS：巨大肌肉黑猩猩（震盪大地）、受污染的狂暴巨熊（狂暴威嚇）、持妖刀的蒙面刀客（瞬移居合斬），出招前地上有紅圈，詠唱結束就消失。
  - 角色 Lv.10 以上時，地下城深處會混入這些怪，並隨機出現一隻野外 BOSS。未滿 Lv.10 維持原樣。
  - 圖檔由 `tools/import_wild_monsters.py` 從素材庫打包，像素大小與主角一致。
- 主要檔案：`scripts/enemies/*.gd`、`data/config/enemies_config.json`、`data/config/enemy_clips.json`、`assets/enemies/wild/`、`scripts/main.gd`（生成）、`scripts/player.gd`（減速狀態）、`scripts/hud.gd`（血條顯示最近的 BOSS）、`scripts/core/game_config.gd`（設定校驗）。
- 驗證結果：
- `verify_wild_monsters.gd` 59/59（新增）。
- 全套 21 支功能測試＋1 支效能基準（Windows 本機，獨立 APPDATA）：22 支全部 Exit 0。
- 實際畫面：以正式渲染器擷圖檢查怪物大小、名牌、三種必殺技的紅圈與 BOSS 血條。
- 回歸與存檔：存檔格式未變。
- 尚未完成：
  - 骷髏魔法師、大型機器人、山賊頭目與學徒小骷髏只有單張圖，這次沒有加入。
  - 18 張野外地圖還沒做，所以怪物先放在地下城。
  - 11 種一般怪中有 8 種只有一張圖，動作是程式做的跳動、飄浮與前撲。
  - 放大鏡、輿圖與強化石掉落尚未加入；AI 隊友不會被巨熊減速。
- 未驗證：
  - 打起來的手感與難度：Lv.40 但完全沒配點的角色只有 100 血，黑猩猩的震盪大地會打 181，等於一下倒地。
  - 紅圈是否夠清楚、閃避時間是否合理。
  - 帶 AI 隊友一起打的情況。

## 紀錄 LOG-026｜2026-12-12｜中央主城「星環城」與 `M` 大地圖（`PR-18`、`WORLD-HUB-01`、`DEC-320`）

- 任務 ID：`WORLD-HUB-01`（新增 → `REVIEW`）。編號跳過其他待合併 PR 已使用的號碼。
- 修改前狀況：沒有主城，`M` 鍵只會顯示提示文字。
- 實作摘要：
  - 新增主城「星環城」：使用精修構圖當地面，城牆、花圃、攤位與路燈都會擋路，走到傳送門、路燈或城門後面時會被遮住。
  - 六座城門各通往一座村莊，六村與星環原野也各有一座傳送門可以回到星環城。
  - 加入倉庫管理員（帳號共用倉庫）與補給商人（買賣）。
  - 按 `M` 開啟星環大陸地圖：顯示主城、六村、星環原野與 18 張野外圖的位置，並標出玩家目前位置。再按 `M` 或 `Esc` 關閉。
  - 地下城的返回傳送門與領域傳送師多了「星環城」選項。
- 主要檔案：`tools/build_star_ring_city.py`（由素材庫產生地面、前景遮擋、行走格線與 NPC 圖）、`assets/maps/layouts/star_ring_city.json`、`scripts/ui/world_map_panel.gd`、`scripts/world.gd`、`scripts/main.gd`、`scripts/hud.gd`、`scripts/world_registry.gd`、`data/config/world_config.json`。
- 驗證結果：
  - `verify_world_map_and_hub.gd` 142/142（新增）：六村雙向傳送、每一格都走得到、牆壁擋得住、倉庫與商店、大地圖開關不影響小地圖也不會傳送、存檔。
  - 全套 21 支功能測試＋1 支效能基準（Windows 本機，獨立 APPDATA）：22 支全部 Exit 0。
  - 過程中 `verify_input_bindings.gd` 曾失敗：星環原野的新傳送門離引導者太近，會搶走 `F` 鍵互動。已把傳送門移遠，之後通過。
  - 效能：大地圖開啟 p50 1.28 ms（門檻 16 ms）；切換到六村最慢 25 ms。
  - 實際畫面：以正式渲染器擷圖看過廣場、六座城門、倉庫、商人、遮擋與大地圖。
- 回歸與存檔：存檔格式未變，可以在星環城存檔與讀檔。
- 尚未完成：
  - 中央的輿圖傳送門只有外觀，輿圖副本屬於 PR-20。
  - 18 張野外圖還沒做，大地圖上標示「尚未開放」。
  - 攤位裡的人物是畫在地面上的，不會動；可以互動的是站在旁邊的兩位 NPC。
- 未驗證：
  - 負責人對廣場配置、城門標示與大地圖文字大小的看法。
  - 實際用滑鼠走完全城的手感，碰撞以 32 px 格線計算，斜牆旁會有階梯感。

## 紀錄 LOG-027｜2026-12-12｜隱藏浮動武器、改用角色美術內建武器＋「戰士」改名「劍士」（`WP-005`、`DEC-322`、`DEC-323`）

- 任務 ID：`WP-005`（新增 → `REVIEW`）。負責人經另一工作階段轉達兩則需求：（1）拿劍或其他武器仍會飄浮，先隱藏另外疊上去的手持武器圖層，直接用角色美術裡的武器；（2）素材庫的角色都已配好武器，找出來改用，不要維持空手；「戰士」改成「劍士」。素材位置：雲端硬碟「遊戲素材／角色／職業角色」。
- 素材盤點（雲端硬碟同步版）：
  - 魔法師、德魯伊：12-10 版走路／跳躍／攻擊／死亡男女 8 方向皆已持魔導書／法杖（專案內為 12-07 空手版）。
  - 劍士：只有「揮劍」有劍（男女 8 方向），走路／跳躍仍空手。
  - 忍者：短劍組已於 `WP-004` 匯入。槍騎兵、機械師、初心者：無持武器素材。
  - 大張「原生序列圖」底色不透明，改用每資料夾的 `預覽.gif`（6 格透明）；與 `01.png` 比對平均 RGB 差 2.7、僅邊緣半透明不同。
- 實作摘要：
  - `weapon_hold_styles.gd`／`.json`：新增 `follow.show_held_overlay`（預設 0 = 隱藏）、`held_overlay_enabled()` 與測試用 `set_held_overlay_override()`。
  - `scripts/player.gd`：浮動圖層停用時隱藏武器與職業武器；武器普攻播放角色 `attack_<方向>` 動畫，有揮砍弧的握法保留揮砍特效。
  - `tools/import_v2_jobs.py` 支援 `--src`／`--out`，重新匯入魔法師、德魯伊男女 768 格（`sprite_frames.tres` 不變）；`pixel_art.gd` 兩職業標 `in_sprite_weapon`。
  - `tools/import_armed_sets.py` 改為參數化（`--layout`、`--motion`、`--attack-durations`、`--idle-from-attack`）；重跑忍者輸出與既有 `.tres` 逐位元相同。新增 `assets/characters/v2/warrior/{male,female}_sword/`（揮劍 96 格＋`sprite_frames.tres`），`armed_sets.warrior` 對應大劍／戰斧／戰鎚／各式劍。
  - 「戰士」→「劍士」：`login_screen.gd`、`item_db.gd`、`world_registry.gd`、`pixel_art.gd`、`jobs_config.json` 與兩支測試的顯示文字；程式碼與設定檔已無「戰士」字樣，職業 ID 維持 `warrior`。
  - 測試更新：`verify_weapon_hold.gd`（預設隱藏、劍士用持劍組、法系 `in_sprite_weapon`；疊圖機制改以快捷欄戰斧強制開啟測試）、`verify_fist_overlay.gd`（略過內建武器職業）、`verify_armed_sets.gd`（劍士組、機器人）、`verify_asset_integration.gd`、`verify_ux_and_six_jobs.gd`。
- 驗證結果（Godot 4.7.2-stable Linux，雲端環境）：`verify_weapon_hold.gd` 145/145、`verify_fist_overlay.gd` 38/38、`verify_armed_sets.gd` 96/96；全套 20 支腳本（`run_checks.sh`，依 `tools/run_all_checks.ps1` 清單，含 master 新增的 `verify_skill_vfx.gd`）於合入最新 master 後重跑，全部 Exit 0、0 failures。`capture_weapon_poses.gd` 以 llvmpipe 截圖目視：劍士待機／揮劍持劍、走路空手（素材缺口）；魔法師各方向持書（東北／西北待機書被身體擋住，為原圖如此）；德魯伊持杖。
- 回歸與存檔：存檔格式未變；職業 ID 未改，舊存檔的 `warrior`／`swordsman` 角色照常讀取並顯示「劍士」。
- 尚未驗證／風險：未於 Windows 實機目視；劍士走路／跳躍仍空手，與待機／揮劍持劍會切換（待補 `ART-WP005-01`）；槍騎兵、機械師目前看不到武器（無素材、浮動圖層已隱藏）；外部鏡像 `../開發日誌/` 位於負責人本機，本輪未同步。
- 合併衝突處理（df17082）：保留主線新功能與兩邊紀錄；合併版的 Godot 測試與 Windows 實機驗收尚未執行。

## 紀錄 LOG-028｜2026-12-12｜素材庫路徑統一（`TOOL-001`、`DEC-324`）

- 任務 ID：`TOOL-001`（新增 → `REVIEW`）。負責人確認素材庫與專案分開存放，並要求統一路徑。
- 修改前狀況：4 支 Godot 腳本指向已不存在的 `D:/Gemini/遊戲製作/AI專案/遊戲素材`，輸出位置也已失效；`import_v2_jobs.py` 預設為另一台電腦的桌面路徑；其餘 Python 腳本要手動輸入路徑。
- 實作摘要：
  - 新增 `tools/art_library.json`（預設位置）與 `tools/art_paths.py`／`tools/art_paths.gd`（讀取規則相同，環境變數 `NEWFOUND_ART_ROOT` 優先）。
  - 9 支匯入腳本改用上述模組，輸出一律寫回目前專案的 `assets/`；預覽圖改放系統暫存資料夾。
  - 對應素材庫搬移後的位置：地下城與天空之城在 `地圖/` 下、職業角色在 `角色/職業角色/` 下、「斥候」資料夾現名「刺客」。
  - 修好輸出路徑後，`import_all_assets.gd` 的清除舊資料夾步驟會真的作用，因此 Godot 匯入腳本與 `import_v2_jobs.py` 都改為先檢查來源資料夾，缺少任何一項就列出並以 exit 1 結束，不刪除也不覆蓋。
  - `import_all_assets.gd` 新增 `--dungeon-only`，讓仍有來源的地下城素材可單獨重匯。
  - 新增 `tools/verify_art_paths.gd` 並加入 `run_all_checks.ps1`。
- 驗證結果（Windows 本機、Godot 4.7.2，於暫存 worktree 執行，未改動專案素材）：
  - 地下城與天空之城重新匯入 78 張，與 Git 內檔案逐位元相同；忍者短劍組、怪物、技能特效、星環城重跑後圖片與設定內容無差異。
  - 魔法師、德魯伊、劍士揮劍共 864 張，修改前後的腳本輸出逐位元相同。
  - 4 支來源不齊的 Godot 腳本、缺資料夾的 `import_v2_jobs.py` 與錯誤的素材庫位置，皆以 exit 1 結束且未改動素材。
  - `verify_art_paths.gd` 50/50（新增）。
  - 全套 24 支功能測試（完整匯入素材後執行，獨立 APPDATA）：23 支 Exit 0；`verify_combat_math.gd` 的效能項目 p50 50.4 ms，略超過 50 ms 門檻，單獨重跑 5 次為 47.5～49.0 ms、皆 87/87。該測試不使用本次修改的檔案。效能基準未執行。
- 回歸與存檔：未改遊戲程式、素材與存檔格式。
- 發現：
  - 專案內的魔法師、德魯伊、劍士揮劍 864 張與直接由 PNG 原稿匯入的結果有像素差異（平均約 15% 像素）。`WP-005` 當時取自 `預覽.gif`，差異應來自於此。本輪未更換素材。
  - 素材庫已有劍士「持劍待機／走路／跳躍」（`ART-WP005-01` 的缺口），以及槍騎兵「持槍走路／跳躍」「長槍突刺」、機械師「持槍走路／跳躍」「槍械射擊」（其後已由 `WP-006` 匯入，見 LOG-029）。
- 合併衝突處理（ecaf3ac）：五份文件兩邊紀錄全部保留；`import_armed_sets.py` 自動合併後重跑槍騎兵組，輸出與專案內檔案一致。
- 尚未驗證／風險：舊版 `劍士/揮劍` 與初心者舊圖不在素材庫，`import_all_assets.gd` 完整匯入、`generate_unarmed_attacks.gd`、`slice_assets.gd`、`import_novice_hd.gd` 無法實際產圖，只驗證了停止行為。

## 紀錄 LOG-029｜2026-12-12｜劍士、槍騎兵、機械師持武器動作接線（`WP-006`、`DEC-325`）

- 任務 ID：`WP-006`（新增 → `REVIEW`）。編號跳過 PR 15（`TOOL-001`）使用的 LOG-028／DEC-324。
- 素材盤點（逐檔檢查尺寸、透明、空白、貼邊與同方向重複格，並對照交付清單）：
  - 齊全：劍士 `持劍待機`／`持劍走路`／`持劍跳躍`／`揮劍`、槍騎兵 `持槍走路`／`持槍跳躍`／`長槍突刺`／`持長槍死亡`、機械師 `持槍走路`／`持槍跳躍`／`槍械射擊`／`持槍死亡`，每個動作男女各 48/48 格，皆 640×576 RGBA。
  - 缺少：劍士持劍死亡（只有東向樣板，待確認）、槍騎兵與機械師持武器待機、各武器專屬外觀。已登錄 `ART-WP006-01`～`04`。
- 實作摘要：
  - 匯入 1,152 格（三職業各 384 格）。其中劍士揮劍 96 格原本取自 `預覽.gif`，改由 PNG 原稿重匯；動作與構圖相同，只差色彩精度。
  - `tools/import_armed_sets.py`：死亡可用持武器圖（`--motion die=<資料夾>`，未指定時沿用空手版）、`--idle-from <動作>:<格>`、`--durations <動作>=…`。重跑忍者全組與舊參數的劍士設定，輸出與修改前相同。
  - `weapon_hold_styles.json` 的 `armed_sets` 新增 `lancer`／`mechanist`；AI 玩家沿用同一設定，也會持武器。
  - `verify_armed_sets.gd`：逐格檢查每個動作來自正確的資料夾與影格、代用待機的來源、玩家實際死亡時播放的圖、新手拿新手長槍／手槍不受影響。
  - `verify_weapon_hold.gd`、`verify_fist_overlay.gd`：槍騎兵與機械師的職業武器不再使用浮動圖層，疊圖機制改以快捷欄武器或新手武器測試。
  - `capture_weapon_poses.gd` 新增 `--motions=jump_die`，可截跳躍與死亡。
- 驗證結果（Windows 本機、Godot 4.7.2，先執行 `--import`）：
  - `verify_armed_sets.gd` 262/262、`verify_weapon_hold.gd` 147/147、`verify_fist_overlay.gd` 38/38。
  - 全套 23 支功能測試（獨立 APPDATA）全部通過（Exit 0，0 失敗），`verify_combat_math.gd` 效能 47.5 ms（上限 50 ms）。效能基準（bench）未執行。
  - 以正式渲染器截圖目視三職業男女 8 方向的走路、待機、攻擊、跳躍、死亡：武器都在手上、沒有浮動武器、腳底位置一致；劍士死亡為空手（缺圖）。截圖在 `tools/evidence/wp006/`。
- 回歸與存檔：未改遊戲程式與存檔格式。
- 負責人核准（2026-12-12）：接受每職業武器共用一組動作（`DEC-325`）；實機目視仍待進行，任務維持 `REVIEW`。
- 尚未驗證／風險：
  - 未在遊戲中實際操作（走動、轉向、戰鬥手感），待負責人目視。
  - 換裝長矛、火炮、衝鋒槍、戰斧、戰鎚時，角色手上仍是共用武器外觀。
  - 影格一致性小問題見 `ART-WP006-03`。
  - 素材庫的四職業預設資料夾已換成持武器版，重跑 `import_v2_jobs.py` 會蓋掉專案內的空手圖，見 `ART_PIPELINE.md`。

## 紀錄 LOG-030｜2026-12-12｜18 張野外地圖的生成提示詞（`ART-WILD-01`、`DEC-326`）

- 任務 ID：`ART-WILD-01`（新增 → `REVIEW`）。負責人要求提供提示詞，交由 Codex 生成其餘地圖。
- 實作摘要：新增 `docs/ART_PROMPTS_WILD_MAPS.md`，含共用規格、樣板「赤岩峽谷 I」與六區共 18 張的構圖、動線和英文提示詞；`ART_PIPELINE.md` 登錄 `A-045`。
- 依據：地圖名稱、場景 ID 與怪物取自 `world_config.json`／`enemies_config.json`；鏡頭比例以星環城精修構圖為準；BOSS 場地大小依現有最大招式半徑 220 px 訂定。
- 驗證結果：以程式比對 18 個場景 ID 與名稱皆和設定檔一致。只改文件，未執行 Godot 測試。
- 尚未驗證／風險：尚未實際生圖，提示詞效果要看樣板；每張約 2×2 個畫面，練功空間是否足夠待試玩；`PR-19` 的場景、傳送與怪物出生程式尚未開始。

## 紀錄 LOG-031｜2026-12-12｜初心者持短刀動作接線（`WP-007`、`DEC-327`）

- 任務 ID：`WP-007`（新增 → `REVIEW`）。起因：負責人在遊戲中看到初心者仍是空手。
- 原因：`WP-005` 隱藏浮動武器後，角色只顯示美術內建的武器；`WP-006` 只處理劍士、槍騎兵、機械師。素材庫已於 12-12 換成持短刀版，但尚未匯入專案。
- 素材盤點：`初心者/動作/<男|女>/{走路,跳躍,短刀揮砍}` 各 48/48 格；死亡仍為空手版，沒有待機。
- 實作摘要：
  - 以 `import_armed_sets.py --layout gender-first --idle-from jump:0` 匯入 288 格到 `novice/<性別>_dagger`；原空手圖保留。
  - `weapon_hold_styles.json` 的 `armed_sets` 新增 `novice`：近戰武器帶揮擊弧光，遠程武器不帶。
  - `login_screen.gd`：創角預覽依所選新手武器顯示持短刀動作。
  - 男女立繪換成素材庫的持短刀版。
  - `verify_armed_sets.gd` 新增初心者檢查；`verify_fist_overlay.gd` 的初心者案例改用仍無持武器圖的木棒與短劍。
- 驗證結果（Windows 本機、Godot 4.7.2，先執行 `--import`）：
  - `verify_armed_sets.gd` 354/354、`verify_fist_overlay.gd` 38/38、`verify_weapon_hold.gd` 147/147、`verify_login_flow.gd` 62/62。
  - 全套結果見 LOG-032。
  - 以正式渲染器截圖目視男女 8 方向的走路、待機、攻擊、跳躍：短刀都在手上，沒有浮動武器；死亡為空手（缺圖）。截圖在 `tools/evidence/wp007/`。
- 回歸與存檔：未改存檔格式與戰鬥數值。
- 尚未驗證／風險：未在遊戲中實際操作，待負責人目視；缺圖與修圖見 `ART-WP007-01`～`03`。

## 紀錄 LOG-032｜2026-12-12｜場景背景、品質框接入與美術全面比對（`ART-BG-01`、`ART-UI-01`、`ART-AUDIT-01`、`DEC-328`）

- 任務 ID：`ART-BG-01`、`ART-UI-01`、`ART-AUDIT-01`（新增 → `REVIEW`）。負責人要求匯入新增美術，並檢查所有美術是否為最新且已進遊戲。
- 實作摘要：
  - `tools/import_scene_backdrops.py`（新增）：匯入 7 場景各 3 層圖到 `assets/villages/backdrops/`，並把畫布位置與前景範圍寫入 `assets/maps/layouts/*.json`。可走格、碰撞、互動點未改。
  - `world.gd`：疊入背景、交界裝飾與前景遮擋，與星環城共用同一段程式；`world_registry.gd`：7 場景的鏡頭限制在畫面內。
  - `hud.gd`、`pixel_art.gd`：裝備圖示加上七品質外框與徽記，移除背包與快捷欄的單字標籤。
  - 魔法師、德魯伊 768 格由 PNG 原稿重匯。原本取自 GIF，只差色彩精度，構圖相同。
  - 新增 `verify_scene_art.gd`（加入全套測試）與 `capture_scene_art.gd`。
- 比對結果：
  - 已是最新（重跑匯入腳本，輸出與遊戲內相同）：怪物、26 招技能特效、星環城、忍者短劍、劍士持劍、槍騎兵持槍、機械師持槍。
  - 已是最新（逐像素相同）：六職業與劍士單手武器、防具飾品圖示、教學圖示、26 招技能圖示、各職業男女立繪、召喚物 16 張、六村與原野拆件 119 張。地下城與天空之城 78 張於 `TOOL-001` 比對相同，原檔之後未變動。
  - 素材庫有、遊戲未使用：
    - 野外地圖 4 張：需要新場景、傳送與怪物出生程式（`PR-19`）。
    - 潛能重鑄石圖示：遊戲還沒有這個道具（`PR-11`）。
    - 山賊頭目、德魯伊短杖樣板（`首批樣板_2026-12-12_v1`）：標示待負責人確認，且只有單一方向。
    - 劍士、巨熊、古代胸甲、小型機器人、天使長的「精修」版：只有單張姿勢，直接替換會和其他方向或動作不一致。影子分身目前由程式複製角色影像，未用圖檔。
    - 骷髏魔法師、大型機器人、山賊頭目與學徒小骷髏：仍只有單張圖（`A-044`）。
    - 新手短刀圖示：遊戲的「新手短刃」沿用忍者短劍圖示。
- 驗證結果（Windows 本機、Godot 4.7.2，先執行 `--import`）：
  - 全套 26 支：25 支通過。`verify_combat_math.gd` 有 1 項未過：1 萬次計算 50.6 ms，標準 50 ms。稍早單獨跑為 48.2、48.0 ms；機器忙時升到約 190 ms，修改前的版本在同一時間交替執行也一樣慢（181–197 ms），而且戰鬥計算程式未改，判定為機器狀態。
  - `verify_scene_art.gd` 76/76、`verify_world_map_and_hub.gd` 143/143。
  - 登入載入時間單獨跑 5 次為 413–490 ms（標準 600），與加背景前的 484 ms 相當；機器忙時曾量到 1301 與 6416 ms。
  - `verify_world_map_and_hub.gd` 的鏡頭檢查已更新：原本要求村莊沒有鏡頭限制，現在檢查限制等於該村莊的範圍，並新增地下城沒有限制的檢查。
  - 以正式渲染器截圖目視 7 場景的出生點與全景、七品質外框，截圖在 `tools/evidence/art_bg01/`。
- 回歸與存檔：未改存檔格式、地圖碰撞與戰鬥數值。
- 尚未驗證／風險：
  - 未在遊戲中實際走動與切換場景，待負責人目視；效能基準未執行。
  - 交界處有方塊痕跡，見 `ART-BG01-01`。
  - 本機有兩個未提交的舊檔 `assets/weapons/v2/held/`，會讓 `verify_asset_integration.gd` 失敗 1 項；移開後通過。檔案已保留原處。

## 紀錄 LOG-033｜2026-12-12｜測試工具：一鍵 Lv.100 與四轉（`TOOL-002`）

- 任務 ID：`TOOL-002`（新增 → `REVIEW`）。負責人要求，方便測試遊戲。
- 實作摘要：
  - `player.gd` 新增 `debug_max_out()`：沿用既有的 `gain_exp()` 與 `advance_job()`，等級取自轉職設定的四轉等級，能力點照常發放。
  - `hud.gd` 新增「測試工具」面板（F10 或左上角「測試」按鈕）：只升級，或升級並完成六職業任一的四轉。已有職業也能換成別的職業。
  - 換職業時，身上的舊職業武器會放回背包；背包滿時保留原職業與武器。
  - 只在 debug build 建立面板，匯出的正式版沒有按鈕，函式也不會執行。原有的 F9（升一級）不變。
- 驗證結果：新增 `verify_debug_tools.gd`，51/51；涵蓋六職業連續切換、技能、滿血、能力點不重複、存檔格式與背包滿。截圖在 `tools/evidence/tool002/`。全套結果見 LOG-032。
- 尚未驗證／風險：會直接改變目前角色並自動存檔，面板上有提示。未測試匯出的正式版。
- 附記：負責人上一場遊戲紀錄有持劍圖載入失敗 192 張，原因是更新後尚未執行 Godot 匯入就開啟遊戲。匯入已完成；之後拉取含新圖的版本，需先用 Godot 編輯器開啟專案一次，或執行 `--import`。

## 紀錄 LOG-034｜2026-12-12｜赤岩峽谷 I 接入遊戲（`WILD-001A`、`DEC-329`）

- 任務 ID：`WILD-001A`（新增 → `REVIEW`）。負責人要求接入已交付的樣板地圖。`PR-19` 其餘 17 張維持未完成。
- 實作摘要：
  - `tools/import_wild_maps.py`（新增）：匯入前檢查格網邊界、連通、傳送點、怪物區與前景像素；輸出無損 WebP 與 `assets/maps/layouts/wild_red_rock_1.json`。
  - `world_registry.gd`：新增 `WILD_MAPS`；之後每張野外圖加一列設定、一段怪物設定並匯入圖即可。
  - `world.gd`：野外圖與星環城共用整張地面圖的建置方式；新增村莊入口、返回門與「尚未開放」標示。
  - `wild_spawner.gd`、`main.gd`：依地圖的怪物區出怪與補怪；進入時提示怪物等級。
  - `hud.gd`：野外圖顯示自己的目標文字。倒下訊息改為「已回到此區域的入口」。
- 驗證結果（Windows 本機、Godot 4.7.2）：
  - 新增 `verify_wild_maps.gd` 91/91：與世界規劃一致、雙向傳送、牆面碰撞 48 個方向、Lv.5／18／100 的怪物數量與等級、補怪、倒下、存讀檔、大地圖標記；切換場景 120～214 ms。
  - 全套 27 支：25 支通過。`verify_base_regression.gd` 因固定檢查「場景正好 10 個」失敗，改為 10 個加野外圖數量後單獨重跑 145/145。`verify_combat_math.gd` 計時 62.3 ms，標準 50 ms；戰鬥計算未改，原因見 LOG-032。
  - 以正式渲染器截圖目視入口、怪物區、前景遮擋與全景，截圖在 `tools/evidence/wild001/`。
- 回歸與存檔：存檔格式未改；在野外圖存檔後，舊版程式不認得這個場景。
- 尚未驗證／風險：未實際試玩戰鬥手感、怪物密度與自動戰鬥；野猴只有單張圖（`A-043`）。

## 紀錄 LOG-035｜2026-12-12｜星輝群峰三張地圖接入遊戲（`WILD-002A`、`DEC-330`）

- 任務 ID：`WILD-002A`（新增 → `REVIEW`）。`PR-19` 還有 14 張圖未接入。
- 實作摘要：
  - 以 `import_wild_maps.py` 匯入三張圖，格網、連通、怪物區與前景檢查全部通過。
  - `world_registry.gd`：新增三列地圖設定；入口在星塔村商人北側。
  - `enemies_config.json`：星霧林徑 I（Lv.10～30，12 隻）與浮空學院外廊 II（Lv.31～55，16 隻），怪物為魔法書與小精靈。
  - `world.gd`、`main.gd`：往回走時出現在剛才的傳送門旁。
  - 不死法師聖壇沒有怪物；進入提示、目標文字與大地圖都標示 BOSS 尚未登場。
- 驗證結果（Windows 本機、Godot 4.7.2）：
  - 全套 27 支全部通過；`verify_combat_math.gd` 這次為 48.1 ms（標準 50）。
  - `verify_wild_maps.gd` 擴充為四張圖，328/328；切換場景單獨執行時 79～90 ms。
  - 以正式渲染器截圖目視三張圖的入口、出口、怪物區、前景遮擋與全景，截圖在 `tools/evidence/wild001/`。
- 回歸與存檔：存檔格式未改。
- 尚未驗證／風險：
  - 未實際試玩。浮空學院外廊 II 的出口靠近兩個怪物區，從聖壇返回時可能立刻被多隻遠程怪攻擊。
  - 魔法書與小精靈只有單張圖（`A-043`）。

## 紀錄 LOG-036｜2026-12-13｜翡翠森境三張地圖、走動動畫與巨熊領地（`WILD-003A`、`DEC-331`）

- 任務 ID：`WILD-003A`（新增 → `REVIEW`）。`PR-19` 還有 11 張圖未接入。
- 實作摘要：
  - 匯入三張圖並接上雙向傳送；入口在古木庇護所右側空地。
  - `enemies_config.json`：翡翠草原 I（Lv.10～35，12 隻）、暗蝕古林 II（Lv.36～65，16 隻）、狂暴巨熊秘境（巨熊 Lv.66～85）。
  - `import_wild_monsters.py`：可用走動圖集新增或取代走動動畫，採用素材庫的 10 幀版；其餘 11 種怪物重產後圖檔不變。
  - `wild_enemy.gd`、`wild_boss.gd`：走動依各自的播放速度；有走動圖的怪物不再跳動搖擺。
  - `wild_spawner.gd`、`main.gd`：BOSS 領地的生成與重生；提示與目標文字會標示 BOSS。
- 驗證結果（Windows 本機、Godot 4.7.2）：
  - 全套 27 支全部通過；`verify_wild_maps.gd` 583/583、`verify_wild_monsters.gd` 68/68。
  - 第一次全套有 4 項計時超標。原因是 CPU 時脈降到約 65%，新舊版本同樣變慢；時脈恢復後兩版速度相同，重跑全套通過。
  - 以正式渲染器截圖目視三張圖與巨熊，截圖在 `tools/evidence/wild001/`。
- 回歸與存檔：存檔格式未改；BOSS 重生時間不存檔。
- 尚未驗證／風險：
  - 未實際試玩，巨熊的難度與獎勵未調整。
  - 梅花鹿與小熊仍沒有攻擊、受擊、死亡動畫。

## 紀錄 LOG-037｜2026-12-13｜讓專案可交給 Orca 多副本並行開發（`TOOL-003`、`DEC-332`）

- 任務 ID：`TOOL-003`（新增 → `REVIEW`），負責人要求。
- 實作摘要：
  - `orca.yaml`、`.worktreeinclude`：Orca 建立新副本時複製 Godot 匯入快取，等初始設定完成才啟動 AI。
  - `tools/worktree_setup.py`：尋找 Godot、匯入專案，並檢查素材庫與日誌鏡像。
  - `tools/run_all_checks.ps1`：全機同一時間只跑一組測試，其他執行會排隊；新增 `-Only`。
  - `tools/sync_devlog_mirror.py`、`tools/devlog_mirror.json`：日誌鏡像改用固定設定；鏡像有手動修改的檔案不覆寫。
  - `AGENTS.md` §7、`CLAUDE.md`：多個 AI 同時工作的規則；工作區上層 `AGENTS.md`（不在版本控制內）也註明副本視同主專案。
  - `.gitattributes`：`.import`／`.uid`、`orca.yaml`、`.worktreeinclude` 固定 LF；主目錄約 3,900 個假修改已清除。補上漏掉的 `verify_loot_and_auto.gd.uid`。
- 驗證結果（Windows 本機）：
  - 全新副本模擬 Orca 流程：複製快取後初始設定成功，匯入 297 秒；未複製快取需 474 秒。兩次都沒有錯誤，副本也沒有多出任何修改。
  - 在副本中執行 `verify_asset_integration`、`verify_scene_art`、`verify_wild_maps`、`verify_armed_sets`，全部通過。
  - 同時啟動兩組測試時，第二組會等待第一組結束才執行；名稱錯誤時回傳 1。
  - `sync_devlog_mirror.py`：以暫存資料夾測試新增與保護手改檔案，正常；找不到鏡像時跳過並回傳 0。
- 回歸與存檔：遊戲程式與存檔未改。
- 尚未驗證／風險：
  - 未在 Orca 介面中實際建立副本；Orca 對 `.cmd` 的執行方式依官方文件模擬。
  - Orca 第一次執行專案的初始設定時，可能要求使用者核准。

## 紀錄 LOG-038｜2026-12-13｜劍士三招改為揮到時命中，橫掃改 135 度（`SK-WAR-HIT-01`、`DEC-333`）

- 任務 ID：`SK-WAR-HIT-01`（新增 → `REVIEW`），負責人核准 135 度與三招命中時機。
- 修改前狀況：三招按下當下就結算；橫掃提示為 180 度且上移 10 px，緊貼背後 6 px 內的敵人也會中。
- 實作摘要：
  - `skill_executor.gd`：新增延遲命中流程，三招共用。成功施放即起算冷卻，命中時刻以當下位置結算一次；死亡、切場、開介面會取消並清掉提示與特效。
  - `skill_effect.gd`：新增 `strike` 地面提示，命中前跟著角色，命中時在結算位置閃亮。
  - `skill_vfx.gd`／`skill_vfx.json`：特效亮峰對齊命中時刻；橫掃特效裁成與判定相同的扇形；震地的地裂不會提早出現。
  - `player.gd`：揮劍圖依命中時刻安排影格；命中前不受跳躍、普攻、換欄位影響。
  - 時間與角度都在 `skills_config.json` 的 `mechanics`。
- 審查後補修：
  - 傷害用按下當下的攻擊數值計算；命中前換快捷欄武器、藥水或空格都不影響。角色外觀等收招後才換。
  - 橫掃命中姿勢由 2 格延長為 5 格（約 0.08 秒），時間取自收招，總長不變。
  - 橫掃特效命中前維持淡色，命中那一格才全亮；震地範圍圈加深色外框，大小不變。
  - 躍擊途中不能施放震地，不消耗冷卻；落地後即可施放。
- 驗證結果（Windows 本機、Godot 4.7.2）：
  - 新增 `verify_warrior_strikes.gd`，以每秒 60 步逐步推進；211/211（含 LOG-039）。故意改錯角度、貼身規則、定身或秒數時都會失敗。
  - `verify_engine_skills.gd` 208/208：其中依「按下即命中」寫的舊檢查改為等命中時刻後再查。
  - 全套 29 支全部通過。
  - 先前 6 支失敗是電腦降速造成：5 支只是計時超標；verify_bots 是切換場景超過測試等待的 3.5 秒，沒等切完就往下檢查。正常速度下切場約 1.3 秒，改動前後相同。`verify_bots.gd` 改為等到真的切完，60 秒仍未完成就回報「切場逾時」並停止。
  - 截圖 `tools/evidence/warrior_strikes/skills_right.webp`、`skills_upright.webp`（由上而下為旋風斬、橫掃、震地；各欄為 0.04、0.07、0.10、0.14、0.20、0.26、0.32、0.42 秒）。
- 回歸與存檔：存檔格式未改。AI 隊友不使用技能引擎，不受影響；自動戰鬥施放三招都會命中。
- 尚未驗證／風險：
  - 未由真人試玩手感。
  - 已知限制：同一物理步內開啟又關閉介面，不會取消未結算的傷害；機率很低，未處理。
  - 受擊閃光在 144 Hz 螢幕上比數字晚約 3 格，由後續的 COMBAT-HIT-01 修正。
  - 遊戲每秒結算 60 次，實際命中比設定值晚最多 0.017 秒；震地後接技能也可能晚一步（0.317 秒）。

## 紀錄 LOG-039｜2026-12-13｜劍士橫掃八方向動作匯入（`WP-008`）

- 任務 ID：`WP-008`（新增 → `REVIEW`），圖由負責人核准。
- 實作摘要：
  - `import_armed_sets.py` 新增 `--clip`，把單一技能的動作匯入到獨立資料夾；本次男女各 8 向 × 6 格，共 96 格。
  - 動作名稱寫在 `skills_config.json` 的 `body_clip`，只有橫掃設定；圖的位置在 `weapon_hold_styles.json` 的 `skill_frames`。缺圖時退回揮劍動作。
  - 第 3 格與傷害在同一步出現。
- 驗證結果：
  - `verify_warrior_strikes.gd` 涵蓋：男女 8 向各 6 格與逐格時間、靴底與揮劍圖同高（差 2 px 內）、第 3 格對齊命中、移動中施放、播完回到待機或走路、其他招式與普攻不使用、缺圖退回。
  - 截圖 `sweep_hit_8dir.png`（上排男、下排女）與原速動態圖 `sweep_realtime.gif`；命中姿勢停留 `sweep_hit_hold.webp`；補修前後對照 `review_before_after.webp`（由上而下：橫掃前、後，震地前、後），位於 `tools/evidence/warrior_strikes/`。
- 尚未驗證／風險：未由真人目視；圖本身待修的細節列在 `ART-WP008-02`。

## 紀錄 LOG-040｜2026-12-13｜近戰普攻改為碰到才命中，加強受擊回饋（`COMBAT-HIT-01`、`DEC-334`）

- 任務 ID：`COMBAT-HIT-01`（新增 → `REVIEW`），依賴 `SK-WAR-HIT-01`（PR #23）。
- 修改前狀況：普攻按下當下就扣血，武器還沒揮到；連續攻擊時有些揮擊根本沒播到接觸影格。受擊只有紅色閃爍，數字會重疊。
- 實作摘要：
  - `scripts/combat/delayed_hit.gd`：「起手後到時間才結算一次」的共用流程，劍士三招、玩家普攻與 AI 隊友普攻都用它。
  - `player.gd`、`bot_adventurer.gd`：起手鎖定方向，接觸時以當下位置找目標；刀光、音效、擊退移到命中時刻。揮劍圖依命中時刻安排影格。
  - 傷害用起手當下的攻擊數值計算；命中前換快捷欄武器、藥水或空格都不影響，外觀等揮完才換。
  - `scripts/combat/hit_feedback.gd`、`hit_numbers.gd`、`hit_spark.gd`：數字、閃白、火花。每隻怪物各有一疊數字，放在名牌上方；經驗與掉落文字會避開數字。
  - 三種怪物腳本移除原本的紅色閃爍。暴擊文字由 `CRIT! 192` 改為 `192!`。
- 驗證結果（Windows 本機、Godot 4.7.2）：
  - 全套 30 支全部通過。
  - 新增 `verify_basic_attacks.gd`，199/199。
  - 一次命中 12 隻怪物：第一次 7.8 毫秒，之後 3.3～3.9 毫秒；平均每格時間沒有變長。
  - 截圖在 `tools/evidence/hit_feedback/`，`before_*` 為修改前。
- 審查後修正（2026-12-13）：
  - 連續受擊時數字越疊越高：改成只有新的一行跳過第一格，其他行照常計時；每隻怪物最多 5 行。建議值 8 行約 290 px，超出主角到畫面上緣的 225 px，所以調低。
  - 經驗與掉落文字避讓數字：每格共用一份數字清單，並先排除左右碰不到的怪物。20 隻怪、每秒各 10 下、同時約 36 個文字時，每格由約 14 毫秒降為約 2.2 毫秒（PR #23 約 0.9 毫秒）。
  - 「隊友倒下會取消攻擊」改為等隊友復活後再檢查沒有補打；拿掉取消時測試會失敗。
- 回歸與存檔：存檔格式未改。攻擊間隔、傷害、範圍未改。
- 尚未驗證／風險：
  - 未由真人試玩手感。
  - 同一物理步內開啟又關閉介面，不會取消未結算的一下；機率很低，未處理。

## 紀錄 LOG-041｜2026-12-13｜劍士 Q、W 對調，旋風斬改為按住持續旋轉（`SK-WAR-SPIN-01`、`DEC-335`）

- 任務 ID：`SK-WAR-SPIN-01`（新增 → `REVIEW`），依賴 `COMBAT-HIT-01`（PR #24）。
- 修改前狀況：旋風斬在 `Q`，按一下打一圈、冷卻 4 秒；橫掃在 `W`。
- 實作摘要：
  - 技能 ID 不變，只改 `jobs_config.json` 與 `skills_config.json` 的槽位與轉數；技能列、圖示、教官預覽與存檔都跟著設定走。
  - 沿用槍騎兵 `R` 的按住／放開／冷卻流程（`on_release`），新增 `hold_spin` 一種行為。每圈、方向、命中、身體圖、火焰圖都由同一個時鐘算出，60 與 144 步結果相同。
  - 傷害跟著劍的角度落下；第 2 圈起擊退由 320 降為 40。16 隻怪物轉 10 秒，第 2 圈起留在圈內的比例：320 為 27.7%，120 為 99.0%，40 為 99.6% 以上。
  - 火焰特效分前後兩層，一次只顯示一張；放開後播 80 毫秒收尾。
  - `sanitize_job_state`：一轉角色舊存檔裡的旋風斬改為橫掃。
- 驗證結果（Windows 本機、Godot 4.7.2）：
  - 全套 31 支全部通過。
  - 新增 `verify_warrior_whirlwind.gd`：點放、按 2 秒、按滿 10 秒、冷卻起點、各種中斷、移動、換快捷欄、舊存檔、自動戰鬥、男女 8 方向的圖；60 與 144 步各跑一次。
  - 16 隻怪物按滿 10 秒：每格中位數 7.0 毫秒（站著不動 7.2），最慢 16.8 毫秒，沒有掉格。畫面上最多 47 個數字，集中在怪物上方。
  - 截圖與動圖在 `tools/evidence/warrior_whirlwind/`。
- 回歸與存檔：存檔格式未改，舊檔可直接讀取。橫掃的倍率、角度、時間、冷卻未改。
- 尚未驗證／風險：
  - 手感與畫面待負責人親自驗收。
  - 用滑鼠點技能列上的 `W` 只會轉一圈，按住滑鼠不會持續旋轉（與槍騎兵 `R` 相同）。
  - 躍擊飛行中不能開始旋風斬。

## 紀錄 LOG-042｜2026-12-13｜震地改為蓄力 1 秒砸地（`SK-WAR-QUAKE-01`、`DEC-336`）

- 任務 ID：`SK-WAR-QUAKE-01`（新增 → `REVIEW`），依賴 `SK-WAR-SPIN-01`。
- 修改前狀況：震地按下 0.24 秒就命中，用一般揮劍動作，命中前顯示帶深色外框的範圍圈。
- 實作摘要：
  - 沿用 `DEC-333` 的延遲命中流程，只改設定值；新增 `root_until_unlock`（定身到可以接動作為止）與 `quiet_windup`（命中前不畫範圍圈），移除只有震地用過的外框設定。
  - 特效分前後兩層，跟著同一個命中時鐘播放。蓄力時火花跟著每一格的拳頭；命中後地裂固定在第 05 格的接地點。
  - 八個方向的接地點都在腳底同一高度附近（最多差 1.5 px），所以前後層的順序八個方向相同；實機截圖確認沒有遮錯。
  - 起身階段（1.24～1.46 秒）若開始走路，直接接走路動作，不會蹲著滑行。
  - 自動戰鬥以 `auto_range_px` 72 限制使用距離。
  - 新增 `tools/play_warrior.cmd`：雙擊即可試玩，使用獨立存檔。
- 驗證結果（Windows 本機、Godot 4.7.2）：
  - 2026-12-14 併入 master 後重跑全套：31 支中 29 支通過，另外 2 支只有計時項目超標，其餘檢查都通過。單獨重跑仍超標。
    - 當時電腦重開機後使用「Silent」電源模式。同一台電腦與 master（389a4d4）交替各跑 3 次，master 也超標，本分支沒有比較慢。
    - `verify_core_config` 設定載入（上限 5 毫秒）：master 12.4～15.5，本分支 10.1～10.8。
    - `verify_equipment_7slots` 生成一萬件裝備（上限 120 毫秒）：master 290～327，本分支 259～300。
  - 男女 8 方向逐步比對：命中前沒有地裂與傷害；1.00 秒那一步身體、地裂、傷害同時出現；地裂位置等於拳頭接地點且不再移動。
  - 測試時發現命中後到 1.24 秒之間仍可跳躍，已一併擋下。
  - 截圖與動圖在 `tools/evidence/warrior_whirlwind/quake_*`。
- 回歸與存檔：存檔格式未改。倍率、半徑、冷卻未改。
- 尚未驗證／風險：
  - 手感與畫面待負責人親自驗收。
  - 命中後的範圍閃光保留，與其他招式相同；只移除命中前的圈。
- 併入 master（389a4d4）後，依 PR #24 審查補兩項測試（`verify_basic_attacks.gd`）：
  - 經驗與掉落文字改為在每格更新完後比對，測的是遊戲實際走的共用清單；關掉每格避讓時會失敗。
  - 隊友傳送歸隊時取消未結算的攻擊；拿掉取消時會失敗。
- 2026-12-14 依 PR #25 審查修正（含 LOG-041 的旋風斬）：
  - 自動戰鬥關閉「施放技能」時放開按住標記，旋風斬不再轉滿 10 秒。
  - 自動戰鬥設定升為版本 2；舊版劍士存檔的 `Q`、`W` 勾選跟著技能對調一次。
  - 自動戰鬥只在圈內有 3 隻以上小怪時持續旋轉（`auto_hold_min_targets`），`E`、`R`、`Q` 可用時放開；BOSS 或目標不到 3 隻只轉一圈。手動操作不變。
  - 依負責人指示只跑 `verify_warrior_whirlwind.gd`；全套與 BOSS 傷害沒有重測。

## 紀錄 LOG-043｜2026-12-14｜幽影林地、蒼風草原、齒輪荒原九張地圖接入遊戲（`WILD-004A`～`WILD-006A`、`DEC-337`）

- 任務 ID：`WILD-004A`、`WILD-005A`、`WILD-006A`（新增 → `REVIEW`），負責人要求一次匯入，每區一個提交。`PR-19` 還有赤岩高原 2 張圖未接入。
- 實作摘要：
  - 九張圖以 `import_wild_maps.py` 匯入，格網、連通、怪物區與前景檢查全部通過。
  - `world_registry.gd`：新增九列地圖與三個村莊傳送門。
  - `enemies_config.json`：三區的野外 I 各 12 隻、野外 II 各 16 隻；妖刀幽谷一隻 BOSS，120 秒重生；山賊頭目營寨與機樞反應廣場是空場，標示「尚未登場」。
  - `import_wild_monsters.py`、`wild_enemy.gd`、`wild_boss.gd`：機器人與黑衣人換上核准的五組動作，每格時間照交付說明；走路依實際移動速度播放，閒晃或體型較大的怪也不會滑步。其他 12 種怪物重新匯入後圖檔不變。
  - 黑衣人採用第二版（`素材盤點/蒙面黑衣人動畫小樣_2026-12-13_v2`），高度由 54 改為 58 px，步幅才會符合 108 px/s。
- 驗證結果（Windows 本機、Godot 4.7.2）：
  - 全套 30 支跑過兩輪：第一輪 26 支通過，4 支只超過計時標準；第二輪另有 `verify_wild_maps.gd` 1 項誤判，已修正測試。同一台電腦跑舊版 master 也一樣慢，原因是電腦降速。黑衣人動畫加入後沒有再跑全套，依負責人指示改由負責人試玩。
  - `verify_wild_maps.gd` 第一輪 1487/1487；之後加上怪物清單比對，分區重跑時蒼風草原 272/272，其他區未再重跑完整版：新增整條路線實際走到 BOSS 場地並走回村莊、出生點與傳送門不在牆內、怪物不生在碰撞裡、BOSS 與入口的距離。
  - `verify_wild_monsters.gd` 96/96（含黑衣人動畫）：新增五組動作、每格時間，以及命中與攻擊第三格同一時刻。
  - 九張圖各有一張全景實機截圖 `tools/evidence/wild001/<場景 ID>_overview.webp`，另有傳送門、怪物區與 BOSS 截圖；黑衣人五組動作見 `wild_azure_1_assassin.webp`。
- 與匯入前檢查清單不同的地方：
  - 妖刀幽谷的 BOSS 站在中央往北 3 格，不在 (0,0)；原因見 DEC-337。
  - 其餘座標、等級、怪物與數量都相同。
- 回歸與存檔：存檔格式未改；戰士技能、普攻與既有地圖未改。
- 尚未驗證／風險：
  - 未由真人試玩；怪物密度、難度與獎勵未調整。
  - 鋼鐵廢廠 II 的出口靠近兩個怪物區，從廣場返回時可能很快被機器人射擊。
  - 機器人的子彈從身體中央射出，畫面上的砲口亮光在身體前方約 26 px、高約 18 px，兩者沒有對齊。

## 紀錄 LOG-044｜2026-12-14｜忍者四招改為揮到才命中（`SK-NIN-HIT-01`、`DEC-338`）

- 任務 ID：`SK-NIN-HIT-01`（新增 → `REVIEW`）。
- 修改前狀況：`Q` 兩段、`R` 的傷害都在按下那一刻結算，之後才播動作；`E` 按下即出手；分身圖與追擊不同步。
- 實作摘要：
  - 四招的時間、身體格與距離放在 `skills_config.json`，沿用 `DelayedHit` 計時。傷害用按下當時的數值。
  - 分身追擊在每一段命中當下判斷，延遲後的 `Q` 不會漏掉；改由技能執行器計時，因此中斷時能一起清掉。
  - 分身的攻擊動作晚 0.10 秒；追擊的數字右移 12 px，火花較小、紫色。
  - `Q` 的刀光分成兩段，第二弧在第二刺才出現。`R` 在原地留下殘影，命中時才亮刀光。
  - 其他職業共用的單體與連鎖技能沒有改。
  - 新增 `tools/play_ninja.cmd`：100 級四轉忍者、獨立存檔；`F6` 叫怪、`F7` 換男女、`F8` 切換不死。
- 驗證結果（Windows 本機、Godot 4.7.2）：`verify_ninja_skills.gd` 26 項通過；專案與試玩啟動檔能載入，沒有腳本錯誤。
- 回歸與存檔：存檔格式未改。`verify_engine_skills.gd` 的忍者檢查配合延遲命中加了等待時間，但沒有執行。
- 尚未驗證／風險：
  - 依負責人指示，沒有跑全套測試、截圖、錄影或比對 30／60 FPS；畫面與手感由負責人試玩。
  - 專案目前沒有音效，規格中的命中音與風聲沒有做。
  - 待負責人試玩確認：分身到期後最後一次追擊照樣打完；閃現落地後離敵人太遠就不命中。

## 紀錄 LOG-045｜2026-12-14｜不死的骷髏魔法師進駐不死法師聖壇（`WILD-002B`、`DEC-339`）

- 任務 ID：`WILD-002B`（新增 → `REVIEW`），依賴 `WILD-002A`、`WILD-006A`。
- 修改前狀況：聖壇是空場；怪物子彈從身體中央畫出，和砲口沒有對齊。
- 實作摘要：
  - `skeleton_mage.gd` 沿用 `wild_boss.gd` 的蓄力、收招與取消流程，三招共用同一個狀態，同一時間只出一招。
  - 魔力束的範圍圖與命中用同一條線，遇牆截止；光束由水晶畫出後接回該線。
  - 小骷髏繼承 BOSS 50% 血量、攻擊、防禦；自爆與補召由 BOSS 的同一個計時觸發。
  - BOSS 死亡或換地圖時，小骷髏、子彈、光束與地面標記一併清除。
  - 出手位置由 `import_wild_monsters.py` 從原圖座標換算，寫進 `enemy_clips.json` 的 `muzzle`，依面向翻轉、依大小縮放。BOSS、學徒小骷髏與機器人使用。
  - 學徒小骷髏使用素材庫的單張專用圖 `monster_星輝群峰_學徒小骷髏.png`，走動與攻擊由程式晃動代替。
- 驗證結果（Windows 本機、Godot 4.7.2）：`verify_skeleton_mage.gd` 20/20，涵蓋三招倍率、召喚上限、自爆、死亡與離場清場；專案能載入，沒有腳本錯誤。
- 回歸與存檔：存檔格式未改。`verify_wild_monsters.gd` 的 BOSS 數量改為 4，但沒有執行。
- 尚未驗證／風險：
  - 依負責人指示，沒有跑全套、截圖或開啟試玩檔；畫面、手感與難度由負責人試玩。
  - 受擊圖已匯入，但沿用現有 BOSS 規則，被打時只閃白，目前不會播放。
  - 沒有測 15 隻小骷髏同場的效能。

## 紀錄 LOG-046｜2026-12-14｜忍者手里劍投擲八方向專用動作匯入與接線（`WP-009`、`DEC-340`）

- 任務 ID：`WP-009`（新增 → `REVIEW`，對應項目 36），依賴 `SK-NIN-HIT-01`、`WP-004`。
- 修改前狀況：`SK-NIN-03`（`E` 連鎖手里劍）沿用短劍攻擊格 `attack_<dir>`，第 3、4 格沒有投擲姿勢，第 5 格仍帶出短劍前刺收尾。
- 實作摘要：
  - 以 `tools/import_armed_sets.py`（`--clip shuriken --durations shuriken=3,2.5,2.5,6,5,5`）自 `素材盤點/忍者手里劍投擲_2026-12-14` 匯入男女 8 方向 × 6 格（共 96 張 640×576 透明 PNG 縮為 110×99），輸出至 `assets/characters/v2/ninja/{male,female}_dagger_shuriken/`，不改動既有待機／走路／跳躍／攻擊／死亡圖。
  - `data/config/weapon_hold_styles.json`：於 `armed_sets.ninja` 註冊 `skill_frames` 合併 `shuriken_<dir>` 動畫。
  - `data/config/skills_config.json`：`SK-NIN-03` 新增 `"body_clip": "shuriken"`，保留既有的 `hit_times_sec: [0.08]`、`recover_sec: 0.24` 與 `body_frames`（第 4 格於 0.08 秒離手、每格 30/25/25/60/50/50 ms）。
  - `scripts/skills/skill_executor.gd` 與 `scripts/player.gd`：`play_skill_frames` 支援選用 `body_clip`（缺圖時退回 `attack_<dir>`），`_update_shadow_clone` 一併識別 `shuriken_` 維持 W 分身 0.10 秒延後效果，`_end_skill_swing` 清理 `_skill_swing_clip`／`_skill_swing_keys` 且保留 `play_skill_swing` 設定的 `_skill_swing_clip_hold` 不影響劍士橫掃。
  - 新增試玩啟動檔 `tools/play_ninja_shuriken.cmd`（啟動前先檢查男女手里劍 `.ctex` 快取，缺少時先執行 headless `--import`，再呼叫 `play_ninja.cmd`，使用獨立存檔 `playtest_ninja`；未實際雙擊開啟）。
- 驗證結果（Windows 本機、Godot 4.7.2）：
  - `tools/run_all_checks.ps1 -Only verify_ninja_shuriken_art`：**19 checks, 0 failures**（exit=0），涵蓋男女 8 方向 96 張圖檔與 110×99 尺寸、影格時間 30/25/25/60/50/50 ms、第 5 格與第 2 格像素一致、僅第 3／4 格為新圖、8 方向 `E` 於第 4 格 0.08 秒離手、`Q`/`R` 不誤用、W 分身延後動作、缺圖退回機制。
  - `tools/run_all_checks.ps1 -Only verify_warrior_strikes`：**181 checks, 0 failures**（exit=0），確認劍士橫掃 0.09 秒命中格停留與 `body_clip` 清單皆通過。
  - `Godot_v4.7.2-stable_win64_console.exe --headless --path main_project --quit`：Exit 0，無腳本解析或載入錯誤。
- 回歸與存檔：存檔格式未改；其他職業與無關技能未改；`tools/verify_warrior_strikes.gd` 已通過。
- 尚未驗證／風險：
  - 依負責人指示，未開遊戲試玩、未截圖、未跑全套舊測試，亦未實際雙擊開啟 `tools/play_ninja_shuriken.cmd`。
  - 實際畫面節奏、男女八方向投擲姿勢觀感、移動中施放與裝備非匕首武器時的退回表現留待負責人實機試玩確認。

## 紀錄 LOG-047｜2026-12-15｜劍士 270° 火焰橫掃（`SK-WAR-FLAME-01`、`DEC-341`，取代已關閉 PR #30，項目 19）

- 任務 ID：`SK-WAR-FLAME-01`（新增 → `REVIEW`，對應項目 19），依賴 `SK-WAR-SPIN-01`、`WP-008`。
- 修改前狀況：`SK-WAR-02`（`Q` 橫掃）為前方 135°、半徑 125 px、120 ms 命中／300 ms 收招、八方向舊動作圖，且舊火焰特效具 `start=1`、`hits=[4]`、`squash=0.76`、`speed=1.5` 覆寫與左向 Y 鏡射。
- 實作摘要：
  - `data/config/skills_config.json`、`scripts/skills/skill_executor.gd`：`SK-WAR-02`（保留 `Q` 一轉，不動 `W` 旋風斬）更新為 `arc_degrees=270`、`radius_px=145`、移除 `hits_behind=false`；時間表調整為 `hit_sec=0.17`、`recover_sec=action_unlock_sec=0.42`、`body_clip="sweep"`、`body_clip_4dir=true`、`body_clip_hit_frame=2`、`body_clip_hit_hold_sec=0.09`；角色與火焰特效共用同一 `DelayedHit` 時鐘（F1 0–90、F2 90–170、F3 170–260 命中 1 次、F4 260–320、F5 320–380、F6 380–420 ms，420 ms 全清解鎖），死亡／切圖／開戰鬥阻擋介面時清待命中與殘效、已命中不回溯、不退 CD。
  - `tools/import_armed_sets.py`、`assets/characters/v2/warrior/{male,female}_sword_sweep/`、`scripts/player.gd`：自 `素材盤點/劍士火焰橫掃_男女四向全套_2026-12-15` 匯入男女東／西／南／北 48 張 `640×576` 原畫至 `110×99`（格長權重 `9, 8, 9, 6, 6, 4`），移除舊斜向 sweep 圖檔與 `.import`；新增 `Player.vec_to_dir4`／`dir8_to_dir4` 依連續向量 `(x, y)` 鎖定最近正向（45° 平手歸水平、零向量沿用當前面向八向對照表），不量化火焰與傷害角度 `θ`，全域移動與其他動作維持原本八向，420 ms 前禁普攻／技能／跳躍／換欄取消，且不額外觸發普攻弧光；`import_armed_sets.py` 補上 `--dirs` 無 `--clip` 或與 `--whirl`/`--slam` 併用即報錯防呆。
  - `tools/import_skill_vfx.py`、`assets/vfx/skills/sk_war_02_once.png`、`data/config/skill_vfx_clips.json`、`data/config/skill_vfx.json`、`scripts/skills/skill_vfx.gd`：新增原生 1:1 `--clip` 打包模式，由 6 張 `320×320` 火焰原畫產出 `sk_war_02_once.png`（`cell=[248,290]`、`origin=[57,15]`、`starts_ms=[0,90,170,260,320,380,420]`），`_build_schedule` 遇到完整 `starts_ms` 直接保留不被 `fit`/`hits` 重算；`skill_vfx.json` 改為 `anchor=[160,160]`、`ref=145`、`directional=true`、`no_flip_y=true`（僅 `SK-WAR-02.once` 禁用 `dir.x < 0` 局部 Y 鏡射，其他技能不變），並使用 270° 凹扇形裁切確保背後 90° 缺口不被填滿。
  - `tools/play_warrior_sweep.cmd`：新增 Lv.100 四轉劍士獨立存檔（`playtest_warrior`）試玩啟動檔，啟動前清 sweep 與 `sk_war_02_once` 舊快取並跑 headless `--import`（未實際開啟）。
- 驗證結果（Windows 本機、Godot 4.7.2）：
  - `tools/run_all_checks.ps1 -Only verify_warrior_flame_sweep`：**60 checks, 0 failures**（exit=0），驗證四向 48 格尺寸與權重、八向表與 `44°/45°/46°` 分界、未量化 `θ` 與無鏡射變換、270° 凹扇形裁切、`169/170/259/260/419/420 ms` 格界與單步跨界、`starts_ms` 不被重算、`±135°/±136°/180°` 與 `157/158 px`、`2.0x` 倍率與 `5s` CD、移動後結算固定火焰、命中前後中斷與停用特效一致性。
  - `Godot_v4.7.2-stable_win64_console.exe --headless --path main_project --quit`：Exit 0，專案載入無腳本解析或載入錯誤。
- 回歸與存檔：存檔格式未改；`SK-WAR-01`（`W` 旋風斬）與其他職業／技能未改。
- 尚未驗證／風險：
  - 依負責人指示，未開遊戲試玩、未截圖、未跑全套舊測試，亦未雙擊開啟 `tools/play_warrior_sweep.cmd`。
  - 既有舊測試 `tools/verify_warrior_strikes.gd` 與 `tools/verify_engine_skills.gd`（第 344 行 `await _wait(0.15)`）仍為舊 135°／120 ms／八向假設，依指令未執行亦未改動，待下次全套回歸時同步更新。
  - 實機畫面節奏、男女四向橫掃姿勢與 270° 火焰順時針視覺觀感留待負責人雙擊 `tools/play_warrior_sweep.cmd` 親自驗收。

## 紀錄 LOG-048｜2026-12-15～16｜全地圖鏡頭縮放（`2.4 → 2.8`）、傳送點放大／點擊區修正與 NPC 放大至玩家 1.2×（`CAM-PORTAL-01`、`DEC-342`，項目 42）

- 任務 ID：`CAM-PORTAL-01`（新增 → `REVIEW`，對應項目 42），分支 `camera-zoom-and-portal-scale`（PR #34）。
- 修改前狀況：全地圖 `Camera2D.zoom` 統一為 `2.4`（16:9 視窗可視 `25.0 × 14.06` 格），玩家約佔畫面高 13.3%，720p 預設開窗顯得偏遠；村莊與野外主題傳送門僅 `60 × 54–63 px`（與玩家同高），地下城／天空之城返回水晶僅 `41 × 49 px`（比玩家還矮），精靈型傳送門缺乏 `click_area`；站點人形 NPC 實心高度僅 `45–52 px`（比玩家 `60 px` 矮約 15%）。
- 實作摘要（依負責人核准之方案 C ＋ 2026-12-16 補充需求「NPC 比玩家大 1.2 倍」與 PR #34 審查兩項建議）：
  - `scenes/player.tscn`、`scripts/player.gd`、`scripts/combat/hit_numbers.gd`、`scripts/enemies/wild_enemy.gd`、`tools/capture_visual_evidence.gd`：將 `Camera2D.zoom`（場景與動態補建保底，補設 `cam.name = "Camera2D"`）、傷害數字 `DRAW_ZOOM`、怪物名牌 `LABEL_ZOOM` 與截圖工具預設鏡頭統一由 `2.4` 調為 `2.8`；不動 `HUD`、`SkyBackdrop`、玩家 `sprite_scale (0.84)`、AI 同伴（`bot_adventurer.gd`）、怪物與技能特效。
  - `scripts/world.gd`（傳送點與審查補強）：主題傳送門 `scale = 1.30`、`position.y = -28`；水晶傳送門 `sky_crystal = 1.35`、`crystal_purple_lg = 1.45`、`position.y = -20`（脈動維持新基準 `±6%`）；精靈門與星環城底圖傳送門（`_add_hub_tag`）文字牌縮放 `0.60` 水平置中（`x = -60`），並依 `+6%` 脈動峰頂（主題門最高 `-68.0`、水晶門 `-61.5`）上移至 `y = -92`／`-86` 確保零遮蓋；補上 `click_area`（主題門 `Rect2(-60,-96,120,114)`、水晶門 `Rect2(-60,-90,120,112)`）與 `tag_rect`（`find_clickable_npc_at` 同時計入 `tag_rect` 中心距離並取最近命中，解決重疊搶點），碰撞盒維持 `24 × 20`。
  - `scripts/world.gd`（全地圖站點 NPC 放大至玩家 `~1.2×` ≈ `72 px`）：
    - 人形 NPC（`star_guide_npc`、`travel_npc`、5 位教官、`star_ring_stash_keeper`、`star_ring_supply_merchant`）：`scale = 1.45`、`position.y = -32`（實心高 `50–52 → 72.5–75.4 px` = `1.21–1.26×` 玩家）。
    - `instructor_druid`（原實心較矮 `45 px`）：`scale = 1.60`、`position.y = -36`（`45 → 72.0 px` = `1.20×` 玩家）。
    - 地下城／天空之城程式生成 `shop_npc`（原實心 `49 px`）：`scale = 1.47`、`position.y = -25`（`49 → 72.0 px` = `1.20×` 玩家）。
    - 6 村攤位型補給商人 `village_*_merchant`（原實心 `55–68 px`）：`scale = 1.32`、`position.y = -31`（`72.6–89.8 px` = `1.21–1.50×` 玩家，寬 `89.8 px` 不壓鄰近傳送門）。
    - 全部 NPC 頭頂標籤同步上移（故事／傳送 NPC `y=-94`、倉庫 `center.y=-82`、星環城商人 `y=-90`、村莊攤位商人 `y=-100`、地下城／天空城商人 `y=-86`）確保高於頭頂，全部補上 `click_area` 與 `tag_rect`，碰撞盒維持原狀（`24×17`／`24×20`）。
  - `tools/play_camera_portal.cmd`：新增獨立存檔試玩啟動檔（預設進 `village_warrior`，支援 `--scene=...` 覆寫；未實際雙擊開啟）。
  - `tools/verify_camera_portal_scale.gd`、`tools/run_all_checks.ps1`：更新並登記單支短測試。
- 驗證結果（Windows 本機、Godot 4.7.2）：
  - `tools/run_all_checks.ps1 -Only verify_camera_portal_scale`：**476 checks, 0 failures**（exit=0），驗證 `Camera2D.zoom`、`DRAW_ZOOM`/`LABEL_ZOOM`、全地圖 11 場景傳送門縮放／脈動／`+6%` 峰頂標籤淨空／點擊區內外邊界、全地圖所有站點 NPC 實心高度（`72–75.4 px`，攤位 `72.6–89.8 px`）／腳底對齊／標籤高於頭頂／精靈與標籤點擊命中，以及玩家／AI 同伴／怪物／技能未誤改。
  - `Godot_v4.7.2-stable_win64_console.exe --headless --path main_project --quit`：Exit 0，專案載入無腳本解析或載入錯誤。
- 回歸與存檔：存檔格式未改；玩家 `0.84`、AI 同伴、怪物、技能與 HUD 均維持不變。
- 尚未驗證／風險：
  - 依負責人指示，未開遊戲試玩、未截圖、未跑全套舊測試，亦未實際雙擊開啟 `tools/play_camera_portal.cmd`。
  - 實機鏡頭距離感、NPC 與玩家同框視覺比例、村莊緊湊區淨空與傳送門／NPC 點擊手感留待負責人雙擊 `tools/play_camera_portal.cmd` 親自驗收。

## 紀錄 LOG-050｜2026-12-16｜忍者雙重打擊四向專用動作匯入與接線（`WP-010`、`DEC-344`）

- 任務 ID：`WP-010`（新增 → `REVIEW`），依賴 `SK-NIN-HIT-01`、`WP-004`。
- 修改前狀況：`SK-NIN-01`（`Q` 雙重打擊）沿用短劍攻擊格 `attack_<dir>`（`body_frames` 1,2,3,4,2,3,4,5），沒有專用的第二刀姿勢。
- 實作摘要：
  - `tools/import_armed_sets.py`：`--clip` 改為依來源資料夾實際格數匯入（原本寫死 6 格），`--durations` 個數須與格數相同；以 `--clip doublestrike --dirs e,w,n,s --durations doublestrike=3,3,5,4,7,4,2,2` 自 `角色/職業角色/忍者/動作/雙重打擊` 匯入男女 4 向 × 8 格（64 張 640×576 縮 110×99）至 `assets/characters/v2/ninja/{male,female}_dagger_doublestrike/`，未動其他圖與素材庫。
  - `data/config/weapon_hold_styles.json`：`armed_sets.ninja.skill_frames` 加入 doublestrike。
  - `data/config/skills_config.json`：`SK-NIN-01` 加 `body_clip: doublestrike`、`body_clip_4dir: true`、`body_clip_frames`（0/30/60/110/150/220/260/280 ms 對第 1～8 格）；`hit_times_sec [0.06, 0.22]`、`recover_sec 0.3`、傷害與冷卻不變，舊 `body_frames` 留作缺圖退回。
  - `scripts/player.gd`、`scripts/skills/skill_executor.gd`：`play_skill_frames` 支援 `clip_keys` 與 `clip_4dir`（斜向取最近 4 方位）；新增 `Player.skill_clip_facing()`，`_update_shadow_clone` 對 `doublestrike_` 也延後 0.1 秒重播（與分身延後的打擊同步）；`_land_stab` 在顯示四向動作時把 `cut_1`／`cut_2` 紫刃轉向身體出刀方向，放在穿過敵人的出刀線上（落空時同方向 40 px）。
  - `tools/verify_warrior_strikes.gd`：自帶 `body_clip` 的技能清單加入 `SK-NIN-01`。
  - 新增 `tools/verify_ninja_double_strike.gd`（並登記於 `run_all_checks.ps1`）、`tools/capture_ninja_double_strike.gd`、`tools/play_ninja_double_strike.cmd`（獨立存檔 `user://playtest_ninja*.json`，進 `wild_red_rock_1`，F6 召喚怪物、F7 換性別）。
- 驗證結果（Windows 本機、Godot 4.7.2）：
  - `verify_ninja_double_strike.gd`：**17 checks, 0 failures**——男女 4 向 × 8 格 110×99、每格毫秒與總長 300 ms、沿用格與短劍揮砍像素一致且第 5、6 格為新圖、無斜向動畫、12 個瞄準角度（含 30°/60° 等斜向）播最近 4 方位、各格時點正確、60/220 ms 各命中一次、腳底與縮放不變、紫刃在出刀線上、W 分身延後 0.1 秒重播四向動作、缺圖退回。
  - `verify_ninja_skills.gd` 26/26、`verify_ninja_shuriken_art.gd` 19/19、`verify_engine_skills.gd` 210/210、`verify_warrior_strikes.gd` 181/181。
  - `Godot_v4.7.2-stable_win64_console.exe --headless --path . --quit`：Exit 0，無腳本錯誤。
  - 實機截圖（Forward+，`capture_ninja_double_strike.gd`）：男女 × 東南西北＋斜 30°，各取第 3 格與第 6 格，存於 `tools/evidence/ninja_double_strike/`（`sheet.png` 為總表）。
- 回歸與存檔：存檔格式未改；其他三招、其他職業、HUD、數值與冷卻未改。
- 尚未驗證／風險：未跑全套舊測試；未實際雙擊 `tools/play_ninja_double_strike.cmd`（以同一 `play_ninja.gd` 的 `--shot` 模式確認可進場景）；新格的圍巾、腰飾細微差異的連播觀感留待負責人試玩。

## 紀錄 LOG-051｜2026-12-16｜有怪物的地方不放 NPC：天空之城改純城鎮、地下城中央安全區（`SAFE-001`、`DEC-345`）

- 任務 ID：`SAFE-001`（新增 → `REVIEW`），分支 `claude/safe-zone-sky-town`。負責人指示「現在開始有怪物的地方不能有 NPC」，並決定：天空之城改純城鎮、城鎮中央設安全區、地下城中央設安全區、天空史萊姆王搬到地下城深處。
- 修改前狀況：地下城與天空之城中央都有商人與旅行 NPC，同時會出怪。只有天空之城有寫死的 9 格聖域（`is_sky_safe_cell`）；地下城沒有安全區，`verify_input_bindings` 把史萊姆放在地下城商人旁 1 格，PR #34 放大 NPC 後玩家追怪途中會誤開商店視窗。
- 實作摘要：
  - `data/config/world_config.json`：新增 `safe_zones.dungeon.radius_tiles = 9` 與 `dungeon_population`（內圈綠史萊姆 28、外圈 24、同時上限 52、兩隻史萊姆王 `dungeon_king`／`sky_king`、至少相隔 12 格）；`game_config.gd` 補驗證與內建預設。
  - `scripts/world.gd`：`is_sky_safe_cell` 改為通用 `is_safe_cell`，半徑於 `load_scene` 時由設定檔讀入（`get_safe_zone_radius`）。`slime.gd`、`slime_king.gd`、`wild_enemy.gd`、`wild_boss.gd`、`bot_adventurer.gd` 的既有聖域邏輯（不進入、不鎖定區內目標、召喚小怪避開）改用新函式，因此地下城一併適用。
  - `scripts/world_registry.gd`：天空之城 `has_enemies`、`has_boss` 改為 `false`（保留 AI 冒險者，可組隊、不打怪）。
  - `scripts/main.gd`：地下城生怪與補怪改讀 `dungeon_population` 並排除安全區；BOSS 生成改為依設定逐一放置兩隻史萊姆王於深處並保持距離；城鎮不派冒險者打怪；移除天空之城專用的生怪分支。
- 測試修正（場景假設改變）：
  - 新增 `tools/verify_safe_zones.gd`（已加入 `run_all_checks.ps1`）：設定讀取、天空之城無怪無 BOSS且保留兩位 NPC、地下城生怪與補怪都在區外、兩王都在地下城深處且相隔足夠、史萊姆不走進安全區也不追區內玩家、地下城兩位 NPC 都在區內。
  - `verify_input_bindings`：左鍵點敵測試改在安全區外的空地進行（同時修好 PR #34 後在 master 上失敗的這一項）。
  - `verify_bots`：天空之城改檢查無怪、不派冒險者打怪；地下城中央的冒險者戰鬥機制測試段落暫時關閉安全區（安全區行為由新測試涵蓋）。
  - `verify_base_regression`、`verify_onboarding`、`verify_wild_monsters`：地下城 BOSS 數改為兩隻史萊姆王（加野外 BOSS 為三隻）、怪物上限 52；天空之城改檢查無 BOSS。
- 驗證結果（雲端 Linux，Godot 4.7.2 headless）：
  - `verify_safe_zones` 21/21（連跑 3 次）、`verify_bots` 83/83（連跑 5 次）、`verify_input_bindings` 53/53（連跑 3 次）。
  - 全套 37 支：34 支 0 失敗；3 支有失敗，但在未改動的 master 上同樣失敗，與本批無關——`verify_basic_attacks` 3 項（槍兵出手時間點、忍者影分身跟打次數）、`verify_warrior_whirlwind` 1 項（橫掃數值）、`verify_login_flow` 進世界耗時 636 ms 超過 600 ms 門檻（雲端容器較慢）。`verify_warrior_flame_sweep` 本次通過（先前一輪有 1 項時好時壞）。
- 回歸與存檔：存檔格式未變。舊存檔停在天空之城者照常載入，只是不再出怪；地下城存檔照常載入。
- 尚未驗證／風險：未於 Windows 實機試玩；地下城同時多一隻史萊姆王與約 10 隻史萊姆，難度與密度需試玩確認；安全區半徑 9 格是否剛好蓋住中央聖所需目視確認；未截圖。

## SAFE-001-FIX｜2026-12-16｜PR #36 安全區回歸（REVIEW）

- 安全區驗證在初始化時分開指定兩種測試存檔，逾時記為失敗。地下城野外 BOSS 套用安全區過濾。基準測試同步檢查地下城雙王與天空之城無怪、無 BOSS。
- Windows Godot 4.7.2 headless，tools/run_all_checks.ps1 -Only verify_safe_zones：半徑 59 格案例修正前失敗，修正後 23/23。暫將計時器縮至 0.001 秒驗證 exit 1，已恢復 90 秒。正常及逾時各保留隔離目錄中 6 個模擬檔案。實際帳號存檔及備份 SHA-256 前後相同。
- tools/run_all_checks.ps1 首輪 34/38 通過，含 verify_save_v3 52/52、verify_login_flow 62/62、verify_wild_maps 1520/1520。用 -Only 重跑 4 支，bench_baseline 更新過時預期後通過。
- 對照 978a0fd 與修正後的遊戲程式，兩邊皆重現 verify_warrior_flame_sweep 起手跟隨、verify_basic_attacks 影分身跟打及 verify_warrior_whirlwind 橫掃參數失敗。首輪火焰橫掃失敗點為 170 ms 結算。未修改戰鬥邏輯，尚待另查，未進行圖形介面試玩。

## 紀錄 LOG-052｜2026-12-16｜忍者四招美化版接入（`WP-011`、`DEC-346`）

- 任務 ID：`WP-011`（新增 → `REVIEW`），依賴 `WP-010`。
- 修改前狀況：`Q` 用舊的單張紫刃（`cut_1`／`cut_2`），有四向動作時刃畫在穿過敵人的面向直線上，敵人在斜向時火花不在敵人身上（PR #35 審查建議）；`W` 分身只延遲重播本體動作；`E` 用舊飛行貼圖且投擲八向；`R` 借用短劍攻擊格，以向量圓圈、直線與本體殘影表現。
- 實作摘要：
  - 素材（正式路徑，SHA-256 與盤點稿一致）：動作 `角色/職業角色/忍者/動作/{分身斬,閃現打擊}` 以 `import_armed_sets.py --clip bunshin|blink --dirs e,w,n,s` 匯入 `assets/characters/v2/ninja/{male,female}_dagger_{bunshin,blink}/`（96 張 110×99）；`雙重打擊`、`連鎖手里劍` 動作與專案內既有圖逐格相同，不重新匯入。特效 `技能/戰鬥特效/忍者/<SK-NIN-0N>/美化版_2026-12-16/` 以新工具 `tools/import_ninja_skill_vfx.py` 縮為人物比例（×110/160）打包成 36 張圖集與 `data/config/skill_vfx_ninja_clips.json`。
  - `scripts/skills/skill_vfx.gd`：載入 `skill_vfx_ninja_clips.json`；`play()` 新增 `clip`（每方向一張圖）、`scale_mul`（乘人物縮放）、`offset` 選項，版面可指定 `z`。`skill_effect.gd`：投射物可指定飛行用的特效條目，缺圖退回 `missile`。
  - `scripts/skills/skill_executor.gd`：`Q` 施放時在身上播 `back_<dir>`，每一刀打到時把紫斬層中心移到敵人胸口（PR #35 審查：斜向 45°、72 px 時紫刃中心原本偏離敵人約 51 px），命中（未閃避）才在敵人身上播命中光點，揮空則紫斬留在身上沿面向；無美化圖時退回舊紫刃，且命中時畫在敵人身上。`E` 飛行改 `flight_<dir>`、每次命中彈跳畫命中光點。`R` 在落點播 `back_<dir>` 與 `ghost_<性別>_<dir>`、命中畫光點，取代舊殘影與直線。`W` 施放記下分身動作設定並讓分身以 `bunshin` 現身。
  - `scripts/player.gd`：新增 `begin_shadow_chase()`，本體每次命中（觸發分身追擊時）分身改播 `bunshin_<dir>` 240 ms，影霧與殘影跟著分身；分身傷害在 100 ms 後（第 4 格開始）落下並在敵人身上畫命中光點；`keyed_frame()` 共用逐格時間表。
  - `data/config/skills_config.json`：`SK-NIN-02` 加 `shadow_clip*`；`SK-NIN-03` 加 `body_clip_4dir`；`SK-NIN-04` 加 `body_clip: blink`、`body_clip_4dir`、`body_clip_frames`。`weapon_hold_styles.json` 登記兩組新動作；`skill_vfx.json` 加 `back`／`ghost`／`flight`／`hit` 版面。
  - `tools/import_armed_sets.py`（PR #35 審查漏修）：`--clip` 寫檔前檢查所有性別、所選方向都是無缺號且格數相同的 01..NN，`--dirs` 只換圖時再比對既有 `sprite_frames.tres` 各動畫格數，不一致即報錯停止、不寫任何檔；640×576 檢查也移到寫檔前。新增 `tools/verify_import_armed_sets.py`（暫存資料夾造缺第 4 格與 5 格素材，確認報錯且未寫檔；舊版工具在此測試失敗 3 項）。
  - 退回規則（PR #38 審查）：`SkillExecutor.has_polish()` 在每次施放前，依該次朝向檢查專用動作與所需圖層（`Q` 後景＋命中、`E` 四向飛行＋命中、`R` 後景＋殘影＋命中、`W` 分身動作＋後景＋殘影＋命中）一次，結果沿用到該次的每一刀、每次彈跳與 impact；`W` 的施放與每次追擊各自判斷，舊版追擊不播新命中光點；同一幀一刀打中多名敵人時，第一名決定騰空方向與新舊，其餘沿用同一結果（只騰空一次、每名都有追擊與光點）。新增測試：東、南兩名敵人兩種遍歷順序；退回案例逐案檢查舊特效（`Q` 紫刃、`E` impact、`R` 起點光圈＋直線＋打擊、`W` 弧光）。另：非匕首（無專用動作的動作組）與缺後景、缺殘影、缺命中、缺某一方向時整套退回舊特效，其他方向仍播新版。
  - 新增 `tools/verify_ninja_skills_polish.gd`（登記於 `run_all_checks.ps1`）、`tools/capture_ninja_skills_polish.gd`、`tools/play_ninja_skills_polish.cmd`；`verify_ninja_double_strike`（改驗後景與命中光點位置、分身騰空）、`verify_ninja_shuriken_art`（斜向取最近 4 方位）、`verify_warrior_strikes`（自帶動作的技能加 `SK-NIN-04`）、`verify_skill_vfx`（忍者美化圖集約 11.8 MB 另列 14 MB 預算，其餘職業維持 32 MB）配合更新。
- 驗證結果（Windows 本機、Godot 4.7.2）：
  - `verify_ninja_skills_polish.gd`：**31 checks, 0 failures**——四招逐格時間與總長、命中／離手／追擊時間、男女 4 向圖載入與 110×99、腳底與走路圖差 ≤1 px（分身斬第 2 格騰空除外）、斜向 6 個角度取最近方位、`Q` 8 種位置（含 45°、72 px）兩刀的紫斬中心與命中光點都在敵人胸口、揮空不播命中、`W` 分身騰空格對時與 160 ms 分身傷害、`E` 80 ms 離手與兩次彈跳光點、`R` 80 ms 命中與 120 ms 撐地格、腳底與縮放不動、數值不變。
  - `python tools/verify_import_armed_sets.py`：5/5。
  - `verify_ninja_double_strike` 18/18、`verify_ninja_skills` 26/26、`verify_ninja_shuriken_art` 19/19、`verify_skill_vfx` 18/18、`verify_warrior_strikes` 181/181、`verify_engine_skills` 210/210。
  - `Godot_v4.7.2-stable_win64_console.exe --headless --path . --quit`：Exit 0，無腳本錯誤。
  - 實機截圖（Forward+，`capture_ninja_skills_polish.gd`）：男女 × `Q` 東、`Q` 斜 45°（72 px，紫斬與光點在怪物身上）、`W` 南（分身出手）、`E` 北（離手）、`R` 西（撐地），存於 `tools/evidence/ninja_skills_polish/`（`sheet.png` 為總表）。
- 回歸與存檔：存檔格式未改；技能數值、傷害、冷卻、範圍、其他職業與 HUD 未改。`R` 的 `recover_sec` 仍為 0.26 秒（動作 240 ms 後停在末格 20 ms）。
- 尚未驗證／風險：未跑全套舊測試；未實際雙擊 `tools/play_ninja_skills_polish.cmd`；新姿勢髮型衣飾細微差異的連播觀感、特效疊在怪物上的層次與實機手感留待負責人試玩；非匕首武器的忍者只播舊特效（未截圖）。

## 紀錄 LOG-053｜2026-12-18｜槍騎兵四招美化版接入（`WP-012`、`DEC-347`）

- 任務 ID：`WP-012`（新增 → `REVIEW`），依賴 `WP-011`。
- 修改前狀況：槍騎兵四招只用長槍突刺的攻擊格與舊特效；`Q`、`R` 傷害在按下當下結算，看不到出槍的命中格。
- 實作摘要：
  - 素材（正式路徑，SHA-256 與盤點稿一致）：動作 `角色/職業角色/槍騎兵/動作/{突刺,霸王槍,龍捲風,槍連擊}` 以 `import_armed_sets.py --clip pierce|overlord|tornado|rush --dirs e,w,n,s` 匯入 `assets/characters/v2/lancer/{male,female}_spear_<clip>/`（192 張 110×99）；特效 `技能/戰鬥特效/槍騎兵/<SK-LAN-0N>/美化版_2026-12-16/{後景,殘影,命中}` 以 `tools/import_skill_polish_vfx.py lancer` 打包成 52 張圖集與 `data/config/skill_vfx_lancer_clips.json`。突刺動作與既有長槍突刺逐格相同，仍匯入為獨立 `pierce`，讓非長槍武器能整套退回。
  - 共用：`tools/import_ninja_skill_vfx.py` 改名為 `tools/import_skill_polish_vfx.py <ninja|lancer>`（忍者輸出圖檔不變，只改 JSON 的 `generated_by`）；`SkillVfx` 改讀 `POLISH_CLIPS_PATHS`（忍者、槍騎兵各一檔）；`has_polish()`、`play_body_art()`、`_play_clip_art()` 沿用忍者版，`_play_hit_art()` 改收腳底座標。
  - `scripts/skills/skill_executor.gd`：`Q` 改走 `_begin_combo`，120 ms 貫穿；`W` 集氣時後景與殘影跟著身體，1000 ms 命中時後景移到目標胸口並播命中光點，中斷時連同動作一起停；`E` 100 ms 生成龍捲風，綠色風柱跟著龍捲風循環到最後一擊，每一擊每名敵人各一個命中光點；`R` 每輪開頭播動作、速度線與殘影，60 ms 刺擊，放開即停。新的 `_body_clock` 讓動作在命中後照自己的時鐘播完；`_strike_line()` 讓 `Q`／`R` 對線上每名命中敵人各播一個光點、後景只移到最近一名。
  - `scripts/player.gd`：新增 `stop_skill_swing()`（換場景原本的四行改呼叫它）。
  - `data/config/skills_config.json`：`SK-LAN-01`～`04` 加 `body_clip*`、`hit_times_sec`（Q 0.12、E 0.1、R 0.06）、`recover_sec`（Q 0.12、E 0.1）；`weapon_hold_styles.json` 長槍組登記四組動作；`skill_vfx.json` 四招加 `back`／`ghost`／`hit`。
  - 測試：新增 `tools/verify_lancer_skills_polish.gd`（登記於 `run_all_checks.ps1`）；`verify_skill_vfx` 槍騎兵圖集另列 28 MB 預算（忍者 14 MB、其他 32 MB 不變）；`verify_engine_skills` 的突刺檢查改為等 150 ms 再看；`verify_warrior_strikes` 的專用動作清單加入四招槍騎兵。
  - 新增 `tools/capture_lancer_skills_polish.gd`、`tools/play_lancer.gd`、`tools/play_lancer_skills_polish.cmd`。
- 驗證結果（Windows 本機、Godot 4.7.2）：
  - `verify_lancer_skills_polish.gd`：**104 checks, 0 failures**（審查修正後 110/110）——四招逐格時間與總長、命中時間（Q 120、W 1000、E 600 起每 500 ms 共 20 次、R 60/240/420 ms）、男女 4 向動作載入、110×99、腳底與走路圖差 ≤1 px、斜向映射、Q／W／R 斜向（含 45°、72 px）光點與後景在敵人身上、揮空不播光點、W 集氣中斷、R 放開即停；退回逐案各一個檢查（拿劍、缺後景／殘影／命中／該方向動作、施放後補回圖層仍維持舊版；無關方向缺圖仍是新版，R 需四向）；多目標（Q 兩名敵人、E 東與南兩名，各兩種順序）；龍捲風期間換武器、死亡、換場景不殘留。
  - `verify_engine_skills` 210/210、`verify_skill_vfx` 19/19、`verify_ninja_skills_polish` 31/31、`verify_ninja_skills` 26/26、`verify_ninja_double_strike` 18/18、`verify_loot_and_auto` 68/68、`verify_warrior_strikes` 181/181。
  - `Godot_v4.7.2-stable_win64_console.exe --headless --path . --quit`：無腳本錯誤。
  - 實機截圖（Forward+，`capture_lancer_skills_polish.gd`）：男女 × `Q` 東命中、`Q` 斜 45° 72 px、`Q` 貫穿兩隻、`W` 集氣滿命中、`E` 風柱首擊、`R` 北向刺擊，存於 `tools/evidence/lancer_skills_polish/`（`sheet.png` 為總表）。
- 回歸與存檔：存檔格式、技能數值、傷害、冷卻、範圍、其他職業與 HUD 未改。時點對齊：`Q` 傷害從施放當下改到 120 ms，`E` 龍捲風晚 100 ms 生成（最後一擊在 10.1 秒），`R` 每輪刺擊晚 60 ms（5 秒上限內仍是 28 次；按下不到 60 ms 就放開則不刺）。`Q` 施放後 120 ms、`E` 施放後 100 ms 內不能接別的動作。
- PR #40 審查修正（2026-12-18）：①`E` 玩家死亡時（不必換場景）立即停止自己生成的龍捲風、風柱與舊版循環圖，之後不再追敵、傷害或播光點；換武器仍保留同一柱與原本判斷。②`R` 每輪的身體動作與速度線、殘影都從該輪實際已過的時間起播（含步長溢出的餘數），1/60 秒步長下每一刺都落在第 4 格；放開即停。③`Q` 120 ms 命中改用按下時的攻擊快照。新增測試：死亡後跨過下一個 500 ms 無新傷害與光點（新舊兩版）、60 Hz 連續 6 輪與中途放開、`Q` 攻擊快照；`verify_lancer_skills_polish.gd` 110/110（舊 head 上這 5 項皆失敗）。
- 待負責人決定（未改）：`R` 按不到 60 ms 就放開時一刺都沒有，仍進 6 秒冷卻；`Q`、`E` 新增的 120、100 ms 動作鎖與這段期間可被打斷的時間窗。
- 尚未驗證／風險：未跑全套舊測試；未實際雙擊 `tools/play_lancer_skills_polish.cmd`（`play_lancer.gd` 以 `--shot` 自動截圖啟動過）；新格盔甲與身形和舊格略有差異的連播觀感、冠形金光圖集較大（27 MB 貼圖記憶體）與實機手感待負責人試玩；人物位移與招式動作特性（突進、騰空等）不在本次範圍。

### LOG-053 補充｜2026-12-20｜合併 master（#41～#44）與重測（PR #40）
- 合併 `origin/master` 7da37c4f：衝突只在四份紀錄檔，兩邊都保留，`DEC-347` 排在 346 與 349 之間、`LOG-053` 排在 052 與 055 之間；程式、場景、資料自動合併。對 master 的程式差異仍只有槍騎兵相關（`skill_executor.gd`、`skill_vfx.gd`、`player.gd` 的 `stop_skill_swing()`），沒有帶回點擊互動、寫死 2.8 倍率、舊商人或舊教官圖。
- 鏡頭倍率：槍騎兵特效、殘影與命中光點都是世界座標的貼圖，跟著鏡頭一起縮放；沒有新增螢幕文字或寫死倍率，不需接 `PixelCamera.sharpen_control`／`pixel_zoom_text`。
- 測試：`verify_lancer_skills_polish.gd` 110/110（分 `--part=1` 74 項、`--part=2` 55 項，共用的 19 項兩段都跑）、`verify_engine_skills`、`verify_skill_vfx`、`verify_warrior_strikes`、`verify_ninja_skills_polish`、`verify_ninja_skills`、`verify_f_key_interact`、`verify_pixel_sharp`、`verify_camera_portal_scale` 皆通過（`run_all_checks.ps1 -Only`），headless `--quit` 無腳本錯誤。這台電腦同時有其他副本在跑 Godot，整支槍騎兵測試超過 300 秒上限（到 101/110 都通過時被截斷），所以新增可選的 `-- --part=1|2` 分兩段跑；不帶參數時行為不變。
- 截圖：合併後重拍男女 × 六個時刻，存於 repo 外 `D:/dev/NewfoundExile/evidence/lancer_skills_polish/`（`sheet.png` 為總表）。
- 手感待負責人確認（未改）：`Q` 出招 120 ms 後命中、`E` 100 ms 後生成龍捲風、`R` 每輪 60 ms 刺擊；`R` 按不到 60 ms 就放開時沒有刺擊，仍進 6 秒冷卻。
- 尚未驗證：全套舊測試；實際雙擊 `tools/play_lancer_skills_polish.cmd` 試玩。

### LOG-053 補充｜2026-12-20｜`R` 槍連擊改切換式（PR #40，`DEC-347` ⑧）
- 負責人試玩後改規格：按一下 `R` 開始一輪接一輪刺擊（不用按住），施放中再按一下停止，停止後才進 6 秒冷卻；第一刺（60 ms）前再按，仍等第一刺落下才停，所以按下至少刺一次；死亡、換場景、開介面（含換裝備）照樣立即停止，不殘留特效或傷害；視窗失焦不再視為放開。原本「按不到 60 ms 放開沒有刺擊仍進冷卻」的情況已不存在。
- 實作：`skill_executor.gd` 的 `_cast_channel()` 記下 `automatic`，新增 `request_channel_stop(slot)`；`physics_tick()` 手動施放不看按鍵、只看再按的要求，且至少刺一次才停；`release_channel()`（視窗失焦）只對戰士按住旋轉有效。`player.gd` 的 `try_cast_engine_slot(slot, automatic := false)` 先把再按交給 `request_channel_stop()`；`auto_battle_controller.gd` 以 `automatic` 施放，按住／放開不變。簽名與 master #46（戰士旋風斬切換）相同。
- 資源：技能沒有 MP 消耗；沿用 `max_channel_sec` 5 秒上限自動停止並進冷卻，不另加規則。
- 測試：`verify_lancer_skills_polish.gd` `--part=1` 90/90、`--part=2` 55/55（新增男女各 9 項＋2 項：開著不按鍵連刺、再按停止並進冷卻、冷卻中再按不重開、0／20 ms 再按仍刺一次、5 秒上限、自動戰鬥按住／放開、死亡／換場景／開介面立即停止且無殘留；既有 `R` 測試改用再按停止），`verify_engine_skills` 211/211、`verify_loot_and_auto` 68/68，headless `--quit` 無腳本錯誤。
- 截圖（實際開遊戲，repo 外，未提交）：`D:/dev/NewfoundExile/evidence/lancer-r-toggle/`（開啟 0.3 s、1.3 s 不按鍵仍在刺、再按後停止並冷卻、冷卻中再按無效）。
- 尚未驗證：負責人實際試玩手感；全套舊測試；`capture_hit_feedback.gd`／`capture_skill_vfx.gd` 仍以按住方式驅動 `R`，槍騎兵那列會刺到 5 秒上限（僅截圖工具）。

### LOG-053 補充｜2026-12-20｜合併 master（含 #39 動作時間軸 7476a527）、`R` 冷卻 4 秒（PR #40，`DEC-347` ⑨）
- 合併 `origin/master` 7476a527（#39 `MOTION-1`、#45～#47）。程式衝突與取捨：
  - `skill_executor.gd`：保留 #39 的 `physics_tick()` → `_tick_skills()` ＋ `motion.tick()`，`_step_delta` 移到 `_tick_skills()` 開頭；槍連擊保留每輪 60 ms 刺擊的迴圈，`motion.emit("stab")` 改在每次實際刺擊後發（施放當下不再發，因為第一刺在 60 ms），刺擊造成換場景時不發。槍騎兵沒有 `mechanics.motion`，這些事件對它不產生動作，行為不變。
  - 身體圖層：`_play_clip_layers()`／`_play_ghost()` 改照 #39 跟著身體圖（`BodyRoot` 底下的 `_sprite`），所以 `Q`／`W`／`R` 後景與殘影、`E` 殘影會隨身體抬起、傾斜；`E` 風柱跟著龍捲風本體，不掛身體。
  - `player.gd`：`try_cast_engine_slot()` 先處理 #46 的戰士 `W` 再按停止，再處理槍騎兵 `R` 再按停止。`release_channel()` 與 `_notification()` 失焦放開已無作用（`R`、`W` 都是切換式，自動戰鬥按住時本來就不放開），一併移除。
  - `auto_battle_controller.gd`：取 master 的 `not is_spinning()` 條件。
  - 四份紀錄檔兩邊都保留，依編號排列（`DEC-347` 在 348 前、`LOG-053` 在 054 前、`WP-012` 在 `MOTION-1` 前）。
- `R` 冷卻 6 → 4 秒（停止後開始計）；前搖不改。
- `capture_hit_feedback.gd`、`capture_skill_vfx.gd` 不再用按住，改為到時間再按一次同鍵停止（`--hold` 改為「幾秒後再按一次」）。
- 測試（headless，各 ≤300 秒）：`verify_lancer_skills_polish` `--part=1` 90/90、`--part=2` 57/57（新增：身體抬高 10 px 時 `R` 後景與殘影、`E` 殘影仍貼著身體圖），`verify_engine_skills` 212/212，`verify_loot_and_auto` 68/68，`verify_skill_motion` 133/133，`verify_motion_grip` 2496 姿勢 0 差異，`verify_warrior_whirlwind` 207/207，headless `--quit` 無腳本錯誤。
- 尚未驗證：負責人實際試玩、全套舊測試；`capture_*` 工具本次未重拍。

## 紀錄 LOG-054｜2026-12-18｜技能動作時間軸引擎（`MOTION-1`、`DEC-348`）

- 任務 ID：`MOTION-1`（新增 → `REVIEW`），依賴 `WP-011`。方案文件：`motion-traits-2026-12-18.md`（方案 B，第 2、4、6、7、10、12 節）。
- 修改前狀況：只有躍擊與閃現兩支專用函式會移動身體；躍擊飛行中直接設座標，騰空靠 0.48 秒跳躍計時（與 0.38 秒飛行不同步）；沒有通用的位移、騰空、縮放、傾斜，也沒有鏡頭震動；雙重打擊身體原地不動。
- 實作摘要：
  - 新增 `scripts/skills/skill_motion.gd`：讀 `mechanics.motion`，軌道在施放階段事件後 `t` 秒啟動，每個物理步計算 BodyRoot 抬升／縮放／傾斜與位移速度；`every`、`alt` 支援；`move: lock` 在 dash／lift／spin_facing 進行中或 `lock_sec` 內鎖走路，`slow:x` 乘走路速度；`cancel()` 立即歸位。
  - `skill_executor.gd`：`execute()` 成功後 `motion.start()`（`cast`，集氣中再發 `charge`、持續刺第一刺發 `stab`）；`_tick_combo`／`_tick_strike` 每刀落下發 `hit`、收招發 `end`；躍擊落地發 `hit`＋`end`；`physics_tick` 集氣放出前發 `release`、每刺發 `stab`；`stop_channel` 發 `end`；`interrupt_strike()`（含所有 `interrupt()`）呼叫 `motion.cancel()`；新增 `plan_dash()`（身體形狀 `cast_motion` 截到牆前 2 px → 每 4 px 查身體前緣是否可站 → `stop_before_enemy` → `min_px`）；`locks_movement()` 併入動作鎖。槍騎兵 `_cast_*`、`_channel_stab`、`_release_charge` 本體未改，只在 `physics_tick` 呼叫它們的位置旁加事件。
  - `player.gd`：`_ready` 動態建立 `BodyRoot`，把身體圖、武器 pivot、副手搬入（座標不變）；影子、燈、碰撞、分身留在外面。`velocity` 加上 `_skill_motion_vel`；騰空時影子依高度縮小；`shake_camera()`／`stop_camera_shake()` 作用於 `Camera2D.offset`，`teleport_to()` 歸零；換身體圖時取消動作；`leave_afterimage()` 帶 BodyRoot 的縮放與傾斜；躍擊改用 `_skill_leaping` 播跳躍圖、不再啟動跳躍計時。
  - `skill_data.gd`：`validate_motion()` 併入 `validate_skill()`（不合格不能施放）。`skills_config.json`：`runtime.motion`（`shake_scale` 1.0、`max_dash_px` 96、`max_lean_deg` 12、`squash_min/max` 0.85/1.2、`max_lift_px` 32、`max_shake_px` 4、`shadow_full_lift_px` 20、`dash_wall_margin_px` 2、`dash_probe_step_px` 4）；`SK-WAR-03` 起跳拉伸、`lift` 22 px／0.38 秒弧線、落地 squash＋2.5 px 震動；`SK-NIN-01` 兩段 dash 12／8 px（`stop_before_enemy`）＋微傾、命中 0.6 px 震動、`auto_range_px: 72`（維持原自動施放距離）。
  - `auto_battle_controller.gd`：`_skill_reach()` 加上往前 dash 距離（`auto_range_px` 優先）。
  - 測試配合：`verify_ninja_double_strike`、`verify_ninja_skills_polish` 原本要求雙重打擊「腳完全不動」，改為「只沿瞄準方向前進、不超過動作設定的 20 px，身體圖位移與縮放不變」，後景圖位置改比對它跟隨的玩家位置（測試在引擎物理步之後才手動推進玩家；遊戲中特效 `process_physics_priority = 10` 在玩家之後跟隨，不會落後）；`verify_camera_portal_scale` 改找 `BodyRoot/Sprite`；`play_warrior.gd` 加 `_save_tag` 讓新啟動檔用獨立存檔。
- 驗證結果（Windows 本機、Godot 4.7.2，`run_all_checks.ps1 -Only`）：
  - 新增 `verify_skill_motion.gd`：**104 checks, 0 failures**——兩招設定合法、26 招仍通過驗證、槍騎兵四招未加 motion；26 種不合法設定（未知類型／階段／欄位、NaN、無限、負數、字串數字、dur 0、dash 合計超過、lean 15°、squash 0.8／1.3、lift／震動超上限、ease／dir／curve／dirs／every／tint／move 錯誤）全擋；新手村牆：計畫停在牆前 2 px、無碰撞時牆格本身擋下、實際 90 px 衝刺停在牆前；天空之城步道邊緣：有碰撞停在邊緣、拿掉碰撞時停在第一個無地板格前、實際衝刺仍在步道上；`stop_before_enemy` 停在怪前 22 px、偏離 30 px 不擋、太近不位移；自動戰鬥距離（100＋30、`auto_range_px`、雙重打擊 72、躍擊 220）；`lock`／`slow:0.5`／`free`；ui／死亡／換場景／重置／下一招五種中斷後 BodyRoot、速度、鏡頭立即歸位且不再移動；躍擊空中換場景、換身體圖、`shake_scale 0`；躍擊 0.19 秒最高 22 px、影子縮到 0.68、0.38 秒落地、落地 squash 與震動、0.8 秒後歸位；雙重打擊敵人 60 px 時 0.055 秒前進 12 px、0.215 秒共 20 px，30 px 時只前進 8 px，兩刀都命中、不貼近 22 px 以內。
  - 新增 `verify_motion_grip.gd`：六職業 × 男女 ×（預設武器、另一把手持武器＋圓盾並開啟 WP-005 疊圖）× 8 方向 ×（走路 6 格＋待機＋普攻 6 時點），共 **2496 個姿勢**的身體、武器、拳頭、副手全域位置／旋轉／縮放與 origin/master 錄下的基準（`tools/baselines/motion1_grip.json`）**0 差異**。遊戲中 WP-005 關閉疊圖，六職業武器都畫在身體圖裡。
  - `capture_weapon_poses.gd` 六職業預設武器在 origin/master 與本分支各算一張，逐像素比對**完全相同**（`tools/evidence/motion1/grip_pixel_diff.txt`）。
  - `verify_warrior_strikes` 181/181、`verify_ninja_double_strike` 18/18、`verify_ninja_skills_polish` 31/31、`verify_engine_skills` 210/210、`verify_camera_portal_scale` 476/476。
  - `Godot_v4.7.2-stable_win64_console.exe --headless --path . --quit`：無腳本錯誤。
  - 實機截圖（Forward+，`capture_skill_motion.gd` → `make_motion_sheet.py`）：躍擊起跳／最高點／落地／落地後、雙重打擊施放前／第一步後／兩步之間／第二步後、90 px 衝刺撞新手村牆與天空之城步道邊緣前後、六職業握持，總表 `tools/evidence/motion1/sheet.png`。
  - 試玩：`tools/play_skill_motion.cmd`（`--job=ninja`、`--scene=dungeon` 可選；F9 劍士／忍者、F10 回步道邊緣、F6 召喚怪物、F7 性別、F8 無敵；獨立存檔 `playtest_skill_motion`），已確認能啟動並放到天空之城步道邊緣。
- 回歸與存檔：存檔格式、技能數值、傷害、冷卻、範圍、HUD、槍騎兵設定與施放函式均未改。雙重打擊前衝讓身體離敵人更近（不超過 20 px、不近於 22 px），判定距離數值不變。
- 尚未驗證／風險：未跑全套舊測試；未由人實際操作試玩；`charge`／`release`／`stab`／`spin_facing`／`afterimage` 只有單元層級（驗證與事件），沒有正式技能使用（MOTION-2 槍騎兵）；地圖外邊界只驗證了不可走判定，沒有實際衝到地圖邊；鏡頭震動未接「減少特效」設定（目前只有 `shake_scale`）；若槍騎兵美化分支也改 `physics_tick` 或 `stop_channel`，後合併者需 rebase。
- 2026-12-20 審查修正與合併 origin/master（同屬 LOG-054，不另占編號）：
  - 必修 (a) 落點保護：`skill_executor.gd` 新增 `body_fits()`（身體圓心＋邊緣 8 點都要可站）與 `clamp_motion_velocity()`；`plan_dash()` 改為每 2 px 檢查整個身體；`player.gd` 每個有 dash 的物理步（含走路、擊退）都從當下位置重算，滑牆後若落在不可站格就退回；`skill_motion.gd` 的 `_stepping` 讓 dash 最後一步仍鎖走路。
  - 必修 (b) 開介面中止躍擊：`_tick_engine_skills` 在 `ui_modal_open`／`transition_locked` 時，躍擊中也呼叫 `interrupt("ui")`，落地前一步打開介面不會瞬移、不扣血，關閉後也不會補落地。
  - 必修 (c) 記憶體洩漏：`SkillMotion` 改以 `WeakRef` 指向 executor，釋放玩家時兩者一起釋放（測試以 weakref 驗證）。
  - 建議：雙重打擊移除寫死的 `auto_range_px: 72`，改為「先選目標的招不加 dash 距離」（`reach_bonus_px()`）；一次施放的 dash 合計受 `max_dash_px` 限制；`dash_probe_step_px` 4→2；後景特效跟隨身體圖（BodyRoot 抬升、傾斜時同步）。
  - 合併 #41～#46：`player.gd` 自動合併，未帶回點擊互動或 `_has_pending_interact`；PixelCamera 的平滑是自己做的，`Camera2D.reset_smoothing()` 無效，因此新增 `follow_tight`：躍擊與 dash 期間鏡頭不累積落後量（修正前測得落後 34／48 px，落地 `teleport_to` 時會整段跳回），鏡頭震動位移取整數世界單位以維持像素對齊。文件衝突兩邊都保留、依編號排列；`run_all_checks.ps1` 同時列入 `verify_pixel_sharp`、`verify_skill_motion`、`verify_motion_grip`。
  - 驗證（Godot 4.7.2 headless）：`verify_skill_motion` 133/133（新增：45° 雙重打擊、最後一步鎖定、途中出現牆／格子變水、dash 預算、開介面中止躍擊、天空之城步道斜角、釋放、鏡頭跟隨）、`verify_motion_grip` 2496 姿勢 0 差異、`verify_warrior_strikes` 181/181、`verify_ninja_skills` 26/26、`verify_ninja_shuriken_art` 19/19、`verify_ninja_double_strike` 18/18、`verify_ninja_skills_polish` 31/31、`verify_f_key_interact` 43/43、`verify_pixel_sharp` 42/42、`verify_camera_portal_scale` 443/443、headless 載入無腳本錯誤。`verify_warrior_whirlwind` 207/207、`verify_warrior_flame_sweep` 60/60、`verify_engine_skills` 211/211（合併 #45、#46 後；#46 在 `execute()` 加了 `automatic` 參數，本分支已把它傳進拆出的 `_run_behaviour()`）。
  - 截圖：`D:\dev\NewfoundExile\evidence\skill_motion\`（不放 repo）。

## 紀錄 LOG-055｜2026-12-19｜NPC 與傳送門改為靠近按 F 互動（`INPUT-F-01`、`DEC-349`）

- 任務 ID：`INPUT-F-01`（新增 → `REVIEW`）。決策：`DEC-349`（修訂 `DEC-302` 操作表、取代 `DEC-342` ④ 的點擊範圍）。
- 修改前狀況：左鍵點 NPC／傳送門會互動，距離不夠時自動走過去再互動；`F`／右鍵先看滑鼠指向格、再看身邊 3×3、再看核心祭壇，都沒有時使用選中的消耗品；所有名牌一直寫「點擊對話 / F」或「[F]」。
- 實作摘要：
  - `scripts/world.gd`：新增 `find_interact_target()`（以角色位置找最近目標；NPC、傳送門、物件三組，距離差小於 `npc_priority_margin` 時 NPC → 物件 → 傳送門）、`interact_nearest()`（只對該目標呼叫既有 `try_interact_prop()`／`interact_core()`，沒有目標時發出「附近沒有可互動對象」）；每幀更新焦點，只有焦點名牌顯示「名稱 [鍵] 動作」並轉淡金色，其他名牌只留名稱；木門、未開寶箱、核心祭壇沒有名牌，改用頭上泡泡。移除 `find_clickable_npc_at()`、`click_area`、`tag_rect` 與 6 個點擊範圍常數。
  - `scripts/player.gd`：移除 `_try_click_npc()`、自動走近互動（`_has_pending_interact`）、`NPC_CLICK_REACH`、右鍵互動與未再使用的 `_get_target_cell()`／`REACH_PX`；`_do_secondary_action()` 改呼叫 `world.interact_nearest()`，不再喝藥。
  - `scripts/core/input_config.gd`、`project.godot`：`secondary_action` 只綁 `F`（標籤「互動 (靠近 NPC/傳送門)」），仍可重綁。
  - `data/config/world_config.json`：新增 `interaction`（NPC 64、傳送門 72、物件 56、核心祭壇 92、優先差 8），`game_config.gd` 驗證與預設同步。
  - 文字：`hud.gd` 操作說明與教學提示、`main.gd` 進場提示改為「靠近按 F 互動」。
  - 新增 `tools/verify_f_key_interact.gd`（已登記 `run_all_checks.ps1`）、`tools/play_f_key_interact.{cmd,gd}`。
  - 更新測試：`verify_input_bindings`（右鍵不再互動、左鍵點身旁 NPC 不開對話、只有焦點名牌有 [F]）、`verify_onboarding`（點引導者只移動、走近按 F 才開）、`verify_ux_and_six_jobs`（焦點名牌隨重綁更新）、`verify_world_map_and_hub` 與 `verify_wild_maps`（逐張地圖確認從可走格按 F 能選到每座大門與傳送門）、`verify_camera_portal_scale`（點擊範圍改為 F 範圍邊界）。
- 驗證結果（Windows 本機、Godot 4.7.2，`run_all_checks.ps1 -Only`）：
  - `verify_f_key_interact` 43/43：NPC 64／傳送門 72 四個方向邊界（差 1 px 內外）、NPC 與傳送門重疊時差 6 px NPC 優先與差 10 px 傳送門優先、左鍵點傳送門只移動且走到門上也不傳送、右鍵不互動、範圍外按 F 不傳送不喝藥並提示、焦點名牌與木門泡泡、改綁 H 後舊 F 失效且提示更新、星環城六座大門站在門底就是焦點。
  - `verify_input_bindings` 55/55、`verify_onboarding` 164/164、`verify_ux_and_six_jobs` 17/17、`verify_world_map_and_hub` 176/176、`verify_wild_maps` 1536/1536、`verify_camera_portal_scale` 407/407；另跑直接呼叫 `try_interact_prop` 的 `verify_bots`、`verify_jobs_four_tiers` 137/137 與設定驗證 `verify_core_config` 67/67，全部通過。
  - `Godot --headless --path . --quit-after 300`：無腳本錯誤。
  - 實機截圖（Forward+，`play_f_key_interact.gd --shots=`）：星環城大門、倉庫管理員、原野傳送門、村莊教官與回城門的 [F] 焦點，地下城木門泡泡，範圍外按 F 的提示，存於 repo 外 `D:\dev\NewfoundExile\evidence\f_key_interact\`（不 commit）。
- 回歸與存檔：存檔格式未改；舊存檔若曾自訂互動鍵，只存鍵盤鍵，載入後仍有效。技能、戰鬥數值、HUD 版面未改。
- 尚未驗證／風險：未跑全套舊測試；未實際手動雙擊 `tools/play_f_key_interact.cmd` 遊玩；`G` 同時是「職業轉職指引」固定鍵，把互動改綁成 `G` 會兩者一起觸發（改前就有，不在本次範圍）；右鍵目前沒有拾取功能（拾取仍為自動吸取）。

## 紀錄 LOG-056｜2026-12-19｜畫面清晰：整數倍率鏡頭與 2D 像素對齊（`PIXEL-SHARP-01`、`DEC-350`）

- 任務 ID：`PIXEL-SHARP-01`（新增 → `REVIEW`），依賴 `CAM-PORTAL-01`。
- 修改前狀況：設計解析度 1920×1080、stretch `canvas_items`／`expand`，鏡頭 zoom 寫死 2.8，畫面實際倍率為 2.8×s（1280×720 時 1.867 倍、1920×1080 時 2.8 倍），每個像素被放大成寬窄不一；沒開 2D 對齊；頭頂文字與傷害數字依 2.8 繪製，傳送門／NPC 標籤用 18 px 字縮小後再被鏡頭放大。
- 實作摘要：
  - 新增 `scripts/core/pixel_camera.gd`（掛在 `scenes/player.tscn` 的 Camera2D，`player.gd` 的備用鏡頭也改用它）：`integer_zoom()` 算 `round(2.8×s)/s`（上限 4.0），`_ready` 與 `size_changed`（改視窗、F11 全螢幕）時重算。
  - `project.godot` 開啟 `snap_2d_transforms_to_pixel`、`snap_2d_vertices_to_pixel`。
  - 平滑：實測對齊開啟後舊鏡頭（內建平滑）走動時玩家來回 1 px（每 1.5 秒 26 次）。原因是 Godot 依父節點單位取整，玩家取整到世界單位，鏡頭取整到螢幕像素。改為每個繪製幀把鏡頭放在玩家內插位置取整後的世界單位，加上同樣取整的平滑落後量（與舊設定同為速度 9.0、同一條曲線），並且不朝移動反方向退；跳過 96 單位以上或 `Player.teleport_to()`（`reset_physics_interpolation`）時立即對準。地圖邊界仍由 Camera2D limits 處理。
  - 文字：`hit_numbers.gd`、`wild_enemy.gd`（含 BOSS 名稱）、`floating_text.gd` 依 `PixelCamera.zoom_for()` 的實際 zoom 放大繪製再縮回；`world.gd` 五處標籤底板（傳送門、城中站點、NPC、商人、祭壇）用 `PixelCamera.sharpen_control()` 依 zoom 放大字型、邊框、圓角、留白再縮回，世界中顯示大小與位置不變。
  - 測試與工具：新增 `tools/verify_pixel_sharp.gd`（登記於 `run_all_checks.ps1`）；`verify_camera_portal_scale.gd` 改驗 zoom 3.0 與標籤顯示比例；`capture_visual_evidence.gd` 第 10 張改用整數 zoom；新增 `tools/capture_pixel_sharp.gd`（站立、走動、傷害數字截圖與 3 倍特寫，並以兩個色塊逐幀量走動抖動）；`play_warrior.gd` 加 `_save_tag`；新增 `tools/play_pixel_sharp.gd`、`play_pixel_sharp.cmd`（1280×720）、`play_pixel_sharp_1080.cmd`（全螢幕）。
- 驗證結果（Windows 本機、Godot 4.7.2）：
  - `verify_pixel_sharp.gd` 34/34：兩項對齊設定已開、預設視窗仍 1280×720；換算表（2/3→3.0／2 倍、1→3.0／3 倍、1600×900→2.4／2 倍、2560×1440→3.0／4 倍）；實際改視窗 1280×720→1920×1080→1600×900→2560×1440→1280×720 每次重算；備用鏡頭；走動時鏡頭在整數像素、落後量只增不退、停下後歸位、傳送與 `teleport_to()` 立即對準、邊界不露出；1600×900 下傷害數字、浮動文字、怪物名稱、星環城全部標籤依 zoom 2.4 繪製。
  - `verify_camera_portal_scale` 476/476、`verify_wild_monsters` 96/96、`verify_input_bindings` 53/53、`verify_onboarding` 163/163。
  - `verify_basic_attacks` 216/217：「the shadow echoes that blow once」失敗；同一測試在 origin/master（cbef52bc）同樣失敗，非本次造成。
  - `Godot --headless --path . --import`：無腳本錯誤。
  - 實機截圖（Forward+，`capture_pixel_sharp.gd`，存於 repo 外 `D:\dev\NewfoundExile\evidence\pixel_sharp\`，未提交）：改動前（origin/master）與改動後，1280×720 與 1920×1080（全螢幕）各有站立、走動、傷害數字與 3 倍特寫，另有改動後星環城 1280×720。走動逐幀量測（約 1.5 秒）：改動後兩種尺寸地面 0 次回跳、玩家穩定在同一位置（僅停下後回中）；改動前未開對齊時也 0 次，對照組「舊鏡頭＋開對齊」玩家回跳 26 次。
- 回歸與存檔：存檔格式、戰鬥數值、角色與怪物 `sprite_scale 0.84`、素材未改；HUD 截圖與改動前一致。F 鍵互動相關程式未動（`world.gd` 只在五處標籤建好後各加一行）。
- 尚未驗證／風險：未跑全套舊測試；未實際雙擊 `play_pixel_sharp*.cmd` 手動試玩；角色與怪物因 0.84 縮放仍非整數像素（負責人指定不動）；遊戲實際視窗由 `main.gd` 設為螢幕 85%（1080p 螢幕約 1541×866，2 倍），此時看到的範圍比舊版寬約 12%，1280×720 與 1920×1080 則拉近約 7%；1280×720 下 HUD 小字因整體縮小本來就偏軟（本次未改）；144 Hz 等高更新率螢幕與 HiDPI 縮放未實測。

### LOG-056 補充｜2026-12-19｜審查修正（PR #43）

- 視窗改變或 F11 全螢幕後，已在場上的標籤原本不會重算（實測 1541×866 載入星環城後改 1920×1080，鏡頭 3.0、標籤仍 2.493）。`PixelCamera.sharpen_control()` 第一次執行時記下原始字型、邊框、圓角、留白與最小尺寸並加入 `pixel_zoom_text` 群組；`fit_zoom()` 在 zoom 變動時依記下的原值重套整組標籤，怪物與 BOSS 名稱改由 `apply_pixel_zoom()` 重新計算。
- `verify_pixel_sharp.gd` 新增：1600×900 載入星環城與怪物後改成 1920×1080，既有標籤 scale 等於 1/3 且地圖上寬度不變、既有怪物名稱 scale 與字級跟著 zoom 3.0。
- `capture_visual_evidence.gd`、`record_showcase_20261205.gd`、`capture_scene_art.gd`、`capture_star_ring_city.gd` 改呼叫鏡頭的 `snap_to_player()`（`reset_smoothing()` 對新鏡頭無效）；`DECISIONS.md` DEC-350 補上「影響模組」欄；`play_camera_portal.cmd` 註解更新。
- 驗證（Godot 4.7.2 headless，每支加 240～280 秒逾時、隔離 APPDATA）：`--import` 無腳本錯誤；`verify_pixel_sharp` 37/37、`verify_camera_portal_scale` 476/476、`verify_wild_monsters` 96/96、`verify_input_bindings` 53/53、`verify_onboarding` 163/163、`verify_skeleton_mage` 20/20。啟動視窗為螢幕 85% 的行為未改，待負責人決定。
- 合併 origin/master（PR #41 F 鍵互動、PR #42 商人 v2）：F 鍵提示泡泡 `_show_interact_bubble` 改經 `sharpen_control()` 依實際 zoom 繪製並加入 `pixel_zoom_text`，改視窗或 F11 時重繪；商人「補給商人 [F] 交易」焦點名牌是既有標籤底板，已跟著 zoom。`sharpen_control()` 也處理本身就是 Label 的控制項。
- 合併後驗證（每支 240～290 秒逾時、隔離 APPDATA）：`--import` 無腳本錯誤；`verify_pixel_sharp` 41/41（新增 BOSS 名稱與 F 鍵泡泡改視窗後跟著 zoom）、`verify_camera_portal_scale` 443/443、`verify_f_key_interact` 43/43、`verify_asset_integration` 319/319、`verify_onboarding` 164/164、`verify_world_map_and_hub` 176/176、`verify_input_bindings` 55/55、`verify_wild_monsters` 96/96。
- 第三輪審查：F 鍵泡泡是 Label，沒有自己的 panel 樣式，原本 `sharpen_control()` 會改到全專案共用的 `ThemeDB.fallback_stylebox`（每次改視窗再放大一次）。改為只在控制項有自己的 panel 樣式時才記錄與修改；`verify_pixel_sharp` 42/42（新增共用樣式不變的檢查，舊程式會失敗），`verify_f_key_interact` 43/43、`verify_camera_portal_scale` 443/443、`--import` 無腳本錯誤。

## 紀錄 LOG-057｜2026-12-19｜商人統一重畫 v2 接入與商人同玩家身高（`MERCHANT-V2`、`DEC-351`）

- 任務 ID：`MERCHANT-V2`（新增 → `REVIEW`），依賴 `CAM-PORTAL-01`。
- 修改前狀況：六村商人是 72×72 攤棚＋人物組合圖並放大 `1.32×`（實心 72.6–89.8 px）；星環城商人 48×56 放大 `1.45×`；地下城與天空之城用程式繪製的攤位商人放大 `1.47×`，都比玩家（約 60 px）高。
- 素材：只從正式歸檔 `角色/NPC/補給商人/商人統一重畫_2026-12-19_v2` 匯入，匯入前讀對照表並逐張計算 SHA-256（對照表沒有雜湊欄，以歸檔原檔為準，複製後雜湊相同）；9 張皆 64×72 RGBA、Alpha≥128 實心高 60 px（y=6–65）、腳底下緣 y=66。
  - 星環城 → `merchant_v2_star_ring_city.png`（69d79972…）；地下城 → `merchant_v2_dungeon.png`（474b2031…）；天空之城舊區 → `merchant_v2_sky_city.png`（73641386…）
  - 鐵誓營地 v2 → `merchant_v2_village_warrior.png`（51168cd5…）；風矛前哨 → `merchant_v2_village_lancer.png`（b889ffcb…）；星塔村 → `merchant_v2_village_mage.png`（72578531…）
  - 暮影聚落 v2 → `merchant_v2_village_ninja.png`（930c76e1…）；古木庇護所 → `merchant_v2_village_druid.png`（a51803a7…）；銅輪工坊 → `merchant_v2_village_mechanist.png`（ae9b8a23…）
- 實作摘要：
  - `scripts/pixel_art.gd`：`village_*_merchant` 與 `star_ring_supply_merchant` 改指向新圖；新增 `dungeon_supply_merchant`、`sky_city_supply_merchant`。舊圖保留未刪。
  - `scripts/world.gd`（只動商人）：新增 `SCENE_MERCHANT_KEYS`（星環城／地下城／天空之城）；商人三種放大分支合為一種：1.0×、`MERCHANT_SPRITE_POS (0, -23)`（錨點 (32, 66) 落在玩家腳底線 y=+7）、`MERCHANT_TAG_POS (-46, -72)`；合併 #41（DEC-349）後不設滑鼠點擊區，名牌用 `_register_interact_tag(tag, "補給商人", "交易")`；移除 `NPC_MERCHANT_STALL_*`、`NPC_SHOP_FALLBACK_*`。其他 NPC、F 鍵互動與鏡頭未動。
  - 測試：`verify_camera_portal_scale.gd` 新增 `_verify_merchant`（實心高 = 60 px、縮放 1.0、貼圖 64×72、錨點在玩家腳底線，並沿用名牌在頭頂上方、碰撞盒 24×20；合併 #41 後改驗 F 鍵：站在前方與站在旁邊一格都能選中、超出半徑選不到）；`verify_asset_integration.gd` 六村商人尺寸改 64×72、地下城／天空之城商人改驗新貼圖。
  - 新增 `tools/play_merchant_v2.gd`／`.cmd`（獨立存檔 `user://playtest_merchant_v2.json`，`--scene=` 指定場景、F6 換下一個有商人的場景、`--shots=<dir>` 逐場景截圖）。
- 全專案商人引用處：`world.gd`（`_place_prop` 商人貼圖選擇與尺寸、`SHOP_OFFSET` 地下城 1078／天空之城 1493 行、版面 `merchant` 地標 535／598 行、`shop_npc_interacted`）、`world_registry.gd`（六村 `merchant_key`）、`pixel_art.gd`（貼圖鍵；`shop_npc` 程式繪製圖保留但已無場景使用）、`main.gd`／`hud.gd`（商店介面，不受影響）、六村與星環城版面 JSON 的 `merchant` 座標、`world_config.json` 的 `shop_npc` 種類、`tools/build_star_ring_city.py`（仍會重產舊 `supply_merchant.png`，遊戲已不讀）。
- 驗證結果（Windows 本機、Godot 4.7.2、`run_all_checks.ps1 -Only`）：`verify_camera_portal_scale` 503/503、`verify_asset_integration` 319/319、`verify_onboarding` 163/163、`verify_world_map_and_hub` 143/143、`verify_safe_zones` 23/23；`--import` 新圖無錯誤；headless 載入專案與 `play_merchant_v2.gd --check-only` 無腳本錯誤。
- 實機截圖（Forward+，玩家站在商人旁同框）：9 個場景各一張，存於 `D:\dev\NewfoundExile\evidence\merchant_v2\`（repo 外、未提交）。
- 回歸與存檔：存檔格式、商店商品與價格、戰鬥數值、其他 NPC 尺寸、鏡頭倍率、F 鍵互動未改。
- 尚未驗證／風險：未跑全套舊測試；未實際雙擊 `tools/play_merchant_v2.cmd` 實際按 F 開商店（F 鍵選中由測試驗證）；星環城地圖底圖本身畫有攤位（非 NPC），不在此次範圍。

## 紀錄 LOG-058｜2026-12-19｜六村教官換成去半透修正版貼圖（`INSTRUCTOR-ALPHA-01`、`DEC-352`）

- 任務 ID：`INSTRUCTOR-ALPHA-01`（新增 → `REVIEW`），依賴 `CAM-PORTAL-01`。
- 修改前狀況：六張教官貼圖邊緣與內部大量半透明（可見像素 89～93%），在場景上顯得發灰、透出地面。
- 實作摘要：
  - 從素材庫 `角色/NPC/村莊導師/村莊導師透明修正_2026-12-19/`（只讀，未改任何素材庫檔案）複製六張到 `assets/villages/props/`，匯入前核對 48×56 與 SHA-256，換入後 repo 內檔案雜湊與來源一致：
  - `instructor_druid.png`（古木庇護所）：`ac11d010397d5b95de6d4e2af1192e51fb5b9225c391b272185a919ca44c14dd`，舊圖半透明率 90.7% → 新圖 0%。
  - `instructor_lancer.png`（風矛前哨）：`5822d7223e27d4013d50e8c7a3d0150ffe66c6ab39e7831e9176791aef31fbf0`，舊圖半透明率 88.7% → 新圖 0%。
  - `instructor_mage.png`（星塔村）：`10fa2285106ad219851610521de2a72c9dd293424c86c65d943b9422e25204e4`，舊圖半透明率 93.4% → 新圖 0%。
  - `instructor_mechanist.png`（銅輪工坊）：`bb0d39aa5ce04dd7eed2bd255f7386b1d93dd7a1703ee99c332e94f0851de801`，舊圖半透明率 92.0% → 新圖 0%。
  - `instructor_ninja.png`（暮影聚落）：`5811075051a18713c5d072d89380080fb4daaf82f214738c5adbb12307c15762`，舊圖半透明率 89.7% → 新圖 0%。
  - `instructor_warrior.png`（鐵誓營地）：`4ee4c2af063b7e0a65db9440d28349e14a08568eff0ef55db9b554c73ad9df05`，舊圖半透明率 91.2% → 新圖 0%。
  - 腳底：新舊圖最後一列不透明像素都是 y=53（下緣 y=54），外框相同、原半透明腳影已移除，因此不做對位修正；`NPC_HUMANOID_SCALE`、`NPC_DRUID_INSTRUCTOR_SCALE`、名牌、碰撞盒、互動範圍與 F 鍵、鏡頭程式都沒動。
  - `tools/verify_asset_integration.gd`：新增 `_verify_instructor_alpha()`，直接讀 PNG 原檔檢查六張都是 48×56、沒有半透明像素、腳底下緣 y=54。
  - 新增 `tools/play_instructor_alpha.cmd`／`.gd`：獨立存檔 `user://playtest_instructor_alpha.json`，以初心者站在教官左側 4 格，`--scene=village_mage` 等可直接進指定村；`--shots=<資料夾>` 依序拍六村後結束（截圖用）。
- 驗證結果（Windows 本機、Godot 4.7.2，`run_all_checks.ps1 -Only`）：
  - `verify_asset_integration` 337/337；把舊德魯伊圖換回時新檢查失敗（1225 個半透明像素），確認檢查有效。
  - `verify_camera_portal_scale` 443/443（六村教官高度 70～77 px、腳底、名牌在頭上、碰撞盒 24×17 不變）。
  - `verify_ux_and_six_jobs` 17/17（教官轉職）、`verify_onboarding_assets` 23/23、`verify_f_key_interact` 43/43、`verify_pixel_sharp` 42/42（合併 master 28ff1053 後）（教官 48×56）。
  - headless `--import` 與 `--quit`：Exit 0，無錯誤（只有 Godot 結束時固定的 resources still in use 訊息）。
  - 實機截圖（Forward+）：六村各一張教官與玩家同框（`new/`），同位置舊圖（`old_shots/`），左右對照 `compare_village_*.png` 與 6 倍放大對照 `compare_sprites_6x.png`，存於 repo 外 `D:/dev/NewfoundExile/evidence/instructor_alpha/`（不 commit）。
- 回歸與存檔：存檔格式未改；其他 NPC、商人、其他素材未改。
- 尚未驗證／風險：未跑全套舊測試；未實際雙擊 `tools/play_instructor_alpha.cmd` 手動走動；夜間或特效疊加下的觀感未看。

## 紀錄 LOG-059｜2026-12-20｜WILD-ANIM-07｜REVIEW

依 DEC-353 將兩種面具猴、魔法書、小精靈、蒙面黑衣人、不受控機器人與學徒小骷髏接入既有圖集。原速待機與移動各 30 格，攻擊 4 格，第 3 格命中，受擊按原時長選 3 或 4 格。保留機器人與黑衣人倒下圖，重製前後各 4 格相對腳底的像素一致。四種遠程怪重新對準出彈位置。不改戰鬥數值、地圖或存檔格式。

- tools/run_all_checks.ps1 -Only verify_wild_monsters,verify_skeleton_mage,verify_wild_maps,verify_pixel_sharp,verify_save_v3 在隔離存檔下分別通過 149、20、1536、42、52 項。未跑全套。
- 實機發現魔法書光效碰到名稱，改用待機與走動最高輪廓計算名牌和血條高度。重跑 capture_monster_motion、verify_wild_monsters、verify_pixel_sharp、verify_skeleton_mage 均通過。
- Godot 4.7.2，RTX 4060 Laptop，1541 × 866。赤岩峽谷固定站位，七隻共用野外敵人播放邏輯，依實際經過時間驅動，待機和全速走路各 3.2 秒，各 210／210 格。畫面間隔第 95 百分位分別為 17.547、21.548 ms，最大 18.802、25.076 ms，走路含截圖成本。攻擊與受擊定格檢視輪廓、刀光、魔法及煙霧。召喚行為另由骷髏法師測試覆蓋。
- 實機證據存於 D:/dev/NewfoundExile/evidence/monster_motion_1797696696/。黑衣人與兩猴循環換腳可見，保留原畫順序。未測大量同屏、不同硬體或全程人工操作。機器人和黑衣人圖寬超過 4096，其他平台需確認貼圖上限。

## 紀錄 LOG-060｜2026-12-20｜SK-WAR-SPIN-02｜REVIEW

依 DEC-354 改用旋風斬施放來源及計時判斷停轉，不再依賴按住 W。調整劍士四技冷卻、旋風斬首圈與後續傷害、試玩提示及正式規格。自動模式沿用 R、E、Q、W 優先順序，施放後不因目標變少、其他技能可用或玩家再按 W 而停轉。單次旋轉 7 秒，蓄勢與收劍另計，保留強制中斷。其他職業的按住技能與存檔格式不變。

- 從 origin/master 7da37c4f 獨立開發，負責人同意與 PR #39、#40 的重疊檔案分支並行。未合併這兩支或怪物圖集 PR #45。
- 透過 tools/run_all_checks.ps1 -Only 執行隔離測試。verify_warrior_whirlwind 207、verify_engine_skills 211、verify_warrior_strikes 181、verify_warrior_flame_sweep 60、verify_loot_and_auto 68、verify_save_v3 52，分項最後一次皆通過，未跑完整測試套件。
- 原橫掃移動測試假設角色在命中前移動 30 px，實測僅約 16～17 px。修正測試假人位置，明確驗證由 157 px 之外走入範圍。首次重測發現命中後位移採樣過早，改在 367 ms 檢查火焰位置，保留原 15 px 位移與 0.1 px 定位門檻。未改命中或收招時間。
- 旋風斬在 60 與 144 步進驗證時間及命中，另測單一目標、移動追擊、目標消失、16 隻怪物、死亡、轉圖與舊存檔。第 22 圈未轉完整，持續留在範圍內的敵人依相對方向可命中 21 或 22 次。
- 另用 Godot 4.7.2 視窗及隔離存檔，透過 Input.parse_input_event 送出 W 按放、重複鍵與方向鍵事件，確認手動停轉與自動轉完接 Q。首次看到跨分支快取混用圖集，已重跑 tools/worktree_setup.py 匯入本分支資源。測試紀錄及截圖位於 D:/dev/NewfoundExile/evidence/warrior_spin_1151220/。
- 重匯後視窗複測通過，畫面無圖集重疊。60 Hz 下含蓄勢預期 426 步，實測手動 427、自動 425（觀測起點相差一個物理步）。自動 W 期間再按 W 不會取消，恢復後接 Q。驗證用臨時腳本另存實機證據目錄，未變更正式測試入口。

## 紀錄 LOG-061｜2026-12-20｜PLAY-WAR-F6-07｜REVIEW

劍士試玩按 F6 時，在附近可走的不同格子放置微笑面具野猴、兇狠面具持刀猴、失控魔法書、憤怒小精靈、學徒小骷髏、蒙面黑衣人及不受控機器人各一隻。沿用等級 25、生命 3000。小骷髏使用召喚物腳本，獨立於首領。再按只替換本批，空間不足則保留舊批並提示。忍者試玩仍召喚 16 隻蒙面刀客。

- tools/run_all_checks.ps1 -Only verify_warrior_f6 以隔離存檔載入赤岩峽谷 I，確認七種各一、可受擊、重召保留原生怪、旋風斬能命中且再按可停，0 失敗。
- 以暫時的視窗測試入口呼叫 play_warrior.gd --shot，確認同一召喚函式與 W 效果同框。實機證據在 D:/dev/NewfoundExile/evidence/warrior-f6-seven/。正式測試入口僅新增 verify_warrior_f6。
- 開啟獨立四轉劍士試玩視窗。未自動操作實體 F6，未跑全套或逐招重測 Q、E、R。沒有修改正式遊戲生怪、技能、存檔格式或素材。

## 紀錄 LOG-062｜2026-12-20｜WP-013｜REVIEW

逐格審查 `D:/dev/遊戲素材/角色/職業角色/劍士/動作/劍士動作修正版` 全部 26 份預覽圖與 864 張身體圖／1,728 張特效圖，檢出女劍士 3 處異常：① 北向普攻三段連斬第 24～31 幀誤為正面站姿；② 南向 Q 橫掃第 18～25 幀收招反手朝左且左手殘留鞘口；③ 東西向 Q 橫掃第 18～33 幀劍尖於畫布邊緣裁切並在對側出現捲繞浮島。依負責人指示保留原資料夾不變，於旁建立 `劍士動作修正版_v2` 逐格修復並重建預覽圖，自動掃描 `V2_AUDIT_ISSUES=0` 且目視通過。

以 `tools/import_warrior_actions_v2.py` 匯入全部 4 組素材並依 DEC-355 接線：
- 普攻粉紅三段連斬：男女四向 `assets/characters/v2/warrior/{male,female}_sword_combo/`（各 32 張去重 110×99 PNG）與 `SK-WAR-BASIC` 四向粉紅特效（E/W/S `z=6`、N `z=3`），1.2 秒連段窗循環 `combo1 -> combo2 -> combo3 -> combo1`，維持 0.30 秒間隔與 0.10 秒命中，不改既有 `warrior/{male,female}_sword/attack_*`。
- Q 拔劍橫掃（`SK-WAR-02`）：男女四向 6 姿勢更新至 `70/50/50/90/90/70 ms`（總長 420 ms、第 4 姿勢於 170 ms 命中並停留 90 ms）與 33 幀藍白同步特效 `sweep_front_<e|w|s>`／`sweep_back_n`，保留 270 度扇形、145 px 半徑、2.0 倍傷害與 1.5 秒冷卻。
- W 金色旋風斬（`SK-WAR-01`）：新增 `whirl12_0..11` 12 角度順暢旋轉並同步更新 8 向蓄勢／收劍，搭配 24 幀 `gold_back`（`z=3`）與 `gold_front`（`z=6`）隨起始朝向對齊刀尖，保留 7 秒旋轉、0.32 秒／圈、1.8x／0.7x 與手動／自動邏輯。
- 怪物受擊特效（`HitSpark`）：更新為 12 幀 × 30 ms（`0.36 s`），新增 `normal_flipped`／`crit_flipped` 並於連續受擊間正反交替；精簡模式定格於第 3 幀爆發星芒。
- 劍士特效圖集統一採 1:1 像素密度（110×99），總 RGBA 記憶體 `7.53 MB`（低於 `12 MB` 上限）。

測試與實機證據（Windows 本機、Godot 4.7.2、`tools/run_all_checks.ps1 -Only`）：
- `verify_warrior_actions_v2` 24/24 PASS、`verify_skill_vfx` 20/20 PASS、`verify_warrior_flame_sweep` 60/60 PASS、`verify_warrior_strikes` 181/181 PASS、`verify_basic_attacks` 217/217 PASS、`verify_warrior_whirlwind` 207/207 PASS、`verify_armed_sets` 354/354 PASS、`verify_motion_grip` 2496/2496 PASS、`verify_engine_skills` 212/212 PASS、`verify_warrior_f6` 7/7 PASS、`verify_save_v3` 52/52 PASS（以上皆 0 失敗、0 腳本錯誤）。
- `verify_art_paths` 100 checks 中 `import_warrior_actions_v2.py` 通過；唯一失敗項目為 `origin/master` 既有的 `make_motion_sheet.py`，本輪未改動該檔。
- 另順帶修正 `verify_basic_attacks.gd` `_test_shadow()` 因 `origin/master` 改由 `skill_executor._tick_shadow_hits` 驅動卻未推進物理步的測試陳舊問題。
- Forward+ 實機渲染（NVIDIA GeForce RTX 4060 Laptop GPU）擷取 12 張男女普攻三段（含女北向背影下砸）、Q 橫掃命中與收招（含女東向劍尖與女南向右手收招）、W 金色旋風斬與怪物正反斜斬暴擊截圖，逐張目視確認對位、前後圖層與修圖結果無異常。
- 尚未驗證／風險：未執行 `tools/run_all_checks.ps1` 全套 45 支腳本，亦未人工操作鍵鼠連續試玩手感。存檔格式、技能冷卻與戰鬥傷害公式均未變動。

## 紀錄 LOG-063｜2026-12-20｜WP-014｜REVIEW

依負責人於 `play_warrior.gd` 實機試玩後之回饋與核准計畫（DEC-356），調整新接入的三組劍士動作節奏、恢復 W 外圈大旋風特效並將旋風斬全面轉為順時針：
- Q 拔劍橫掃（`SK-WAR-02`）：6 姿勢時長由 `70/50/50/90/90/70 ms`（`420 ms`）放慢至 `130/130/100/160/150/130 ms`（`800 ms`），`hit_sec` 調為 `0.36 s`、`recover_sec`/`action_unlock_sec` 調為 `0.80 s`、`body_clip_hit_hold_sec` 調為 `0.16 s`，33 幀藍白特效時間戳同步拉開至 `0..800 ms`（命中於第 12 格 `360 ms`），拔刀出鞘姿勢清晰可見。
- W 旋風斬（`SK-WAR-01`）：`tick_interval_sec` 由 `0.32 s` 放慢至 `0.48 s`（`windup_sec` `0.18 s`、`recover_sec` `0.22 s`、`SPIN_TAIL_FRAME_SEC` `0.06 s`）；`import_warrior_actions_v2.py` 將 12 向身體圖與 24 幀金色刀光水平鏡射為順時針，並將金色刀光升至 `220×198`（2 倍解析度）＋增亮加飽和（總劍士特效記憶體 `8.45 MB < 12 MB`）；`skill_vfx.gd` 新增 `"flip_x": true` 支援，使既有的 `216 px` 外圈旋風（`spin_back` `z=2`、`spin_front` `z=12`）與內圈金色刀光（`gold_back` `z=3`、`gold_front` `z=6`，`scale: 0.65`）同步以順時針雙層呈現；`skill_executor.gd` `SPIN_DIRS` 改為 `["s", "sw", "w", "nw", "n", "ne", "e", "se"]` 且 `_spin_hits()` 改為順時針掃描。
- 劍士普攻三段連斬：`item_db.gd` `warrior.atk_cd` 由 `0.30 s` 調至 `0.42 s`，`combat_config.json` `basic_attack.hit_sec.warrior` 由 `0.10 s` 調至 `0.15 s`，`player.gd` `BASIC_COMBO_SPECS` 放慢至 `0.48 / 0.44 / 0.82 s`（連段窗 `1.5 s`）。E 躍擊與 R 震地不變。

測試與實機證據（Windows 本機、Godot 4.7.2、`tools/run_all_checks.ps1 -Only`）：
- `verify_warrior_actions_v2` 24/24 PASS、`verify_skill_vfx` 20/20 PASS、`verify_basic_attacks` 217/217 PASS、`verify_warrior_flame_sweep` 60/60 PASS、`verify_warrior_strikes` 181/181 PASS、`verify_warrior_whirlwind` 207/207 PASS、`verify_armed_sets` 354/354 PASS、`verify_motion_grip` 2496/2496 PASS、`verify_engine_skills` 212/212 PASS、`verify_warrior_f6` 7/7 PASS、`verify_save_v3` 52/52 PASS（全部 11 支 0 失敗、0 腳本錯誤）。
- Forward+ Vulkan 實機渲染（NVIDIA GeForce RTX 4060 Laptop GPU）於 `wild_red_rock_1` 擷取 8 張對照圖，目視確認 Q 橫掃 `150 ms` 拔刀出鞘、`370 ms` 藍白橫掃、`560 ms` 收招，以及 W 旋風斬雙層特效（外圈 216 px 火焰環＋內圈 2 倍增亮金色刀光）於男女角色皆清晰呈現並依序 **南 → 西 → 北 → 東（順時針）** 旋轉。
- 尚未驗證／風險：待負責人於 `play_warrior.gd` 再次實玩確認新節奏與雙層旋風視覺；未執行全套 45 支腳本。存檔格式、技能冷卻與傷害倍率均未變動。

## 紀錄 LOG-064｜2026-12-20｜WP-015｜REVIEW

依負責人第二輪實機試玩回饋（DEC-357），重做 Q 拔刀橫掃 33 幀連續動作以消除重複靜止格，並收束 W 外圈火焰貼近刀鋒：
- Q 拔刀橫掃素材重做（`D:/dev/遊戲素材/角色/職業角色/劍士/動作/劍士動作修正版_v2`，原始 `劍士動作修正版` 完整保留未動）：為男女 `E_東`／`S_南`／`N_北` 補齊 6 組中間姿勢（起手下蹲、半拔刀出鞘、出鞘蓄勢、揮擊中段、收招過渡、站定緩衝），共 12 組完整姿勢（72/72 格自動審核 0 警告、0 紫邊、鞋底鎖定 `y=510`），同步清除女劍士東向原稿左側殘留劍尖並統一女劍士南向收招髮髻位置；套用腳底固定之微幅重心與衝刺漸變產出 33 張連續幀並鏡射 `E_東 -> W_西`，重建全 8 組 `preview.png` 與 `preview.gif`。
- 遊戲內匯入與同步：`tools/import_warrior_actions_v2.py` 改為匯入全部 33 幀（`warrior/{male,female}_sword_sweep/` 各 132 張 `110×99` PNG），每格時長對齊 `starts_ms`（前 12 格合計 `360 ms`、後 21 格合計 `440 ms`，總長 `800 ms`）；`data/config/skills_config.json` 將 `SK-WAR-02` 設為 `body_clip_hit_frame = 12`、`body_clip_hit_hold_sec = 0.0`，角色與 33 幀藍白特效全程 1:1 鎖步推進無卡停。
- W 旋風斬外圈火焰收束：`data/config/skill_vfx.json` 將 `SK-WAR-01.spin_back` 與 `spin_front` 加上 `"scale": 0.48`，使火焰核心精準貼合 36 px 刀尖位置與內圈金色刀光融合；傷害半徑 `108 px` 與順時針判定不變。

測試與實機證據（Windows 本機、Godot 4.7.2、`tools/run_all_checks.ps1 -Only`）：
- `verify_warrior_actions_v2` 24/24 PASS、`verify_skill_vfx` 20/20 PASS、`verify_basic_attacks` 217/217 PASS、`verify_warrior_flame_sweep` 60/60 PASS、`verify_warrior_strikes` 181/181 PASS、`verify_warrior_whirlwind` 207/207 PASS、`verify_armed_sets` 354/354 PASS、`verify_motion_grip` 2496/2496 PASS、`verify_engine_skills` 212/212 PASS、`verify_warrior_f6` 7/7 PASS、`verify_save_v3` 52/52 PASS（全部 11 支 0 失敗），另以 `Godot --headless --path . --quit` 確認 0 啟動錯誤。
- Forward+ Vulkan 實機渲染（NVIDIA GeForce RTX 4060 Laptop GPU）於 `wild_red_rock_1` 擷取 13 張實機截圖（男東向 Q 80/230/340/370/460/600 ms、女南向 Q 230/460/600 ms、男女 W 順時針貼刃火焰），逐張目視確認拔刀出鞘、中段揮擊、收招連續過渡與貼刃外圈火焰皆清晰無紫邊。
- 尚未驗證／風險：待負責人於 `play_warrior.gd` 實玩驗證新 33 幀連續手感與貼刃旋風火焰；未執行全套 45 支腳本。存檔格式、技能冷卻與傷害倍率未變動。
## 紀錄 LOG-065｜2026-12-21｜NIN-V78｜REVIEW

依 DEC-358 與素材庫 v78 規格接入忍者普攻三連斬、Q 雙重打擊、W 分身斬、E 影刃突襲、R 閃現打擊及分身連動 11 組演出。接手 Codex 在 `codex/ninja-v78` 工作樹未提交的實作（負責人指示停用 Codex 後接手），改在 `claude/ninja-v78` 分支繼續。

- 架構：每次施放記錄施放編號、刀次、來源、目標與預定時點，依戰鬥時間逐一處理本幀跨過的事件（`skill_executor.gd` 的 `_start_ninja`／`_tick_ninja`），演出由 `ninja_dash_fx.gd` 依同一時鐘播放，不決定傷害。命中紀錄在 `ninja_log`（時間、來源、目標、傷害、暴擊、回血、無敵）。
- 本輪修正：① 分身追擊與擊中特效改以「命中成立」判定，有效傷害只用於吸血（原本以 hp 差判定，無 hp 變化的目標會漏追擊）；② 吸血按實際損失生命計，同次施放小數餘數累計，三刀分身 1.5＋1.5＋2 回 5 點；③ 忍者命中不再疊加通用金色火花，改由擊中.png、X 斬、Thousand Cuts 表現；④ 分身改為半透明深色內身、實心青綠描邊與發光雙眼，靈魂分裂只亮描邊；⑤ shadow-clone-sheet 黑煙轉為青綠發光煙；⑥ E 圖示縮為 256 × 256；⑦ 實機截圖腳本改在執行期載入怪物腳本並輸出到 `tools/evidence/ninja_v78/`。
- 新增 `tools/verify_ninja_v78_acceptance.gd`（18 項）：速查表數值、低特效與 15 FPS 下傷害／吸血／時點不變、六刀各播一次擊中.png 且無通用火花、揮空無特效。
- `tools/run_all_checks.ps1 -Suite unit` 45 支：39 支首輪通過，含 verify_ninja_skills 121、verify_ninja_double_strike 440、verify_ninja_skills_polish 150、verify_ninja_shuriken_art 40、verify_ninja_v78_acceptance 18、verify_basic_attacks 209、verify_engine_skills 212、verify_save_v3、劍士與槍騎兵全部。首輪失敗 6 支：E 圖示尺寸（已修，重匯入後通過）；verify_core_config、verify_combat_math、verify_login_flow、verify_equipment_7slots 為計時門檻，機器負載高時超標，單獨重跑全數通過（例：resolve_hit p50 45.8 ms、login 381.9 ms），乾淨 master 同時段亦通過；verify_art_paths 為 master 既有 `make_motion_sheet.py` 字型路徑問題，與本變更無關。
- 實機：Godot 4.7.2 視窗模式、RTX 4060 Laptop、赤岩峽谷 I，`tools/run_all_checks.ps1 -Only capture_ninja_skills_polish` 以戰鬥時鐘逐格截取 11 組演出（男女兩列）及普攻 8 向、Q／E／R 8 向瞄準，共 222 張，命中紀錄寫入 `tools/evidence/ninja_v78/combat.json`。截圖腳本手動推進時鐘、不推進 Tween，敵人受擊閃白在圖中會停留，實際遊戲為 0.07 秒。
- 未驗證：負責人親手試玩（鍵盤滑鼠實操、自動戰鬥長時間）、密集敵群效能、各職業以外的武器類別套用忍者普攻、多次連續轉移的實機畫面（僅自動測試覆蓋）。

### LOG-066｜2026-12-21｜WP-NIN-01｜REVIEW
以 PR #49 bbd99b64 和 master 3b06f288 為基準。男劍士四向普攻共 204 幀，內嵌斬光，三段各 12、10、29 幀。忍者 Q/W/E/R 冷卻為 1.25、7.5、2.5、4.5 秒。未調整存檔結構。見 DEC-359。

Godot 4.7.2 匯入無錯誤。隔離存檔執行 tools/run_all_checks.ps1 -Only verify_warrior_actions_v2,verify_basic_attacks,verify_engine_skills,verify_ninja_v78_acceptance,verify_ninja_double_strike,verify_ninja_shuriken_art,verify_ninja_skills，依序通過 26、209、213、18、440、40、121 項，無失敗。待實機確認收招與腳底對位。

### LOG-067｜2026-12-22｜TOOL-004｜REVIEW
負責人核准的設定檢查結果。只改規則、文件與一個工具設定，未改遊戲程式、素材與存檔格式。
- `tools/art_library.json`：素材庫改為 `D:/dev/遊戲素材`。修改前 `art_paths.art_dir()` 回報資料夾不存在並停止。
- `CLAUDE.md`、`AGENTS.md`、`docs/START_PROMPT.md`：`DEVLOG.md`、`docs/DECISIONS.md` 改為只讀相關段落；`CLAUDE.md` 另修正 Godot 執行檔、天空之城、行數與證據位置。
- `docs/ART_PIPELINE.md`、`docs/ART_PROMPTS_WILD_MAPS.md`：更新素材庫位置。
- 測試（Windows、Godot 4.7.2）：`run_all_checks.ps1 -Only verify_art_paths` 102 項，101 項通過、1 項失敗：`make_motion_sheet.py` 第 37 行寫死 `C:/Windows/Fonts/`。該檔與 `origin/master` 相同，本輪未修。`art_paths.art_dir()` 可找到新素材庫。副本未匯入貼圖，未跑其他測試。
- 未驗證：沒有實際重新匯入素材；`capture_ninja_skills_polish.gd`、`capture_visual_evidence.gd` 的預設輸出位置沒有改。見 DEC-360。

## 紀錄 LOG-068｜2026-12-20｜MOTION-2｜REVIEW

依 DEC-361 把槍騎兵 Q/W/E/R 接上動作時間軸，並匯入 72 張新動作格（男女 × 東西南北）。Q 換提膝伸展格並前衝 40 px，W 兩段壓低蓄力、命中後前衝 28 px，E 舉槍召風後飄浮 10 px，R 雙數輪換刺姿 2 並左右交替前傾。背層、殘影與特效跟著 BodyRoot。

- 從 origin/master 87a3fbbd（含 #39、#40）開分支。素材實際位置是 D:/dev/遊戲素材/…（D:/Gemini/遊戲素材 沒有槍騎兵），以絕對路徑匯入。
- Godot 4.7.2 headless、隔離 APPDATA、每支 290 秒上限：verify_lancer_skills_polish --part=1 93/93、--part=2 60/60、verify_skill_motion 133/133、verify_motion_grip 2496 姿勢 0 失敗、新增 verify_lancer_motion 37/37；headless 載入無腳本錯誤。
- 測試調整：verify_lancer_skills_polish 改以 POSES 釘住每招實際顯示的動作與格（含 R 雙數輪），Q／W 允許前衝移動腳底，E 的「身體抬起」改看動作時間軸實際抬升；verify_skill_motion 的「槍騎兵尚無 motion」改為四招 motion 皆有效。
- 視窗實機截圖（男女各 8 張＋總表）在 D:/dev/NewfoundExile/evidence/lancer-motion/，以 tools/capture_lancer_motion.gd 產生。試玩：tools/play_lancer_motion.cmd（存檔 user://playtest_lancer_motion*.json）。
- 未測：人工手感試玩、全套 run_all_checks、自動戰鬥長時間實戰、其他職業回歸（未改動）。
- 2026-12-20 審查修正（PR #48）：①Q 貫穿線起點改為施放當下的位置，前衝不再把手動射程拉到 175 px 以上（正東 120／135 px 中、145／175 px 不中，與 base 相同）；②Q、W、E 的 motion 改 `move: "free"`，`locks_movement()` 時序回到 base（Q、E 不鎖，W 只鎖集氣 1000 ms），原紀錄「E 鎖到 280 ms」作廢；③verify_lancer_motion 新增 Q 射程、Q/E/W 走路鎖時序與中斷後無傷害斷言，41/41。DEC-361 同步更正。
- 2026-12-22 合入 master（#49～#52）：衝突只在 DEVLOG、DECISIONS、PROGRESS_LOG、TASK_BOARD，兩邊條目都保留；DEC-355、LOG-062 已被 WP-013 使用，本任務改為 DEC-361、LOG-068。合併後重跑：verify_lancer_motion 41/41、verify_skill_motion 133/133、verify_lancer_skills_polish 93/93 與 60/60、headless 載入無腳本錯誤；verify_motion_grip 與全套 run_all_checks 未重跑。

## 紀錄 LOG-069｜2026-12-22｜CLEAN-002｜REVIEW

依 DEC-362 把 `tools/evidence/` 搬到 repo 外的 `D:/dev/NewfoundExile/evidence/`。未改遊戲程式、美術素材與存檔格式。

- 搬移：234 個檔、107,810,492 bytes，保留子資料夾結構。逐檔比對 SHA-256，234 個全部相符後才 `git rm`；清單在 `evidence/_from_repo_manifest.sha256`。其中 13 個檔（`lancer_skills_polish/` 的 12 張截圖與 `sheet.png`）和外部同名檔內容不同，改放 `evidence/_from_repo/lancer_skills_polish/`，外部原檔未動。
- 腳本：新增 `tools/evidence_paths.json`、`tools/evidence_paths.gd`；`capture_ninja_skills_polish.gd`、`capture_visual_evidence.gd`、`capture_monster_motion.gd` 的預設輸出改為 `<主題>/<日期_時間>/`。`capture_monster_motion.gd` 原本用 `res://../evidence`，在 worktree 中會寫錯位置，一併修正。其他截圖腳本的輸出位置由參數指定，預設不寫進 repo，未改。
- 文件：`AGENTS.md`、`CLAUDE.md` 寫明證據不進 repo；既有紀錄（`DECISIONS.md`、`DEVLOG.md`、`PROGRESS_LOG.md`、`TASK_BOARD.md`、`ART_PIPELINE.md` 的舊條目與舊開發日誌）依「只新增不改」保留原文，其中的 `tools/evidence/<路徑>` 現在位於 `D:/dev/NewfoundExile/evidence/<路徑>`，`lancer_skills_polish/` 則在 `evidence/_from_repo/lancer_skills_polish/`；對照見 DEC-362。
- 測試（Windows、Godot 4.7.2 headless）：新增 `verify_evidence_paths` 123/123；`verify_art_paths` 107 項有 1 項失敗，是 LOG-067 已記錄的 `make_motion_sheet.py` 寫死字型路徑，本輪未修。headless 載入無腳本錯誤。三支截圖腳本以 headless 執行，都在新位置建立資料夾，repo 內沒有產生證據檔；另以一次性腳本確認 PNG 可寫入預設位置。測試用資料夾已清除。
- 未驗證：headless 沒有畫面可擷取，三支截圖腳本沒有實際拍出圖（`capture_ninja_skills_polish`、`capture_monster_motion` 因此結束碼為 1）；全套 `run_all_checks` 未跑。

## 紀錄 LOG-070｜2026-12-22｜CLEAN-001｜REVIEW

依 DEC-363 刪除沒有引用的舊美術、死函式與退役工具。遊戲數值、玩法與存檔格式未改。

- 刪除 934 個檔、3,014,634 bytes：巢狀 `unarmed/` 915 檔、`weapon_icon.png` 與 `class_sword.png`（含 `.import`）8 檔、工具 11 檔。另刪 8 個函式，以及 `import_all_assets.gd` 產生 `class_sword.png` 的段落。
- 合併主線（#39～#52、#54）：衝突只有 `CLAUDE.md` 的證據說明（以主線為準，拿掉已刪除的腳本）與主線改過的 `capture_visual_evidence.gd`、`record_showcase_20261205.gd`（確認沒有引用後維持刪除）。
- 在 `origin/master` 0916903c 上重查 `res://` 路徑、檔名、`uid://`、場景與資源、autoload、JSON、字串拼接路徑與字串呼叫：清單內項目都沒有引用，沒有項目需要還原。
- 測試（Windows、Godot 4.7.2 headless、存檔隔離）：全套 48 支在合入 #54 前跑完（`verify_lancer_skills_polish` 分兩段），41 支通過、7 支失敗。#54 只改工具與文件，合入後單獨重跑這 7 支與 `verify_evidence_paths`、`verify_scene_art`：`verify_save_v3`、`verify_warrior_flame_sweep` 與新增的兩支通過；`verify_core_config`、`verify_combat_math`、`verify_login_flow`、`verify_equipment_7slots` 各有 1 項計時門檻未過，`verify_art_paths` 有 1 項失敗（`make_motion_sheet.py` 寫死字型路徑）。這 5 支在 `origin/master` 同樣條件下失敗在相同的檢查項目。
- 重新匯入後，登入畫面與主場景 headless 載入沒有缺資源或腳本錯誤。
- 實機截圖在 `D:/dev/NewfoundExile/evidence/cleanup_batch1/`：天空之城機器人（職業與等級由截圖腳本指定）、六職業與初心者、三個舊職業、武器圖示，都沒有佔位圖。
- 未驗證：人工試玩；刪減後的 `import_all_assets.gd` 沒有實際重新匯入素材。

## 紀錄 LOG-074｜2026-12-22｜SKY-GARDEN-SPEC（REVIEW）

補入[皇家花園正式規格](SKY_ROYAL_GARDEN.md)與晨曦、暮光參考圖，記錄 DEC-367、A-047。文件審查核對連結及圖檔來源。後續依專章驗證橋口格網、池邊互動、長椅與特效，不變更現行存檔或功能。

## 紀錄 LOG-071｜2026-12-12～22｜強化石掉落、強化交易與 `O` 鍛造介面（`ENH-001`～`ENH-003`、`DEC-364`）

- 任務 ID：`ENH-001`（READY → `REVIEW`）、`ENH-002`、`ENH-003`（TODO → `REVIEW`）。負責人經另一工作階段轉達：「請接著做強化石掉落加鍛造介面」。本機最初做在 WP-005 分支上；12/14 依負責人核准，捨棄與 master（PR #16、#18）重複的持武器美術改動，從最新 master（`344bc08f`）重開分支後只重新套用本批改動（`hud.gd` 與 master 新增的除錯面板並存、`run_all_checks.ps1` 清單合併）。依相依順序拆三個子任務，各有獨立驗收。
- 修改前狀況：掉率設定（`loot_config.json`）、費用函式（`SafeMath.enhance_cost`）、強化倍率與 `O` 熱鍵綁定已存在，但 ItemDB 沒有強化石、怪物不會掉、沒有強化交易，按 `O` 只顯示「PR-11 實裝面板」提示。另發現倍率是逐級迴圈（極大等級會卡住），且 +1000 以上每級加成會退回 5%。
- 實作摘要：
  - `ENH-001`：ItemDB 新增「強化石」（素材、堆疊 999、使用既有 V2 圖示 A-016）；新增 `scripts/equipment/enhancement.gd`（掉率讀設定、擲骰、生成掉落）；`slime.gd`、`slime_king.gd`、`wild_enemy.gd`、`wild_boss.gd` 在玩家方擊殺時呼叫 `Enhancement.drop_stones_at()`。
  - `ENH-002`：`Player.enhance_equipment(where, key, expected_level)`：先檢查裝備、等級、石頭與金幣，再一次扣除並更新等級與基礎屬性，最後統一發出訊號（觸發自動存檔）；`get_forge_item()`／`list_forge_items()`。`equipment_instance.gd` 倍率改分段閉式計算。
  - `ENH-003`：新增 `scripts/ui/forge_panel.gd`：`[強化]`／`[潛能重鑄]`／`[分解]` 三分頁，左側列出已穿戴與背包裝備（品質色），右側顯示 +N → +N+1、各屬性目前→下一級、強化石與金幣需求／持有、確認鈕與錯誤提示；`hud.gd` 以 `toggle_forge`（預設 `O`，可改鍵）開關，與其他視窗互斥並暫停操作。新增擷圖工具 `tools/capture_forge_panel.gd`。
  - 設定：`equipment_config.json` → `enhancement.ui_click_cooldown_sec: 0.35`。
- 驗證結果（雲端 Linux，Godot 4.7.2 headless）：
  - 新增 `tools/verify_enhancement.gd` 62/62（已加入 `run_all_checks.ps1`）：掉率 60,000 次 15.03%、1/2/3 顆 3045/2994/2980；四個費用邊界 1/100、2/200、2/200、4/400；倍率 +10=1.5、+20=2.1、+30=2.9、+40=3.9、+1000=99.9，+10 億 11 µs；野怪／BOSS／史萊姆擊殺掉落、非玩家擊殺不掉；堆疊與溢出到第二格；不足金幣／石頭不扣任何資源；重送請求拒絕；背包裝備可強化；+1 兆封頂安全拒絕；Account Save v3 存檔重開後 +2 與屬性、石頭、金幣不變；面板連點兩次只強化一次、不足時按鈕停用並提示、開著面板撿石頭會即時更新。
  - `verify_input_bindings.gd` 更新：`O` 開啟／再按關閉面板，改鍵 `K` 後同樣可開關。
  - 以 opengl3 渲染擷圖目視面板（強化前、強化後、金幣不足、重鑄分頁）。
  - 全套：合入 master `24539277`（含 PR #34）後重跑 36 支（雲端 Linux 無頭，Godot 4.7.2）：31 支 0 失敗；5 支有失敗，但在未改動的 master 上同樣失敗，與本批無關——`verify_basic_attacks` 3 項（槍兵出手時間點、忍者影分身跟打次數）、`verify_warrior_flame_sweep` 1 項（170 ms 落點）、`verify_warrior_whirlwind` 1 項（橫掃數值）、`verify_input_bindings` 1 項（左鍵點敵自動追擊：PR #34 後玩家途中觸發介面視窗而停下，master `24539277` 上重跑兩次皆失敗）、`verify_login_flow` 進世界耗時 661 ms 超過 600 ms 門檻（雲端容器較慢）。`verify_enhancement` 62/62、`verify_save_v3` 52/52。
- 回歸與存檔：存檔格式未變（`enhance_level` 與 `base_stats` 原本就在 v3 裝備欄位內）；舊存檔沒有強化石照常讀取。
- 尚未驗證／風險：未於 Windows 實機操作；+41 以上「高強化光效」未做；`[潛能重鑄]`／`[分解]` 僅暫代說明（待 `AFX-001`～`003` 與分解任務）；外部鏡像 `../開發日誌/` 位於負責人本機，本輪未同步。
- 2026-12-22 收尾（PR #33，合入 `origin/master` 84e081db，含 #48、#53、#54）：
  - 衝突在 `run_all_checks.ps1`、`DECISIONS.md`、`PROGRESS_LOG.md`、`DEVLOG.md`，兩邊條目都保留，重複的 `DEC-342` 只留一份。本任務改用 `DEC-364`、`LOG-071`；三條強化規則由負責人核准。
  - `capture_forge_panel.gd` 改寫到 `EvidencePaths.new_run_dir("forge_panel")`，解析度 1920×1080，並加拍強化石不足與分解分頁。
  - 新增 `verify_forge_mid_cast.gd`：劍士 `W`（起手、旋轉中）與槍騎兵 `Q`／`W`／`E`／`R` 施放途中按 `O` 並強化武器，男女各測「中斷前同一步」與「中斷後」兩種時機。技能都被中斷，不殘留施放狀態，視窗開著時不再命中（`E` 已生成的龍捲風除外，沿用原規則）；身體圖、手持武器與鏡頭回到施放前，關閉視窗後可再次施放並命中。遊戲程式不需修改。
  - 新增試玩 `play_forge.cmd`（`play_forge.gd`），存檔為 `user://playtest_forge*.json`；`F4` 切換材料充足／強化石不足／金幣不足。
  - 測試（Windows、Godot 4.7.2 headless）：`verify_forge_mid_cast` 353/353、`verify_enhancement` 62/62、`verify_input_bindings` 58/58、`verify_save_v3` 52/52、`verify_evidence_paths` 122/122；headless 載入無腳本錯誤。
  - 截圖：`D:/dev/NewfoundExile/evidence/forge_panel/20261222_145916/`。
  - 未驗證：全套 `run_all_checks` 未重跑；人工試玩；劍士與槍騎兵以外的職業在施放中強化。

### LOG-072｜2026-12-22｜SKY-DUAL-03 雙城場地與安全橋（DEC-365）

- 沿用第一城存檔識別，建置四座練功浮島與第二城四座大型 Boss 扇區。廣場各 208 格可走，四區各 416／624 格。兩城合計 8 座斜橋，兩端各保留 8 × 6 格淨空。同步調整小地圖、碰撞、安全判定、投射物及機器人路徑。
- 日間及夕照背景搭配懸空花園、地標、瀑布與地紋。實機截圖在 `D:/dev/NewfoundExile/evidence/sky_dual_03/20261222_155231/`。透過 `$env:SKY_DUAL_CAPTURE="1"` 及 `./tools/run_all_checks.ps1 -Only verify_sky_dual` 重現。
- Godot 4.7.2 隔離存檔測試 12 組通過 11 組。雙城含截圖 8490/8490、無畫面 8486/8486。另通過 bots、base_regression、safe_zones、camera_portal_scale、asset_integration、ux_and_six_jobs、save_v3、wild_monsters、enhancement、skill_motion。
- verify_combat_math 86/87，唯一失敗為一萬次 resolve_hit 的中位時間 176.086 ms，單跑 106.018 ms，再測 164.797 ms，門檻 50 ms。未修改公式或門檻，未跑全套。
- 待負責人目視及試玩確認。僅由驗證場景切入第二城，風晶、復活標記目前只保留位置。未啟用雙城怪物、Boss、解鎖、跨城傳送及重登規則。

### LOG-073｜2026-12-22｜SKY-DUAL-04 練功與帳號解鎖（DEC-366）

- 接續已核准的 PR #55 地圖。第一城四島各 6 隻一般怪、1 隻精英。以出生區限制追擊與補怪。一般怪脫戰回原位補滿，精英每秒回復 5%。實際平衡待試玩。
- 帳號層依四區記錄討伐並立即保存。沿用角色召喚物歸屬，不接受 AI 冒險者代打。中央風晶列出缺區、永久解鎖狀態及 Lv.60 需求。保留登入前舊模式的練功功能，只有帳號角色可記錄進度。
- Godot 4.7.2 透過 `./tools/run_all_checks.ps1 -Only` 分批通過 10 組。verify_sky_training 含截圖 160/160、無畫面 157/157，verify_sky_dual 8490/8490、無畫面 8486/8486，verify_save_v3 67/67。另通過 verify_safe_zones、verify_bots、verify_base_regression、verify_camera_portal_scale、verify_wild_monsters、verify_ux_and_six_jobs、verify_asset_integration。
- 初測修正型別、舊純城鎮斷言、測試載入時機及退橋後物理更新順序。實測隔離帳號換角、重建主場景從磁碟重讀、重複討伐、舊資料與獨立帳號，未手動重啟客戶端或跑全套。上階段戰鬥公式效能未重測。
- 設 `$env:SKY_DUAL_CAPTURE="1"` 再執行 `./tools/run_all_checks.ps1 -Only verify_sky_training`。截圖在 `D:/dev/NewfoundExile/evidence/sky_training_04/20261222_160545/`。未啟用跨城傳送、復活與重登新規則或第二城 Boss。

### LOG-075｜2026-12-23｜SKY-GARDEN-01 雙城皇家花園整合（A-047、DEC-367）

- 兩城廣場接上 A-047 素材：雙層噴泉與懸浮風晶、四座弧形花壇、花藤涼亭、兩張長椅、左右天馬、補給與旅行 NPC 道具，加上 8 種環境動態。第一城藍白，第二城粉紫與暖金燈光。造景由 `scripts/sky_garden.gd` 產生。
- 水池半徑 64 px 與花壇石槽不可穿越，花草可穿越，機器人路徑同步避開。長椅按互動鍵坐下，移動、攻擊、技能、跳躍、受傷、傳送或換場景時起身，沒有額外恢復或屬性。坐姿為 14 張單張靜態圖，沒有起身過渡動作。
- 天馬、花盆、拱門與長椅原本壓到橋口 8 × 6 格淨空，已移開。拱門柱、長椅與天馬沒有碰撞，規格只要求水池與石槽阻擋。
- 新增 `verify_sky_garden`（無畫面 269 項、含截圖 273 項）與試玩腳本 `play_sky_garden.gd`。新增 `docs/.gdignore`，避免 Godot 匯入文件圖片。
- 測試（Windows、Godot 4.7.2、存檔隔離）：全套 53 支，47 支通過、6 支失敗。
  - `verify_core_config`、`verify_combat_math`、`verify_login_flow` 各 1 項計時超過門檻，`verify_art_paths` 1 項是 `make_motion_sheet.py` 寫死字型路徑。這 4 支在沒有花園改動的程式上也失敗在相同項目，本輪未修。
  - `verify_warrior_flame_sweep` 在全套中失敗 1 項，單獨重跑 60/60 通過，不穩定的原因未查。
  - `verify_skill_motion` 失敗 1 項：移除舊燈後，測試改挑到另一個走道邊緣，關閉碰撞時剛好壓線，浮點誤差約 0.0005 px。遊戲有碰撞時，抽查的 24 個邊緣都提早約 2 px 停下。測試改為容許 0.01 px，未改遊戲程式。
  - 修正後重跑 `verify_skill_motion` 133/133、`verify_sky_garden` 269/269、`verify_sky_dual` 8846/8846、`verify_sky_training` 157/157，全數通過；全套未再重跑。
- 截圖在 `D:/dev/NewfoundExile/evidence/sky_garden/20261223_095516/`，地標、配置與花色和核准圖相符。開關特效的畫面時間都約 16.7 ms，但受 60 FPS 上限限制，只能確認沒有低於 60 FPS。
- 未驗證：人工試玩、坐姿與特效的美術確認、較低階裝置的流暢度。第二城風晶仍顯示原有的「嵌入碎片」，沒有更動。存檔格式未改。

### LOG-076｜2026-12-23｜SKY-GARDEN-01 負責人確認完成

- 負責人試玩後同意合併，PR #58 已合併進 `master`（973abbe8），任務狀態改為 `DONE`。PR #55、#56、#57 的內容一併合併，`SKY-DUAL-04` 維持 `REVIEW`。
- 試玩視窗正常結束，沒有錯誤訊息。紀錄中沒有切換到第二城的訊息，第二城以自動測試與截圖為依據。
- 本次只改文件，未重跑測試。規格驗收清單中未勾選的項目維持原狀。

### LOG-077｜2026-12-23｜SKY-GARDEN-02｜雙城皇家花園第二輪修整規格（DEC-368、A-047）

依兩張定案圖、兩城全景及右椅近景整理五階段修整順序。先修平台與天馬，再調整花壇、噴泉和服務區，接著補光影、外緣與動態，最後比對同視角畫面及驗證動線。列明可沿用圖檔、隔離測試與交付證據。第一輪整合維持完成。本輪只更新文件，後續實作為 READY，未更動遊戲或素材，未執行遊戲回歸。

### LOG-078｜2026-12-23｜SKY-GARDEN-02｜第二輪美術修整實作（DEC-369、A-047）

- 五階段依序完成，全部沿用既有素材，沒有新增圖片。
  - 平台與天馬：北側長椅、拱柱與涼亭階梯都有連續石面，天馬外移到獨立承台，中央露出瀑布。承台只是造景，屏障與可行走格不變。
  - 花壇、噴泉、服務區：花壇加厚加密並加大斜度，水柱加寬並有落水波紋，兩側道具分開擺放。石槽圖片原本比碰撞低約 16 至 18 px，改為移動圖片對齊，碰撞未改。
  - 光影：新增 `scripts/sky_garden_shade.gd`，晨曦短影、暮光朝右下的紫灰長影，影子不會落進橋口。調低風晶、NPC 與傳送點燈光，消除東側與南側過亮。
  - 外緣與動態：兩側平台、南側承台補垂吊花藤與花簇，蝴蝶、落花與羽翼閃光跟隨新位置。
- 長椅外移到 (±80, -322)，互動距離改從椅前 20 px 起算，原有站位仍可坐下。坐姿加上隨座位的影子。
- 測試（Windows、Godot 4.7.2、存檔隔離）：全套 54 支，49 支通過、5 支失敗。`verify_sky_garden` 4383/4383、新增 `verify_sky_walk` 64/64、`verify_sky_dual` 8846/8846、`verify_sky_training` 157/157。
  - `verify_sky_garden` 新增橋口 8 × 6 格逐像素淨空、石槽對位、承台封閉、交易與旅行介面開關、動態檢查。`verify_sky_walk` 以實際按鍵往返 8 座橋、繞池並走到兩側 NPC。
  - 失敗的 `verify_core_config`、`verify_combat_math`、`verify_login_flow`、`verify_equipment_7slots`（計時門檻）與 `verify_art_paths`（字型路徑）改用修改前的程式重跑，同樣失敗在相同項目，修改前後數值相近。
- 效能（RTX 4060 Laptop，不限幀率，1672 × 941）：修改後第一城開／關特效 3.00／2.53 ms，第二城 2.49／2.13 ms。修改前分別為 2.13／2.12 與 2.20／2.10 ms。
- 對照頁：`D:/dev/NewfoundExile/evidence/sky_garden/20261223_SKY-GARDEN-02_compare/index.html`，含兩城各 8 個視角三欄對照與動態片段。
- 與定案圖仍有差異：天馬、長椅較靠中央且天馬較低，因為定案圖的位置會壓到橋口淨空。NPC 沿用遊戲既有角色。晨曦地面比定案圖略灰。
- 未驗證：人工試玩與美術確認、較低階裝置。第二城旅行 NPC 只提示經風晶返回，屬既有規則。存檔格式未改。

### LOG-079｜2026-12-23｜SK-CD-HALF-02｜四職技能冷卻減半（DEC-370）

- 直接改 `data/config/skills_config.json` 的 16 個 `cooldown_sec`（以 `cbef52bc` 原值減半，槍連擊 6→3）。劍士、忍者、魔法彈、冰霜彈與所有 `cooldown_trigger` 不變，沒有全域倍率。逐招數值見 DEC-370。
- 顯示：召喚物離場訊息改一位小數（`skill_executor.gd`）。HUD `Q` 提示原本只顯示一位小數，1.25、1.75 會被四捨五入，改為最多兩位、去掉尾端 0（`hud.gd`）。自動戰鬥、AI 冒險者與技能說明沒有寫死的職業技能冷卻，未改。
- 新增 `verify_skill_cooldowns`（53 項）：26 招的冷卻與起算規則、HUD 與離場訊息、16 招實際施放後擋到冷卻結束才能再放，以及龍捲風、蔓藤地獄兩個並存時的結算與清除。`verify_engine_skills`、`verify_lancer_skills_polish` 改為新值。
- 測試（Windows、Godot 4.7.2、存檔隔離）：全套 55 支，50 支通過、5 支失敗。`verify_core_config`、`verify_combat_math`、`verify_login_flow`、`verify_equipment_7slots` 是計時超過門檻，`verify_art_paths` 是 `make_motion_sheet.py` 的固定路徑。同 5 支在乾淨 master `9d637c08` 上失敗在相同項目。
- 重疊（同一支測試內比較一個與兩個）：龍捲風一個 20 跳、兩個 40 跳，每跳傷害相同。蔓藤地獄兩片實測 20 跳、每跳 14、共 280，束縛取較長者；一片的 140 是由每跳 14 × 10 跳推算，沒有另外量測總傷害。結束後沒有殘留特效，死亡時兩個龍捲風同時停止。
- 平衡基準（`bench_skill_balance`，只跑改後，105 筆，Lv.100 四轉、預設武器、未配點）：神聖守護無敵覆蓋率實測 30.0%，改前依 3÷20 秒推算為 15%。擊殺秒數與 DPS：

  | 目標 | 槍騎兵 | 機械師 | 德魯伊 | 魔法師 |
  |---|---|---|---|---|
  | 地下城史萊姆王 | 4.4 秒／156 | 3.1 秒／232 | 7.3 秒／121 | 3.8 秒／191 |
  | 天空史萊姆王 | 5.3 秒／174 | 5.4 秒／176 | 12.7 秒／100 | 6.9 秒／146 |
  | 狂暴巨熊（推估） | 848 秒／148 | 663 秒／189 | 1112 秒／113 | 680 秒／185 |
  | 蒙面刀客（推估） | 4667 秒／107 | 3413 秒／147 | 5560 秒／90 | 3257 秒／154 |
  | 骷髏魔法師（推估） | 538 秒／140 | 448 秒／169 | 757 秒／100 | 402 秒／188 |

  野外 BOSS 在 120 秒內都沒打倒，秒數由最大 HP ÷ DPS 推估。機械師、德魯伊的數字偏高，因為基準把玩家血量固定在 10 億，召喚物也跟著打不死。
- 未驗證：召喚物在場率與前後實測傷害未量測（負責人 2026-12-23 指示縮短測試，master 平衡基準與 master 全套取消）。人工試玩未做。平衡數值未另行調整，存檔格式未改。
- 證據：`D:/dev/NewfoundExile/evidence/skill_cooldown_half/`（`20261223_after_SK-CD-HALF-02/`、`20261223_231210/`、`20261223_before_master_9d637c08_rerun/`）。

### LOG-079 補記｜2026-12-24｜SK-CD-HALF-02｜審查後修正（DEC-370）

- 蔓藤地獄對 BOSS 每次施放只束縛 3 秒（新設定 `boss_root_sec`），從施放起算，跳傷不延長。沿用 `bosses` 群組判定，精英與一般怪維持 10 秒。施放訊息在打到 BOSS 時加註「（BOSS 3 秒）」。
- 召喚物離場訊息改成與 HUD 同一規則（10 秒、1.25 秒，不再是 10.0 秒），取代 LOG-079 原寫的一位小數。
- 測試與工具：`verify_skill_cooldowns` 原本永遠通過的劍士、忍者檢查改為核對實際設定，並新增真實 BOSS 的束縛測試。`verify_engine_skills` 註解改新冷卻值。`bench_skill_balance` 寫檔失敗會回傳 1，零傷害場次不再產生 -1 秒樣本（只檢查語法，未重跑基準）。
- 更正 LOG-079：單片蔓藤 140 是推算值，不是實測。
- 測試（`run_all_checks.ps1 -Only`，Windows、Godot 4.7.2、存檔隔離）：`verify_skill_cooldowns` 60/60、`verify_engine_skills` 213/213。真實狂暴巨熊兩次施放各束縛 3 秒，之後恢復移動、可放必殺，兩片重疊時中間至少有 2.8 秒可行動。`verify_skill_cooldowns` 第一次有 4 項失敗，原因是測試沒有取得 BOSS 位置，修正測試後通過，遊戲程式未改。
- 未驗證：依負責人指示未跑全套與平衡基準。故意改錯設定的反向測試延到合併後。人工試玩未做。存檔格式未改。
- 證據：`D:/dev/NewfoundExile/evidence/skill_cooldown_half/20261224_review_fixes/`。

### LOG-080｜2026-12-24｜SHIELD-001｜所有角色基礎護盾（DEC-371）

- 玩家與 AI 冒險者各有 5 層護盾，每次命中扣 1 層、不扣血。破盾放出半徑 120 px 衝擊波，把怪推開 160 px、不造成傷害，10 秒後補滿。沒破盾時停止受擊 8 秒後每 3 秒回 1 層。規則與四個待決問題的做法見 DEC-371，數值全在 `combat_config.json` 的 `shield`。
- 程式：核心 `scripts/combat/base_shield.gd`、特效 `base_shield_vfx.gd` 與三張特效圖搬自舊工作區 `base-shield`（該工作區未更動），受擊流程依現行 `player.gd` 重新套用，排在跨島、受擊無敵、技能無敵與 MISS 之後。
- 比舊版多做：衝擊波只推同一座天空島上的怪；被推開的怪滑行時不走路，原本會邊退邊追而推不到 160 px；持續傷害不再被受擊無敵擋掉；長椅上被護盾擋下也會起身。
- HUD：HP 條下方新增一列護盾格與倒數。原本放在 HP 條右邊，截圖發現倒數文字會把左上面板從 399 撐到 465 px，並壓到頂部提示列，所以改成獨立一列。
- 測試（Windows、Godot 4.7.2、存檔隔離）：貼圖匯入檢查 7747 個目標、0 個缺少。相關測試 13 支全部通過，新增 `verify_base_shield` 143/143。相關測試跑完後只改了 HUD 版面，改後重跑 `verify_base_shield` 通過。
- **整套測試沒跑完**：負責人 2026-12-24 指示提早收尾，55 支加新增 1 支中跑了 29 支後停止，25 支通過、4 支失敗。失敗的 `verify_core_config`、`verify_combat_math`、`verify_login_flow`、`verify_equipment_7slots` 都是計時超過門檻，與 `9d637c08`、`c8bfabb` 的紀錄是同一項目。其餘 27 支沒有在整套中跑，其中 6 支已在相關測試通過。
- **獨立驗收沒做**，負責人同意先合併。未驗證：人工試玩、平衡影響（依指示不做平衡基準）。
- 平衡風險：BOSS 大招也只扣 1 層；群怪至少要約 3 秒才能打破護盾；神聖守護冷卻減半後與護盾疊加，隊伍更難倒下。覺得太簡單時，先調 `absorbed_hit_invuln_sec`，再調回層秒數。
- 存檔：護盾不寫入存檔，格式未改，讀檔一律滿盾。
- 證據：`D:/dev/NewfoundExile/evidence/base_shield/`（`20261224_000013/` 四張截圖、`run_all_checks_unit.log` 未跑完的整套紀錄）。

### LOG-081｜2026-12-24｜SHIELD-001、SK-CD-HALF-02｜合併後整套測試與護盾驗收

- PR #63（蔓藤地獄對 BOSS 束縛 3 秒）與 PR #64（基礎護盾）依序以 merge commit 合併，master 為 `32481083`。兩者合併前 GitHub 檢查全綠。#64 合入 #63 時，四份紀錄檔衝突兩邊都保留。
- 環境：負責人電腦關機，改在 Linux 雲端容器以官方 Godot 4.7.2 執行，存檔隔離、一次一支。未用 `run_all_checks.ps1`（容器沒有 PowerShell）。貼圖匯入 7750 個目標、0 個缺少。
- #63 複查：`verify_skill_cooldowns`、`verify_engine_skills`（213 項）通過，程式複查沒有發現問題。補做反向測試：把 `boss_root_sec` 改成 10，測試如預期失敗 3 項，設定已還原。
- 整套測試（master `32481083`）：56 支，51 支通過、5 支失敗。
  - `verify_core_config`、`verify_combat_math`、`verify_login_flow`（計時門檻）與 `verify_art_paths`（字型路徑）是已知項目。`verify_equipment_7slots` 這次通過。
  - `verify_world_map_and_hub` 不在已知清單：開世界地圖要在 16 ms 內，這台超過。另寫量測程式與 `6697c8a8` 交替各跑 7 次，中位數舊版 9.7～16.5 ms、新版 9.9～17.2 ms，判斷是機器波動，不是退步。Windows 上尚未重跑。
- 護盾驗收：規劃檔的 8 項清單在負責人電腦，讀不到，改依 DEC-371 自訂 8 項，用真實怪物攻擊、從外部觀察。
  1. 5 下真實命中各扣 1 層、不扣血：通過。
  2. 玩家被 4 隻怪圍攻，扣層間隔都不低於 0.72 秒：通過（最短 0.95 秒，受怪物攻速限制，未直接量到 0.72 秒）。
  3. 破盾推開 160 px、不造成傷害：通過（160.0 px）。
  4. BOSS 施放中被打斷、不被推開：通過。精英被推開只由 `verify_base_shield` 驗證。
  5. 破盾後 10 秒補滿：通過（9.98 秒）。
  6. 停止受擊 8 秒回 1 層、再 3 秒回 1 層：通過。
  7. AI 冒險者擋傷害、破盾推怪、10 秒補滿：通過。兩次驗收中有一次，剩 2 層時同一格被 3 隻怪打中，第 3 下扣了血，因為牠沒有受擊無敵。
  8. 不寫入存檔、讀檔滿盾：通過。
- 截圖檢查滿盾、剩 2 層、破盾、補回四個畫面，HUD 與特效正常。
- 待決定：DEC-371 寫明 AI 冒險者不加受擊無敵，負責人交接文字可解讀為玩家與 AI 冒險者都有 0.72 秒無敵。目前維持 DEC-371，未改程式。
- 未驗證：原規劃的 8 項清單、人工試玩、平衡。外部日誌鏡像尚未同步，需在負責人電腦執行 `python tools/sync_devlog_mirror.py`。

### LOG-082｜2026-12-24｜SHIELD-001、PERF-TEXT-01、TEST-PERF-01｜AI 冒險者受擊無敵與失敗測試修正（DEC-371～DEC-373）

- **AI 冒險者受擊無敵**（負責人決定）：護盾擋下一擊後和玩家一樣有 0.72 秒無敵，沿用 `absorbed_hit_grants_invuln`、`absorbed_hit_invuln_sec`。持續傷害不受影響。被 3 隻怪圍攻時，破盾時間由約 2.35 秒變成 4.25 秒。護盾破掉後受傷仍沒有無敵。
- **中文字型**（DEC-372）：開場登記引擎會選的系統中文字型，中文標籤由約 1.3 ms 降到 0.08 ms。雲端容器實測進世界 1661 → 約 600 ms，開世界地圖約 11 → 1.2 ms。遊戲用到的非英文字元 989 個，980 個的字型、字寬、行高相同，另外 9 個符號改用中文字型的字形。登入、轉職、世界地圖截圖前後比對沒有可見差異。
- **計時測試**（DEC-373）：`verify_core_config`、`verify_combat_math`、`verify_login_flow`、`verify_equipment_7slots` 改為換算基準電腦時間，門檻不變、另留 15%。
- **字型路徑**：`make_motion_sheet.py` 不再寫死 `C:/Windows/Fonts`，改由 Pillow 搜尋系統字型，`verify_art_paths` 通過。
- **護盾測試**：`verify_base_shield` 的史萊姆推距原本就偶發失敗（未修改的 master 12 次失敗 3 次），因為把推完後的隨機走動也算進去。改為只量被推的那段，連跑 8 次通過。另加 4 項冒險者無敵檢查，共 147 項。
- 測試（Linux 雲端容器、Godot 4.7.2、存檔隔離、一次一支）：整套 57 支，56 支通過。唯一失敗的 `verify_combat_math` 超出門檻 4.7%，之後改了換算方式，與另外 3 支計時測試重跑都通過，整套未再重跑。新增 `verify_ui_font`。
- 未驗證：Windows 上的字型選擇、畫面與計時，以及人工試玩。存檔格式未改。外部日誌鏡像需在負責人電腦同步。

### LOG-088｜2026-12-24｜AFX-001～003｜未鑑定裝備、放大鏡與潛能（DEC-379）

- **掉落**：怪物掉落的裝備依品質帶 1～6 條潛能，並依品質有 10%～100% 機率未鑑定。結果在掉落當下擲定，讀檔、倉庫與重開介面都不會重擲。
- **放大鏡**：補給商人售價 50 G，怪物 3% 掉落。鑑定每次消耗 1 個，連點、重送、已鑑定或數量不足都不會多扣。
- **介面**：未鑑定裝備在背包與裝備欄右上角標「?」，名稱加註「（未鑑定）」。選取後原「使用消耗品」按鈕改為「鑑定」，鑑定後列出全部潛能數值。
- **效果**：21 個詞綴項目都會進入角色數值。金幣掉落率與物品掉落率原本只有數值、沒有作用，已接上怪物掉落。
- **順手修正**：商店出售清單的裝備名稱過長時會把「賣」按鈕擠出視窗，改為自動換行。
- 主要檔案：新增 `scripts/equipment/appraisal.gd`、`drop_bonus.gd`、`tools/verify_appraisal.gd`、`tools/capture_appraisal.gd`；修改 `equipment_generator.gd`、`player.gd`、`hud.gd`、`equipment_tooltip.gd` 與各怪物掉落。
- 測試（Linux 雲端容器、Godot 4.7.2、存檔隔離）：`verify_appraisal` 64 項通過。整套 58 支分 3 組同時執行，57 支通過。`verify_warrior_flame_sweep` 有 3 項失敗，未修改的 master `1d574c82` 在同一台機器連跑 3 次也是同樣 3 項失敗，判斷與本次無關，原因未查。未用 `run_all_checks.ps1`（容器沒有 PowerShell）。
- 效能：產生 1 萬件裝備換算約 87 ms（原約 47 ms，門檻 120 ms）。
- 截圖檢查背包鑑定前後、缺少放大鏡與商店四個畫面，圖檔留在雲端容器，未存入證據資料夾。可在負責人電腦執行 `tools/capture_appraisal.gd` 重拍。
- 存檔：格式版本未改，沿用既有的 `appraised`、`affixes` 欄位。舊裝備維持已鑑定、無潛能。
- 未驗證：Windows、人工試玩、平衡。潛能數值依規格，全身高品質裝備會讓角色明顯變強。目前沒有怪物使用元素攻擊，四種抗性暫時沒有實戰作用。
- 未實作：潛能重鑄、裝備分解。外部日誌鏡像需在負責人電腦執行 `python tools/sync_devlog_mirror.py`。
- 編號：PR #66 已用到 LOG-087、DEC-378，本次從 LOG-088、DEC-379 開始。

### LOG-083｜2026-12-24｜DRU-VIS-01｜德魯伊四招視覺規格（DEC-374、A-257）

- 依負責人最新鍵位更新主規格 §4.2、§4.3。Q 治療術、W 召喚野狼、E 神聖守護、R 神聖之光各附四向動作、獨立特效、合成 GIF 與六格分鏡。野狼和綠色印記為示意。
- 使用 Pillow 解碼 12 個 GIF 全部影格與 4 張 PNG，核對 16 個相對引用及合成長度（依序 2.20、2.70、4.50、2.30 秒）。抽看各招畫面，E 保護區間 0.70 至 3.70 秒，R 於 0.60 秒鎖定、0.80 秒轟擊。
- REVIEW。女角施法圖待補，野狼戰鬥規則待確認。遊戲程式與存檔未改，未執行 Godot 回歸或實機驗收。

### LOG-084｜2026-12-24｜DRU-VIS-02｜W 野狼移動、攻擊與特效（DEC-375、A-258）

- 主規格 §4.3 增加右向疾跑、撲咬、踏葉、弧光與命中、追擊合成共 5 個 GIF，另附六格分鏡和時間表。延續原站姿生成動作圖，保留召喚展示。
- Pillow 逐格解碼全章 17 個 GIF 與 5 張 PNG，22 個相對路徑均正確。移動與踏葉各 0.60 秒，撲咬與攻擊特效各 1.50 秒，合成 3.20 秒。抽看 2.10 秒咬合及命中位置。
- REVIEW。僅為文件示意，未調整程式、遊戲素材或存檔，未執行 Godot 實機測試。

### LOG-085｜2026-12-24｜DRU-VIS-03｜德魯伊透明特效合成（DEC-376、A-259）

- 主規格 §4.3 改用 14 組補幀去背素材。更新 Q、W、E、R 和野狼追擊，新增疾跑、撲咬命中、撲空三段合成與分鏡。四向人物與野狼原動作圖保留。
- Pillow 逐格解碼 20 個 GIF，檢查 8 張分鏡、28 個相對引用與 8 段合成時長。E 的流光覆蓋 0.70 至 3.70 秒，R 於 0.60 秒鎖定、0.80 秒轟擊。野狼追擊 2.10 秒對齊金星，撲空版無命中火花。
- REVIEW。僅更新文件展示，未調整程式或存檔，未執行 Godot 回歸與實機測試。女角施法圖、野狼正式方向和戰鬥規則仍待確認。

### LOG-086｜2026-12-24｜DRU-VIS-04｜女德魯伊造型與動作（DEC-377、A-260）

- 主規格 §4.3 新增男女造型對照、女角八向行走、跳躍、普攻、倒地，以及 Q、W、E、R 各自的四向動作、合成與六格分鏡。素材盤點保留 1,528 張透明圖。
- 核對 45 項媒體引用，逐格解碼女角 12 個 GIF，四招動作與合成的每格時長皆與男角相同。24 格分鏡逐格比對合成圖通過。
- REVIEW。待確認髮辮及 R 北向獸首遮擋，獨立受擊待補。未替換遊戲圖集，未執行 Godot 實機測試。

### LOG-087｜2026-12-24｜DRU-VIS-05｜女德魯伊全身版（DEC-378、A-261）

- §4.3 替換造型對照、八向基礎動作、四招施法、合成與分鏡共 17 項媒體。移除拼接頭像，改用原有女角全身圖與新繪全身施法姿勢。
- Pillow 核對 1,528 張透明圖尺寸及透明度、12 個女角 GIF、男女四招時間、24 個分鏡取樣與全章 45 個媒體引用。
- REVIEW。待確認姿勢切換及原有普攻差異。僅文件與展示圖，未改動遊戲或存檔，未執行 Godot 實機回歸。

### LOG-091｜2026-12-24｜DRU-SK-01｜男德魯伊四招實作（DEC-381、A-262）

- 遊戲內 W 改為召喚野狼，E 改為神聖守護。男角 Q、W、E、R 接上各自的四向施法動作與 14 組特效，女角暫用原攻擊動作。野狼會從法陣現身、追擊、撲咬，目標跑開則撲空。天使長停用，素材保留。
- 野狼數值為暫定：1 隻、100% HP、80% 攻擊、每 1.2 秒撲咬 1.0x、移動 235 px/s、死亡後 CD 10 秒。鍵位解鎖編號未變，存檔格式未改。
- 新增 `verify_druid_skills.gd`。它抓到撲咬會瞬移追上已逃走的敵人，已加上單次躍進距離上限。
- 在雲端 Linux、Godot 4.7.2 執行全部 58 支 unit 測試，57 支通過。`verify_warrior_flame_sweep.gd` 失敗 2 至 3 項，未含本次修改的版本在同一環境也失敗，屬既有或環境計時問題。另以真實繪製截圖檢查四個方向。
- 狀態 REVIEW。未驗證：Windows 實機手感、效能基準 `bench_baseline.gd`、技能平衡基準（只跑到部分德魯伊數據即逾時）、負責人電腦的日誌鏡像尚未同步。待辦：確認野狼數值，補野狼南北向與透明原圖、R 獸角邊緣、女角四招。

### LOG-089｜2026-12-24｜DRU-VIS-06｜男女共用德魯伊特效（DEC-380、A-263）

- 更新 §4.3 造型對照與四招動作、合成、分鏡共 13 項，補齊人物光效、14 組戰場特效與播放時間。同步素材庫女版及兩份外部 Word，男版保留。
- 在主專案執行 ../evidence/druid-06/verify.py live（腳本位於上層 evidence）。核對 1,336 張 PNG、東西鏡像、人物與合成 GIF 的格數及逐格時長、45 個引用與兩份 Word 的內嵌媒體。Word 匯出專冊 20 頁、完整版 40 頁。
- REVIEW。待審分段姿勢與光效邊緣。未修改遊戲程式、圖集及存檔，未跑 Godot 回歸。

### LOG-090｜2026-12-24｜DRU-SK-01｜光環切邊修正（A-262、A-SHIELD-01、A-SHIELD-03）

- 負責人回報身上的守護光環也被切到。基礎護盾圈原圖上緣是平切的缺口，以 `tools/complete_shield_ring.py` 用圈身像素補成完整圓，所有職業與 AI 冒險者共用。補滿動畫同步處理，格數與尺寸不變。
- E 神聖守護的光環加寬到包住全身與手杖，數值與判定不變。R 鹿首超出原圖的部分改為向外散成光焰，不再有平直切邊。
- 狀態 REVIEW。以截圖比對並執行 `verify_base_shield`、`verify_skill_vfx`、`verify_druid_skills`、`verify_asset_integration`，全部通過。未驗證 Windows 實機。完整鹿首仍需加大畫布重新輸出原圖。


### LOG-092｜2026-12-24｜DRU-WALK-01｜德魯伊動作改用素材庫新版（DEC-382、A-264）

- 負責人反映走路不順，並要求檢查所有動作。原因是遊戲仍用每方向 6 格的舊圖。走路改接素材庫圖，男角每方向 21 至 34 格，女角 21 格，一個步態仍為 0.6 秒。
- 一併更新男角普攻，以及女角普攻、倒地、待機、立繪與四招施法。男角倒地與立繪和素材庫相同。跳躍與斜向沒有新圖，沿用舊圖或側面圖。數值、判定與存檔未改。
- 合併 master（PR 67）。因編號與其重複，DRU-SK-01 的決策與日誌改編為 DEC-381、LOG-091。
- 在雲端 Linux、Godot 4.7.2 執行 59 支 unit 測試。LANCER_RESULT `verify_motion_grip` 因普攻格數改變而重錄德魯伊的基準，其他五個職業未變，身體位置未變，重跑通過。`verify_warrior_flame_sweep` 失敗 3 項，未改動的版本也會失敗。
- 狀態 REVIEW。已用真實繪製截圖檢查男女四方向走路與普攻、三方向倒地。未驗證：Windows 實機、效能與平衡基準、日誌鏡像同步。

### LOG-093｜2026-12-24｜DRU-WALK-01｜德魯伊動作圖放大並統一身高（DEC-383）

- 負責人試玩後反映男女動作圖偏小。男角統一為 71 像素、女角 72 像素。男角背面的普攻與四招放大約兩成，其他方向約 3% 至 5%。女角放大約一成多。
- 男角待機改用新版站姿，女角跳躍舊圖同步放大。手持物的握點一併調整，德魯伊的握持基準重錄，其他職業與德魯伊的身體位置不變。
- 執行 `verify_druid_skills`、`verify_weapon_hold`、`verify_motion_grip`、`verify_movement_smoothness`、`verify_basic_attacks`、`verify_asset_integration`、`verify_base_shield`、`verify_armed_sets`，全部通過。以遊戲截圖檢查男女四方向走路與普攻。
- 狀態 REVIEW。待負責人在 Windows 再試玩確認。

### LOG-101｜2026-12-25｜DRU-VIS-07｜女德魯伊南向四招定稿

- 負責人確認 W、R 及 Q、E 南向動作。更新 §4.3 的造型對照、四向圖、戰場動畫與六格分鏡共 13 項，同步兩份外部 Word 和素材庫。
- 執行上層 evidence/druid-south-approved/publish.py live，核對 334 張南向圖和 4 個戰場 GIF 與核准檔逐位元組一致。驗證預覽格數、播放時間、45 個媒體引用及兩份 Word 的內嵌圖檔。原件保存在同目錄 backup。
- DONE 僅指素材與文件。未改遊戲圖集、程式或存檔，未執行 Godot 回歸。

### LOG-103｜2026-12-25｜DRU-SK-01、DRU-WALK-01｜野狼數量與耐打程度、男角背面顏色（DEC-389）

- 依負責人試玩意見，野狼改為一次 3 隻、最多 12 隻，HP 改為玩家的 8 倍，冷卻改為施放後起算。技能欄顯示「在場 N/12」。野狼各有跟隨位置並保持距離，有多隻怪物時分散追擊。
- 男角背面走路的髮色與亮度逐格對齊站姿，走路開始與停止時不再變色。
- 在雲端 Linux、Godot 4.7.2 執行 `verify_druid_skills`、`verify_engine_skills`、`verify_skill_cooldowns`、`verify_skill_vfx`、`verify_asset_integration`、`verify_warrior_strikes`、`verify_loot_and_auto`、`verify_jobs_four_tiers`、`verify_motion_grip`、`verify_weapon_hold`、`verify_base_regression`，全部通過。並以遊戲截圖檢查 12 隻野狼與怪物交戰的畫面。未重跑全套測試。
- 狀態 REVIEW。待負責人確認 800% HP、80% 攻擊與 12 隻同場的手感。未驗證：Windows 實機效能、平衡基準、日誌鏡像同步。

### LOG-104｜2026-12-25｜DRU-WALK-01｜女德魯伊南向四招改用定稿圖

- 負責人已確認女角南向 Q、W、E、R 定稿（LOG-101，在 PR #72）。遊戲的 `female_skills` 南向改用素材庫的定稿，每招 10 格，取格時間與數值不變。R 獸首完整，不再做邊緣消散。
- 身高以每招收勢的站姿量測，維持 72 像素。其他方向與男角的圖不變。
- 執行 `verify_druid_skills`、`verify_asset_integration`、`verify_skill_vfx`，全部通過，並檢查匯出圖集。狀態 REVIEW，待負責人在 Windows 確認。

### LOG-105｜2026-12-25｜DRU-SK-01｜野狼血量調低（DEC-389）

- 依負責人試玩意見，野狼 HP 由玩家的 8 倍改為 5 倍，數量、攻擊與冷卻不變。
- 執行 `verify_engine_skills`、`verify_druid_skills`，全部通過。16 隻怪物圍攻 60 秒的模擬中，場上維持 2 至 3 隻。狀態 REVIEW，待負責人確認。

### LOG-097｜2026-12-24｜PIXEL-SHARP-02｜介面文字與角色像素（DEC-385）

- 介面文字在視窗模式不再缺筆畫；角色、怪物、NPC、手持武器的像素寬度均勻。鏡頭倍率、顯示大小、存檔不變。
- 測試（Linux 雲端容器、Godot 4.7.2、存檔隔離）：整套 57 支，56 支通過。唯一失敗的 `verify_warrior_flame_sweep` 是 master 上既有的失敗（橫掃特效跟隨與定位 3 項），負責人已說後續會改。
- 截圖比對 1280×720、1541×866、1920×1080：「士」「赤」等字筆畫完整。
- 未驗證：Windows 實機畫面、人工試玩。外部日誌鏡像需在負責人電腦執行 `python tools/sync_devlog_mirror.py`。

### LOG-098｜2026-12-24｜HD-CHAR-01｜男劍士高清試看（DEC-386、A-HDCHAR-01）

- 持劍男劍士 684 張動作改用 220×198。匯入時每張原圖縮回 110×99 後都和現有圖逐像素相同，證明沒有配錯。
- 五個動作組載入時間：原圖 136 ms，高清 108 ms（容器無頭模式，不含顯示卡上傳）。
- 遊戲內以相同操作錄下待機、走路、橫掃、旋風斬、震地、三連斬，原圖與高清站位一致。
- 測試（Linux 雲端容器、Godot 4.7.2、存檔隔離）：併入 master（含 PR #67）後跑整套 59 支，57 支通過。`verify_motion_grip` 失敗是本次造成的：高清圖讓副手盾牌的握點算錯。改成在原圖上量握點後通過，另重跑 10 支相關測試也都通過，整套未再重跑。`verify_warrior_flame_sweep` 是 master 既有的失敗。新增 `verify_hd_character`，檢查動畫名稱、時間、尺寸、站位、開關與沒有高清圖時的退回。`verify_armed_sets`、`verify_warrior_strikes`、`verify_warrior_flame_sweep` 核對原圖檔案路徑的段落改為先關閉高清。
- 未驗證：Windows 實機畫面、幀率與顯示記憶體、人工試玩。存檔格式未改。

### LOG-099｜2026-12-25｜HD-CHAR-01、HD-MON-01、HD-MAP-01｜角色、怪物高清圖與赤岩峽谷 I 試看（DEC-386、DEC-387）

- 六職業與初心者（德魯伊除外）共 46 組動作改用 220×198。除初心者死亡動作依檔名配對外，每張原圖縮小後都和現有圖逐像素相同。
- 16 種野外怪物與 BOSS 改用 2 倍圖：6 種全部取自原圖，3 種部分動作取自原圖，7 種由 AI 放大現有圖。
- 赤岩峽谷 I 地面與前景改用 3328×1856。載入由 139 ms 變成 216 ms（容器實測）。
- 取代 LOG-098 的檔案格式：圖片裁到人物範圍，顯示記憶體約省三分之二。
- `hit_feedback.gd` 的怪物範圍計算改為支援 2 倍圖。`verify_hd_character` 擴充到全部動作組、怪物與地圖。
- 測試（Linux 雲端容器、Godot 4.7.2、存檔隔離）：全套 59 項，58 項通過。`verify_warrior_flame_sweep` 有 3 個失敗，和未修改的 master 相同。`verify_ninja_double_strike` 與 `verify_lancer_skills_polish` 起初失敗，因為它們檢查原尺寸素材檔，改成檢查時關閉高清圖後通過
- 未驗證：Windows 實機畫面、幀率與顯示記憶體、人工試玩。存檔格式未改。外部日誌鏡像需在負責人電腦執行 `python tools/sync_devlog_mirror.py`。

### LOG-108｜2026-12-25｜HD-CHAR-01｜男德魯伊與各職業空手動作的高清圖（DEC-386）

- 併入 master（含 PR #68）。`import_druid_skills.py` 可輸出 2 倍圖，1 倍輸出與原本逐像素相同（女角南向四招另有定稿，除外）。
- 新增 13 組：男德魯伊的身體、動作與四招，以及劍士、忍者、槍騎兵、機械師、初心者男女的空手動作。沒有原圖的動作由 AI 放大。共 59 組。
- 修正 `fist_overlay.gd`：同一張合併圖的各格共用一個圖片編號，德魯伊副手物品因此量到別格的手。現在每格分開量，德魯伊副手位置最多移動約 3 像素，`motion1_grip.json` 只有德魯伊副手的 137 筆更新。
- 測試（Linux 雲端容器、Godot 4.7.2、存檔隔離）：全套 60 項，58 項通過。`verify_warrior_flame_sweep` 與 master 一樣失敗；`verify_motion_grip` 因上述問題失敗，修正後連同 4 項相關測試重跑通過。
- 未驗證：Windows 實機畫面、幀率與顯示記憶體、人工試玩。存檔格式未改。外部日誌鏡像需在負責人電腦執行 `python tools/sync_devlog_mirror.py`。

### LOG-106｜2026-12-25｜DRU-WALK-01｜女德魯伊站姿與走路風格一致（DEC-390）

- 女角四個方向的待機圖改取自走路圖，大小與位置和走路相同。待機握點同步更新，德魯伊女角的握持基準重錄，其他職業與身體位置不變。男角、普攻、四招與數值不變。走路與站姿原圖去背殘留的白色（手杖頂端、髮際、手臂與腿間）一併清除。
- 執行 `verify_druid_skills`、`verify_movement_smoothness`、`verify_motion_grip`、`verify_weapon_hold`、`verify_asset_integration`、`verify_basic_attacks`、`verify_armed_sets`，全部通過，並以遊戲截圖檢查東、南、北三個方向，西為東的鏡像。未重跑全套測試。
- 狀態 REVIEW，待負責人在 Windows 確認。

### LOG-107｜2026-12-25｜DRU-WALK-01｜女德魯伊四招與普攻對齊走路造型（DEC-391）

- 匯入工具新增修形步驟：女角四招與普攻的頭部縮小、身形收窄、腿部拉長，衣服改為走路圖的橄欖綠，站立高度與腳底位置不變。正面的手杖改到與走路相同的一側。原圖、男角、格數、時間與數值不變。
- 德魯伊女角的握持基準重錄，其他職業與身體位置不變。
- 執行 `verify_druid_skills`、`verify_movement_smoothness`、`verify_motion_grip`、`verify_weapon_hold`、`verify_asset_integration`、`verify_basic_attacks`、`verify_armed_sets`、`verify_skill_vfx`，全部通過，並檢查匯出圖集，以遊戲截圖檢查南、北方向的四招。未重跑全套測試。
- 狀態 REVIEW，待負責人在 Windows 確認。

### LOG-113｜2026-12-25｜DRU-WALK-01｜女德魯伊跳躍與倒地對齊走路造型（DEC-391）

- 負責人決定沿用原本的造型，不換新造型圖，在意的是各動作不夠統一。因此跳躍與倒地也套用同一套修形與顏色，正面的手杖改到與走路相同的一側。倒地時由站到趴逐格減少修形。原圖、男角、格數、時間與數值不變。
- 執行 `verify_druid_skills`、`verify_movement_smoothness`、`verify_motion_grip`、`verify_weapon_hold`、`verify_asset_integration`、`verify_basic_attacks`、`verify_armed_sets`，全部通過，並檢查匯出圖集。未做跳躍與倒地的遊戲截圖，未重跑全套測試。
- 狀態 REVIEW，待負責人在 Windows 確認。

### LOG-100｜2026-12-25｜SHIELD-001｜護盾與受擊無敵的平衡模擬（DEC-388）

- **做法**：新增 `tools/bench_party_survival.gd`（在真的地下城場景跑隊伍與單人自動戰鬥）與 `tools/bench_party_survival_report.py`（整理成表格）。同一批怪物、同一個種子，只換護盾設定。相同條件重跑，結果逐位元相同。共 3,504 場：Lv.10、30、60、100，劍士、魔法師、德魯伊，每組 4～6 個種子。
- **受擊無敵影響很小**：無敵 0.72 秒、0.36 秒、關閉三種設定，Lv.60 單人（一般裝備無潛能，36 場）玩家倒下 1、2、2 場，差距在誤差範圍內。無護盾時是 11 場。難度主要由護盾層數決定，不是無敵時間。
- **隊伍在 Lv.10～60 偏簡單**：這個範圍的隊伍戰，玩家在任何設定下都沒有倒下，連沒有護盾也一樣。Lv.10 隊伍打 BOSS 約 3 秒、Lv.30 約 5 秒，原因是怪物太弱，調護盾救不了。
- **潛能讓差距更大**：全身優良裝備加潛能後，有護盾的單人戰在各等級都沒有倒下，Lv.60 最低血量平均仍有 96%～98%（沒潛能時 73%～88%）。Lv.30 單人 BOSS 由 27.5 秒縮短為 17.5 秒。
- **Lv.100 仍有難度**：隊伍一場 BOSS 平均倒下 5～6 位冒險者（可重複倒下），無潛能時 24 場隊伍戰玩家倒下 1 場。Lv.100 單人只在試跑看過少量場次，全敗，未列入正式比較。

| 設定（一般裝備、無潛能） | Lv.60 單人玩家倒下（36 場） | Lv.60 單人最低血量（4 隻一波／BOSS） | Lv.60 隊伍冒險者倒下（12 隻一波／BOSS，每場） |
|---|---:|---:|---:|
| 無護盾 | 11 | 54%／59% | 4.39／2.50 |
| 5 層、無敵關閉 | 2 | 82%／73% | 0.33／0.44 |
| 5 層、無敵 0.36 秒 | 2 | 84%／73% | 0.17／0.44 |
| **目前：5 層、無敵 0.72 秒** | **1** | **88%／73%** | **0.00／0.28** |
| 3 層、無敵 0.72 秒 | 5 | 75%／64% | 0.28／0.94 |
| 5 層、破盾 20 秒後補滿 | 3 | 77%／65% | 0.28／0.50 |
| 3 層、破盾 20 秒後補滿 | 6 | 68%／62% | 0.61／1.22 |

- **模擬的假設**：自動戰鬥不會閃招，不喝藥水，全身 7 件同等級優良裝備、未強化，配點為攻擊 40%、生命 40%、防禦 20%。冒險者最高 Lv.30。真人會閃招與喝藥水，實際通常會更簡單。
- **限制**：75 場超過 240 秒上限，幾乎都是隊伍打 12 隻一波，至少一部分是自動戰鬥的玩家卡在地形。扣掉有逾時的種子後重算，上述結論不變。各組只有 12～18 場，倒下場數差 1～4 場不能當成確定的差異，血量的趨勢較可靠。
- **未驗證**：Windows、人工試玩、槍騎兵、忍者、機械師。沒有改遊戲程式與設定，所以沒有重跑既有測試。這支工具未加入 `run_all_checks.ps1`，因為預設範圍要跑數小時，用法寫在檔頭。外部日誌鏡像需在負責人電腦執行 `python tools/sync_devlog_mirror.py`。

### LOG-102｜2026-12-25｜SHIELD-001｜護盾由 5 層改為 3 層（DEC-388）

- **負責人決定**：玩家與 AI 冒險者的護盾由 5 層改為 3 層。破盾 10 秒補滿、回層時間、衝擊波與 0.72 秒受擊無敵都不變。
- **護盾圖**：原圖畫 5 顆晶石，滿盾 3 層會像少了 2 層。由原圖去掉左右兩顆，產生 3 顆版本的層數圈與補滿動畫（`tools/make_shield_layers_3.py`），原圖保留。
- **程式**：只改設定與內建預設值，介面的格數與「護盾 3/3」文字會自動跟著設定。
- **預期影響**（LOG-100 模擬，一般裝備無潛能）：Lv.60 單人 36 場倒下由 1 場變 5 場，Lv.10～60 隊伍玩家仍不會倒下。
- 測試（Linux 雲端容器、Godot 4.7.2、存檔隔離、4 支同時執行）：整套 58 支，57 支通過。`verify_warrior_flame_sweep` 有 3 項失敗，是 master 上已知的失敗。`verify_base_shield` 145 項通過，已改為核對 3 層。
- 截圖檢查滿盾、剩 2 層、破盾、補滿四個畫面，介面與特效正常。圖檔留在雲端容器，未存入證據資料夾。
- `bench_party_survival.gd` 的 `current` 會讀目前設定，所以現在是 3 層。要重做 LOG-100 的舊設定請用 `layers_5`。
- **合入 master `81d83349` 後**：master 已把護盾光環補成完整圓（LOG-090），3 顆晶石的圖改由新版原圖重新產生，截圖確認為完整圓。整套 59 支重跑，只有 `verify_warrior_flame_sweep` 失敗。LOG-100 的德魯伊數據是在野狼等新招式合併前跑的，未重跑。
- **試玩腳本**：新增 `tools/play_shield.cmd`，直接以 Lv.60、全身優良裝備（與 LOG-100 相同）的劍士開局，F6 叫出 4 隻 Lv.60 怪物。原有試玩腳本的角色沒有裝備和配點，無法用來判斷難度。
- 存檔格式未改。未驗證：Windows、人工試玩。未用 `run_all_checks.ps1`（容器沒有 PowerShell）。外部日誌鏡像需在負責人電腦同步。編號 LOG-101 已被另一個分支使用。

### LOG-114｜2026-12-25｜HD-ART-01、HD-CHAR-01｜其餘圖片與女德魯伊的高清圖（DEC-392、DEC-386）

- 併入 master（含 PR #73）。女德魯伊三組動作依 DEC-391 的步驟輸出 2 倍圖；同一工具的 1 倍輸出與現有圖逐像素相同。
- 其餘地圖 15 張、村莊與星環原點外圍、主城、433 張小圖（地磚、物件、NPC、召喚物、坐姿、史萊姆、特效）改用高清圖。赤岩峽谷 I 也補回地面細紋。
- `verify_hd_character` 擴充到 62 組動作、24 個場景與 433 張小圖，比對大小、位置與開關。五支量測原尺寸素材的測試改為檢查時關閉高清圖：`verify_asset_integration`、`verify_camera_portal_scale`、`verify_onboarding_assets`、`verify_scene_art`、`verify_sky_garden`。
- `verify_motion_grip` 基準重錄，只有德魯伊副手物品的 134 筆不同，身體與武器位置不變。
- 測試（Linux 雲端容器、Godot 4.7.2、存檔隔離）：全套 60 項，59 項通過；其中上述五支與 `verify_motion_grip` 首次失敗，修改後重跑通過。`verify_warrior_flame_sweep` 失敗，與修改前的 master 相同。
- 以遊戲截圖比對 16 個場景、六職業技能、召喚物、五種特效與史萊姆。
- 未驗證：Windows 實機畫面、幀率與顯示記憶體、人工試玩。存檔格式未改。外部日誌鏡像待同步。

### LOG-115｜2026-12-25｜HD-ART-01｜3 顆晶石護盾的高清圖（DEC-392）

- 併入 master（含 PR #71）。`shield_layers_3.png`、`shield_refill_3.png` 改用 2 倍圖，對外仍回報原尺寸，所以設定與格子尺寸不變。移除遊戲已不使用的 5 顆晶石高清圖，5 顆的原圖保留。
- 執行 `verify_base_shield`、`verify_hd_character`、`verify_core_config`、`verify_skill_vfx`，全部通過，並以遊戲截圖檢查滿盾、剩 2 層與補滿。未重跑全套測試。
- 未驗證：Windows 實機畫面與人工試玩。

### LOG-116｜2026-12-26｜STAT-004｜角色能力值隨等級成長（DEC-398）

- **原本的狀況**：玩家升級只給 5 點自由點數，角色本身永遠是 Lv.1 的 HP 100、攻擊 12、防禦 9。AI 冒險者與怪物則一直有等級成長，只有玩家沒有。
- **改法**：各職業每升一級自動增加 HP、攻擊、防禦、命中與迴避，數值在 `jobs_config.json` 的 `level_growth`。自由點數仍是每級 5 點，既有配點不變。
- **能力值表**（`S`）每一列新增「等級 +N」。
- **存檔**：格式未改，成長由等級算出。舊角色讀檔後直接得到對應等級的加成，目前 HP 維持存檔時的數值，需要補血才會滿。

| 職業 | HP | 攻擊 | 防禦 | 命中 | 迴避 |
|---|---:|---:|---:|---:|---:|
| 初心者 | 6 | 0.5 | 0.3 | 0.75 | 0.75 |
| 劍士 | 12 | 0.8 | 0.7 | 0.75 | 0.75 |
| 忍者 | 7 | 1.0 | 0.4 | 2.0 | 2.5 |
| 槍騎兵 | 10 | 0.9 | 0.6 | 1.25 | 1.25 |
| 機械師 | 8 | 1.1 | 0.4 | 2.0 | 1.5 |
| 德魯伊 | 10 | 0.8 | 0.6 | 1.5 | 1.5 |
| 魔法師 | 7 | 1.3 | 0.3 | 2.0 | 1.5 |

- **模擬**：六職業、Lv.10／30／60／100、單人打 BOSS、單人打 4 隻一波、隊伍打 BOSS，每組 3 個種子，三種設定共 648 場。全身優良裝備、無潛能、自動戰鬥、不喝藥水。「怪物調強」是試算：`hp_linear_per_level` 0.15 改 0.18、`stat_linear_per_level` 0.09 改 0.10，沒有套用。

| 單人戰，每格 36 場 | 玩家倒下：調整前 | 調整後 | 調整後＋怪物調強 |
|---|---:|---:|---:|
| Lv.10 | 0 | 0 | 0 |
| Lv.30 | 0 | 0 | 0 |
| Lv.60 | 9 | 4 | 6 |
| Lv.100 | 16 | 11 | 12 |

| 打 BOSS 秒數（三種設定都獲勝的場次） | 調整前 | 調整後 | 調整後＋怪物調強 |
|---|---:|---:|---:|
| 單人 Lv.10／30／60／100 | 16.5／30.6／30.3／81.6 | 14.2／24.6／23.5／60.0 | 16.1／28.9／27.8／71.9 |
| 隊伍 Lv.10／30／60／100 | 2.9／5.0／17.0／62.3 | 2.8／4.8／15.4／55.0 | 3.1／5.4／18.7／65.8 |

- **結論**：Lv.10～30 的單人戰變得更輕鬆，Lv.60 以上原本偏難的單人戰有改善。隊伍低等級打 BOSS 只需 3～5 秒的問題幾乎不受影響，因為傷害主要來自冒險者。怪物維持原樣：全面調強無法解決低等級隊伍太簡單，Lv.100 隊伍的冒險者倒下次數卻會由每場 11.1 次增為 15.5 次。
- **另外發現**：忍者單人自動戰鬥在 Lv.60 與 Lv.100 的 12 場，調整前全部倒下，調整後仍倒下 10 場。其他職業合計 60 場倒下 5 場。原因未查。
- **限制**：每個職業與等級只有 3 個種子，倒下場數差幾場不能當成確定的差異。真人會閃招與喝藥水。
- **測試**（Linux 雲端容器、Godot 4.7.2、存檔隔離、最多 4 支同時執行）：全套 60 支全部通過，包含先前登記為已知失敗的 `verify_warrior_flame_sweep`（本次未查原因）。`verify_stats_and_lv150` 新增職業成長、轉職不降低能力、重算不重複加成與無效設定的檢查。`verify_base_regression`、`verify_equipment_7slots` 的預期值加入等級成長。截圖確認能力值表沒有文字重疊。
- **未驗證**：Windows 實機、人工試玩、`run_all_checks.ps1`（容器沒有 PowerShell）。外部日誌鏡像待同步。

### LOG-117｜2026-12-26｜STAT-004｜試玩通過與每級 5 點配點的平衡評估（DEC-398）

- 負責人在 Windows 試玩後表示「目前遊玩起來還可以」，並同意檢查無誤後合併。
- 執行遊戲檢查：用改動前的版本建立 Lv.9 存檔，改用新版讀取，能力值正確補上等級加成。再由自動戰鬥擊殺怪物升到 Lv.10、更換職業、存檔後重新讀檔，數值都一致。
- 追加 846 場單人模擬，比較配點數量與極端配法。條件同 LOG-116，六職業、每組 3 個種子；Lv.30、60、100 打 BOSS 與 4 隻一波，Lv.150 只打 BOSS。5 點平均配法在 Lv.30～100 沿用 LOG-116 的資料。

| 每級點數（攻 4：血 4：防 2，含等級成長） | Lv.60 與 Lv.100 玩家倒下（72 場） |
|---|---:|
| 改動前：5 點、沒有等級成長 | 25 |
| 不配點 | 34 |
| 3 點 | 21 |
| **5 點（目前）** | **15** |
| 7 點 | 10 |

- **結論**：每級 5 點維持不變，高等級仍有難度。Lv.150 單人 BOSS 18 場中倒下 12 場、逾時 3 場。
- **極端配法**：沒有打不死的配法。全血與全迴避較耐打，但擊殺時間約為平均配法的 1.4～2 倍，Lv.150 全部沒打贏。
- **各項點數不等值**：全攻擊的擊殺時間比平均配法短約三到五成，存活只略差（72 場倒下 19 場）。全防禦幾乎等於不配點（倒下 29 場）。這是原有公式的問題，與等級成長無關，尚未處理。
- 只用自動戰鬥，每組 3 個種子，倒下差幾場不能當成確定差異。沒有模擬潛能裝備。本次只改文件，未重跑測試。

### LOG-094｜2026-12-24｜AFX-004、DIS-001｜潛能重鑄與裝備分解（DEC-384）

- **潛能重鑄**：`O` 鍛造介面第二個分頁。勾選要保留的潛能，其餘花潛能重鑄石重抽，費用依鎖定條數 1/2/6/18/54/162 顆，至少留一條不鎖。固定值依角色目前等級放大。連點或重送不會多扣。
- **裝備分解**：第三個分頁。可逐件或依品質勾選背包裝備，按兩次確認後得到強化石與潛能重鑄石，依品質各 1～64 顆。穿戴中與鎖定的裝備不會分解，背包放不下時整批不動。
- **裝備鎖定**：存檔原本就有鎖定欄位但沒有地方可以設定，這次在分解分頁加上按鈕。鎖定的裝備不能分解或出售，提示框會標示「已鎖定」。
- **新道具**：潛能重鑄石，圖示為暫代圖（A-265）。
- **驗收補記**：負責人試玩 AFX-001～003 後表示「測試完畢，潛能可以合併」，任務表改為 DONE。
- 主要檔案：新增 `scripts/equipment/reforge.gd`、`scripts/ui/forge_reforge_tab.gd`、`forge_dismantle_tab.gd`、`tools/verify_reforge_dismantle.gd`；修改 `player.gd`、`forge_panel.gd`、`item_db.gd`、`pixel_art.gd`、`equipment_tooltip.gd`。`tools/play_forge.cmd` 加上重鑄石、帶潛能的裝備與可分解的裝備，方便試玩。
- 測試（Linux 雲端容器、Godot 4.7.2、存檔隔離）：`verify_reforge_dismantle` 47 項通過。整套 59 支分 3 組同時執行，58 支通過。`verify_warrior_flame_sweep` 有 3 項失敗，與先前在未修改的 master 上看到的 3 項失敗數相同，負責人表示後續會再修改，本次未處理。未用 `run_all_checks.ps1`（容器沒有 PowerShell）。
- 合入 master `81d83349`（PR #68）後重跑整套 60 支，全部通過。再合入 `32a03570`（PR #73）後重跑，59 支通過，`verify_warrior_flame_sweep` 又有 3 項失敗。同一份程式單獨再跑 6 次，每次 2 項失敗，可見這支測試的結果會變動，前一次通過不代表已修好。
- 合入 `ead417c2`（PR #71）後重跑，60 支中 59 支通過，火焰橫掃 2 項失敗。
- 合入 `b599e92e`（PR #69 高清圖）後重跑，61 支中 60 支通過，火焰橫掃 2 項失敗。兩個分頁重新截圖，畫面正常。
- 合入 `a693a09c`（PR #75 等級成長）後重跑，61 支中 60 支通過，火焰橫掃 2 項失敗。
- 截圖檢查兩個分頁。原本沒勾選的方框在深色面板上幾乎看不見，已改為有邊框的樣式。圖檔留在雲端容器，可用 `tools/capture_forge_panel.gd` 重拍。
- 存檔：格式版本未改，沿用既有的 `affixes`、`locked` 欄位。
- 未驗證：Windows、人工試玩、平衡。外部日誌鏡像需在負責人電腦執行 `python tools/sync_devlog_mirror.py`。
- 編號：PR #68、#69 已用到 LOG-093、DEC-383、A-264，本次從 LOG-094、DEC-384、A-265 開始。

### LOG-124｜2026-12-25｜WAR-WALK-01｜男劍士走路與待機改用新版皇室劍士（DEC-393、A-266）

- 素材前處理：由 `角色/職業角色/劍士/走路` 的南／東／北三支 24 fps 原地步行影片各自切出一個完整兩步循環並均勻取 24 格，去白底且清除半透明雜點；北向披風校色為白底金紋以對齊 2K 參考圖（保留紅裡襯下擺、金紋與紅劍）；西向由東向水平鏡像產出；另產出四向待機與預覽 GIF 存於 `角色/職業角色/劍士/走路/處理完成_2026-12-25/`（原檔全數保留）。
- 遊戲整合：新增 `tools/import_warrior_royal_walk.py`，以 140×139 格、統一身高 72 px、腳底 y=108 與頭部水平中心對齊打包至 `assets/characters/v2/warrior/male_sword_motions/`（`walk.png`、`idle.png`、`sprite_frames.tres`，每步態 0.60 秒、斜向沿用側向）。`weapon_hold_styles.json` 加入 `motion_frames`，`scripts/pixel_art.gd` 於 `SpriteFrames` 複本套用覆蓋並保留 `#motion` 路徑標記，`scripts/player.gd` 與 `scripts/bot_adventurer.gd` 接入；女劍士及劍士既有攻擊／技能動作暫不更動。
- 測試與證據（Windows、Godot 4.7.2、`tools/run_all_checks.ps1` 隔離存檔）：重錄 `tools/baselines/motion1_grip.json`（僅更新 `warrior_male_held_*` 55 筆，其餘 5 職業與女劍士 0 變更）；11 支檢查腳本全數 PASS（`verify_armed_sets` 354、`verify_weapon_hold` 148、`verify_motion_grip` 2496、`verify_movement_smoothness` 19、`verify_asset_integration` 337、`verify_warrior_actions_v2` 26、`verify_warrior_strikes` 181、`verify_warrior_whirlwind` 207、`verify_art_paths` 125、`verify_bots` 83、`verify_pixel_sharp` 42，全部 0 失敗）。Vulkan Forward+ 實機四向截圖存於 `D:/dev/NewfoundExile/evidence/warrior_royal_walk/20261225_105421/`，目視確認通過。
- 存檔相容：存檔格式未變更。未驗證：完整全套 59 支測試、效能基準與人工實機手感試玩。狀態 REVIEW。

### LOG-118｜2026-12-25｜WAR-ATK-01｜男劍士普攻三段連斬改用新版皇室劍士紅金烈焰斬（DEC-394、A-267）

- 來源為 `角色/職業角色/劍士/Gemini_Generated_Gif_74ad83b0d7bb61f9.gif`（30 格，640×360），去背與三段切分結果存於 `角色/職業角色/劍士/動作/皇室劍士普攻_2026-12-25/`（`combo1` 11 格、`combo2` 10 格、`combo3` 7 格，西向鏡像東向，另附預覽 GIF）。
- 以 `tools/import_warrior_royal_walk.py` 打包至 `assets/characters/v2/warrior/male_sword_motions/combo.png`（240×139 格、統一身高 72 px、腳底 y=108、保留金紅火焰半透明柔光、零裁邊）並寫入 `sprite_frames.tres` 覆蓋 `combo1..3_{e,w,n,s}`（南／北向依負責人選擇暫用東向）。`scripts/player.gd` 將男劍士第 3 段收招時長微調為 `0.56 s`（女劍士不變）；`tools/verify_warrior_actions_v2.gd` 同步更新預期格數 `[11, 10, 7]`。
- 測試（Windows、Godot 4.7.2、`tools/run_all_checks.ps1` 隔離存檔）：7 支檢查腳本全數 PASS（`verify_warrior_actions_v2` 26、`verify_basic_attacks` 209、`verify_armed_sets` 354、`verify_weapon_hold` 148、`verify_motion_grip` 2496、`verify_asset_integration` 337、`verify_art_paths` 125，全部 0 失敗）。
- 實機截圖與試玩：Vulkan Forward+ 拍攝 `D:/dev/NewfoundExile/evidence/warrior_royal_walk/20261225_112837/實機三段連斬總覽.png` 目視通過，並已開啟 `play_warrior.gd` 試玩視窗供負責人確認手感。存檔格式未變。狀態 REVIEW。

### LOG-119｜2026-12-25｜WAR-ATK-01｜劍士三段連斬結束後加入 1.6 秒中斷停頓（DEC-395）

- 於 `data/config/combat_config.json` 新增 `basic_attack.warrior_combo_finish_cd_sec: 1.6`（`DelayedHit.warrior_combo_finish_cd_sec()`），`scripts/player.gd` 於劍士第 3 段連斬出手後套用該冷卻，營造「1 → 2 → 3 → 停頓 1～2 秒 → 下一輪 1」的明確中斷節奏（停頓期間可自由走位、跳躍或放技能，不影響第 3 段命中時間 `0.15 s`）。
- 同步修正 `scripts/pixel_art.gd` `motion_frames` 複本 `resource_path` 唯一性，消除引擎重複路徑錯誤。
- 測試（Windows、Godot 4.7.2、`tools/run_all_checks.ps1` 隔離存檔）：`verify_core_config`（67/67）、`verify_warrior_actions_v2`（27/27）、`verify_basic_attacks`（209/209）全數 PASS；存檔格式未變。狀態 REVIEW。

### LOG-120｜2026-12-25｜WAR-WALK-01、WAR-ATK-01｜三段連斬頓點調為 0.88 秒與 12 格備戰呼吸待機（DEC-396）

- 依負責人試玩回饋調整 `data/config/combat_config.json` 的 `basic_attack.warrior_combo_finish_cd_sec` 為 `0.88` 秒（收招後約 0.32 秒清爽頓點，避免中斷卡頓感）。
- 男劍士待機升級為 4 方向 × 12 格戰鬥待命呼吸循環（10 fps / 1.2 秒，鎖定鞋底不滑動，含微蹲蓄勢、身體微傾、持劍微晃、紅劍呼吸微光與披風微風；東／西向採戰鬥微蹲起手姿無縫銜接普攻第 1 段），更新 `tools/import_warrior_royal_walk.py` 與 `assets/characters/v2/warrior/male_sword_motions/{idle.png,sprite_frames.tres}`。
- 測試（Windows、Godot 4.7.2、`tools/run_all_checks.ps1` 隔離存檔）：重錄 `motion1_grip.json`（僅 `warrior_male_held_*` 5 筆變更），7 支腳本全數 PASS（`verify_core_config` 67、`verify_warrior_actions_v2` 27、`verify_basic_attacks` 209、`verify_armed_sets` 354、`verify_motion_grip` 2496、`verify_asset_integration` 337、`verify_art_paths` 125，全部 0 失敗）。存檔格式未變。狀態 REVIEW。

### LOG-121｜2026-12-25｜WAR-ATK-01｜男劍士第三段收招殘心定格與移動打斷（DEC-397）

- `scripts/player.gd` 將男劍士第 3 段連斬 `swing_dur` 對齊 `_action_cd`（`0.88 s`），搭配 `tools/import_warrior_royal_walk.py` 的 `combo3` 尾格權重 `16.0`，使砍完第 3 下後穩穩停在第三段收勢姿勢約 0.36 秒再滑順接下一輪第 1 刀，不再於頓點中閃回待機；若於命中後收勢期間移動則立刻打斷切回走路。同步修補 `combo3/05.png` 披風旁白洞並重包 `combo.png`。
- 測試（Windows、Godot 4.7.2、`tools/run_all_checks.ps1` 隔離存檔）：`verify_warrior_actions_v2`（27/27）、`verify_basic_attacks`（209/209）全數 PASS；存檔格式未變。狀態 REVIEW。

### LOG-122｜2026-12-25｜WAR-ATK-01｜劍士第三段重斬放慢蓄力與 1.6 倍重擊傷害（DEC-399）

- `data/config/combat_config.json` 新增 `warrior_combo3_hit_sec: 0.24`、`warrior_combo_damage_mults: [1.0, 1.0, 1.6]`，並將 `warrior_combo_finish_cd_sec` 調為 `1.05` 秒；`scripts/combat/delayed_hit.gd` 與 `scripts/player.gd` 套用第 3 刀慢蓄力、1.6 倍傷害、1.25 倍擊退與命中敵人微幅鏡頭震動；`tools/import_warrior_royal_walk.py` 調整 `combo3` 影格權重為 `[5, 5, 7, 6, 5, 5, 12]`。
- 測試（Windows、Godot 4.7.2、`tools/run_all_checks.ps1` 隔離存檔）：`verify_core_config`（67/67）、`verify_basic_attacks`（209/209）、`verify_warrior_actions_v2`（28/28，含非暴擊傷害倍率驗證 `36 -> 36 -> 57`）全數 PASS；存檔格式未變。狀態 REVIEW。

### LOG-123｜2026-12-26｜WAR-WALK-01、WAR-ATK-01｜合入主線 2× 原生高清、皇室立繪與女劍士／AI 修正（DEC-400、A-268）

- **主線合併與編號順延**：合入 `origin/master`（`b599e92e`，含 PR #69／#71／#73 之 3 層晶石護盾、`HD-CHAR-01`／`HD-ART-01` 與 `PIXEL-SHARP-02`）；核對主線與開啟中 PR #70／#72／#75 後，將本分支既有紀錄重編為 `DEC-393..397, 399`、`LOG-117..122`（其中 `LOG-117` 後因與 PR #75 撞號，再改為 `LOG-124`）、`A-266..267`，消除全部撞號。
- **2× 原生高清與立繪（A-268）**：擴充 `tools/import_warrior_royal_walk.py` 支援 `--hd-out` 輸出 2× 原生圖集與立繪去雜點匯入；以 `pack_hd_character.gd --only=warrior/male_sword_motions` 打包 `assets/characters/v2_hd/warrior/male_sword_motions/sprite_frames.res`（200 張精靈，0 跳過）；`scripts/pixel_art.gd` 讓 `motion_frames` 同步接入 `_sharpest_frames_path()`／`_load_frames()`／`_forget_old_hd_sets()` 與單調遞增 `#motion_<seq>`；更新 `tools/verify_hd_character.gd`（`SETS=63` 並納檢 `motion_frames`）；將素材庫 `角色/職業角色/劍士/立繪.png` 清雜點後匯入 `assets/characters/v2/portraits/warrior/male.png`（1199×1312）。
- **一致性修正（P1）**：`scripts/player.gd` 將女劍士第 3 段收招 `swing_dur` 同步對齊 `_action_cd`（`1.05 s`，消除 0.23 秒閃回待機）；`scripts/bot_adventurer.gd` 讓男劍士 AI 冒險者普攻改播皇室 `combo1_<dir4>`（命中格 5，不再閃變舊藍背心）；補齊 `tools/capture_warrior_royal_walk.gd.uid` 並於 `tools/verify_warrior_actions_v2.gd` 新增 3 項回歸斷言。
- **握持基準與測試證據（Windows、Godot 4.7.2、`tools/run_all_checks.ps1` 隔離存檔）**：重錄 `tools/baselines/motion1_grip.json`（相對 `origin/master` 僅 `warrior_male_held` 55 筆變更，其餘 5 職業與女劍士 0 變更）；16 支核心與回歸測試全數 PASS（合計 6,037 項檢查／姿勢、0 失敗）：`verify_hd_character` 1514、`verify_warrior_actions_v2` 31、`verify_basic_attacks` 209、`verify_warrior_strikes` 181、`verify_warrior_whirlwind` 207、`verify_warrior_flame_sweep` 60、`verify_armed_sets` 354、`verify_weapon_hold` 148、`verify_motion_grip` 2496、`verify_movement_smoothness` 19、`verify_asset_integration` 337、`verify_base_shield` 145、`verify_core_config` 67、`verify_bots` 83、`verify_art_paths` 138、`verify_pixel_sharp` 48；無頭啟動 `--quit` Exit 0。
- **實機視覺驗收**：Vulkan Forward+（RTX 4060）擷圖存於 `D:/dev/NewfoundExile/evidence/warrior_royal_walk/20261226_234205/`，目視確認 2× 高清四向走路／待機／紅金三段斬、3 層晶石護盾疊加與 HUD 左上角新版立繪均清晰無誤。存檔格式未變。未驗證：完整全套 60 支腳本與人工實機長時間試玩。狀態 REVIEW。
- **2026-12-28 補記**：合入 `origin/master`（`3cc24fd8`，含 PR #70 潛能重鑄與分解、PR #75 等級成長），解決 5 份文件衝突，兩邊內容都保留。走路紀錄由 `LOG-117` 改為 `LOG-124`。
- 補記測試（Linux 雲端容器、Godot 4.7.2、存檔隔離、最多 3 支同時執行）：合併後跑全套 61 支，60 支通過。`verify_warrior_flame_sweep` 2 項失敗，與 LOG-094 記錄的主線情況相同。未驗證：Windows、人工試玩、外部日誌鏡像同步。


### LOG-125｜2026-12-28｜STAT-005｜每點防禦由 +1 改為 +5（DEC-401）

- 負責人同意調高每點防禦的效果。自由點數每點防禦由 +1 改為 +5，與命中、迴避相同（`combat_config.json` 的 `stat_point_gains`）。
- 只影響自由點數。裝備、等級成長、怪物的防禦與減傷公式不變。
- 能力值表的「每點加多少」改由設定讀取，不再寫死在介面。
- 存檔記的是點數，格式未改。已點防禦的舊角色讀檔後直接變成新效果。
- 模擬 684 場（條件同 LOG-117）。Lv.60 與 Lv.100 單人，每格 72 場，未獲勝場數（倒下或超過 240 秒）：

| 配法（每級 5 點，含等級成長） | 每點防禦 +1 | 每點防禦 +5 |
|---|---:|---:|
| 全防禦 | 29 | 21 |
| 攻 4：血 4：防 2 | 15 | 10 |

對照（不受影響）：不配點 34、全攻擊 19、全 HP 17、全迴避 18。

- **每點 +3**：全防禦仍有 26 場未獲勝，不夠有感。**每點 +8**：19 場，但防禦值過高，且開始出現打不完的場次。所以選 +5。
- **沒有打不死的配法**：HP 與防禦各半最耐打，Lv.60 與 Lv.100 仍有 15 場未獲勝，擊殺時間也較長。Lv.150 單人 BOSS，全防禦與 HP 防禦各半的 18 場都沒打贏。
- **低等級**：Lv.30 全防禦由 5 場未獲勝降為 0 場。Lv.60 隊伍打 BOSS 的時間不變（15.4 秒）。
- **限制**：自動戰鬥、每組 3 個種子、優良裝備、無潛能。倒下差幾場不能當成確定差異。平均配法也會稍微變強。
- **測試**（Linux 雲端容器、Godot 4.7.2、存檔隔離）：合併 PR #70 前全套 60 支通過；合併後重跑相關的 12 支，全部通過。
- **未驗證**：Windows 實機、人工試玩。容器的繪圖程式當掉，沒有截到能力值表的新畫面，欄位文字以自動測試核對。外部日誌鏡像待同步。

## LOG-126｜2026-12-28｜TOOL-005｜代理工作規則（REVIEW）

依任務區分唯讀、指定修改與自主開發。改按相依查閱文件，移除舊啟動指令與代理身分綁定，補上動畫連續動作驗收及鏡像工具例外。見 DEC-402。
文件驗收以 PowerShell 核對章節、引用、三種任務的行動邊界與鏡像內容，並執行 git diff --cached --check。未改遊戲或存檔，未跑 Godot 測試。實際任務成效待觀察。

TOOL-005／LOG-126 追加（2026-12-28，PR #77）。§1 定義長時間開發的里程碑、停點與交接，§2 加入隔離試玩、修正及回歸，§7 分配多代理責任並保留全機串行測試，§6 明確沿用現有 PR。文件驗收核對章節、行動邊界、鏡像及 Git 差異。未執行遊戲或多代理長跑。

TOOL-005／LOG-126（2026-12-28，PR #77）。AGENTS.md 按 L0 至 L3 分級，依目標整合相關 ID、沿用 PR。交付時統一記錄，只有實際衝突才暫停相關工作。README.md 同步修正。已核對分級、引用、權限及 Git 差異，未跑遊戲。

### LOG-127｜2026-12-28｜WAR-ATK-01｜男劍士四方向三段普攻統一重畫（DEC-403、A-269）

- 負責人先要求補齊南、北向普攻，試看後指出東西與南北的畫風明顯不同，並同意以 Codex 重新生圖。南、北向先換上專屬圖，東向三刀再依同一套做法重畫，西向由東向鏡像。
- 四個方向格數相同（16／16／18），命中格也相同，放在 `combat_config.json` 的 `basic_attack.male_combo_contact_frames`（`[9, 7, 5]`），玩家與 AI 冒險者共用。命中時間（0.15／0.24 秒）、動作總長、傷害都沒有改。
- `tools/import_warrior_royal_walk.py` 改為四個方向各讀自己的圖，每格時間比例由素材的 `meta.json` 提供。一般圖集 200 格，高清圖集 344 張（原 200 張），高清檔由 6.1 MB 增為 12.1 MB。
- 畫風量測（2× 尺寸，三刀所有格平均）：

| 方向 | 人物飽和度 | 清晰度 | 火焰飽和度 | 火焰面積（千像素／格） |
|---|---:|---:|---:|---:|
| 舊東、西 | 0.30 | 37.1 | 0.68 | 2.6 |
| 新東、西 | 0.31 | 36.7 | 0.80 | 3.5 |
| 南 | 0.34 | 38.0 | 0.79 | 3.0 |
| 北 | 0.26 | 38.6 | 0.81 | 2.7 |

- 修正既有錯誤：高清角色圖被快取淘汰後再載入時，畫面上正在使用的圖會再縮小一半（截圖時 AI 冒險者一出現，玩家就變成一半大）。`PixelArt._load_frames()` 改為每張圖各自記錄是否縮過。新測試在修正前失敗（62×74 變成 31×37），修正後通過。
- 合入 `origin/master`（`e0691e48`）。四份紀錄文件兩邊都是新增，全部保留。
- **測試**（Windows、Godot 4.7.2、存檔隔離）：全套 61 支跑一次，59 支通過、2 支失敗，兩支單獨重跑都通過。`verify_basic_attacks` 有 3 項失敗，是測試寫死舊圖的命中格（5、2、2），改為新圖的命中格後 209 項通過。`verify_wild_maps` 有 11 項切換場景超過 600 毫秒（最高 2,806 毫秒），單獨重跑為 143 至 565 毫秒，1,536 項通過，推測是當時電腦忙碌，原因未進一步確認。`verify_warrior_actions_v2` 42 項、`verify_hd_character` 1,514 項、`verify_warrior_strikes` 181 項、`verify_warrior_flame_sweep` 60 項、`verify_bots` 83 項皆通過。
- **畫面檢查**：以 Vulkan 拍下四個方向三刀的揮劍前、命中、收招，以及 AI 冒險者四個方向，存於 `D:/dev/NewfoundExile/evidence/warrior_royal_walk/20261228_143828/`。四個方向的線條、火焰與腳底位置一致。對照圖與 GIF 存於 `D:/dev/NewfoundExile/evidence/warrior_ns_combo_trial_v3/`。
- **已知限制**：第 1、2 刀命中前只有 0.15 秒，起手格每格約 0.02 秒，肉眼不易看清。東、西向火焰面積比南向大約 17%。南向第 1 刀部分格的劍鞘偏短。東、西向的待機圖仍是舊的一批，線條比南、北向待機粗糙，這次沒有處理。
- **未驗證**：人工試玩手感、低階顯示卡的記憶體用量。存檔格式未改。狀態 REVIEW。

## LOG-128｜2026-12-28｜WAR-ATK-01｜男劍士三刀重新設計、連段順暢度與新站姿（DEC-404、A-270）

- 負責人試玩後提出三點：站姿和攻擊圖不同、攻擊有卡頓感且第三刀要保持攻擊姿勢、東西向第三刀有多餘動作。並指定三刀為右到左、左到右、右到左大範圍，左右以角色自己為準。
- **三刀**：第一刀由角色右側砍到左側，第二刀反手砍回右側，第三刀由右到左大範圍橫掃並收在左側弓步。三刀的命中格為 `[5, 7, 5]`。命中時間（0.15／0.15／0.24 秒）、間隔與傷害不變。
- **沿用與重畫**：東向第一刀重畫，三個方向各補第三刀的收勢、回手與收劍，東向補第二刀開頭，共用 Codex 5 次（上限 8 次）。南、北向第一刀拿掉舉劍過頭的格子後沿用。西向鏡像東向，持劍手因此左右相反，與先前做法相同。
- **卡頓原因**：怪物被擊退後，自動追擊會把每一刀的收勢切成走路動畫，下一刀前走路 0.2 至 0.7 秒；第三刀後另有約 0.015 秒的站姿閃現。修改前後的逐格時間線在 `D:/dev/NewfoundExile/evidence/warrior_combo_flow_v4/timeline_before.txt` 與 `timeline_after.txt`。
- **修正**：追擊距離在 60 px 內時保持攻擊姿勢跟上，停止攻擊才播收劍動作再站直，第三刀接第一刀時先把劍帶回右側。玩家用鍵盤移動仍可立即打斷。數值在 `combat_config.json` 的 `basic_attack.combo_flow`。
- **畫面更新時間**：中位數 7 毫秒。量測中偶有 22 至 138 毫秒的單次停頓，較大的幾次出現在測試清空怪物後的整批補怪。補怪單獨計時為 13 至 16 毫秒。這部分沒有修改。
- **站姿**：四個方向改用與攻擊同畫風的站姿，各 12 格輕微呼吸，腳底不動。走路圖沒有更換，和新站姿、攻擊圖相比頭較小、身形較瘦，切換時看得出差別。
- 高清圖檔由 12.1 MB 減為 11.1 MB（307 張）。
- **測試**（Windows、Godot 4.7.2、存檔隔離）：全套 61 支跑一次，60 支通過。唯一失敗的是 `verify_motion_grip`（5 項）：盾牌位置跟著畫面上的拳頭計算，換站姿後移動不到 0.6 px。重錄基準（只有 `warrior_male_held_*_6` 5 筆副手變動）後單獨重跑 2,496 項全過。劍士專用 58 項、普攻 209 項、高清角色 1,514 項全過。
- **畫面檢查**：遊戲內錄下四個方向各三輪連打並逐格看過，存於 `D:/dev/NewfoundExile/evidence/warrior_combo_flow_v4/`（`game_e.jpg` 等四張、`four_directions_3rounds_normal.gif`、`four_directions_3rounds_slow.gif`、`before_after_slow.gif`）。
- **未驗證**：人工試玩手感、低階顯示卡的記憶體用量。存檔格式未改。狀態 REVIEW。

## LOG-129｜2026-12-28｜WILD-ANIM-09、A-265｜接入素材庫現成的圖（REVIEW）

- **小熊與梅花鹿**：接入素材庫既有的待機、走路、攻擊、受擊，取代單張待機、10 格走路與程式前撲。一般圖與 2 倍高清圖都由原圖製作，前四組沒有生成新圖，也沒有用 AI 放大。
- **格數**：梅花鹿待機 24、走路 16，小熊待機 20、走路 23，各取一段可循環的動作。攻擊 4 格，第 3 格開始時命中。受擊 3 格。挑格方式沿用 DEC-353。走路一輪約 1 秒，與原本相同。
- **潛能重鑄石**：背包與掉落物改用素材庫圖示（A-265），程式畫的石頭只在缺圖時出現。實圖是暗紫灰八角石配橘銅色箭頭，縮小後以橘色為主，與 A-265 原訂的紫色系略有不同，待負責人確認。
- **匯入工具**：`import_wild_monsters.py` 新增白底圖去背與 `--only`，`import_hd_monsters.py` 共用。
- **死亡動作（同日追加）**：負責人要求以 generate2dsprite 補上。兩隻各 6 格（90／110／120／180／260 毫秒，最後一格停住再淡出），第 4 格為腐化能量炸開的特效。用已登入的 Codex 生圖 2 次。技能建議用影片生成角色動作，但該環境沒有影片工具，改用一張 6 格圖。第 6 格藤蔓由程式調暗。
- **不變**：血量、攻擊、速度、攻擊距離、命中時間與存檔。
- **與 WILD-ANIM-08 的關係**：分支 `claude/relaxed-bohr-lojnkk` 的小熊爪擊是未合併的備案，紀錄寫明既有素材合用就取代，因此不再需要。
- **測試**（Linux 雲端容器、Godot 4.7.2、存檔隔離、最多 4 支同時執行）：全套 61 支，59 支首次通過。`verify_hd_character` 因梅花鹿極小的光點失敗，匯入時去掉小於遊戲一個像素的碎點後，與 `verify_wild_monsters` 重跑通過。`verify_warrior_flame_sweep` 有 3 項失敗，是已知會時好時壞的測試，負責人表示後續會再修改。
- **死亡動作的測試**：`verify_wild_monsters`、`verify_hd_character`、`verify_wild_maps`、`verify_loot_and_auto`、`verify_core_config` 通過，沒有重跑全套。
- **畫面**：在翡翠草原 I 截圖檢查兩隻的五組動作。
- **盤點**：仍缺死亡動作的有兩種面具猴、魔法書、小精靈、小骷髏。山賊頭目與大型機器人只有立繪，尚未登場。
- **未驗證**：Windows 實機、人工試玩、`run_all_checks.ps1`。外部日誌鏡像待同步。

## LOG-130｜2026-12-28｜DUN-001～004｜輿圖隨機副本（REVIEW）

- **掉落**：怪物、BOSS 與史萊姆會掉「輿圖」，基本 2%，受物品掉落率加成。自動拾取的「輿圖」篩選可用。
- **開啟**：星環城中央傳送門按 F，確認後消耗 1 張。副本生成且載入成功才扣，生成失敗或連點都不會多扣。
- **地圖**：依種子生成 7～9 個房間與走道，七種外觀。同種子可重現。BOSS 房只連最近的房間，其他怪物不會被擋在 BOSS 後面。
- **等級**：怪物與 BOSS 固定為開啟時的玩家等級，途中升級不變。
- **離開**：打倒 BOSS 後從 BOSS 房離開。中途離開要按兩次。倒下會回星環城並關閉副本。
- 測試工具（F10，只在除錯版）加了「取得 5 張輿圖」，方便試玩。
- **測試**（Linux 雲端容器、Godot 4.7.2、存檔隔離）：`verify_atlas_dungeons.gd` 312 項全過，含 100 組種子的連通、出生點與出口檢查，每張平均約 5 ms、最慢約 15 ms（門檻 40／120 ms）。
- **全套** 62 支中 61 支通過。`verify_warrior_flame_sweep` 失敗，這支在 master 上原本就會失敗，負責人已知。
- **火焰橫掃測試**：負責人要求「先拿掉」，因為劍士技能都要大改。已把 `verify_warrior_flame_sweep` 移出 `run_all_checks.ps1`，腳本檔保留。技能本身見 LOG-131。
- **畫面**：以 `capture_atlas_dungeons.gd` 截圖檢查七種主題的入口、怪物房、BOSS 房與全圖。使用 OpenGL 相容模式，不是遊戲正式的 Forward+。
- **未驗證**：Windows 實機、戰鬥難度與手感、每場所需時間、輿圖掉落多寡的感受。外部日誌鏡像待同步。
- 暫定規則見 DEC-406。

## LOG-131｜2026-12-28｜SK-WAR-FLAME-01｜劍士 Q「橫掃」先停用

- 負責人說「火焰橫掃先拿掉、因為劍士的技能都要大改」，並選擇現在就拿掉技能。規則見 DEC-407。
- 按 Q 不會施放，技能欄顯示「改版中，暫無技能」，自動戰鬥會跳過 Q，一轉按鈕不再寫解鎖橫掃。W、E、R 不變。
- **測試**：全套 61 支，首輪 54 支通過，7 支因為預期 Q 是橫掃而失敗。更新後這 7 支都通過，並新增 Q 停用時的檢查。測試中會暫時打開橫掃，保留原本的檢查範圍。
- 截圖確認技能欄與提示文字（OpenGL 相容模式）。Windows 實機未驗證。

## LOG-132｜2026-12-28｜AFX-005｜刪除沒有作用的潛能（REVIEW）

- 逐一對照 21 種潛能的使用處，只有火、冰、電、毒抗性沒有作用，因為沒有任何攻擊傳入元素傷害。四種已刪除，剩 17 種。
- 暴擊抵抗有作用但用途有限：怪物暴擊率只有 3～5%，加上角色基礎 1%，最低一條（5%）就足以讓怪物無法暴擊，再多沒有效果。這次不改。
- 舊存檔的穿戴、背包與倉庫裝備在讀檔時替換，規則見 DEC-408。
- **測試**（Linux 雲端容器、Godot 4.7.2、存檔隔離、最多 4 支同時執行）：全套 61 支通過。`verify_appraisal` 新增舊存檔的檢查，涵蓋穿戴、背包、倉庫與重複讀檔。能力值表以截圖檢查（OpenGL 相容模式）。
- 2026-12-29 合併 master（PR #74、#83、#84、#86）後，重跑相關 23 支，22 支通過。`verify_save_v3` 的讀寫時間在 4 支同時跑時超過 10 ms 門檻，單獨跑通過。背包變大後，舊潛能檢查原本多花約 2 ms，已改為每次讀檔只查一次刪除清單，現在多約 0.6 ms，單獨跑為 7.8～9.2 ms。改完後重跑 9 支全部通過。
- **未驗證**：Windows 實機、人工試玩、`run_all_checks.ps1`。外部日誌鏡像待同步。

## LOG-134｜2026-12-28｜SFX-001｜第一批音效（REVIEW）

- **有聲音的時機**：打中（一般與爆擊不同聲）、受擊、護盾擋下、走路、怪物／史萊姆／BOSS 死亡、玩家倒下、升級。共 11 種、39 個檔案。
- **腳步**：依走路動畫的進度，每輪兩步，在腳落地的那一格發聲。現有 6 格走路、德魯伊與 PR 74 的 12 格走路都是第一格與正中間落地，換圖不必改。石地與草地聲音不同，場景分類在 `sfx.json`。
- **音量**：系統選單新增「音效音量」拉桿，預設 80%，存在帳號設定 `settings.sfx_volume`。舊存檔沒有這欄就用預設值，拉到 0 為靜音。
- **播放**：新增 Autoload `SfxPlayer`（`scripts/core/sfx.gd`）。同一種聲音有最短間隔，範圍技能打中一群怪不會疊成噪音。遠處的打擊會變小聲。音量、間隔、音高變化都在 `sfx.json`。
- **來源**：首版為 Kenney 的 CC0 音效（後續更動見下方試聽回饋），見 `assets/audio/sfx/CREDITS.md`、DEC-410。專案與雲端素材庫原本都沒有遊戲音效；筆電離線，`D:/dev/遊戲素材` 未查。
- **不變**：戰鬥數值、命中時機、掉落與隨機數（音效用自己的亂數）。
- **測試**（Linux 雲端容器、Godot 4.7.2、存檔隔離、4 支同時執行）：全套 62 支全部通過，含新增的 `verify_sfx.gd` 34 項。之後只調整腳步音量與拉桿外觀，重跑 `verify_sfx`、`verify_input_bindings`、`verify_world_map_and_hub` 通過。
- **錄影**：以 OpenGL 相容模式錄了走路、打怪、升級、受擊與倒下，確認各時機都有聲音、沒有破音。
- **未驗證**：聲音好不好聽需要人耳確認，這次只量了音量與時間點。Windows 實機未驗證，外部日誌鏡像待同步。
- **沒做**：背景音樂、技能專屬音效、揮空、撿東西、介面按鍵、AI 隊友的腳步。
- **試聽回饋（同日追加）**：負責人要求「打怪要有砍東西的聲音，死亡則是人類的叫聲」。
  - 打擊與爆擊改為刀刃劃過、砍進肉與重擊混合的聲音，所有職業共用。
  - 玩家與 AI 隊友倒下改為人類叫聲，男女不同，取代原本的下行音樂。蒙面黑衣人、蒙面刀客、妖刀刀客與山賊頭目 BOSS 死亡時也會叫（`enemies_config.json` 的 `death_voice`）。動物、機械、雕像與史萊姆維持非人聲。
  - 人聲第一版太像慘叫，負責人從 19 個候選中選了「男 1、女 1」（短促悶哼），已換上。來源為 0 A.D.（Wildfire Games，CC BY-SA 3.0），發布時要註明出處。砍擊聲仍為 CC0。（同日攻擊聲再依候選更換，見下。）
  - 砍擊聲以 YAMNet 聲音分類模型檢查，判為 Whack／Slap（首批砍擊聲，後來已更換）。換上男 1、女 1 後只重跑 `verify_sfx`、`verify_wild_monsters`、`verify_core_config`，全部通過。
  - 測試：`verify_sfx`、`verify_bots`、`verify_wild_monsters`、`verify_core_config`、`verify_atlas_dungeons`、`verify_loot_and_auto`、`verify_skeleton_mage`、`verify_base_shield` 通過，沒有重跑全套。
- **攻擊聲選定（同日追加）**：負責人從 23 個候選中選了「砍 2、刀劍 5、法術 4」。
  - 初心者、劍士、忍者、槍騎兵輪流播砍 2 與刀劍 5；機械師、德魯伊、魔法師播法術 4。職業對應由 Claude 判定，設定在 `sfx.json` 的 `hit_by_job`。
  - 爆擊為同一個聲音加上重擊聲。裁掉揮刀的前段，讓聲音和傷害數字同時出現。
  - BOSS 必殺無視護盾扣血時（BOSS-FIGHT-001）也有受擊聲。
  - 召喚物沒有職業，使用砍擊聲。來源為 0 A.D. 與 Flare（CC BY-SA 3.0）。目前共 14 種、36 個檔案。

## LOG-133｜2026-12-28｜PROG-001、BOSS-RWD-001｜放慢升級、提高 BOSS 報酬（REVIEW）

- **升級**：單人約 20 小時到 Lv.100（推算）。連續實測劍士與魔法師到 Lv.30 約 1.9 小時、到 Lv.45 約 3.6 小時，各 1 個種子。
- **BOSS**：血量不變。經驗等於同等級 25 隻怪，掉 2 件裝備、其中 1 件保證稀有以上且職業可用，另有強化石、放大鏡，輿圖機率 5 倍。
- **試玩**：以滑鼠鍵盤輸入從創角玩到 Lv.13（男劍士，含 3 場輿圖副本），發現 10 個問題，未在本次修改。
- **待決定**：強化累積過快，新裝備失去意義。Lv.126 以上沒有練功野外圖。
- **測試**：全套 62 支，60 支首輪通過，2 支更新 BOSS 掉落的預期後通過。
- **未驗證**：Windows 實機、Forward+ 畫面、Lv.13 以上人工試玩。外部日誌鏡像待同步。
- 量測與試玩細節見[當日日誌](開發日誌/115-12-28_開發日誌_升級速度與BOSS報酬.md)。規則見 DEC-409、DEC-411。

## LOG-135｜2026-12-28｜ENH-004｜強化上限等於裝備等級（REVIEW）

- Lv.30 裝備最多 +30。已超過的舊裝備保留原樣，不能再往上。新手武器不能強化。鍛造介面會顯示上限。
- 重跑 Lv.1 模擬，到 Lv.30 約 2 小時，與加上限前相近。到 Lv.100 推算約 21 小時，曲線不調整。
- **測試**：全套 62 支通過。Windows 實機與人工試玩未驗證，外部日誌鏡像待同步。
- 細節見[當日日誌](開發日誌/115-12-28_開發日誌_強化上限.md)。規則見 DEC-412。

## LOG-136｜2026-12-28｜SHIELD-002、BOSS-FIGHT-001、ENH-005｜BOSS 至少 5 分鐘、護盾回復、一轉新手武器（REVIEW）

- **護盾**：10 秒沒被打中才補滿，被打中就重新計時（DEC-413）。
- **BOSS**：血量拉長到 5 分鐘以上，加入三階段、躲不掉就扣半血的必殺與 3 秒虛弱。經驗等於 150 隻同級怪，掉 4 件裝備。輿圖副本可復活 2 次（DEC-414）。
- **一轉**：收回新手武器前先確認，舊存檔退還強化石與金幣。
- **模擬**：會躲必殺的單人 BOSS 戰 32 場，全部 5 分鐘以上，最久約 18 分鐘（Lv.30 劍士、槍騎兵）。
- **實際打**：Lv.14 劍士用最終血量打贏一場，5 分 21 秒。
- **測試**：全套 63 支：62 支首輪通過；`verify_boss_fight` 抓到 Lv.100 BOSS 血量低於 Lv.99，修正後重跑通過。這支測試另有一項會因怪物 MISS 而隨機失敗，已改寫並連跑 9 次通過。修正後相關的 6 支也重跑通過。合併主線的劍士新三刀（PR 74）後，全套 63 支全部通過。劍士 BOSS 戰重測 8 場（Lv.13、30、60、100），5 分 22 秒到 17 分 23 秒，與合併前相近，血量不用調整。2026-12-29 再合併主線的山賊頭目（PR 86）與背包 240 格（PR 84），全套 64 支全部通過。山賊頭目套用共同的階段、必殺與虛弱規則（DEC-420），模擬 12 種職業與等級組合都要 5 分鐘以上：最短 5 分 7 秒（Lv.60 德魯伊），Lv.13 劍士推算約 9 到 18 分鐘（以略低的血量實測 8 到 16 分鐘）。2026-12-29 PR 83 合併後，以滑鼠鍵盤輸入操作 Lv.14 劍士打山賊頭目（測試副本把輿圖 BOSS 都換成他）：4 分 3 秒就打贏，沒有倒下。因此把 Lv.13 的血量由 0.63 倍調回 0.8 倍，再打一場也打贏，依傷害速度推算整場約 6 分鐘（開頭由自動戰鬥打、結尾沒有計到時間）。同等級、潛能普通的劍士大約要兩倍時間。相關的 5 支測試通過，只改設定所以沒有重跑全套。
- **未驗證**：Windows 實機、Forward+ 畫面、真人手感。外部日誌鏡像待同步。
- 細節見[當日日誌](開發日誌/115-12-28_開發日誌_BOSS戰與護盾回復.md)。

## LOG-138｜2026-12-28｜BAG-001、SHOP-001｜背包 240 格、5 分頁與批次販賣（REVIEW）

- **背包**：24 格改為 240 格，分 5 頁，每頁 48 格，不分類。快捷欄維持 8 格。撿到的東西放進第一個空格，整理會整理全部頁。
- **換頁搬移**：拖著道具停在頁碼上會翻頁，直接放在頁碼上則放進該頁空格。背包裡新增鎖定按鈕。
- **商店**：勾選多件一次賣出，可按品質勾選，要按兩次才成交。鎖定的不能勾。強化過的裝備、快捷欄與非裝備道具不會被品質按鈕勾到。內容有變動時整批不賣。原本的單件販賣保留。
- **存檔**：32 格舊存檔讀取時自動擴充，道具位置不變，原檔先另存為 `account_save_v3.json.bag32.bak`。
- **相容風險**：新版存檔後，沒有這項改動的舊版本讀不到該存檔。
- **測試**（Linux 雲端容器、Godot 4.7.2、存檔隔離、最多 4 支同時執行）：新增 `verify_bag_and_shop.gd`，48 項全過，含以滑鼠事件拖曳到別頁。全套 62 支首輪 61 支通過，`verify_equipment_7slots` 仍以 32 格填滿背包，更新後通過。`verify_base_regression`、`verify_login_flow`、`verify_save_v3` 也改為新格數。
- **效能**：3 個角色背包全滿加 64 格倉庫，序列化與驗證中位數約 8.6 ms（門檻 10）。背包全滿時，一般更新約 1.9 ms，開啟商店、倉庫或分解清單約 65 ms，只在內容改變時重建。
- **畫面**：以 `capture_bag_and_shop.gd` 截圖檢查背包兩頁與商店四個狀態（OpenGL 相容模式，不是正式的 Forward+）。
- **未驗證**：Windows 實機、人工試玩、`run_all_checks.ps1`。外部日誌鏡像待同步。
- 規則見 DEC-415。試玩用 `tools/play_bag.cmd`。
- 2026-12-29 合併 master（PR #74 男劍士動作）後重跑全套 62 支，全部通過。

## LOG-140｜2026-12-28｜AUTO-005～007｜自動戰鬥繞牆與主動找怪、怪物不再黏住角色（REVIEW）

- **原因**：自動戰鬥看直線距離選怪、走直線。近戰頂著牆走，遠程對著牆射擊。怪物在角色上方時，被當成站在移動平台上。
- **修正**：新增 `scripts/combat/auto_path.gd`，選怪、撿東西與找怪都走尋路。怪物碰撞改為俯視模式。規則見 DEC-419。
- **修正前**（地下城，無頭執行）：新手、劍士各 10 分鐘，卡超過 15 秒 7 次與 12 次。魔法師 4 分鐘約有 207 秒在射牆。
- **修正後**（地下城，新手、劍士、魔法師各 10 分鐘）：卡住 2 秒以上 0 次，持續 3 秒以上射牆 0 次。
- **輿圖副本**（槍兵、機械師、劍士各一場 3 分鐘）：BOSS 以外的怪都清完。其中一場 BOSS 自己找上門，也打倒了。量測時角色血量固定補滿，沒有驗證生存。
- **黏住**：角色跑約 267 像素，四種怪只移動 11～53 像素。修正前史萊姆與史萊姆王會跟滿 267 像素。
- **效能**：找下一隻怪單次最慢約 2.3 毫秒。
- **測試**：全套 62 支首輪全數通過（Linux 雲端容器、Godot 4.7.2、存檔隔離、最多 3 支同時執行）。新增的 `verify_auto_battle_walls` 有 21 項檢查，在修正前的程式上會失敗。
- **試玩**：`tools/play_auto_battle.cmd`，Lv.20 直接站在地下城，獨立存檔。F4 換職業，F5 開輿圖副本。
- **未驗證**：Windows 實機、Forward+ 畫面、人工試玩手感。外部日誌鏡像待同步。

## LOG-141｜2026-12-29｜WILD-ANIM-10、HD-MON-02｜五隻小怪的死亡動作與六隻小怪的高清圖（REVIEW）

- **死亡動作與特效**：微笑面具野猴、持刀猴、魔法書、小精靈、學徒小骷髏各新增 6 格（90／110／120／180／260 毫秒，最後一格停住再淡出）。先前是程式把圖轉倒後淡出。第 4 格為特效最強的一格。12 種一般怪至此都有死亡動作。
- **生圖**：以 generate2dsprite、已登入的 Codex 生成，共 6 次（持刀猴重畫 1 次，因為第一版是向後倒）。技能建議角色動作用影片，沿用 WILD-ANIM-09 的一張 6 格圖做法。
- **高清圖重做**：野猴、持刀猴、魔法書、小精靈、機器人、黑衣人的身體改用素材庫原圖的顏色，面具紋路、毛髮、齒輪、書頁文字恢復清楚。輪廓與光暈沿用先前 AI 放大的版本，因為原圖帶有背景。404 格中 402 格由原圖更新，野猴攻擊第 1 格（原圖缺號）與持刀猴攻擊 1 格（與原圖差異過大）沿用舊圖。
- **工具**：`import_wild_monsters.py --fall-only` 只加死亡動作，其他影格逐像素保留。新增 `refine_hd_monsters.py`，自動比對每格出自哪張原圖，差異過大就不採用。
- **不變**：血量、攻擊、速度、命中時間與存檔。機器人、黑衣人的死亡動作沒有改。
- **測試**（Linux 雲端容器、Godot 4.7.2、存檔隔離）：`verify_wild_monsters`（新增五隻的死亡動作檢查）、`verify_hd_character`、`verify_wild_maps`、`verify_loot_and_auto`、`verify_core_config`、`verify_skeleton_mage`、`verify_asset_integration`、`verify_pixel_sharp`、`verify_atlas_dungeons` 共 9 支通過。這次只改圖與匯入工具，沒有跑全套。
- **畫面**：在翡翠草原 I 截圖檢查五隻的待機、攻擊與死亡（OpenGL 相容模式）。
- **已知小瑕疵**：野猴第 4 格腳邊有幾片碎片略帶粉紅。
- **未驗證**：Windows 實機、人工試玩、`run_all_checks.ps1`。外部日誌鏡像待同步。

## LOG-142｜2026-12-29｜BOSS-BANDIT-01｜山賊頭目的全套動作與必殺「狂風陀螺斬」（REVIEW）

- **動作**：待機 4、走路 6、攻擊 4、吼叫 2、旋轉 4、虛弱 2、倒下 6 格（共 28 格），1 倍與高清 2 倍圖都由原圖直接縮放。受擊取倒下第 1 格。各動作原圖的人物大小不同，匯入時以草帽寬度換算成一樣大。
- **必殺「狂風陀螺斬」**：吼叫 2 秒並顯示紅圈，攻擊 +30%、速度 -30% 共 7 秒；接著旋轉 4 秒，一邊追目標，每秒打一次，每次都有跟著他走的紅圈；最後虛弱 2 秒，防禦 -30%、原地喘息。時間與比例沿用 `world_config.json` 的 `wild_boss`，冷卻 15 秒。
- **登場**：山賊頭目營寨（Lv.106 到 125，倒下後 120 秒重生）。輿圖副本「蒼風古寨」的暫代 BOSS 也換成他。
- **暫定數值**：旋轉半徑 105、每次 0.9 倍攻擊、走速、血量倍率等，見 DEC-420。
- **修正**：試錄時發現旋轉打破玩家護盾後，護盾的衝擊會讓旋轉提早結束。改為吼叫可被破盾打斷，旋轉不會；冰凍仍可中斷兩者。
- **生圖**：以 generate2dsprite、已登入的 Codex 生成，共 6 次，另沿用先前試作的待機圖。技能建議角色動作用影片或逐張關鍵畫格，這次沿用一張圖畫一組動作再切格的做法。
- **測試**（Linux 雲端容器、Godot 4.7.2、存檔隔離）：`verify_wild_monsters`（新增吼叫、四次旋轉傷害、虛弱、走開可避開、冰凍與破盾）、`verify_hd_character`、`verify_wild_maps`、`verify_loot_and_auto`、`verify_core_config`、`verify_skeleton_mage`、`verify_asset_integration`、`verify_pixel_sharp`、`verify_atlas_dungeons` 共 9 支通過。另跑 59 支：57 支通過，`verify_skill_cooldowns` 因 BOSS 數量由 4 改為 5 而失敗，更新後通過；`verify_warrior_flame_sweep` 是已移出全套的既有失敗。
- **畫面**：在營寨錄影檢查移動、攻擊、必殺、虛弱與倒下（OpenGL 相容模式）。
- **已知小瑕疵**：走路時上半身幾乎不動；倒下後刀落在身體前方，略低於腳底線。
- **未驗證**：Windows 實機、人工試玩、戰鬥難度、`run_all_checks.ps1`。外部日誌鏡像待同步。與 PR 83（BOSS 血量與必殺改版）尚未對接，該 PR 合併後要統一虛弱與必殺傷害的算法。

## LOG-143｜2026-12-29｜WAR-ATK-01｜男劍士四方向三刀統一、走路跳躍死亡重畫、第三刀後 0.3 秒接第一刀（DEC-421、A-271）

- 負責人要求：第三刀最後一格的劍要順著軌跡收到角色左上方，走路、死亡、跳躍重畫成和攻擊一致的角色。
- **三刀**：負責人先比較後選定東、西向原本的動作，要求用現在的角色重畫，再用同一套動作做南、北向。四個方向都是 11／10／12 格，命中格相同（0 起算為 5、4、5），所以 `male_combo_contact_frames` 改為單一組。第一刀右到左、第二刀左到右、第三刀大範圍橫掃，劍停在角色自己的左上方。西向鏡像東向，南與北分別繪製。命中時間 0.15／0.15／0.24 秒與傷害倍率不變。
- **節奏**：負責人要求第三刀後約 0.3 秒就接第一刀。`warrior_combo_finish_cd_sec` 由 1.05 改為 0.54。實測第三刀命中到第一刀起手：站定、連點、自動戰鬥 0.80 → 0.30 秒，追擊被擊退的怪物 0.30 至 0.58 秒。每輪約 1.92 → 1.42 秒，普通攻擊每秒傷害約多 35%（試玩角色不含爆擊計算值 213 → 288），傷害數值未調整。玩家男女劍士共用，AI 劍士不受影響。女劍士第三刀接第一刀前原本閃一格站姿，已一併修正。
- **走路** 12 格 0.60 秒，**跳躍** 9 格（東、西 8 格）0.48 秒，**死亡** 9 格 1.05 秒。斜向沿用左右向的圖。
- **生圖**：都依 `generate2dsprite` 流程，以已登入的 Codex 生圖。走路、跳躍、死亡與第一版收尾 14 次，東向三刀 3 次，南、北向三刀 6 次。第一版收尾已被新三刀取代。南向走路第一張 12 格都是同一隻腳在前，未採用並重畫。東向走路有 1 格取自重畫的那張。
- **後製**：去背切格後另外做了縮放到站姿身高、走路的頭部縮小以符合站姿比例、腳底對齊、顏色對齊、去除紫邊與藍色殘留、欄距修正。東向走路調亮後腿，東向跳躍刪去劍方向翻轉的 1 格，死亡的火焰改為橘紅色，並去掉一點雜散火花。
- **三刀後製**：借相鄰格補上缺少的火焰與靴子，清除殘留的劍尖、碎點與縫隙。修補範圍與腳本在 `D:/dev/NewfoundExile/evidence/warrior_ew_redraw_v6/`、`warrior_sn_redraw_v7/`。
- **技能檢查，三刀新圖 9 張**：去背與切格都沒有 FAIL（東向第二刀先重排格子才通過）。`identity_head_ratio` 9 張都是 FAIL（0.865 至 1.196，標準 0.95 至 1.05），原因判斷為轉身與低頭時頭部外形改變，已在遊戲錄影逐格看過。WARN 有 `safe_frame`、`torso_drift`、`row_baseline`、`seam`，部分另有 `identity_residual`、`near_duplicates`。原始數值在上述資料夾的 `skill_qc.txt`。
- **技能檢查，走跳倒與第一版收尾 14 張**：去背後不透明的背景色像素為 0，切格檢查沒有 FAIL。逐格檢查 `identity_head_ratio` 在收尾三張、死亡三張、跳躍東與北為 FAIL，原因判斷為低頭、蹲下與倒地時頭部外形改變，已逐格看過。WARN 有 `safe_frame`、`boundary_band`、`near_duplicates`、`identity_residual`、`phase_coverage`、`leg_alternation`、`torso_drift`、`row_baseline`、`seam`。原始數值在 `D:/dev/NewfoundExile/evidence/warrior_full_redraw_v5/skill_new.txt`。
- 待機的底圖仍取自更早一輪的圖，呼吸由程式以單張站姿圖製作。該輪檢查結果在 `D:/dev/NewfoundExile/evidence/warrior_full_redraw_v5/skill_old.txt`。
- **限制**：選到非武器的快捷欄物品時，角色用空手圖組。死亡已換新造型，但空手的站、走、跳仍是舊的藍色背心，因為新圖的劍畫在手上。
- 高清圖檔 11.0 MB（308 張）。握持基準重錄 30 筆，都是男劍士走路的副手位置，最多移動 1.1 px。
- **測試**（Windows、Godot 4.7.2、存檔隔離）：全套 61 個測試全數通過（約 30 分鐘），其中劍士動作 77 項、普攻 209 項、握刀位置 2,496 個姿勢皆 0 失敗。
- **畫面檢查**：走路、跳躍、死亡與新三刀都在遊戲內錄影逐格看過。三刀與連續追擊的錄影在 `D:/dev/NewfoundExile/evidence/warrior_sn_redraw_v7/film_pace/`。前一輪錄下四個方向的待機、走路、三刀、跳躍、死亡並逐格看過，存於 `D:/dev/NewfoundExile/evidence/warrior_full_redraw_v5/`（`全動作_四方向_正常速度.gif`、`全動作_四方向_慢動作.gif`、`全動作一覽.png`、`新舊對照.png`、`game_*.jpg`）。
- **未驗證**：試玩版已開過，負責人對新節奏的回饋尚未收到。低階顯示卡的記憶體用量。存檔格式未改。狀態 REVIEW。

## LOG-144｜2026-12-30｜BOSS-MECH-01｜大型機器人的全套動作與必殺「機群與飛彈齊射」（REVIEW）

- **動作**：待機 4、走路 6、攻擊 4、開艙 2、連射 4、散熱 2、倒下 6 格（共 28 格），另有落下的飛彈 2 格。1 倍與高清 2 倍圖都由原圖直接縮放，受擊取倒下第 1 格。
- **普攻**：每 2 秒一發遠程子彈，從槍口火光處射出。
- **必殺「機群與飛彈齊射」**：開艙 1.2 秒，標出 5 個召喚位置；接著補滿 5 隻機器人，並連射 10 發飛彈，每 0.25 秒一發。每發都有 1.2 秒紅圈預警，第 1、4、7、10 發瞄準玩家當下的位置，其餘落在附近。最後散熱，也就是共同規則的 3 秒虛弱。冰凍會停掉還沒射出的飛彈，破盾不會。
- **召喚的機器人**：與 BOSS 同等級的一般機器人，沒有經驗與掉落，最多同時 5 隻，BOSS 倒下時一起倒下。
- **登場**：機樞反應廣場（Lv.86 到 105，倒下後 120 秒重生）。輿圖副本「齒輪機庫」的暫代 BOSS 也換成他。已開放的五張野外 BOSS 圖至此都有自己的 BOSS（赤岩巨猩領地的地圖尚未製作）。
- **打一場的時間**（自動戰鬥模擬，單人、同等級、裝備強化到等級一半）：Lv.13 德魯伊 7 分 1 秒、Lv.60 魔法師 16 分 30 秒、Lv.100 德魯伊 15 分 5 秒（以 0.75 倍血量實測，定案的 0.8 倍推算約 16 分鐘）；同條件打黑猩猩為 4 分 56 秒、15 分 33 秒、11 分 30 秒。機器人會分散火力，所以血量調低為 0.75 到 0.8 倍（DEC-424）。
- **生圖**：以 generate2dsprite、已登入的 Codex 生成，共 5 次，沒有重試，待機沿用先前試作。與山賊頭目相同，一張圖畫一組動作再切格。技能檢查去背後全部通過；原圖的 `safe_frame`（待機、必殺、倒下）與 `boundary_band`（必殺 50、倒下 88）有警告，逐格看過沒有裁切。
- **測試**（Linux 雲端容器、Godot 4.7.2、存檔隔離）：全套 65 支，首輪 64 支通過。`verify_boss_fight` 抓到高等級血量倍率下降會讓 Lv.100 附近的 BOSS 血量低於前一級，改為 Lv.60 以上固定 0.8 倍後，這支與相關 3 支都通過。`verify_wild_monsters` 新增普攻、召喚、10 發飛彈、虛弱、補滿機器人、冰凍、破盾與倒下清場的檢查。
- **畫面**：在機樞反應廣場錄影檢查移動、攻擊、必殺、散熱與倒下（OpenGL 相容模式）。
- **已知小瑕疵**：開艙那格有掀開的艙蓋，連射時沒有畫出來；走路時上半身幾乎不動。
- **未驗證**：Windows 實機、人工試玩、`run_all_checks.ps1`。外部日誌鏡像待同步。

## LOG-145｜2026-12-30｜BOSS-MECH-02｜機器人的普攻改成飛彈（試做，REVIEW）

- **普攻**：大型機器人與不受控的機器人（野外的與 BOSS 召來的是同一種怪）的普攻由光彈改為飛彈，各有大、小兩種造型。
- **軌跡**：從砲口射出，先慢後快，微微上升後俯衝到開火當下目標所站的位置。機身依飛行方向轉動，沿路冒煙，地面有影子，落點有黃圈，紅圈只留給大招。目標走開就能避開。
- **爆炸**：到達後播放 6 格爆炸，圓圈內的玩家、AI 冒險者與召喚物都會受傷（大型半徑 52 px、小型 30 px）。途中有牆會提早爆炸，牆後的人不受傷。發射者先倒下時只剩爆炸畫面。
- **未改**：普攻的傷害倍率、間隔與射程，以及必殺。數值見 DEC-425。
- **生圖**：以 generate2dsprite、已登入的 Codex 生成，共 2 次，沒有重試，技能檢查全部通過。大型飛彈第 2 格沿用第 1 格彈體，只換火焰；爆炸第 5、6 格的煙左右不對稱。
- **測試**（Linux 雲端容器、Godot 4.7.2、存檔隔離）：`verify_wild_monsters`（新增紅圈、走避、發射者倒下、隔牆、爆炸命中）與相關 7 支通過。沒有重跑全套 65 支。
- **打一場的時間**（自動戰鬥模擬，各 1 場）：Lv.13 德魯伊 9 分 22 秒（改前 7 分 1 秒），Lv.60 魔法師 16 分 28 秒（改前 16 分 30 秒）。第一版落點用紅圈，模擬角色只顧閃躲、幾乎不出手，因此改為黃圈。
- **Codex 審查**（負責人要求；提交 c2ea5c77，唯讀、未執行遊戲）：高 0、中 2、低 2，都已修正：發射者倒下的同一幀飛彈仍可能傷人；落點離機器人太遠時會提早落地；測試沒有驗證命中次數與必殺扣血比例；測試在沒有飛彈時會中斷。前兩項先確認舊程式會讓新測試失敗。
- **Codex 列為待確認、未改**：必殺飛彈從天而降，隔牆仍會被波及；飛行途中新出現的牆不會擋普攻飛彈。
- **Lv.90 打一場的時間**（自動戰鬥模擬，各 1 場）：德魯伊 10 分 43 秒、機械師 14 分 8 秒、槍騎兵 16 分 47 秒；劍士與忍者 20 分鐘內沒打完。都超過 5 分鐘的下限。
- **畫面**：在機樞反應廣場錄影，逐格看過大、小飛彈的飛行與爆炸（OpenGL 相容模式）。
- **未驗證**：Windows 實機、人工試玩、`run_all_checks.ps1`。爆炸尚無音效。外部日誌鏡像待同步。

## LOG-146｜2026-12-30｜PERF-SAVE-MAP-01｜存檔正規化與野外切圖效能優化（REVIEW）

- **任務範圍**：針對全套測試在負載下曾出現的 `verify_save_v3`（`<= 10.0 ms`）與 `verify_wild_maps`（`<= 600 ms`）切圖計時瓶頸，在不放寬任何測試門檻、不改動存檔結構與遊戲規則的前提下優化實際執行效能。
- **修改檔案**：
  - `scripts/core/account_save.gd`：提取常數 `_INT_ITEM_KEYS`、`normalize_account()` 略過空背包格、`_normalize_item_entry()` 改為單次 `get()` 且僅在 `TYPE_FLOAT` 時轉型寫回，並僅於 `has_retired and entry.has("affixes")` 時呼叫 `_Appraisal.replace_retired()`（實測 829 件物品正規化耗時由 `1.83 ms` 降至 `1.40 ms`）。
  - `scripts/world.gd`：新增實例層級上限 4 張的 `_painting_cache`（手繪 4K WebP）與 `_sheet_cache`（近期怪物高清 `.res`）LRU 快取並於 `_exit_tree()` 清空；將 `rebuild_navigation()` 由 `121×121` 全格迴圈改為 `fill_solid_region(region, true)` 後僅掃描實際可行走格（二次切圖 `load_scene` 由 `13.1–13.5 ms` 降至 `3.5–4.2 ms`）。
  - `scripts/enemies/wild_enemy.gd`：載入怪物圖表後透過 `world_ref.cache_recent_texture()` 納入實例 LRU 快取。
- **測試證據**（Windows 11、Godot 4.7.2、`tools/run_all_checks.ps1` 隔離存檔）：
  - `verify_save_v3`：**67/67 PASS**（`cpu_p50_ms=8.17 ms <= 10.0 ms`、`disk_p50_ms=20.49 ms <= 60.0 ms`）。
  - `verify_wild_maps`：**1,584/1,584 PASS**（16 張野外地圖全數過關；相鄰圖切換由 `141–188 ms` 降至 `24–42 ms`，例 `wild_emerald_boss 42.4 ms`、`wild_shadow_2 24.1 ms`、`wild_starlight_2 25.2 ms`、`wild_shadow_1 151.7 ms`）。
  - `verify_wild_monsters`：**216/216 PASS**、`verify_bots`：**83/83 PASS**、`verify_onboarding`：**164/164 PASS**、`verify_hd_character`：**1,518/1,518 PASS**、`verify_appraisal`：**69/69 PASS**。
- **未驗證／風險**：未重跑其餘非相關單元測試；快取上限固定為各 4 張貼圖，於 `World._exit_tree()` 清空。狀態：`REVIEW`。

## LOG-147｜2026-12-29｜ART-ITEM-HD-01｜11 項小道具 2× 高清手繪圖示正式換裝（DEC-422、A-272）

- **任務範圍**：依負責人 2026-12-29 核准之 11 項小道具高清重製清單（含發光漿果枝葉縫隙完整去背），將 8 項既有道具圖示（`hp_potion`、`high_potion`、`berry`、`gold_coin`、`enhancement_stone`、`reforge_stone`、`appraisal_magnifier`、`dungeon_atlas`）升級為統一高清手繪風格，並補齊 3 項原 16×16 程式繪製材料（`slime_gel`、`slime_core`、`core_shard`）正式圖示與 2× 高清貼圖。未改動遊戲數值、存檔結構與既有外部素材庫。
- **修改檔案**：
  - `assets/icons/v2/{appraisal_magnifier,berry,core_shard,dungeon_atlas,enhancement_stone,gold_coin,high_potion,hp_potion,reforge_stone,slime_core,slime_gel}.png`（256×256 RGBA，2×2 Box 縮圖無暈邊）與對應 `.import` 檔
  - `assets/hd/icons/v2/*.res`（11 份 512×512 RGBA，`density=2`，由 `tools/pack_hd_art.gd` 打包）
  - `scripts/pixel_art.gd`（`PROP_ASSET_MAP` 新增 `item_slime_gel`、`item_slime_core`、`item_core_shard`，保留 `_build_tex` 缺圖備援）
  - `tools/verify_asset_integration.gd`（靜態檢核擴充至 186 項並新增 `_verify_hd_item_icons` 驗證全部 11 項 512×512 像素／256×256 邏輯尺寸）
  - `tools/verify_hd_character.gd`（`SMALL_PICTURES` 由 433 更新為 444）
- **測試證據**（Windows 11、Godot 4.7.2、`tools/run_all_checks.ps1` 隔離存檔）：
  - 最終 Box 縮圖重匯與重打包後：`verify_asset_integration` **352/352 PASS**、`verify_hd_character` **1,536/1,536 PASS**（11 件新高清圖 `used_rect` 位移皆 `< 3 px`）。
  - 全套 66 支單元測試（`tools/run_all_checks.ps1 -Suite unit`）63/66 首輪通過後，於 `LOG-146` 修正 `account_save.gd` 正規化與 `world.gd` 切圖快取並併入最新 `origin/master`（`4d6def91`）重跑驗證，全數通過。
- **視覺證據（repo 外）**：`D:/dev/NewfoundExile/evidence/hd_item_icons_11/{items_4k_hd_comparison.png,items_4k_hd_lineup.png}`。
- **回歸與存檔檢查**：存檔格式與物品 ID 均未變動，`verify_save_v3` 67/67 與 `verify_base_regression` 148/148 全數通過。
- **未驗證／風險**：尚未由負責人於實機畫面確認 40×40 背包／商店格實際呈現效果。狀態：`REVIEW`。

## LOG-148｜2026-12-29｜LOGIN-UI-02｜登入與創角介面升級：方案 B 兩段式標題與選角大廳（DEC-423、A-273）

- **任務範圍**：依負責人 2026-12-29 拍板（大廳採方案 B 兩段式、刪除角色改警示紅、創角頁三按鈕全保留），實作全螢幕主視覺標題畫面、自適應三格角色大廳、跨頁共用系統設定對話框與強化版創角頁；自 `origin/master` 開出獨立副本 `wt_login_ui_v2`（分支 `feat/login-ui-v2`），並併入最新 `origin/master`（`12548a45`，含 PR #81–#87、#89–#91）。
- **修改與新增檔案**：
  - `assets/ui/title_backdrop.png`（自素材庫 `介面/NewfoundExile-pixel-title.png` 匯入，1672×941，原檔未改）與 `.import`
  - `scripts/ui/login_settings_dialog.gd`（新增：按鍵重綁、減少特效靜態模式、全螢幕切換，透過合併寫入持久化至 Account Save v3，完整保留 `sfx_volume` 等既有欄位）
  - `scripts/ui/login_screen.gd`（兩段式 `TitleView` → `SelectView` → `CreateView`、自適應 `MarginContainer`、動態待機角色精靈、轉職階級徽章、天空之城四方進度、警示紅刪除鈕與高階角色警示、雙擊進場／空位創角／鍵盤導覽、創角頁隨機名稱＋武器大圖預覽＋三顆底部按鈕）
  - `tools/verify_login_flow.gd`（更新刪角按鈕契約為 `delete_is_red`，並新增標題頁、設定持久化、創角武器預覽與三按鈕檢查，並保留 248 格背包檢核）
  - `docs/GAME_SPEC_FINAL.md`、`docs/DECISIONS.md`、`docs/ART_PIPELINE.md`、`docs/TASK_BOARD.md`、`DEVLOG.md`、`docs/開發日誌/115-12-29_開發日誌_登入介面升級.md`
- **測試證據**（Windows 11、Godot 4.7.2、`tools/run_all_checks.ps1` 隔離存檔）：
  - 併入 `origin/master`（`12548a45`，含 PR #81–#87、#89–#91）後重測 11 支相關測試：`verify_login_flow` **74/74 PASS**（`login_to_world_reference_ms=492.69 <= 600 ms`）、`verify_input_bindings` **58/58 PASS**、`verify_ui_font` **4/4 PASS**、`verify_pixel_sharp` **48/48 PASS**、`verify_bag_and_shop` **48/48 PASS**、`verify_sfx` **71/71 PASS**、`verify_asset_integration` **352/352 PASS**、`verify_hd_character` **1,540/1,540 PASS**、`verify_base_regression` **148/148 PASS**、`verify_art_paths` **154/154 PASS**（10 支全數 0 失敗）；`verify_save_v3` 66/67 功能全過，僅 `cpu_p50_ms=21.91 ms` 受當下本機節能降頻影響（同組 `account_save.gd` 於 `LOG-146` 實測 `7.89 ms <= 10.0 ms` 67/67 通過，本分支未改動存檔腳本）。
  - Forward+ 實機視覺驗證（Vulkan 1.4.357 / RTX 4060）：0 錯誤擷取 4 張實機圖存於 repo 外 `D:/dev/NewfoundExile/evidence/login_ui_v2/{01_title_view,02_select_lobby,03_create_view,04_settings_dialog}.png`。
- **回歸與存檔檢查**：Account Save v3 結構完全相容，`_on_settings_saved` 採欄位合併保留 `sfx_volume`，248 格背包與 v2 舊存檔遷移測試均通過。
- **未驗證／風險**：尚未由負責人實際點擊體驗雙擊／鍵盤與全螢幕切換手感。狀態：`REVIEW`。

## LOG-149｜2026-12-30｜WAR-V2-01｜劍士新四招與四方向專用動作（REVIEW）

- **動作**：炎龍斬兩段、次元裂斬、聖劍裁決、雷神劍（拔刀、維持蓄力、上斬）都有東、西、南、北專用動作，1 倍與高清 2 倍圖。命中時間對齊揮劍的那一格。
- **特效**：火弧、炎龍、裂痕、聖劍陣、三段蓄力劍氣與落雷改用專用圖，沒有圖時退回原本的程式繪製。
- **修正**：雷神劍朝南時落雷會蓋住角色、上斬弧光碰不到敵人，兩項都已修正。
- **女劍士**：這四招暫時沿用普攻動作。圖與特效的位置已可依性別替換，不必改程式。
- **試玩**：`tools/play_warrior_v2.cmd`（獨立存檔）。F6 叫出怪物、F7 換性別、F8 不會死亡、F9 清冷卻、F5 切換新舊技能。
- **測試**（Linux 雲端容器、Godot 4.7.2、存檔隔離）：全套 67 支中 65 支通過。`verify_hd_character`（圖組數量 63 改 64）與 `verify_warrior_strikes`（要允許新增的動作）因測試的預期值過時而失敗，更新後單獨重跑通過。審查修正後重跑全套 67 支全數通過，其中 `verify_warrior_skills_v2` 共 246 項。
- **程式碼審查**：負責人筆電上的 Codex 唯讀審查一次，回報 9 項問題與 1 項待確認，全部已修正：鎖定敵人時自動普攻蓋掉預先按下的技能、暫停選單沒有取消雷神劍蓄力、開選單後仍可能命中、輸入緩衝影響其他職業、第一段被取消後仍可放第二段、轉職畫面顯示舊技能名、試玩工具切換版本的殘留輸入與按鍵衝突、收招截斷普攻動畫、事件紀錄無限累積，以及切換視窗時誤放雷神劍。複查確認全部修好，另指出試玩工具切換版本的冷卻殘留與 3 項測試抓不到舊問題，也已修正；把舊問題放回去時，新測試會失敗。
- **畫面檢查**：四招在四方向與斜向錄影逐格看過（OpenGL 相容模式）。
- **已知限制**：四招沒有專屬音效，只有打擊聲。特效圖約用 130 MB 顯示記憶體，低階顯示卡未測。
- **未驗證**：Windows 全套測試、人工試玩、數值平衡。存檔格式未改。狀態 REVIEW。

## LOG-150｜2026-12-30｜WAR-FEM-01｜女劍士皇室全動作與四招（DONE）

- **動作**：女劍士依立繪「劍士_女」重畫站立、走路、普攻三刀、接回第一刀、收劍、跳躍、死亡，以及炎龍斬兩段、次元裂斬、聖劍裁決、雷神劍，四方向都有 1 倍與高清 2 倍圖。格數、時間與命中格都和男劍士相同，西向是東向鏡像。
- **走路**：上半身 12 格共用同一張圖，左右位移為 0（負責人要求不要晃動）。
- **特效**：共用男劍士的特效圖，只有次元裂斬的殘影是她自己的圖。劍上的電光、升段閃光與出龍閃光依她每一格的劍尖移動，資料在 `skill_vfx_warrior_v2_female_clips.json`。
- **程式**：普攻節奏改看圖組有沒有 `comboend` 動作，不再看性別；AI 劍士相同。男劍士的圖與數值沒有改。她的三刀命中由舊圖的時間改成與男劍士同一格。
- **立繪**：登入與角色介面換成新立繪。
- **工具**：`import_warrior_royal_walk.py`、`import_warrior_v2_skills.py` 都有 `--gender female`。
- **測試**：全套 67 支（Linux 雲端容器、Godot 4.7.2、存檔隔離）中 66 支通過。未過的是 `verify_save_v3` 的速度門檻（存檔中位數約 10.1 到 11 毫秒，重跑 5 次都略超過，上限 10），功能檢查都通過；本次沒有改存檔程式，筆電上的 master 先前也有同一項失敗。`verify_warrior_actions_v2` 改為男女都測四方向；`verify_warrior_skills_v2` 新增女劍士的四招與劍尖特效檢查。
- **基準更新**：`verify_motion_grip` 只重錄女劍士拿非劍類武器時副手盾牌的位置（56 筆，最多差約 3.7 像素），因為身體圖換了；`verify_hd_character` 圖組數量 64 改 66。
- **程式碼審查**：Codex 額度用完，這個分支還沒有經過 Codex 審查。Claude 在負責人筆電上審過一輪，沒有嚴重問題。已修正：次元裂斬的紫色殘影原本是男劍士的身形，改用她自己的突進圖上色（存在 `assets/vfx/skills/warrior_v2_female/w.webp`）；新增檢查，男劍士特效圖重排後若沒有重跑女劍士的匯入，測試會失敗（故意移動座標確認過會報錯）。雷神劍上斬弧光與她的劍尖逐格比對後看不出脫離，維持共用。`verify_warrior_actions_v2` 的「跳躍清掉粉紅特效」檢查在 master 上就已無作用，未處理。之後依負責人指示改由筆電上的 Antigravity 審查（e180b079 對 master），逐項核對後遊戲程式沒有會影響玩家的問題；已修正：特效座標檢查補上藍、黃電光，`verify_basic_attacks` 第二刀命中格改為第 4 格，A-275 打包指令補上 `--src`。沒有改的輕度項目：北向蓄力電光剛出現的 0.14 到 0.2 秒約偏離劍尖 2 像素；特效以 `id` 取代時不分方向，日後只重畫單一方向時要留意。修正後只重跑 `verify_warrior_skills_v2` 與 `verify_basic_attacks`（都通過）。
- **畫面檢查**：四招在四方向錄影逐格看過（OpenGL 相容模式）。
- **已知瑕疵**：北向第一刀第 8 到 11 格看不到劍鞘（男劍士相同）；南向第三刀火焰邊緣有零星小黑點；北向死亡前兩格腳踝略有接縫；原始生成圖的頭部比例檢查有 13 張沒過，成品以目視檢查。
- **試玩**：負責人筆電（Windows）的試玩版在兩支劍士測試通過後開啟；負責人於 2026-12-30 15:05 同意合併（PR 93）。未驗證：聲音。存檔格式未改。狀態 DONE。

## LOG-151｜2026-12-30｜TOOL-006｜素材庫索引與職業總覽圖（REVIEW）

- **素材庫**：新增 `素材索引.json`（46 筆）與七個職業的 `總覽.png`（畫面取自 `assets/`），README 加入由索引產生的現用清單，其餘內容不變。沒有搬動或刪除素材。
- **工具**：`art_paths.py` 新增 `art_item()`、`art_in_use()`；`import_warrior_royal_walk.py`、`import_warrior_v2_skills.py`、`import_druid_skills.py`、`import_ninja_v78.py` 用編號查路徑。新增 `check_art_index.py`（檢查索引、更新 README）與 `build_art_overview.py`（產生總覽圖）。
- **男德魯伊走路**：素材庫的南、北向與遊戲不同，負責人決定保留遊戲的圖。只有索引明確標為現用時才會寫 `walk.png`，缺索引也不會覆寫；2 倍圖無法重做，工具在寫檔前就停止。
- **驗證**：四支工具都從素材庫重跑，寫出的圖片逐像素、文字檔逐字（不計換行）與已提交的檔案相同。索引查詢規則（沒有索引、沒有這筆、未採用、檔案不存在）逐項試過。遊戲程式與 `assets/` 沒有改動，沒有跑遊戲測試。
- **程式碼審查**：Codex 審查提出三項，都已修正：缺索引時走路圖仍會被覆寫、README 標記順序顛倒會寫壞內容、2 倍圖停止前已寫入技能圖。複查確認三項已修好，另指出德魯伊總覽圖多列一張遊戲沒用的技能圖示，已改為只列 `pixel_art.gd` 指定的圖示。
- **範圍擴大**：負責人指示所有圖片都放在素材庫總目錄。索引由 46 筆增為 140 筆，加入怪物、NPC、地圖、道具、介面、特效、舊版角色圖與生圖原稿，`assets/` 內每張圖片（PNG、WebP、JPG、SVG）都剛好對應一筆，`check_art_index.py` 會檢查。素材庫補收女劍士、部分男劍士、女德魯伊、商人、野狼與道具圖示的生圖原稿；找不到原稿的圖，改存遊戲圖本身。只複製，未改動原有素材。
- **未處理**：`import_wild_monsters.py` 仍指向已不存在的 `怪物/BOSS動畫序列圖/`（圖檔現在直接放在 `怪物/`）與 `素材盤點/` 下兩個怪物動作資料夾。`import_armed_sets.py`、`import_v2_jobs.py`、`import_hd_character.py` 仍讀整個職業資料夾，搬動資料夾時再改。`import_layered_vfx.py`、`import_armed_sets.py`、`import_hit_sparks.py` 所指的 6 個來源路徑在這次之前就不在素材庫。

## LOG-152｜2026-12-31｜TOOL-007｜職業素材改用新資料夾分類（REVIEW）

- **素材庫**：忍者資料夾改為 `1_現用`、`2_製作中`、`3_原稿`、`9_封存`（負責人 2026-12-30 同意先拿忍者試搬）。搬動 1,726 個檔案，搬動前後 SHA-256 全部相同，新舊位置記在 `忍者/3_原稿/搬動對照表_2026-12-31.csv`。沒有刪除素材。`四向製作規格.md` 和 `總覽.png` 留在最外層。
- **索引**：忍者六筆動作改為男女各一筆動作、各一筆 Q 雙重打擊；共 138 筆，檢查 0 個問題。
- **工具**：`import_ninja_v78.py` 改讀 `1_現用/忍者_素材索引.json`。`import_armed_sets.py` 新增 `--clip-folder`，可讀 `<男|女>/技能/<招式>/<方向>`。
- **驗證**：搬動前後各重跑一次忍者匯入（v78 圖集、短劍動作、雙重打擊、分身斬、閃現打擊），搬動後再加跑手里劍投擲與死亡，立繪另外比對，都和已提交的檔案相同。`verify_import_armed_sets.py` 0 failures。遊戲程式與 `assets/` 沒有改動，沒有跑遊戲測試。
- **程式碼審查**：Codex 指出手里劍的匯入指令路徑早已失效、死亡動作無法依文件重新匯入，都已修正：`import_v2_jobs.py` 認得新分類，並新增 `--motion`，忍者死亡用 `--motion die ninja` 匯入。複查再指出 `--motion walk ninja` 會把短劍動作蓋到空手圖、單一動作仍會重寫 `sprite_frames.tres`，已改為忍者只接受 `die`，單一動作只換圖片。
- **其他六個職業**：初心者 485、槍騎兵 1,174、機械師 911、魔法師 460、德魯伊 3,314、劍士 4,078 個檔案，同樣只搬動，搬動前後 SHA-256 全部相同。每個職業的新舊位置記在自己的 `3_原稿/搬動對照表_2026-12-31.csv`。女劍士立繪另外複製一份到 `劍士/1_現用/女/立繪.png`，`素材盤點` 的原檔保留。
- **索引（六職業）**：槍騎兵四招由每招一筆改為男女各一筆；共 136 筆，檢查 0 個問題。
- **工具（六職業）**：德魯伊、劍士的匯入工具與 `import_hd_character.py` 改讀新位置。`import_v2_jobs.py` 從素材庫只接受魔法師全套和忍者死亡，其他職業在寫檔前停止，避免把持武器圖蓋到空手圖。
- **驗證（六職業）**：初心者、槍騎兵、機械師、魔法師搬動前後各重新匯入 1,730 個檔案，0 個不同。德魯伊與劍士（男女動作、四招、特效、立繪）搬動後重新匯入，圖片像素與設定檔都和已提交的相同。`import_hd_character.py` 只確認初心者、劍士能從新位置跑完，沒有搬動前的數字可比。舊版劍士的 `import_warrior_actions_v2.py` 從新位置重做人物動作的結果相同，接著在特效停止，因為來源缺男劍士普攻的特效圖；這些圖在搬動前就不在素材庫。
- **程式碼審查（六職業）**：Codex 指出兩點，都已修正：換一種路徑寫法可以繞過 `import_v2_jobs.py` 的來源限制，改為比對實際資料夾；`ART_PIPELINE.md` 說空手原稿在素材庫，但檔案已不在，已改寫。
- **注意**：還沒合併主線的分支，匯入工具仍指向舊路徑。
