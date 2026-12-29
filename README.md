# NewfoundExile

以 Godot 4.7 製作的俯視角像素 RPG（單機，持續開發中）。玩家從新手教學圖「星環原野」出發，前往六座職業村莊轉職，以中央主城「星環城」為樞紐，往六大區域的野外地圖與 BOSS 前進。

> 完整企劃以 [`docs/GAME_SPEC_FINAL.md`](docs/GAME_SPEC_FINAL.md) 為唯一權威規格。下文只列 `master` 上已有程式的內容；標「待驗收」者已實作並有自動測試，但負責人尚未實機確認（狀態見 [`docs/TASK_BOARD.md`](docs/TASK_BOARD.md)）。

## 目前可玩的內容

**帳號與角色**
- 登入選角：一個帳號 3 個角色欄、共用帳號倉庫；創角可選性別與 Lv.0 新手武器。
- 新手教學（星環原野）→ 星環引導者五頁故事 → 傳送到任一職業村莊。
- 等級上限 150，每升 1 級得 5 點自由能力點；`S` 開能力值表分配點數。

**職業與技能**：初心者 + 6 職業，Lv.10／30／60／100 在各村教官處一至四轉，依序解鎖 `Q`／`W`／`E`／`R`。

| 職業 | Q | W | E | R | 普攻技能 |
|---|---|---|---|---|---|
| 劍士 | 改版中，暫停用（DEC-407） | 旋風斬（轉 7 秒，手動再按可停） | 躍擊 | 震地（蓄力 1 秒） | — |
| 忍者 | 雙重打擊 | 分身斬 | 影刃突襲 | 閃現打擊 | — |
| 槍騎兵 | 突刺 | 霸王槍 | 龍捲風 | 槍連擊 | — |
| 機械師 | 雙重射擊 | 手榴彈 | 小型機器人 | 呼叫支援轟炸 | — |
| [德魯伊](docs/GAME_SPEC_FINAL.md#43-德魯伊四招動作與戰鬥特效) | 治療術 | 召喚野狼 | 神聖守護 | 神聖之光 | 魔法彈 |
| 魔法師 | 連鎖閃電 | 蔓藤地獄 | 三重攻擊 | 火隕石 | 冰霜彈 |

- 26 招都可施放並有正式特效（待驗收）。劍士與忍者的技能已改為「揮到才命中」並配有專用動作，其餘職業的個別技能驗收還在進行。
- 技能數值在 `data/config/skills_config.json`，特效在 `skill_vfx*.json`。

![劍士旋風斬](docs/images/readme/warrior_whirlwind_emerald.jpg)
*劍士在翡翠草原 I 按一下 `W` 施放旋風斬，周圍的怪物是試玩工具用 `F6` 召喚的。*

![魔法師蔓藤地獄](docs/images/readme/mage_vine_hell.jpg)
*魔法師 `W` 蔓藤地獄施放後的三個瞬間（技能特效截圖工具）。*

**世界與怪物**
- 星環城：六座城門通往六村、共用倉庫管理員、補給商人；`M` 開大地圖（待驗收）。

![星環城廣場](docs/images/readme/star_ring_city.jpg)
*星環城中央廣場：輿圖傳送門、倉庫管理員與補給商人。*

![大地圖](docs/images/readme/world_map.jpg)
*按 `M` 開啟的星環大陸大地圖，標出主城、六村與各區野外圖。*

- 輿圖隨機副本（待驗收）：怪物掉落「輿圖」，在星環城中央傳送門消耗 1 張，進入每次不同的副本。
- 野外地圖（待驗收），每區「村莊 → I → II → BOSS 領地」雙向傳送：

| 區域（村莊） | 已開放地圖 | BOSS |
|---|---|---|
| 赤岩高原（鐵誓營地） | 赤岩峽谷 I | 尚未開放 |
| 星輝群峰（星塔村） | 星霧林徑 I、浮空學院外廊 II、不死法師聖壇 | 不死的骷髏魔法師 |
| 翡翠森境（古木庇護所） | 翡翠草原 I、暗蝕古林 II、狂暴巨熊秘境 | 狂暴巨熊 |
| 幽影林地（暮影聚落） | 漆黑密林 I、詭譎石像道 II、妖刀幽谷 | 蒙面刀客 |
| 蒼風草原（風矛前哨） | 深山竹林 I、武道高地 II、山賊頭目營寨 | 只有場地，BOSS 待動畫 |
| 齒輪荒原（銅輪工坊） | 蒸汽外區 I、鋼鐵廢廠 II、機樞反應廣場 | 只有場地，BOSS 待動畫 |

- 11 種一般怪（白／藍／黃變異、出手前搖、紅圈預警），BOSS 擊敗後 120 秒重生。數值在 `data/config/enemies_config.json`。
- 既有地下城與史萊姆王保留中：地下城中央設有安全區（商人與旅行 NPC 所在，怪物不會進入），兩隻史萊姆王都在地下城深處。天空之城 1 的四座浮島可練功。使用登入畫面的角色擊敗四方精英，靠近中央風晶按互動鍵即可查看帳號進度與尚缺方位。集滿四區永久解鎖資格，角色入場需 Lv.60，階段 4 尚未開放傳送。可用 `$env:SKY_DUAL_CAPTURE="1"` 後執行 `./tools/run_all_checks.ps1 -Only verify_sky_dual` 查看兩城截圖。

![四隻 BOSS](docs/images/readme/bosses.jpg)
*四隻 BOSS 的外觀（左起巨猩、狂暴巨熊、蒙面刀客、骷髏魔法師），由怪物截圖工具並排生成。巨猩目前只出現在地下城。*

![骷髏魔法師召喚](docs/images/readme/skeleton_mage_summon.jpg)
*骷髏魔法師的亡靈召喚。截圖工具把它生成在村莊旁拍攝，遊戲中它出現在不死法師聖壇。*

**其他系統**
- 7 部位裝備、七品質、裝備提示（`I` 背包，240 格、5 頁）。補給商人可勾選或按品質批次販賣（待驗收）。
- 自動戰鬥：自動喝水、索敵攻擊、依品質篩選自動拾取，介面按鈕開關（待驗收）。
- 組隊與 AI 冒險者隊友（`P`）。
- 鍵位可在設定頁重新綁定。

## 開啟與執行

1. 安裝 **Godot 4.7.2**（Forward+，版本以 `project.godot` 為準）。
2. 用 Godot 開啟專案根目錄的 `project.godot`，按 F5 執行；主場景是 `scenes/login_screen.tscn`。
3. 新的 git worktree 第一次使用前，先執行 `python tools/worktree_setup.py` 匯入貼圖。

測試版（debug build）可按 `F10` 或左上角「測試」按鈕，一鍵升到 Lv.100 並四轉。

### 試玩啟動檔（`tools/play_*.cmd`）

直接雙擊即可。需要 `Godot_v4.7.2-stable_win64_console.exe` 在 PATH 上。會以 Lv.100 四轉角色進入遊戲，**使用獨立的試玩存檔，不會動到正式存檔**。

| 檔案 | 用途 |
|---|---|
| `play_warrior.cmd` | 劍士，於赤岩峽谷 I |
| `play_warrior_sweep.cmd` | 劍士，先重新匯入橫掃圖，測 `Q` 270° 火焰橫掃（技能停用中，要先移除 `skills_config.json` 的 `disabled`） |
| `play_ninja.cmd` | 忍者，於赤岩峽谷 I |
| `play_ninja_shuriken.cmd` | 忍者，確認手里劍圖已匯入，測 `E` 手里劍投擲 |
| `play_skeleton_mage.cmd` | 劍士，直接進不死法師聖壇打骷髏魔法師 |

劍士試玩按 `F6` 在身邊召喚微笑面具野猴、兇狠面具持刀猴、失控魔法書、憤怒小精靈、學徒小骷髏、蒙面黑衣人及不受控機器人各 1 隻。再按一次會換掉上一批試玩怪，保留地圖原生怪。忍者試玩仍召喚 16 隻蒙面刀客。

`F7` 切換男／女、`F8` 切換無敵（預設開啟）。可加參數，例如 `play_warrior.cmd --gender=female --scene=wild_emerald_1`。

## 資料夾結構

| 路徑 | 內容 |
|---|---|
| `scenes/` | 登入（`login_screen.tscn`）、遊戲主場景（`main.tscn`）、玩家 |
| `scripts/` | GDScript：`core/`（設定、職業、存檔模型、輸入）、`combat/`、`skills/`、`equipment/`、`enemies/`、`ui/`；`world.gd` 以程式產生所有地圖 |
| `data/config/` | 所有可調數值的 JSON（戰鬥、職業、技能、裝備、掉落、怪物、世界） |
| `assets/` | 美術素材 |
| `tools/` | `verify_*.gd` 自動測試、`run_all_checks.ps1` 全套測試、`play_*.cmd` 試玩、`capture_*.gd` 截圖、`*.py` 素材匯入 |
| `docs/` | 規格、任務表、決策、進度與開發日誌 |

## 主要文件

| 文件 | 用途 |
|---|---|
| [`AGENTS.md`](AGENTS.md) | AI 開發規則（每輪必讀） |
| [`CLAUDE.md`](CLAUDE.md) | 架構重點與測試指令 |
| [`docs/GAME_SPEC_FINAL.md`](docs/GAME_SPEC_FINAL.md) | 最終權威規格（優先於 `GAME_SPEC.md`、`GAME_SPEC_V2_ADDENDUM.md`） |
| [`docs/TASK_BOARD.md`](docs/TASK_BOARD.md) | 任務 ID、相依與狀態 |
| [`docs/DECISIONS.md`](docs/DECISIONS.md) | 設計決策（`DEC-xxx`） |
| [`docs/PROGRESS_LOG.md`](docs/PROGRESS_LOG.md) | 每輪紀錄與測試證據 |
| [`DEVLOG.md`](DEVLOG.md) | 開發紀錄與歷史驗收 |
| [`docs/開發日誌/`](docs/開發日誌/) | 每日開發日誌 |
| [`docs/SYSTEM_PRODUCTION_PLAN.md`](docs/SYSTEM_PRODUCTION_PLAN.md) | 系統製作計畫 |
| [`docs/ART_PIPELINE.md`](docs/ART_PIPELINE.md) | 美術需求、匯入與驗收規則 |
| [`docs/ART_PROMPTS_WILD_MAPS.md`](docs/ART_PROMPTS_WILD_MAPS.md) | 野外地圖生圖提示詞 |

## 開發中與尚未完成

- **尚未做**：赤岩部落外圍 II、赤岩巨猩領地；山賊頭目與大型機器人 BOSS（待動畫）。
- **待負責人實機驗收**：輿圖副本、26 招技能手感與特效、野外地圖密度與難度、自動戰鬥、裝備強化、潛能重鑄與分解、武器手持動作、移動流暢度等，詳見任務表中 `REVIEW` 狀態的項目。
- 數值多為原型建議值，正式採用由負責人確認。

## 開發流程

在功能分支開發，PR 指向 `master`，不直接推 `master`。同一目標可涵蓋多個任務 ID，沿用開啟中的 PR，逐項驗收。分級、測試與日誌依 [AGENTS.md](AGENTS.md) 執行，沒有實際驗收證據不標 DONE。
