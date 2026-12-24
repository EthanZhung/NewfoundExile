# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## 專案概要
NewfoundExile（原名 CoreKeeperGodot）：Godot 4.7（GDScript，Forward Plus）俯視角像素 RPG，單機、持續開發中。主場景為 `scenes/login_screen.tscn`（登入選角）→ `scenes/main.tscn`。

## 必讀工作規則
`AGENTS.md` 是本專案的 AI 開發規則，**每輪都必須遵守**，重點：
- 每輪開始先讀 `README.md`、`docs/GAME_SPEC_FINAL.md`（最終權威規格，優先於 `GAME_SPEC.md`／`GAME_SPEC_V2_ADDENDUM.md`）、`docs/TASK_BOARD.md`、`docs/PROGRESS_LOG.md` 最後一筆；`DEVLOG.md`、`docs/DECISIONS.md` 用搜尋只讀和本次任務相關的段落（`DEC-360`）；涉及美術讀 `docs/ART_PIPELINE.md`。
- 一輪只處理一個 READY 任務 ID（P0→P1→P2）；狀態定義 TODO/READY/IN_PROGRESS/REVIEW/BLOCKED/DONE/REPORTED_DONE。沒有實際測試證據不得標 DONE；無法執行的測試要列為「未驗證」。
- 每次更新都要同步：`docs/TASK_BOARD.md`、`docs/PROGRESS_LOG.md`、`DEVLOG.md`、`docs/開發日誌/<民國年-月-日>_開發日誌.md`（例：`115-12-12_開發日誌.md`；2026 = 民國 115）與外部鏡像（`python tools/sync_devlog_mirror.py`，位置見 `tools/devlog_mirror.json`）；新決策寫入 `docs/DECISIONS.md`（`DEC-xxx`），新美術需求寫入 `docs/ART_PIPELINE.md`。
- 數值（掉落率、屬性、成長、成本、距離、時間…）放進 `data/config/*.json`，不要寫死。缺圖用可辨識暫代素材並登錄需求，不可假裝已有素材。
- 不擅自更換引擎／加重大依賴、清除存檔、改核心玩法或刪既有素材；交易／消耗／掉落須防連點與重試重複執行。
- 結束時用 `AGENTS.md` §5 的固定格式回報。

## 指令
雲端容器未安裝 Godot；開發者環境為 Windows，執行檔 `Godot_v4.7.2-stable_win64_console.exe` 已在 PATH（沒有 `godot` 這個別名，下方指令的 `godot` 請換成該檔名）。測試全部是 `extends SceneTree` 的無頭腳本，位於 `tools/verify_*.gd`，以 exit code 判定成敗（0 = PASS），失敗行以 `[FAIL]` 開頭。

```bash
# 單一測試
godot --headless --path . --script res://tools/verify_combat_math.gd
```
```powershell
# 全套（隔離 APPDATA 避免污染真實存檔）；Suite: all | unit | bench；-Only verify_xxx 只跑指定測試
powershell -File tools/run_all_checks.ps1 -Suite unit
```
- 新增 verify 腳本時要加進 `tools/run_all_checks.ps1` 的 `$unitScripts`。
- 測試會讀寫 `user://` 存檔，務必隔離（腳本已處理 `APPDATA`；手動執行時自行注意）。`run_all_checks.ps1` 同一時間只讓一組測試執行，其他副本的執行會排隊。
- 新的 git worktree（Orca／Claude Code 副本）先跑 `python tools/worktree_setup.py` 匯入貼圖；多副本協作規則見 `AGENTS.md` §7。日誌鏡像用 `python tools/sync_devlog_mirror.py` 同步。
- `tools/capture_*.gd` 產生截圖證據，證據不進 repo，存到 repo 外的 `D:/dev/NewfoundExile/evidence/<主題>/`（`DEC-362`；位置由 `tools/evidence_paths.json` 或環境變數 `NEWFOUND_EVIDENCE_ROOT` 決定，腳本經 `tools/evidence_paths.gd` 取得，不要寫死路徑）；`tools/*.py` 是素材匯入/切圖工具（Pillow 等，需使用者本機素材庫；位置由 `tools/art_library.json` 或環境變數 `NEWFOUND_ART_ROOT` 決定，一律經 `tools/art_paths.py`／`art_paths.gd` 取得，不要寫死絕對路徑）；`tools/gen_hand_anchors.gd` 在更換角色圖後重產手部錨點。

## 架構重點
- **Autoload**（`project.godot`）：`UiFont`（`scripts/core/ui_font.gd`）開場登記系統中文字型，避免每段中文都重新搜尋（`DEC-372`）；`GameConfig`（`scripts/core/game_config.gd`）載入並驗證 `data/config/` 下各領域 JSON（combat/jobs/equipment/skills/world/loot/enemies），驗證失敗時以內建預設 fallback 並 `push_warning`，用 `get_section(domain)` 取值；`PixelArt`（貼圖／SpriteFrames 快取與程式繪製）；`ItemDB`（物品定義、職業武器、舊職業 ID 對映）。`MCPRuntimeProbe` 與 `addons/godot_mcp` 為編輯器 MCP 外掛。
- **主流程**：`scripts/main.gd` 是協調者——串接 `World`、`Player`、`HUD` 的 signal，負責場景切換、自動存檔、Bot 生成與帳號角色槽讀寫。`world.gd` 透過 signal（`scene_change_requested`、各 NPC `*_interacted`、`progress_committed`）往上通知，HUD 再發 `*_requested` signal 回到 main；跨系統動作沿用這條 signal 路線而非直接互相呼叫。
- **場景／地圖**：`scripts/world.gd` 在單一 `World` 節點內以程式產生所有場景（教學「星環原點」、6 個職業村莊、主城 `star_ring_city`、地下城、天空之城…），`load_scene(scene_id)` 清空後重建 TileMap。場景 ID、村莊與主題資料集中在 `scripts/world_registry.gd`。
- **存檔**：`scripts/save_manager.gd`（I/O，`user://account_save_v3.json`；舊 `user://savegame.json` 由 `migrate_legacy_save_to_v3` 遷移）＋ `scripts/core/account_save.gd`（帳號資料模型：3 角色槽、共用倉庫、`validate_account`/`normalize_account`、以 `tx_id` 去重的倉庫交易）。任何存檔欄位變更都要維持向下相容並更新 `tools/verify_save_v3.gd`。
- **戰鬥／屬性**：`scripts/combat/stat_calculator.gd` 與 `combat_resolver.gd` 是純計算；所有傷害（含技能）都走 `Player.resolve_attack_against()` / `apply_attack_result()`，命中、爆擊、防禦、無敵、吸血、浮字因此一致。`auto_battle_controller.gd` 為自動戰鬥。
- **職業／技能**：`scripts/core/job_system.gd`（新手 + 6 職業、四轉）；`scripts/skills/skill_executor.gd` 依 `skills_config.json` 執行技能（`execute()` 回傳 `{ok, reason, ...}`，`ok=false` 時不得進入冷卻；多幀技能由 `physics_tick()` 推進、`interrupt()` 取消），特效設定在 `skill_vfx*.json`。
- **裝備**：`scripts/equipment/`——7 槽位、`equipment_instance.gd`（實例 ID、品質、強化、潛能）、`equipment_generator.gd`；握持姿勢與手部錨點由 `weapon_hold_styles.json` 與 `hand_anchors` 資料驅動。
- **敵人**：`scripts/enemies/`（`wild_spawner`、`wild_enemy`、`wild_boss`，資料來自 `enemies_config.json`/`enemy_clips.json`）；舊版史萊姆 `slime.gd`/`slime_king.gd` 仍用於地下城（天空之城已是純城鎮、不出怪，見 `DEC-345`）。AI 玩家為 `bot_roster.gd` + `bot_adventurer.gd`。
- `player.gd`（~3.5k 行）與 `hud.gd`（~3.4k 行）非常大，修改前先 grep 定位，採最小變更。
- 物理層：1 Walls、2 Player、3 Enemy、4 Pickups、5 Interactable、6 Bot。輸入動作定義於 `project.godot`，可重綁定邏輯在 `scripts/core/input_config.gd`（設定存於帳號 `settings.keybinds`）。

## 版本控制
在功能分支開發，不直接推 `master`；PR 指向 `master`。`.godot/` 與影片檔（`*.mp4` 等）已被忽略。
