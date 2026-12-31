# NewfoundExile 開發日誌（DEVLOG，原 CoreKeeperGodot）

## 2026-12-22｜SKY-GARDEN-SPEC｜天空之城皇家花園（文件）

- 核准晨曦、暮光兩張構圖。新增雙城安全區專章與參考圖，登錄 DEC-367、A-047、LOG-074。追蹤噴泉與花壇碰撞、座椅互動、橋口淨空及 8 種環境動畫。
- 文件驗證涵蓋圖檔與來源比對、相對連結及差異檢查。未變更遊戲程式、場景、執行素材或存檔。遊戲整合、碰撞與效能尚待實機驗收。

本檔案追蹤每個小階段的實作內容、異動檔案、驗證結果與後續待辦，確保專案能以小步快跑、每步可驗證的方式穩定推進。

---

## 總體進度總覽

| 里程碑 / 階段 | 內容摘要 | 狀態 |
| :--- | :--- | :--- |
| **M1 — 初心者轉職與獨立背包** | Lv.1 初心者出生、Lv.10 三職業轉職（含風術師遠程風刃）、24 格獨立背包、三階史萊姆、轉職祭壇、存檔 v1 與 41.5 秒實機錄影 | ✅ 已完成 |
| **M2 — 每圖 5 位可練等、可組隊機器人** | 獨立 Layer 6 (`Bot`)、共用增量 `AStarGrid2D` 尋路（含天空窄橋）、22 位候選 11 抽 5、自主狩獵與 Lv.10 自動轉職、組隊協戰與經驗加成、`P` 鍵組隊面板＋精簡隊友條＋小地圖標記、存檔 v1→v2 遷移與 2.5s 防抖存檔 | ✅ 已完成 |
| **M3-A — 金幣補給商人 NPC** | 地下城與天空之城廣場「補給商人 [E]」、8 項常駐商品購買、背包／快捷欄單售與全售、滿包與第 1 欄鎖定防呆、小地圖綠點標記 | ✅ 已完成 |
| **M3-B — `Q` 鍵職業主動技** | 四職業專屬主動技（初心者鼓舞衝刺、劍士 360° 旋風重斬、斥候疾風連閃必暴、風術師 6 道風暴新星）、HUD 快捷欄旁冷卻／增益顯示與點擊施放 | ✅ 已完成 |
| **M3-C — 史萊姆王 Boss 戰** | 地下城深淵史萊姆王（Lv.12）與天空之城風晶史萊姆王（Lv.15）、半血狂暴＋召喚護衛史萊姆＋蓄力衝撞、頂部 Boss 血條與小地圖紅金標記、相容組隊協戰與單次結算掉落 | ✅ 已完成 |
| **M3-D — 劍士第一批武器與握點對齊** | 匯入 6 張 256×256 裝備圖（長劍、銅劍、鐵劍、彎刀、單手戰斧、圓盾）與 `weapon_grips.json`，接上握點縮放對齊、可合成新武器與副手圓盾（防禦 +4） | ✅ 已完成 |
| **M4 — 七張地圖完整美術、教學圖示與 V2 角色接線** | 替換 23 張原型圖並匯入 96 張七圖拆件＋7 份場景對齊格網 JSON（含星塔村石橋）、4 張教學方向圖示、V2 初心者男女 40 組動畫與 9 職業男女立繪、3 張 V2 道具圖示註冊 | ✅ 已完成 |
| **PR-01 — Phase 0 基線鎖定與效能探針** | `SYSTEM_PRODUCTION_PLAN.md`、`verify_base_regression.gd`（`BASE-01`～`11`）、`bench_baseline.gd`、`run_all_checks.ps1`，579 項無頭回歸與 Forward+ 實機驗收 | ✅ 已完成 |
| **PR-02 — Phase 1 減法清理（移除採礦／合成／放置）** | 移除挖牆、鎬子、`RECIPES` 與 `C` 合成介面、建築與火把放置，加入舊檔 `LEGACY_REMOVED_ITEMS` 清洗，602 項無頭回歸與 Forward+ 實機驗收 | ✅ 已完成 |
| **PR-03 — Phase 1 集中化 JSON 設定與安全數值模組** | 6 份 `data/config/*.json`、`SafeMath` 大數保護、`GameConfig` 邊界校驗與安全回退 Autoload，`verify_core_config.gd` 66 項與全套 668 項回歸通過 | ✅ 已完成 |
| **PR-04 — Phase 1 實例 ID 與 Account Save v3 遷移** | `IdGenerator`、`AccountSave`（3 角色＋共用倉庫＋冪等存倉交易）、`SaveManager` 原子讀寫與 `DEC-310` 無備份直接轉換（`65f58ca`），`verify_save_v3.gd` 52 項通過 | ✅ 已完成 |
| **PR-05 — Phase 1 滑鼠移動、方向鍵輔助與全系統熱鍵重綁定** | `InputConfig`、移除 WASD 移動改由滑鼠左鍵移動／鎖怪追擊普攻＋方向鍵輔助、`Q/W/E/R/S/O/M/I/F/P` 衝突偵測與按鍵設定 UI 存檔至 v3（`c54864e`），49 項與實機通過 | ✅ 已完成 |
| **PR-06 — Phase 1 登入選角（3 角色欄）、創角、Lv.0 武器與共用倉庫** | `scenes/login_screen.tscn`、`LoginScreen`（0/3～3/3 三鍵狀態機、V2 初心者男女預覽、6 職 Lv.0 新手武器）、`StashPanel` 跨角色共用倉庫與 `World` 共用 `TileSet` 快取，62 項與 Forward+ 4 階段實機通過（**Phase 1 全部完成**） | ✅ 已完成 |
| **PR-07 — Phase 2 純函式統一屬性與 PoE 攻防結算器** | `StatCalculator`（12 屬性與上限）與 `CombatResolver`（強型別 `CombatParams`、物理減傷、純比值命中迴避、暴抗溢出、四元素 90% 上限、等差 ±10%），87 項通過 | ✅ 已完成 |
| **ART-B1B2 — V2 批次 1（裝備／基礎道具）與批次 2（26 招技能／2 召喚物）整合** | 驗收並匯入 66 張 RGBA8 像素圖與 V2 `weapon_grips.json`，接上 `PixelArt`（含 `get_skill_icon`、`get_summon_sprite_frames`）、6 把 Lv.0 新手武器正式圖與手持 256px 縮放修正，全套 1,017 項與 Forward+ 實機通過 | ✅ 已完成 |
| **PR-08 — Phase 2 Lv.150 上限、每級 5 點自由配點與 `S` 能力值表** | Lv.150 等級封頂（顯示 `MAX`）、每級 5 點自由配點（滿級累計 745 點，加 MaxHP 不回滿 HP）、實戰接線 `StatCalculator` 與 `CombatResolver`（含等差 ±10%）、`StatPanel` 顯示全 12 項屬性與 Account Save v3 持久化，全套 1,070 項與 Forward+ 實機通過 | ✅ 已完成 |
| **UX-6JOBS — 動態互動提示、教官限定轉職、地下城傳送與 V2 六職業八向動畫整合** | 移除 `[E]` 寫死提示與遠端切圖／轉職／倉庫按鈕、移除全地圖轉職祭壇改由各村教官單職轉職、新增地下城／天空之城傳送 NPC 與返回傳送點、匯入 V2 六職業男女共 2,304 張八向動畫並原生接線六職業存檔與手持武器，11 支功能／資產／UX 測試 1,031/1,031 PASS | ✅ 已完成 |
| **PR-09 — Phase 2 六職業資料收斂、四階轉職（10/30/60/100）與六村教官整合** | `JobSystem` 四階順序狀態機與武器分類收斂至 `jobs_config.json`、`Player`／`AccountSave` v3 持久化 `job_tier` 與 `unlocked_skill_ids`、六村教官對話卡一至四轉與技能預覽，全套 1,155 checks（`verify_jobs_four_tiers.gd` 137/137）與 Forward+ `PR09_LIVE_SMOKE` 11/11 PASS | 🔎 待審查（實作與驗證完成） |
| **PR-10 — Phase 3 7 部位裝備快照、七品質、`I` 背包穿脫與古代特效靜態模式** | `EquipmentInstance`／`EquipmentGenerator`／`EquipmentTooltip`、14 把 V2 武器＋6 件全職防具飾品、7 部位裝備欄與非色彩品質徽章、古代漸層與 `reduced_ancient_vfx` 存檔開關，全套 1,265 checks（`verify_equipment_7slots.gd` 90/90，`gen_10k_equips_ms=55.65 ms`）與 Forward+ `PR10_LIVE_SMOKE` 21/21 PASS | 🔎 待審查（實作與驗證完成） |
| **WP-002 — 武器手持優化：逐格手部錨點與七種握法** | V2 七職男女 2,128 格自動手部錨點（可手調覆寫）、武器跟隨每格動畫的手、單手／重武器／突刺／法杖／法書／槍械／投擲七種握法與攻擊動作、`verify_weapon_hold.gd` 128/128 | 🔎 待審查（待實機目視驗收） |
| **WP-005 — 隱藏浮動武器、改用角色美術內建武器、戰士改名劍士** | 浮動手持武器圖層預設隱藏；魔法師／德魯伊改用持書／持杖新版 768 格；劍士新增揮劍動作組；「戰士」顯示名稱改「劍士」（ID 仍為 `warrior`） | REVIEW |
| **WP-006 — 劍士、槍騎兵、機械師持武器動作接線** | 劍士待機／走路／跳躍全程持劍；槍騎兵持長槍、機械師持槍械（走路／跳躍／攻擊／死亡），共匯入 1,152 格；各職業武器共用一組動作（`DEC-325`） | REVIEW |
| **WP-007 — 初心者持短刀動作接線** | 初心者裝備新手武器時，走路／跳躍／攻擊／待機都拿著短刀（288 格），創角預覽與男女立繪同步更換；六種新手武器共用短刀外觀（`DEC-327`） | REVIEW |
| **ART-BG-01／ART-UI-01 — 場景背景與品質框接入** | 星環原野與六村加上完整外圍背景、交界裝飾與前景遮擋；背包、快捷欄、裝備欄顯示七品質外框與徽記 | REVIEW |
| **ART-AUDIT-01 — 美術全面比對** | 素材庫與遊戲內逐項比對；魔法師與德魯伊動作改用 PNG 原稿（768 格）；列出尚未接入的素材 | REVIEW |
| **TOOL-002 — 測試工具** | 按 F10 或「測試」按鈕，一鍵升到 Lv.100 並完成任一職業四轉，也可改換職業；正式版不會出現 | REVIEW |
| **TOOL-003 — Orca 並行開發** | 新副本自動匯入貼圖；測試排隊不互搶；日誌鏡像用腳本同步；`AGENTS.md` §7 多代理規則 | REVIEW |
| **WILD-001A — 赤岩峽谷 I** | 第一張野外地圖：從鐵誓營地東側傳送門進入，有兩種野猴、自動補怪、可存檔，大地圖標示為已開放 | REVIEW |
| **WILD-002A — 星輝群峰** | 星霧林徑 I、浮空學院外廊 II、不死法師聖壇三張圖相連，從星塔村進入；前兩張有遠程怪物，聖壇的 BOSS 尚未登場 | REVIEW |
| **WILD-003A — 翡翠森境** | 翡翠草原 I、暗蝕古林 II、狂暴巨熊秘境三張圖相連，從古木庇護所進入；鹿與熊有走動動畫，巨熊是第一隻有自己領地的 BOSS | REVIEW |
| **WILD-004A～006A — 幽影林地、蒼風草原、齒輪荒原** | 九張野外圖從暮影聚落、風矛前哨、銅輪工坊進入；妖刀幽谷有持妖刀的蒙面刀客，另外兩個 BOSS 場地先開放空場；機器人與黑衣人換上五組動作 | REVIEW |
| **WILD-002B — 不死的骷髏魔法師** | 不死法師聖壇的 BOSS 登場：空手魔法彈、可閃避的法杖魔力束、亡靈召喚；小骷髏最多 15 隻；怪物子彈改從手掌或砲口畫出 | REVIEW |
| **SK-WAR-HIT-01／WP-008 — 劍士命中時機與橫掃動作** | 旋風斬、橫掃、震地改為劍揮到時才命中；橫掃改成前方 135 度，並換上男女八方向專用動作 | REVIEW |
| **COMBAT-HIT-01 — 普攻命中與受擊回饋** | 近戰普攻改成武器碰到敵人才扣血；數字會彈出並往上疊，怪物短暫閃白，加上命中火花 | REVIEW |
| **SK-WAR-SPIN-01 — 劍士 Q、W 對調與持續旋轉** | 橫掃改為 `Q`、旋風斬改為 `W`；旋風斬按住持續旋轉，最長 10 秒，停止後冷卻 3 秒，換上火焰特效與八方向動作 | REVIEW |
| **SK-WAR-QUAKE-01 — 震地蓄力砸地** | 震地改為蓄力 1 秒後拳頭砸地才命中，換上男女八方向動作與地裂特效，蓄力時不再顯示範圍圈 | REVIEW |
| **WP-009 — 忍者手里劍投擲八方向專用動作** | 匯入男女 8 方向 × 6 格（96 格）手里劍投擲圖（僅第 3、4 格為新圖，第 5 格同第 2 格），接上 `E` 連鎖手里劍並於第 4 格 0.08 秒離手 | REVIEW |
| **SK-WAR-FLAME-01 — 劍士 270° 火焰橫掃（`SK-WAR-02`）** | 角度 135°→270°、半徑 125→145 px、全程 420 ms 共用時鐘（170 ms F3 命中）；匯入男女四向 48 格與 320×320 火焰 6 格圖集，禁用左向 Y 鏡射保持全方向順時針；新增試玩檔 `tools/play_warrior_sweep.cmd` | REVIEW |
| **CAM-PORTAL-01 — 全地圖鏡頭縮放（`2.4→2.8`）、傳送點放大與 NPC 放大至玩家 1.2×** | 方案 C＋補充需求：全地圖 `Camera2D.zoom` 統一由 `2.4` 調至 `2.8`（同步 `DRAW_ZOOM`/`LABEL_ZOOM`）；主題傳送門 `1.30×`、水晶傳送門 `1.35×`／`1.45×`，標籤 `0.60×` 置中且上移清出 `+6%` 脈動頂端間距、補上 `click_area` 與 `tag_rect` 精準點選；全地圖站點 NPC 放大至玩家實心高度約 `1.2×`（`72–75 px`，攤位商人 `73–90 px`）並同步腳底、頭頂標籤與點擊區、不動同伴與怪物；新增 `tools/play_camera_portal.cmd` 與 `verify_camera_portal_scale.gd`（476/476 PASS） | REVIEW |
| **WP-010 — 忍者雙重打擊四向專用動作（`SK-NIN-01`）** | 匯入男女 4 向 × 8 格（64 格），`Q` 改播新動作（30/30/50/40/70/40/20/20 ms），第 3、6 格命中，斜向取最近 4 方位，紫刃對準出刀方向 | REVIEW |
| **WP-012 — 槍騎兵四招美化版接入（`SK-LAN-01`～`04`）** | `Q` 青藍雙流線、`W` 冠形金光、`E` 綠色風柱、`R` 紅色速度線，四招專用動作與男女殘影，命中光點畫在敵人身上，只用東西南北 | REVIEW |
| **WP-011 — 忍者四招美化版接入（`SK-NIN-01`～`04`）** | `Q` 紫斬後景、`W` 分身騰空動作與影霧殘影、`E` 冰藍飛行拖尾、`R` 撐地落地動作與金紅疾光殘影，命中光點畫在敵人身上，四招只用東西南北 | REVIEW |
| **MOTION-1 — 技能動作時間軸引擎（方案 B 第一階段）** | `mechanics.motion` 軌道（dash／lift／squash／lean／spin_facing／shake／afterimage）掛在施放階段上；BodyRoot 視覺根節點、位移走物理並在牆／浮橋邊緣／怪物前停下、中斷全部歸位、鏡頭震動；樣本躍擊騰空弧線與雙重打擊兩段前衝 | REVIEW |
| **INPUT-F-01 — NPC 與傳送門改為靠近按 F 互動** | 左鍵點 NPC／傳送門只移動；`F` 對角色身邊最近目標互動（NPC 64、傳送門 72 px，距離差 < 8 px NPC 優先），範圍外只提示不喝藥；只有焦點名牌顯示「[F] 動作」；右鍵不再互動 | REVIEW |
| **PIXEL-SHARP-01 — 畫面清晰（整數倍率鏡頭與 2D 像素對齊）** | 鏡頭 zoom 依視窗算成整數倍率（1280×720 為 2 倍、1920×1080 為 3 倍），開啟 2D 對齊，鏡頭自帶整數單位平滑避免走動抖動；世界文字跟著實際 zoom 繪製 | 🔎 待審查 |
| **INSTRUCTOR-ALPHA-01 — 六村教官去半透貼圖** | 六張教官貼圖換成負責人核准的硬邊版（alpha 只有 0／255），尺寸與腳底不變，倍率、名牌、互動範圍不動 | REVIEW |
| **SMOOTH-001 — 角色移動與動畫流暢度** | 物理插值、加速／減速與點擊移動收速、八向切換緩衝、走路步伐不重播、按住滑鼠游標死區與統一 `teleport_to()`，`verify_movement_smoothness.gd` 19/19 與全套 13 支腳本通過（待實機手感驗收） | 🔍 審查中 |
| **WILD-MON-01 — 通用怪物框架、11 種一般怪與 3 隻野外 BOSS** | 資料驅動的 `WildEnemy`／`WildBoss`、白藍黃變異、共用紅圈預警 `TelegraphOverlay`、震盪大地／狂暴威嚇／居合斬，先放進地下城（Lv.10 以上）試玩，`verify_wild_monsters.gd` 59/59 | 🔎 待審查（待實機試玩） |
| **PR-18 — 中央主城「星環城」與 `M` 大地圖** | 以精修構圖製作可行走主城、六座城門雙向連通六村、倉庫管理員與補給商人、`WorldMapPanel` 標示主城／六村／18 張野外圖與玩家位置，`verify_world_map_and_hub.gd` 142/142 | 🔎 待審查（待負責人審視配置） |
| **PLAY-WAR-F6-07 — 劍士試玩七怪** | 按 F6 分散召喚七種新版怪物各一隻，重召保留原生怪 | REVIEW |
| **WP-013 — 劍士動作修正版接入（普攻三段／Q 橫掃／W 旋風斬／怪物受擊）** | 審查並於旁建立 `劍士動作修正版_v2` 修復女劍士 3 處動作異常後，匯入男女四組動作與 1:1 像素密度特效（`7.53 MB`），接線粉紅三段連斬、Q 33 幀藍白橫掃、W 12 向金色旋風斬與 12 幀正反交替受擊斜斬 | REVIEW |
| **WP-014 — 劍士三組動作放慢、W 雙層特效與順時針旋轉** | 依實機試玩回饋放慢 Q 拔劍橫掃（`0.80 s`／`0.36 s` 命中露出拔刀）、W 旋風斬（`0.48 s`/圈）與劍士普攻三段（`0.42 s`／`0.15 s` 命中）；W 全面改為順時針並保留 216 px 外圈旋風疊加 2 倍增亮金色內圈刀光 | REVIEW |
| **Phase 3～6 後續（PR-11～21）** | 鍛造強化／分解／鑑定重鑄、26 招技能、星環城與 18 張野外圖、終局輿圖地城 | ⏳ 依序推進 |
| **ENH-001～003 — 強化石掉落、強化交易與 `O` 鍛造介面** | 怪物 15% 掉 1～3 顆強化石；七部位裝備 100% 成功強化（每 10 級費用加倍），一次扣除、防連點；`O` 鍛造視窗三分頁（重鑄／分解待後續） | REVIEW |

---

## 詳細日誌紀錄

### 2026-12-20（民國 115-12-20）— WP-012 合併 master（含 #39 動作時間軸）與 `R` 冷卻 4 秒（`DEC-347` ⑨）
- **目標**：PR #40 合併已含 #39 的 `origin/master` 並解衝突，保留動作時間軸與 `R` 切換式；`R` 冷卻 6 → 4 秒。
- **主要異動**：`skill_executor.gd`（`_tick_skills()`＋`motion.tick()`、刺擊時發 `stab`、身體圖層跟 `BodyRoot`）、`player.gd`（`W`／`R` 再按停止並存、移除失焦放開）、`auto_battle_controller.gd`、`skills_config.json`（`SK-LAN-04` 冷卻 4 秒）、`capture_hit_feedback.gd`／`capture_skill_vfx.gd` 改再按停止。
- **驗證結果**：`verify_lancer_skills_polish` 90/90＋57/57、`verify_engine_skills` 212/212、`verify_loot_and_auto` 68/68、`verify_skill_motion` 133/133、`verify_motion_grip` 0 差異、`verify_warrior_whirlwind` 207/207，headless 無腳本錯誤。見 LOG-053 補充。
### 2026-12-20（民國 115-12-20）— WP-012 槍騎兵 `R` 槍連擊改切換式（`DEC-347` ⑧）
- **目標**：負責人試玩後改規格，`R` 由按住改為按一下開始、再按一下停止。
- **主要異動**：`scripts/skills/skill_executor.gd`（`request_channel_stop()`、手動施放不看按鍵、至少刺一次才停、失焦不再停止）、`scripts/player.gd`（`try_cast_engine_slot(slot, automatic)` 先處理再按）、`scripts/combat/auto_battle_controller.gd`（以 `automatic` 施放，按住／放開不變）；`docs/GAME_SPEC_FINAL.md` 槍連擊列；測試與 `tools/play_lancer.gd` 提示。沒有 MP 消耗，沿用 5 秒上限。Q/W/E、其他職業、HUD、存檔格式未動。
- **驗證結果**：`verify_lancer_skills_polish.gd` `--part=1` 90/90、`--part=2` 55/55，`verify_engine_skills` 211/211，`verify_loot_and_auto` 68/68，headless `--quit` 無腳本錯誤；實機截圖在 repo 外 `D:/dev/NewfoundExile/evidence/lancer-r-toggle/`。見 LOG-053 補充。
### 2026-12-20（民國 115-12-20）— WP-012 槍騎兵四招美化版：合併 master（#41～#44）與重測（`DEC-347`）
- **目標**：PR #40 合併最新 `origin/master`（F 鍵互動、商人 v2、像素對齊鏡頭、村莊導師），確認槍騎兵四招不受影響、也不覆蓋這四個 PR。
- **主要異動**：合併衝突只在 `DEVLOG.md`、`docs/{DECISIONS,PROGRESS_LOG,TASK_BOARD}.md`，兩邊都保留並依編號排列；程式無衝突。槍騎兵特效都是世界座標的貼圖，沒有寫死鏡頭倍率，不需改成跟 `PixelCamera`。`tools/verify_lancer_skills_polish.gd` 新增可選的 `-- --part=1|2`，不帶參數仍整支跑完。
- **驗證結果**：`verify_lancer_skills_polish.gd` 110/110（分 `--part=1` 74 項、`--part=2` 55 項，共用的 19 項兩段都跑）、`verify_engine_skills`、`verify_skill_vfx`、`verify_warrior_strikes`、`verify_ninja_skills_polish`、`verify_ninja_skills`、`verify_f_key_interact`、`verify_pixel_sharp`、`verify_camera_portal_scale` 皆通過（`run_all_checks.ps1 -Only`），headless `--quit` 無腳本錯誤；合併後實機截圖在 repo 外 `D:/dev/NewfoundExile/evidence/lancer_skills_polish/`。見 LOG-053 補充。
### 2026-12-20（民國 115-12-20）— MOTION-1 審查修正與合併 #41～#46（`DEC-348`）
- **目標**：修完 PR #39 審查的三項必修（落點保護、開介面中止躍擊、互相強引用），並合併 F 鍵互動、商人 v2、像素鏡頭、村莊導師、七隻怪物動作、旋風斬 7 秒。
- **主要異動**：`skill_executor.gd`（`body_fits()`、`clamp_motion_velocity()`、每步重算）、`skill_motion.gd`（弱參照、dash 預算、最後一步鎖定、`reach_bonus_px()`）、`player.gd`（躍擊遇介面中止、滑牆落點退回、鏡頭跟隨旗標、震動取整）、`pixel_camera.gd`（`follow_tight`）、雙重打擊移除 `auto_range_px: 72`。
- **驗證結果**：`verify_skill_motion` 133/133、`verify_motion_grip` 2496 姿勢 0 差異、劍士（含旋風斬 207/207、火焰橫掃 60/60）／忍者相關測試、`verify_engine_skills` 211/211、`verify_f_key_interact` 43/43、`verify_pixel_sharp` 42/42、`verify_camera_portal_scale` 443/443，詳見 PROGRESS_LOG LOG-054。

### 2026-12-19（民國 115-12-19）— INSTRUCTOR-ALPHA-01 六村教官去半透貼圖（`DEC-352`）
- **目標**：把負責人核准的六張「村莊導師去半透修正版」換進遊戲，只換貼圖。
- **主要異動**：`assets/villages/props/instructor_{druid,lancer,mage,mechanist,ninja,warrior}.png` 換成素材庫 `角色/NPC/村莊導師/村莊導師透明修正_2026-12-19/` 原檔（SHA-256 一致，舊圖可見像素 89～93% 為半透明，新圖 0%）；腳底下緣同為 y=54，未改對位與倍率。`tools/verify_asset_integration.gd` 新增教官硬邊與腳底檢查；新增試玩檔 `tools/play_instructor_alpha.cmd`／`.gd`。
- **驗證結果**：`verify_asset_integration` 337/337（新增 18 項：六張 48×56、半透明像素 0、腳底下緣 y=54；換回舊德魯伊圖時該項失敗 1225 px）、`verify_camera_portal_scale` 443/443（六村教官高度、腳底、名牌、碰撞盒）、`verify_ux_and_six_jobs` 17/17（教官轉職）、`verify_onboarding_assets` 23/23、`verify_f_key_interact` 43/43、`verify_pixel_sharp` 42/42（合併 master 28ff1053 後），headless `--quit` 與 `--import` 無錯誤；六村實機截圖與舊圖對照在 `D:/dev/NewfoundExile/evidence/instructor_alpha/`。全套舊測試未跑。見 LOG-058。

### 2026-12-19（民國 115-12-19）— MERCHANT-V2 商人統一重畫 v2 接入與商人同玩家身高（`DEC-351`）
- **目標**：把負責人核准的 9 位新商人接進遊戲，並讓商人和玩家一樣高。
- **主要異動**：新增 `assets/npc_merchants/merchant_v2_*.png`（9 張 64×72）；`scripts/pixel_art.gd` 商人貼圖鍵改指新圖並新增地下城、天空之城商人；`scripts/world.gd` 商人一律 1.0×、錨點 (32, 66) 對齊玩家腳底、名牌與點擊區同步，取消 1.32×／1.45×／1.47× 放大；六村攤棚組合不再使用；其他 NPC 不動。更新 `verify_camera_portal_scale`、`verify_asset_integration`；新增 `tools/play_merchant_v2.cmd`。
- **驗證結果**：`verify_camera_portal_scale` 503/503、`verify_asset_integration` 319/319、`verify_onboarding` 163/163、`verify_world_map_and_hub` 143/143、`verify_safe_zones` 23/23，headless 載入無錯誤；9 個場景實機截圖在 `D:\dev\NewfoundExile\evidence\merchant_v2\`。詳見 PROGRESS_LOG LOG-057。
### 2026-12-19（民國 115-12-19）— PIXEL-SHARP-01 畫面清晰：整數倍率鏡頭與 2D 像素對齊（`DEC-350`）
- **目標**：修正進入遊戲畫面模糊（負責人拍板方案 A）：畫面實際倍率改為整數並開啟 2D 像素對齊，走動不抖。
- **主要異動**：新增 `scripts/core/pixel_camera.gd`（zoom 依視窗算成整數倍率、改視窗或 F11 重算，鏡頭自帶整數單位平滑）；`project.godot` 開啟 2D 對齊；頭頂名稱、傷害數字、浮動文字、標籤底板與 F 鍵泡泡依實際 zoom 繪製，改視窗時既有的也重繪；新增 `verify_pixel_sharp.gd`、`capture_pixel_sharp.gd`、`play_pixel_sharp*.cmd`。
- **驗證結果**：見 PROGRESS_LOG LOG-056。
### 2026-12-19（民國 115-12-19）— INPUT-F-01 NPC 與傳送門改為靠近按 F 互動（`DEC-349`）
- **目標**：依負責人拍板的方案 1，取消滑鼠點擊與右鍵互動，NPC、傳送門、祭壇、木門一律走近按 `F`。
- **主要異動**：`scripts/world.gd`（最近目標搜尋、焦點名牌與泡泡、移除點擊範圍）、`scripts/player.gd`（移除點擊互動與自動走近、`F` 不再喝藥）、`scripts/core/input_config.gd`、`project.godot`、`data/config/world_config.json`、`scripts/core/game_config.gd`、`scripts/hud.gd`、`scripts/main.gd`；新增 `tools/verify_f_key_interact.gd`、`tools/play_f_key_interact.{cmd,gd}`；更新 6 支相關測試。
- **驗證結果**：`verify_f_key_interact` 43/43、`verify_input_bindings` 55/55、`verify_onboarding` 164/164、`verify_ux_and_six_jobs` 17/17、`verify_world_map_and_hub` 176/176、`verify_wild_maps` 1536/1536、`verify_camera_portal_scale` 407/407，headless 載入無錯誤；截圖在 repo 外 `evidence/f_key_interact/`。全套舊測試未跑。詳見 PROGRESS_LOG LOG-055。
### 2026-12-18（民國 115-12-18）— WP-012 槍騎兵四招美化版接入（`SK-LAN-01`～`04`、`DEC-347`）
- **目標**：把負責人核准的槍騎兵四招美化版（動作與方向特效）接進遊戲，做法比照忍者 `WP-011`，共用匯入工具與退回判斷；數值、冷卻、範圍不動，不做人物位移。
- **主要異動**：`tools/import_skill_polish_vfx.py`（由忍者版改為通用）、`assets/characters/v2/lancer/*_spear_{pierce,overlord,tornado,rush}/`、`assets/vfx/skills/sk_lan_0*`、`data/config/{skill_vfx_lancer_clips,skill_vfx,skills_config,weapon_hold_styles}.json`、`scripts/skills/{skill_executor,skill_vfx}.gd`、`scripts/player.gd`、`tools/verify_lancer_skills_polish.gd` 等；每次施放判斷一次新版是否齊全，整套新版或整套舊版，並帶到龍捲風 20 次與槍連擊每一輪。
- **審查修正**：死亡時停止龍捲風與風柱；`R` 每輪身體與圖層跟著該輪實際時間（60 Hz 不錯格）；`Q` 用按下時的攻擊快照。
- **驗證結果**：`verify_lancer_skills_polish.gd` 110/110、`verify_engine_skills` 210/210、`verify_skill_vfx` 19/19、`verify_ninja_skills_polish` 31/31、`verify_ninja_skills` 26/26，headless 載入無腳本錯誤；截圖在 `tools/evidence/lancer_skills_polish/`。全套舊測試未跑，待負責人試玩。

### 2026-12-18（民國 115-12-18）— MOTION-1 技能動作時間軸引擎（`DEC-348`）
- **目標**：依負責人選定的方案 B，做出各職業共用的技能身體動作引擎（位移、騰空、壓縮、傾斜、換面向、鏡頭震動、殘影），先用劍士躍擊與忍者雙重打擊當樣本；技能數值、槍騎兵、HUD、存檔不動。
- **主要異動**：新增 `scripts/skills/skill_motion.gd`；`skill_data.gd`（`validate_motion()`）、`skill_executor.gd`（施放階段事件、`plan_dash()`、中斷歸位）、`player.gd`（BodyRoot、動作速度進 `move_and_slide`、影子、鏡頭震動）、`auto_battle_controller.gd`（施放距離加前衝）、`skills_config.json`（`runtime.motion` 與兩招樣本）；新增 `verify_skill_motion.gd`、`verify_motion_grip.gd`、`capture_skill_motion.gd`、`make_motion_sheet.py`、`play_skill_motion.cmd`。
- **驗證結果**：`verify_skill_motion` 104/104、`verify_motion_grip` 2496 個姿勢 0 差異、`verify_warrior_strikes` 181/181、`verify_ninja_double_strike` 18/18、`verify_ninja_skills_polish` 31/31、`verify_engine_skills` 210/210、`verify_camera_portal_scale` 476/476，headless `--quit` 無腳本錯誤；截圖總表 `tools/evidence/motion1/sheet.png`。詳見 `docs/PROGRESS_LOG.md` LOG-054。

### 2026-12-16（民國 115-12-16）— WP-011 忍者四招美化版接入（`SK-NIN-01`～`04`、`DEC-346`）
- **目標**：把負責人核准的忍者四招美化版（新動作與方向特效）接進遊戲，並修正雙重打擊打斜向敵人時火花畫在面向直線上的問題；數值、冷卻、範圍不動。
- **主要異動**：每次施放先判斷新版圖層是否齊全，整套新版或整套舊版、不混播（`W` 施放與每次追擊各自判斷；同一幀一刀打中多名敵人只騰空一次，每名敵人都有追擊傷害與命中光點）；`Q` 紫斬與命中光點在命中時都落在敵人身上（PR #35 審查）；`tools/import_armed_sets.py --clip` 寫檔前驗證格數一致（PR #35 審查漏修，新增 `tools/verify_import_armed_sets.py`）；新增 `tools/import_ninja_skill_vfx.py` 與產生檔 `data/config/skill_vfx_ninja_clips.json`、`assets/vfx/skills/sk_nin_0N_{back,flight,ghost,hit}_*.png`（36 張圖集）；新增 `assets/characters/v2/ninja/{male,female}_dagger_{bunshin,blink}/`（96 張 110×99）；`data/config/{skills_config,skill_vfx,weapon_hold_styles}.json`；`scripts/skills/{skill_vfx,skill_effect,skill_executor}.gd`、`scripts/player.gd`；新增 `tools/verify_ninja_skills_polish.gd`、`tools/capture_ninja_skills_polish.gd`、`tools/play_ninja_skills_polish.cmd`；更新 `verify_ninja_double_strike`、`verify_ninja_shuriken_art`、`verify_skill_vfx`（忍者美化圖集另列 14 MB 預算，其餘職業維持 32 MB）、`verify_warrior_strikes`、`run_all_checks.ps1`。
- **驗證結果**：`verify_import_armed_sets.py` 5/5、`verify_ninja_skills_polish.gd` 31/31、`verify_ninja_double_strike` 18/18、`verify_ninja_skills` 26/26、`verify_ninja_shuriken_art` 19/19、`verify_skill_vfx` 18/18、`verify_warrior_strikes` 181/181、`verify_engine_skills` 210/210，headless `--quit` 無錯誤；實機截圖在 `tools/evidence/ninja_skills_polish/`。全套舊測試未跑，實機手感留待負責人以 `tools/play_ninja_skills_polish.cmd` 試玩。見 LOG-052。

### 2026-12-16（民國 115-12-16）— WP-010 忍者雙重打擊四向專用動作（`SK-NIN-01`、`DEC-344`）
- **目標**：把負責人核准的忍者雙重打擊男女四向逐格美術接進遊戲，取代原本借用短劍攻擊格的施放動作，數值與冷卻不動。
- **主要異動**：`tools/import_armed_sets.py`（`--clip` 支援任意格數）、新增 `assets/characters/v2/ninja/{male,female}_dagger_doublestrike/`（64 張 110×99 與 `sprite_frames.tres`）、`data/config/{skills_config,weapon_hold_styles}.json`、`scripts/player.gd`、`scripts/skills/skill_executor.gd`、`tools/verify_ninja_double_strike.gd`、`tools/capture_ninja_double_strike.gd`、`tools/play_ninja_double_strike.cmd`、`tools/verify_warrior_strikes.gd`、`tools/run_all_checks.ps1`。
- **驗證結果**：`verify_ninja_double_strike.gd` 17/17、`verify_ninja_skills` 26/26、`verify_ninja_shuriken_art` 19/19、`verify_engine_skills` 210/210、`verify_warrior_strikes` 181/181，headless `--quit` 無錯誤；實機截圖在 `tools/evidence/ninja_double_strike/`。全套舊測試未跑，實機手感留待負責人以 `tools/play_ninja_double_strike.cmd` 試玩。見 LOG-050。

### 2026-12-15（民國 115-12-15）— CAM-PORTAL-01 全地圖鏡頭縮放（`2.4 → 2.8`）與傳送點放大／標籤置中／點擊區修正（方案 C，項目 42）
- **目標**：依負責人核准之「方案 C」（`DEC-342`），在不改動玩家 `sprite_scale (0.84)`、NPC、怪物、技能特效與 HUD 比例的前提下，將全地圖鏡頭微幅拉近約 17%（`2.4 → 2.8`），並放大各類傳送點、重新置中文字牌與補上精靈型傳送門點擊區。
- **主要異動**：
  - `scenes/player.tscn`、`scripts/player.gd`、`scripts/combat/hit_numbers.gd`、`scripts/enemies/wild_enemy.gd`、`tools/capture_visual_evidence.gd`：將 `Player/Camera2D.zoom`（場景與動態補建保底，補設 `cam.name = "Camera2D"`）、傷害數字超採樣常數 `DRAW_ZOOM`、怪物名字超採樣常數 `LABEL_ZOOM` 與截圖工具預設鏡頭統一由 `2.4` 更新為 `2.8`（16:9 可視範圍由 `25.0 × 14.06` 格微調為 `21.4 × 12.05` 格）；玩家 `0.84`、NPC、怪物、技能與 `HUD`/`SkyBackdrop` 完全維持不動。
  - `scripts/world.gd`：
    - 傳送門：主題傳送門基準縮放 `1.30`（`y = -28`）、水晶傳送門 `1.35`（`crystal_purple_lg` `1.45`，`y = -20`），`_animated_decor` 脈動圍繞新基準 `±6%`；文字牌縮放 `0.60` 水平置中（`x = -60`），配合 `+6%` 脈動上限頂端上移至 `y = -92`（主題門，峰頂 `-68.0`）／`-86`（水晶門，峰頂 `-61.5`）確保零重疊；補上 `click_area`（主題門 `Rect2(-60,-96,120,114)`、水晶門 `Rect2(-60,-90,120,112)`）與 `tag_rect`，碰撞盒維持 `24 × 20`。
    - 全地圖站點 NPC（2026-12-16 負責人補充需求，不動 AI 同伴 `bot_adventurer.gd` 與怪物）：人形 NPC（星環引導者、領域傳送師、5 位教官、星環城倉庫管理員＆補給商人）縮放 `1.45`（`y = -32`，實心高 `72.5–75.4 px` ≈ 玩家 `1.21–1.26×`）；德魯伊教官 `1.60`（`y = -36`，`45→72.0 px` = `1.20×`）；地下城／天空之城程式生成補給商人 `1.47`（`y = -25`，`49→72.0 px` = `1.20×`）；6 村攤位型補給商人 `1.32`（`y = -31`，`55–68→72.6–89.8 px` = `1.21–1.50×`）。所有 NPC 頭頂標籤同步上移（故事／傳送 NPC `y=-94`、倉庫 `center.y=-82`、星環城商人 `y=-90`、村莊攤位商人 `y=-100`、地下城／天空城商人 `y=-86`）確保高於頭頂，補上 `click_area` 與 `tag_rect`（點擊文字牌直算牌心距離，避免相鄰 NPC／傳送門互搶），碰撞盒維持原尺寸不阻走道。
  - `tools/play_camera_portal.cmd`：新增獨立存檔試玩啟動檔（呼叫 `play_warrior.cmd --scene=village_warrior`，支援覆寫 `--scene=...`，不動正式存檔；未實際雙擊開啟）。
  - `tools/verify_camera_portal_scale.gd`、`tools/run_all_checks.ps1`：新增並登記 1 支短測試驗證鏡頭縮放、傳送門縮放／脈動／峰頂標籤淨空／點擊區內外邊界、全地圖站點 NPC 實心高度（約 `1.2×` 玩家）／腳底對齊／標籤高於頭頂／精靈與標籤點擊命中，以及玩家／同伴／怪物／技能未誤改。
- **驗證（Godot 4.7.2 無頭）**：
  - `tools/run_all_checks.ps1 -Only verify_camera_portal_scale`：**476 checks, 0 failures**（exit=0）。
  - `Godot_v4.7.2-stable_win64_console.exe --headless --path main_project --quit`：Exit 0，無腳本解析或載入錯誤。
  - 依負責人指示未開遊戲試玩、未截圖、未跑全套舊測試。

### 2026-12-15（民國 115-12-15）— SK-WAR-FLAME-01 劍士 270° 火焰橫掃（`SK-WAR-02`，取代已關閉 PR #30，項目 19）
- **目標**：依負責人核准與「規格發想」定案之《劍士火焰橫掃 SK-WAR-02》規格，以最新 `origin/master` 建立全新分支 `warrior-flame-sweep-270` 完整實作 270° 判定、420 ms 共用時鐘、男女四向角色動作與 270° 順時針火焰橫掃特效。
- **主要異動**：
  - `data/config/skills_config.json`、`scripts/skills/skill_executor.gd`：`SK-WAR-02`（維持 `Q` 一轉，不動已對調的 `W` 旋風斬）更新為 `arc_degrees=270`、`radius_px=145`、移除 `hits_behind=false`，時間表改為 `hit_sec=0.17`、`recover_sec=action_unlock_sec=0.42`、`body_clip_4dir=true`；角色與火焰特效共用同一 `DelayedHit` 時鐘，170 ms 結算並固定火焰、420 ms 全清並解鎖，中斷時清除待命中與殘效（已命中不回溯、不退 CD）。
  - `tools/import_armed_sets.py`、`assets/characters/v2/warrior/{male,female}_sword_sweep/`、`scripts/player.gd`：匯入 `素材盤點/劍士火焰橫掃_男女四向全套_2026-12-15` 男女四向 48 張 `640×576` 原畫至 `110×99`（格長權重 `9, 8, 9, 6, 6, 4`），移除舊斜向 sweep 檔；實作連續向量 `(x, y)` 最近正向選圖 `vec_to_dir4`（45° 平手歸水平、零向量沿用當前面向八向對照表），不量化傷害與火焰角度 `θ`，全域移動與其他動作維持原本八向且不觸發普攻弧光；`import_armed_sets.py` 補上 `--dirs` 必須搭配 `--clip` 且不可與 `--whirl`／`--slam` 併用之防呆。
  - `tools/import_skill_vfx.py`、`assets/vfx/skills/sk_war_02_once.png`、`data/config/skill_vfx_clips.json`、`data/config/skill_vfx.json`、`scripts/skills/skill_vfx.gd`：新增原生 1:1 單剪輯打包模式，產出 `sk_war_02_once.png` 與明確 `starts_ms: [0, 90, 170, 260, 320, 380, 420]`（不受 `fit`/`hits` 重算），設定 `anchor=[160,160]`、`ref=145`、`directional=true`、`no_flip_y=true`（僅 `SK-WAR-02.once` 禁用 `dir.x < 0` Y 軸鏡射，確保全方向順時針），270° 凹扇形裁切保留背後 90° 缺口。
  - `tools/play_warrior_sweep.cmd`：新增 Lv.100 四轉劍士試玩啟動檔（獨立存檔 `playtest_warrior`，啟動前清 sweep 與 `sk_war_02_once` 舊快取並執行 `--import`；未實際開啟）。
- **驗證（Godot 4.7.2 無頭）**：
  - `tools/run_all_checks.ps1 -Only verify_warrior_flame_sweep`：**60 checks, 0 failures**（exit=0）。
  - `Godot_v4.7.2-stable_win64_console.exe --headless --path main_project --quit`：Exit 0，無腳本解析或載入錯誤。
  - 依負責人指示未開遊戲試玩、未截圖、未跑全套舊測試。

### 2026-12-12（民國 115-12-12）— WILD-MON-01 通用怪物框架、11 種一般怪與 3 隻野外 BOSS
- 新增通用怪物框架：怪物的血量、速度、攻擊、掉落與出現地點都寫在 `data/config/enemies_config.json`，之後加怪不用改程式。
- 加入 11 種一般怪，其中魔法書、小精靈、機器人會遠程攻擊；白、藍、黃三種變異依規格放大體型與能力。
- 加入 3 隻野外 BOSS：巨大肌肉黑猩猩（震盪大地）、受污染的狂暴巨熊（狂暴威嚇）、持妖刀的蒙面刀客（瞬移居合斬），出招前地上有紅圈，詠唱結束就消失。
- 角色 Lv.10 以上時，地下城深處會混入這些怪，並隨機出現一隻野外 BOSS。未滿 Lv.10 維持原樣。
- 圖檔由 `tools/import_wild_monsters.py` 從素材庫打包，像素大小與主角一致。
- **驗證**：
- `verify_wild_monsters.gd` 59/59（新增）。
- 全套 21 支功能測試＋1 支效能基準（Windows 本機，獨立 APPDATA）：22 支全部 Exit 0。
- 實際畫面：以正式渲染器擷圖檢查怪物大小、名牌、三種必殺技的紅圈與 BOSS 血條。
- **後續**：18 張野外圖、其餘 3 隻 BOSS、8 種一般怪的正式動畫（`A-043`、`A-044`）。

### 2026-12-12（民國 115-12-12）— PR-18 中央主城「星環城」與 `M` 大地圖
- 新增主城「星環城」：使用精修構圖當地面，城牆、花圃、攤位與路燈都會擋路，走到傳送門、路燈或城門後面時會被遮住。
- 六座城門各通往一座村莊，六村與星環原野也各有一座傳送門可以回到星環城。
- 加入倉庫管理員（帳號共用倉庫）與補給商人（買賣）。
- 按 `M` 開啟星環大陸地圖：顯示主城、六村、星環原野與 18 張野外圖的位置，並標出玩家目前位置。再按 `M` 或 `Esc` 關閉。
- 地下城的返回傳送門與領域傳送師多了「星環城」選項。
- **驗證**：
  - `verify_world_map_and_hub.gd` 142/142（新增）：六村雙向傳送、每一格都走得到、牆壁擋得住、倉庫與商店、大地圖開關不影響小地圖也不會傳送、存檔。
  - 全套 21 支功能測試＋1 支效能基準（Windows 本機，獨立 APPDATA）：22 支全部 Exit 0。
  - 過程中 `verify_input_bindings.gd` 曾失敗：星環原野的新傳送門離引導者太近，會搶走 `F` 鍵互動。已把傳送門移遠，之後通過。
  - 效能：大地圖開啟 p50 1.28 ms（門檻 16 ms）；切換到六村最慢 25 ms。
  - 實際畫面：以正式渲染器擷圖看過廣場、六座城門、倉庫、商人、遮擋與大地圖。
- **後續**：輿圖副本（PR-20）、18 張野外圖（PR-19）。

### 2026-12-11（民國 115-12-11）— SMOOTH-001 角色移動與動畫流暢度
- **目標**：消除角色移動與動畫卡頓：高刷新率螢幕抖動、瞬間起停、八向換向時步伐重播與方向閃爍、按住滑鼠時角色亂轉。
- **主要異動檔案**：
  - 新增：`tools/verify_movement_smoothness.gd`（19 項檢查）。
  - 修改：`project.godot`、`scenes/player.tscn`、`data/config/world_config.json`、`scripts/player.gd`、`scripts/main.gd`、`scripts/bot_adventurer.gd`、`scripts/slime.gd`、`scripts/slime_king.gd`、`scripts/loot_drop.gd`、`scripts/wind_projectile.gd`、`scripts/floating_text.gd`、`scripts/world.gd`、`tools/run_all_checks.ps1`。
  - 文件：`docs/PROGRESS_LOG.md`（`LOG-018`）、`docs/TASK_BOARD.md`、`docs/DECISIONS.md`（`DEC-312`）。
- **驗證結果（Godot 4.7.2-stable 無頭）**：`verify_movement_smoothness.gd` 19/19 PASS，其餘 12 支既有腳本全數 Exit 0；Windows 實機手感尚未驗證。

### 2026-12-11（民國 115-12-11）— WP-002 武器手持優化：逐格手部錨點與七種握法
- **目標**：讓 V2 六職業＋初心者手上的武器在 8 個方向、走路／待機／攻擊／跳躍的每一格都貼著拳頭，並依武器種類有不同的握法與攻擊動作。
- **主要異動檔案**：
  - 新增：`tools/gen_hand_anchors.gd`、`assets/characters/hand_anchors.json`、`assets/characters/hand_anchor_overrides.json`、`scripts/equipment/hand_anchors.gd`、`data/config/weapon_hold_styles.json`、`scripts/equipment/weapon_hold_styles.gd`、`tools/capture_weapon_poses.gd`、`tools/verify_weapon_hold.gd`。
  - 修改：`scripts/player.gd`（手持姿勢、揮動時長、盾牌位置）、`tools/run_all_checks.ps1`。
- **調整方式**：位置不準時，在 `hand_anchor_overrides.json` 依 `jobs/<職業>/<male|female>/<動畫>_<方向>` 填入每格 `[x, y]`；握法角度與攻擊節奏改 `weapon_hold_styles.json`；換新角色圖後重跑 `godot --headless --path . --script res://tools/gen_hand_anchors.gd`。
- **驗證**：全部 15 支單元腳本通過（`verify_weapon_hold.gd` 128/128）；對照圖以 `tools/capture_weapon_poses.gd` 產生並目視檢查。

### 2026-12-11（民國 115-12-11）— PR-10 7 部位裝備快照、七品質、`I` 背包穿脫與古代特效靜態模式（`EQ-001`～`EQ-004`）
- **目標**：建立 7 部位裝備快照模型（武器限職業；衣服、褲子、鞋子、手套、耳環、戒指全職業通用）與七品質權重生成器，接入 `I` 背包 7 格穿脫與非色彩辨識提示卡，並實作古代裝備彩色漸層與可持久化之「減少特效靜態模式」，同時維持既有全部 13 支回歸腳本與圓盾／快捷欄武器相容性。
- **主要異動檔案**：
  - 新增：`scripts/equipment/equipment_instance.gd`（`EquipmentInstance`）、`scripts/equipment/equipment_generator.gd`（`EquipmentGenerator`）、`scripts/ui/equipment_tooltip.gd`（`EquipmentTooltip`）、`tools/verify_equipment_7slots.gd`（90 項檢查＋10,000 件生成效能探針）。
  - 修改：`scripts/item_db.gd`、`scripts/core/account_save.gd`、`scripts/player.gd`、`scripts/loot_drop.gd`、`scripts/world.gd`、`scripts/slime.gd`、`scripts/slime_king.gd`、`scripts/hud.gd`、`scripts/main.gd`、`scripts/ui/stash_panel.gd`、`tools/run_all_checks.ps1`（全套達 14 支單元腳本＋`bench_baseline.gd`）。
  - 文件：`docs/TASK_BOARD.md`、`docs/PROGRESS_LOG.md`（`LOG-016`）、`docs/SYSTEM_PRODUCTION_PLAN.md`、`DEVLOG.md`、`docs/開發日誌/115-12-11_開發日誌.md`（並鏡像至 `../開發日誌/115-12-11_開發日誌.md`）。
- **實作重點**：
  - `EquipmentInstance` 集中管理 7 部位標準快照結構、單次取整基礎值縮放（`SafeMath.equipment_scaled_stat`，武器暴擊率維持模板基準）、`aggregate_equipped_stats()` 屬性聚合、`JobSystem` 委託之武器職業檢查與非色彩品質徽章／古代漸層色碼。
  - `EquipmentGenerator` 透過預編譯累積權重表（55/25/12/5/2/0.8/0.2%）與模板快取於掉落當下鎖定玩家等級快照，角色後續升級、整理、丟棄重拾、進出共用倉庫與存讀 `Account Save v3` 均不改變原實例 ID 與數值。
  - `Player` 新增原子 `equip_from_inventory()` 與滿包防呆 `unequip_slot()`，穿脫即時連動 `StatCalculator`、`CombatResolver`、`StatPanel (S)` 與手持武器外觀，並修正背包整理／交換／丟棄流程保留裝備快照。
  - `HUD` 升級 `I` 背包新增左側 7 部位裝備欄、右側 `EquipmentTooltip`、穿脫／右鍵快速穿脫與每格非色彩品質短標籤，於系統選單加入「減少特效靜態模式」並持久化至 `AccountSave.settings.reduced_ancient_vfx`；同時消除古代特效更新之每幀 `StyleBoxFlat` 配置。
- **驗證結果（Godot 4.7.2-stable 無頭＋Forward+ 實機，隔離 `APPDATA`）**：
  - `comment-sicko` 審查：PR-10 全部新增程式碼與變更區段 0 註解、0 抑制、0 阻塞。
  - `tools/run_all_checks.ps1 -Suite all`：全套 15 支腳本全數 Exit 0，14 支單元／回歸腳本合計 **1,265 checks, 0 failures**（`verify_equipment_7slots.gd` 90/90 PASS、`gen_10k_equips_ms=55.65 ms <= 120 ms`、`verify_combat_math.gd` 87/87 PASS 與 `resolve_10k_p50_ms=46.5260 ms`、`bench_baseline.gd` `errors=0`）。
  - Forward+ 實機視窗驗收（Vulkan 1.4.357 / RTX 4060，1541×866）：驗證七部位七品質穿戴、古代雙手大劍提示卡與動態／靜態模式切換、跨職傳奇匕首警訊、系統選單靜態模式開關、`S` 面板數值連動與地面古代掉落物標籤（`PR10_LIVE_SMOKE` 21/21 PASS，古代漸層每幀增加耗時 `0.8462 ms <= 1.0 ms`，4 張實機圖目視通過）。

---

### 2026-12-08（民國 115-12-08）— PR-09 六職業資料收斂、四階轉職（10/30/60/100）與六村教官整合（`WP-001`、`JOB-001`、`JOB-002`、`DEC-304`）
- **目標**：將六職業定義與武器分類收斂至 `GameConfig`（`jobs_config.json`）單一來源，建立純函式 `JobSystem` 四階轉職狀態機（Lv.10/30/60/100，禁跳轉、禁重領、保留低階技能與 `DEC-304` 0 轉普攻技），並整合六村教官一至四轉對話介面與 Account Save v3 持久化。
- **主要異動檔案**：
  - 新增：`scripts/core/job_system.gd`（`JobSystem`）、`tools/verify_jobs_four_tiers.gd`（137 項檢查）。
  - 修改：`scripts/item_db.gd`、`scripts/core/account_save.gd`、`scripts/player.gd`、`scripts/hud.gd`、`tools/run_all_checks.ps1`（全套達 13 支單元腳本＋`bench_baseline.gd`）。
  - 文件：`docs/TASK_BOARD.md`、`docs/PROGRESS_LOG.md`（`LOG-015`）、`docs/SYSTEM_PRODUCTION_PLAN.md`、`DEVLOG.md`、`docs/開發日誌/115-12-07_開發日誌.md`、`docs/開發日誌/115-12-08_開發日誌.md`（並同步至 `../開發日誌/`）。
- **實作重點**：
  - `JobSystem` 統一讀取 `jobs_config.json` 與 `skills_config.json`，嚴格驗證一至四轉門檻（10/30/60/100）、不可跳轉或重複解鎖、跨職教官阻擋，並以 `validate_weapon_equip()` 集中執行 Lv.0 新手武器轉職鎖定與武器分類相容檢查。
  - `Player` 新增 `job_tier`、`unlocked_skill_ids` 與 `job_tier_changed` 訊號，修正 `restore_progress()` 舊職業 ID 同步問題，並於 `AccountSave` 補齊跨欄位職階驗證與舊版 v1／v2 遷移解鎖技能。
  - `HUD` 教官對話卡新增武器分類與範例武器資訊、目前階級、下一階技能解鎖預覽與對應按鈕鎖定提示；同時保留 `bot_roster.gd` 舊三職相容直到 `PR-16`。
- **驗證結果（Godot 4.7.2-stable 無頭＋Forward+ 實機，隔離 `APPDATA`）**：
  - `tools/run_all_checks.ps1 -Suite all`：全套 14 支腳本全數 Exit 0，13 支單元／回歸腳本合計 **1,155 checks, 0 failures**（`verify_jobs_four_tiers.gd` 137/137、`verify_combat_math.gd` 87/87 與 `resolve_10k_p50_ms=47.9960 ms`、`verify_ux_and_six_jobs.gd` 17/17、`verify_base_regression.gd` 142/142）。
  - 效能探針（`bench_baseline.gd`，5 輪取樣，`errors=0`、`moved_entities=209`～`210`）：本輪筆電處於降頻模式（`verify_onboarding.gd` 耗時為 `PR-01` 基線 2.57 倍），全套內測得 `step_p50=13.912 ms`、`switch_p50=369.593 ms`、`village_p50=122.231 ms`；單跑 `-Suite bench` 測得 `step_p50=8.804 ms`、`switch_p50=397.889 ms`、`village_p50=130.442 ms`。
  - Forward+ 實機視窗驗收（Vulkan 1.4.357 / RTX 4060）：實測鐵誓營地 Lv.10 一轉戰士並鎖定 `starter_warrior` → 星塔村跨職拒轉 → 鐵誓營地完成二至四轉（Lv.30/60/100）→ 重讀 Account Save v3 保留四轉與 4 招技能（`PR09_LIVE_SMOKE PASS` 11/11，3 張實機圖目視通過）。

---

### 2026-12-07（民國 115-12-07）— UX 互動改造、教官限定轉職、地下城傳送與 V2 六職業八向動畫匯入
- **目標**：修正實機遊玩回饋的按鍵誤導與遠端按鈕問題，徹底落實各村教官單職轉職與場內傳送 NPC／返回傳送點體驗，並完成 V2 六大職業（戰士、忍者、槍騎兵、機械師、德魯伊、魔法師）男女八方向動作動畫全面匯入與原生接線。
- **主要異動檔案**：
  - 新增：`tools/import_v2_jobs.py`、`tools/verify_ux_and_six_jobs.gd`（17 項檢查）、`assets/characters/v2/{warrior,ninja,lancer,mechanist,druid,mage}/{male,female}/`（2,304 張 PNG＋`.import`＋12 份 `sprite_frames.tres`）。
  - 修改：`scripts/item_db.gd`、`scripts/pixel_art.gd`、`scripts/world_registry.gd`、`scripts/player.gd`、`scripts/save_manager.gd`、`scripts/world.gd`、`scripts/main.gd`、`scripts/hud.gd`、`scripts/core/input_config.gd`、`tools/verify_asset_integration.gd`、`tools/verify_onboarding.gd`、`tools/verify_bots.gd`、`tools/verify_base_regression.gd`、`tools/verify_input_bindings.gd`、`tools/run_all_checks.ps1`。
  - 文件：`docs/PROGRESS_LOG.md`（`LOG-014`）、`DEVLOG.md`。
- **驗證結果（Godot 4.7.2-stable 無頭，隔離 `APPDATA`）**：
  - `tools/run_all_checks.ps1 -Suite unit`：11 支功能／資產／UX 測試全數 Exit 0，合計 **1,031 checks, 0 failures**（`verify_asset_integration.gd` 309/309 PASS、`verify_ux_and_six_jobs.gd` 17/17 PASS）。
  - `tools/verify_combat_math.gd` 86/87 邏輯通過，1 項效能門檻（`resolve_10k_p50_ms=120.1730 ms <= 50.0 ms`）因主機降頻未過（本輪未更動 `combat_resolver.gd`）。

---

### 2026-12-07（民國 115-12-07）— PR-08 Lv.150 上限、每級 5 點配點、`S` 能力值表與實戰戰鬥接線（`STAT-002`、`STAT-003`、`LV-150`）
- **目標**：將角色等級上限由 Lv.30 升級至 Lv.150（滿級鎖定 `EXP MAX` 並停止經驗與點數）、導入每升 1 級給 5 點自由能力點（Lv.150 累計 745 點，可配 `ATK +1`、`DEF +1`、`MaxHP +10`、`HIT +5`、`EVA +5`）、將玩家與怪物實戰傷害完整接上 `StatCalculator` 與 `CombatResolver`（含等差 ±10% 壓制），並實作熱鍵 `S` 角色能力值表 `StatPanel` 與存檔持久化。
- **主要異動檔案**：
  - 新增：`scripts/ui/stat_panel.gd`（`StatPanel`）、`tools/verify_stats_and_lv150.gd`（52 項檢查）。
  - 修改：`scripts/player.gd`、`scripts/slime.gd`、`scripts/slime_king.gd`、`scripts/wind_projectile.gd`、`scripts/hud.gd`、`scripts/main.gd`、`scripts/save_manager.gd`、`scripts/core/account_save.gd`、`tools/verify_base_regression.gd`（`BASE-01` 對齊 Lv.150）、`tools/verify_input_bindings.gd`、`tools/verify_bots.gd`、`tools/run_all_checks.ps1`（全套達 12 支腳本）。
  - 文件：`docs/TASK_BOARD.md`、`docs/PROGRESS_LOG.md`（`LOG-013`）、`docs/SYSTEM_PRODUCTION_PLAN.md`、`DEVLOG.md`、`../開發日誌/115-12-07_開發日誌.md`。
- **實作重點**：
  - `player.gd` 提升 `MAX_LEVEL = 150`，`get_exp_to_next()` 保留 Lv.1～30 線性成長（相容既有測試）並於 Lv.31～150 加入 `SafeMath` 二次曲線；升級發放 `5 * N` 點；`allocate_stat()` 嚴格邊界保護防負數，加 MaxHP 依 `StatCalculator` 僅截斷 `[0, max_hp]` 不自動補滿 HP；實戰普攻、技能、風刃與受擊全面經 `CombatResolver.resolve_hit()` 結算，同時保留舊 `take_damage()` 直接扣血契約供既有圓盾回歸測試相容。
  - `slime.gd` 與 `slime_king.gd` 新增快取式 `get_combat_stats(player_level)` 並自動套用 `CombatResolver.apply_level_diff_to_monster`（等差 ±10%）；依 `comment-sicko` 審查一併修復 `slime.gd` 既有縮排缺陷，讓索敵史萊姆確實追擊且待機史萊姆恢復漫步。
  - `StatPanel`（590×520 置中不遮擋血條）完整列出全部 12 項屬性與 `+1`／`+5` 加點按鈕，隨熱鍵重綁同步更新關閉標籤並於受擊時即時刷新 HP；`main.gd` 改接專屬 `stat_allocated` 訊號避免切格與 Buff 跳動誤觸存檔；`account_save.gd` 遷移舊檔時同步保留 `unspent_stat_points` 與 `allocated_stats`。
- **驗證結果（Godot 4.7.2-stable 無頭＋Forward+ 實機）**：
  - `tools/run_all_checks.ps1 -Suite all`（12 支腳本全數 Exit 0）：合計 **1,070 checks, 0 failures**（其中 `verify_stats_and_lv150.gd` 52/52 PASS）。
  - 效能探針（`bench_baseline.gd`，5 輪取樣，`errors=0`）：正常頻率實測 `step_p50=3.464 ms`（`2.825`～`3.878 ms`，遠低於 8.0 ms 門檻，且修復史萊姆移動後 `moved_entities` 升至 194 仍零退化）、`switch_p50=103.400 ms`（快於 `PR-01` 基線 21.2%）、`village_p50=36.784 ms`（快於基線 25.9%）。
  - Forward+ 實機視窗驗收（RTX 4060）：驗證 Lv.5 開啟 `S` 面板不遮擋血條、配點 `+5 MaxHP/+5 ATK/+5 HIT` 後受傷 HP 維持 60/150 不回滿、實戰攻擊 Lv.2 綠史萊姆精確造成 15 點等差減傷傷害、達 Lv.150 顯示 `EXP MAX` 並拒絕百萬溢出經驗（`PR08_LIVE_SMOKE` 13/13 PASS，3 張實機圖目視通過）。

---

### 2026-12-07（民國 115-12-07）— 美術批次 1 與批次 2 驗收整合（66 張 V2 裝備、基礎道具、26 招技能與 2 隻召喚物）
- **目標**：盤點並驗收 Codex 生成之批次 1（14 件六職業武器、6 件防具／飾品欄圖示、4 件基礎道具圖示＋`裝備握點.json`）與批次 2（26 招職業技能圖示、2 隻四向召喚物精靈共 16 格），正式匯入 `main_project/assets/` 並接入遊戲與回歸測試。
- **主要異動檔案**：
  - 新增資產：`assets/weapons/v2/`（14 張 256×256 PNG＋`weapon_grips.json`）、`assets/icons/equipment/`（6 張 256×256 PNG）、`assets/icons/v2/{gold_coin,hp_potion,high_potion,berry}.png`（4 張 256×256 PNG）、`assets/icons/skills/sk_*.png`（26 張 256×256 PNG）、`assets/characters/summons/{mechanist_bot,druid_archangel}/`（16 張 64×64 PNG）。
  - 修改腳本：`scripts/pixel_art.gd`（註冊 50 筆 `PROP_ASSET_MAP`、合併載入 `v2/weapon_grips.json`、新增 `get_skill_icon()` 與 `get_summon_sprite_frames()` 並移除 `SpriteFrames` 預設空 `default` 動畫、清理 7 處陳舊註解）、`scripts/item_db.gd`（6 把 Lv.0 新手武器全面替換為專屬批次 1 武器圖）、`scripts/player.gd`（修正非握點 256×256 道具手持縮放下限由 `0.38/0.5` 調整至 `0.05`）、`tools/verify_asset_integration.gd`（由 192 項擴充至 291 項，全面鎖定 182 件靜態圖、20 件握點、26 技能與 2 召喚物）。
  - 文件：`docs/ART_PIPELINE.md`（更新 `A-010`～`A-015`、`A-SK-01`～`A-SK-06`、`A-SK-08`、`A-SK-09` 為 `INTEGRATED`）、`docs/PROGRESS_LOG.md`（`LOG-012`）、`DEVLOG.md`、`../開發日誌/115-12-07_開發日誌.md`。
- **驗證結果（Godot 4.7.2-stable 無頭＋Forward+ 實機）**：
  - 來源 66 張 PNG 全面自動化尺寸／透明四角／非空像素檢查（0 異常）與 3 張接觸表目視檢查通過。
  - `tools/run_all_checks.ps1 -Suite all`（11 支腳本全數 Exit 0）：合計 **1,017 checks, 0 failures**（其中 `verify_asset_integration.gd` 291/291 PASS、`bench_baseline.gd` `errors=0`）。
  - Forward+ 實機視窗驗收（RTX 4060）：創角頁 6 把新手武器與進場星環原野皆以正式像素圖清晰呈現，0 腳本錯誤。
  - `no-comments`（`comment-sicko`）審查：協助檢出並修正 `SpriteFrames.new()` 內建 `default` 動畫與 8 處相鄰陳舊註解。

---

### 2026-12-07（民國 115-12-07）— PR-06 登入選角（3 角色欄）、創角、Lv.0 新手武器與共用倉庫（`LOGIN-001`｜Phase 1 完成）
- **目標**：建立遊戲正式啟動入口 `scenes/login_screen.tscn`，完整實作 3 角色欄位狀態機、V2 初心者男女創角頁、6 職 Lv.0 新手武器、跨角色共用倉庫 `StashPanel` 與 Account Save v3 實機讀寫整合，同時維持既有全部 10 支回歸腳本綠燈並達標 `login_to_world_ms <= 600 ms`。
- **主要異動檔案**：
  - 新增：`scenes/login_screen.tscn`、`scripts/ui/login_screen.gd`、`scripts/ui/stash_panel.gd`、`tools/verify_login_flow.gd`。
  - 修改：`project.godot`（`run/main_scene` 改為 `res://scenes/login_screen.tscn`）、`scripts/item_db.gd`（新增 6 把 Lv.0 新手武器 `starter_warrior`～`starter_mage`）、`scripts/player.gd`（角色名／裝備槽／新手武器一轉後禁穿「與目前職業不相符」／`apply_account_character`／`export_account_character`／`apply_inventory_slots`）、`scripts/main.gd`（統一主導初始場景載入、Account Save v3 角色槽讀寫、共用倉庫存取與返回選角）、`scripts/hud.gd`（接入 `StashPanel`、系統選單與商店倉庫入口及角色名顯示）、`scripts/world.gd`（共用靜態 `TileSet` 快取與 `prewarm_tileset`，移除雙重載圖與死碼）、`tools/run_all_checks.ps1`（全套達 11 支腳本）。
  - 文件：`docs/TASK_BOARD.md`、`docs/PROGRESS_LOG.md`（`LOG-011`）、`docs/SYSTEM_PRODUCTION_PLAN.md`、`DEVLOG.md`、`../開發日誌/115-12-07_開發日誌.md`。
- **實作重點**：
  - `LoginScreen` 嚴格實作企劃書第 2.1 節三鍵狀態機：0/3（進入灰／刪除灰／建立綠）、1～2/3（三鍵皆綠）、3/3（進入綠／刪除綠／建立灰）；刪除須二次確認視窗且保留共用倉庫；啟動時依 `DEC-310` 自動轉換舊版 v1／v2 存檔。
  - 創角頁提供角色命名、男／女切換即時預覽 V2 初心者動畫與立繪，以及 3×2 六職 Lv.0 新手武器選單（數值對齊 `jobs_config.json`），確認後直接進入星環原野。
  - `StashPanel` 以左右兩欄列出共用倉庫與目前角色背包（第 1 欄職業武器受保護），以 `IdGenerator.next_tx_id()` 驅動 `AccountSave` 冪等存倉／取倉交易並即時落盤，滿包原子拒絕不遺失物品。
  - 依 `comment-sicko` 審查清理 `world.gd` 死碼與 `defer_initial_load` 旗標（改由 `Main` 統一主導首次載圖，連帶加速 `verify_base_regression.gd` 由 19.6s 降至 16.1s）、抽出 `Player.apply_inventory_slots()`、去重 `main.gd` 存檔同步、拆分 `hud._stash_provider` 並移除 `stash_panel.gd` 魔術數字。
- **驗證結果（Godot 4.7.2-stable 無頭＋Forward+ 實機）**：
  - `tools/run_all_checks.ps1 -Suite all`（11 支腳本全數 Exit 0）：合計 **918 checks, 0 failures**（其中 `verify_login_flow.gd` 62/62 PASS，`login_to_world_ms=244.14 ms <= 600 ms`）。
  - Forward+ 實機視窗驗收（RTX 4060）：驗證 0/3→創角 1（女／新手魔法書）進星環原野→存銅劍入共用倉庫→創角 2、3 達 3/3 創建變灰→角色 3 領出銅劍→確認刪除角色 2 後重開維持 2/3（`PR06_LIVE_SMOKE PASS` 16/16，`login_to_world_ms=417.23 ms <= 600 ms`；4 張實機圖目視驗收通過）。

---

### 2026-12-07（民國 115-12-07）— PR-05 滑鼠移動、方向鍵輔助與全系統熱鍵重綁定（`CORE-003`、`DEC-302`）＋ PR-04 `DEC-310` 結案與 Git 建庫
- **目標**：完成負責人拍板之 `DEC-310`（舊存檔直接轉換至 Account Save v3 不留 `.v1v2.bak`，寫入並讀回驗證後清理舊檔）與本地 Git 基線初始化（`65f58ca`），並實作 `PR-05` 滑鼠移動、鎖怪自動追擊普攻、方向鍵輔助與 `Q/W/E/R/S/O/M/I/F/P` 可重綁定輸入系統。
- **主要異動檔案**：
  - 新增：`scripts/core/input_config.gd`、`tools/verify_input_bindings.gd`、`.gitignore`。
  - 修改：`project.godot`、`scripts/player.gd`、`scripts/main.gd`、`scripts/hud.gd`、`scripts/save_manager.gd`（`DEC-310`）、`tools/verify_save_v3.gd`、`tools/run_all_checks.ps1`（納入 `verify_input_bindings.gd`，全套達 10 支）。
  - 文件：`docs/DECISIONS.md`（`DEC-310`）、`docs/TASK_BOARD.md`、`docs/PROGRESS_LOG.md`（`LOG-010`）、`docs/SYSTEM_PRODUCTION_PLAN.md`、`DEVLOG.md`、`../開發日誌/115-12-07_開發日誌.md`。
- **實作重點**：
  - `InputConfig` 集中定義 18 個動作規格與 12 個可重綁定動作，移除 `WASD` 移動綁定（僅留方向鍵 `↑↓←→`），將 `secondary_action` 改為 `F`＋滑鼠右鍵（移除舊 `KEY_F` 切換性別），註冊 `Q/W/E/R`、`S`、`O`、`M`、`I/B`、`P`、`Space`、`Shift`，提供保留鍵檢查、跨動作衝突偵測、兩階段無假衝突匯入與 `is_text_input_focused()` 保護。
  - `player.gd` 實作左鍵點地平滑移動（支援按住拖移與碰壁停步）、左鍵點擊怪物鎖定目標自動追擊進射程普攻、方向鍵即時覆寫滑鼠目標，同時維持遠距／近距點擊星環引導者與模態阻擋相容性。
  - `hud.gd` 於系統選單新增「按鍵設定」視窗（全 12 組熱鍵單頁完整顯示無裁切），支援即時改鍵、衝突警告、一鍵恢復預設並即時同步頂部操作列與各按鈕標籤；`main.gd` 啟動載入與變更時自動持久化至 Account Save v3 `settings.keybinds`。
  - 依 `comment-sicko` 審查刪除 `hud.gd` 4 處陳舊註解並於 `player.gd` 抽出明確方法 `latch_primary_release()` 取代原本 `ui_modal_open` 切換副作用。
- **驗證結果（Godot 4.7.2-stable 無頭＋Forward+ 實機）**：
  - `tools/run_all_checks.ps1 -Suite all`（10 支腳本全數 Exit 0）：合計 **856 checks, 0 failures**（其中 `verify_input_bindings.gd` 49/49 PASS）。
  - Forward+ 實機視窗驗收（RTX 4060）：實測左鍵點地移動、點擊地下城怪物追擊普攻、按 `F` 與星環引導者互動不切性別、於按鍵設定視窗測試衝突拒絕（`O→Q`）與有效重綁（`O→K`）並於重開主場景後維持 `K`（`PR05_LIVE_SMOKE PASS` 11/11，按鍵面板實機截圖目視無裁切）。
  - 同主機配對 A/B 效能基準（`bench_baseline.gd`，5 輪取樣）：`65f58ca` 基線 `step_p50=11.566 ms`／`switch_p50=558.238 ms`／`village_p50=187.794 ms`；`PR-05` 測得 `step_p50=10.543 ms`（複測 `11.327 ms`，優於配對基線 2.1%～8.8%）、`village_p50=182.919 ms`（-2.6%），證實零輸入效能退化。

---

### 2026-12-07（民國 115-12-07）— PR-04 實例 ID 與 Account Save v3（已完成）＋ PR-07 純函式統一屬性與 PoE 攻防結算器（已完成）
- **目標**：平行完成 `PR-04`（`CORE-002`：唯一實例 ID、3 角色＋共用倉庫 Account Save v3、`.v1v2.bak` 舊檔保護遷移與冪等存倉交易）與 `PR-07`（`STAT-001`、`DEC-306`：純函式統一屬性計算器與 PoE 式攻防結算器），同時維持既有全部回歸綠燈。
- **目錄同步**：專案根目錄已調整為 `D:\Gemini\遊戲製作\NewfoundExile\main_project`（外部開發日誌位於 `../開發日誌/`）。
- **主要異動檔案**：
  - `PR-04` 新增／修改：`scripts/core/id_generator.gd`、`scripts/core/account_save.gd`、`scripts/save_manager.gd`、`tools/verify_save_v3.gd`。
  - `PR-07` 新增：`scripts/combat/stat_calculator.gd`、`scripts/combat/combat_resolver.gd`、`tools/verify_combat_math.gd`。
  - 共同修改：`tools/run_all_checks.ps1`（納入兩支新驗證腳本，全套達 9 支）、`docs/TASK_BOARD.md`、`docs/PROGRESS_LOG.md`（`LOG-009`）、`docs/SYSTEM_PRODUCTION_PLAN.md`、`DEVLOG.md`、`../開發日誌/115-12-07_開發日誌.md`。
- **實作重點**：
  - `IdGenerator` 以 prefix＋微秒＋session salt＋單調序號生成短 hex ID，10,000 次連發 0 碰撞。
  - `AccountSave` 定義 v3 帳號層與 3 角色槽位 schema、嚴格驗證與整數正規化；`migrate_legacy_v1_v2` 將舊職業 `swordsman`/`scout`/`wind_mage` 對應至 `warrior`/`ninja`/`mage` 並將已移除採礦物品折算金幣；共用倉庫進出以 `processed_tx_ids`（128 筆環形表）確保重試冪等、滿包原子失敗。
  - `SaveManager` 保留既有 v1／v2 讀寫介面供舊測試穩定運行，新增 v3 `.tmp` 讀回校驗、`.bak` 輪換回復與 `.v1v2.bak` 非破壞性遷移。
  - `StatCalculator` 與 `CombatResolver` 全採無場景樹純函式與強型別 `CombatParams` 單一路徑（經 `comment-sicko` 審查刪除 151 行重複快路徑與脆弱鍵數猜測），完整實作全部 12 項屬性上限、純比值命中迴避（相等 80%）、暴抗溢出減暴傷底限 100%、四元素 90% 上限、有效傷害吸血與等差 ±10% 不動元素抗性。
- **驗證結果（Godot 4.7.2-stable 無頭＋Forward+ 實機）**：
  - `tools/run_all_checks.ps1 -Suite all`（9 支腳本全數 Exit 0）：合計 **807 checks, 0 failures**（`verify_save_v3.gd` 52/52、`verify_combat_math.gd` 87/87）。
  - `PR-04` 效能：10 輪取樣純序列化／驗證 `cpu_p50_ms=2.7295 ms`、完整磁碟往返 `disk_p50_ms=17.7010 ms`（`<= 25.0 ms`）。
  - `PR-07` 效能：5 輪各 10,000 次 `resolve_hit` p50 `46.8380 ms`（區間 `45.970`～`52.559 ms`，`<= 50.0 ms`）。
  - Forward+ 實機視窗驗收（RTX 4060）：驗證 v2 舊檔遷移備份、共用倉庫重載保存與即時 `GameConfig` 1,000 次實戰命中 813 次（`PR04_PR07_LIVE_SMOKE PASS`）。

---

### 2026-12-07（民國 115-12-07）— PR-03 集中化 JSON 設定載入器與安全數值模組（`CORE-001`）
- **目標**：將《NewfoundExile》最終版企劃書所有可調數值集中至外部 JSON，建立邊界驗證與安全回退載入器 `GameConfig` 及無溢位純數值模組 `SafeMath`。
- **主要異動檔案**：
  - 新增：`data/config/combat_config.json`、`data/config/jobs_config.json`、`data/config/equipment_config.json`、`data/config/skills_config.json`、`data/config/world_config.json`、`data/config/loot_config.json`、`scripts/core/safe_math.gd`、`scripts/core/game_config.gd`、`tools/verify_core_config.gd`。
  - 修改：`project.godot`（註冊 `GameConfig` Autoload）、`tools/run_all_checks.ps1`（納入 `verify_core_config.gd`）、`docs/TASK_BOARD.md`、`docs/PROGRESS_LOG.md`（`LOG-008`）、`docs/SYSTEM_PRODUCTION_PLAN.md`、`DEVLOG.md`、`../開發日誌/115-12-07_開發日誌.md`。
- **實作重點**：
  - 6 份 JSON 完整對應最終版企劃書（Lv.150、六職四轉、7 部位裝備、七品質權重總和 100.0%、26 招技能、6 區 18 張野外圖與 6 位野外 BOSS、30 秒掉落與自動掛機預設）；第 5.3 節 18 列展開四元素獨立抗性後實為 21 種潛能詞綴（5 固定成長＋16 固定百分比），完整保留並與屬性鍵交叉檢核 0 缺失。
  - `SafeMath` 以 `MAX_SAFE_INT = 2^53 - 1` 封裝加減乘、`pow2_clamped`、`enhance_cost`、`monster_hp_for_level`、`equipment_scaled_stat` 與機率權重驗證，防止極端等級與高強化溢位。
  - `GameConfig` 在邊界對 6 個設定域強制單一 canonical schema 驗證；缺檔、損毀 JSON 或非法機率以 `push_warning` 紀錄並回退至與企劃書對齊的安全預設值，不當機。
- **驗證結果**：
  - `tools/run_all_checks.ps1 -Suite all`（7 支腳本，隔離 `APPDATA`，Exit 0）：合計 **668 checks, 0 failures**（其中 `verify_core_config.gd` 66/66 PASS）。
  - 專屬效能門檻：`config_load_ms` 100 次重載平均 **2.3002 ms／次**（門檻 `<= 5.0 ms`）。
  - Forward+ 實機視窗驗收（RTX 4060）：執行期驗證全 6 域鍵值、動態注入損毀 JSON 確認警告回退續跑 10 幀不當機並正常恢復（`PR03_LIVE_SMOKE PASS`）。

---

### 2026-12-07（民國 115-12-07）— PR-02 減法清理：移除挖礦、鎬子、工作台與建築放置（已完成）
- **目標**：依 `DEC-303` 與 `SYSTEM_PRODUCTION_PLAN.md` 執行 `PR-02`，全面移除採礦、鎬子、工作台合成與玩家放置方塊／火把功能，保留單手劍與圓盾素材庫、地下城環境火把光源、補給商人買賣與舊檔讀取相容性。
- **主要異動檔案**：
  - 修改：`project.godot`、`scripts/item_db.gd`、`scripts/save_manager.gd`、`scripts/player.gd`、`scripts/world.gd`、`scripts/hud.gd`、`scripts/main.gd`、`scripts/slime.gd`、`scripts/slime_king.gd`、`scripts/loot_drop.gd`、`tools/verify_onboarding.gd`、`tools/verify_bots.gd`、`tools/verify_base_regression.gd`。
  - 文件：`DEVLOG.md`、`docs/PROGRESS_LOG.md`（`LOG-007`）、`docs/SYSTEM_PRODUCTION_PLAN.md`、`../開發日誌/115-12-07_開發日誌.md`。
- **實作重點**：
  - 移除 `toggle_craft` 輸入綁定、`ItemDB.RECIPES`、11 項採礦與建築物品（`wood_pickaxe`、`copper_pickaxe`、`iron_pickaxe`、`torch`、`dirt`、`stone`、`wood_floor`、`wood_wall`、`workbench`、`copper_ore`、`iron_ore`）、10 件武器殘留採礦 `power` 欄位與商店火把／礦石。
  - `save_manager.gd` 新增 `LEGACY_REMOVED_ITEMS` 邊界清洗，讀取既有 v1／v2 存檔時清除已移除物品欄位與待領寶箱鍵值而不判存檔損毀。
  - 清理開局木鎬、挖掘／放置邏輯、方塊游標、`WALL_STATS`／`wall_hp`／`crack_sprites`、工作台節點與 `C` 合成介面，同時保留地下城環境火把光源與 `assets/weapons/swordsman/` 6 件裝備。
  - `verify_base_regression.gd` 新增 `BASE-12`（22 項）驗證減法契約，完成 `no-comments` 審查並刪除 4 處殘留採礦／合成註解。
- **驗證結果**：
  - 隔離 `APPDATA` 無頭全套回歸（`tools/run_all_checks.ps1 -Suite all`）：**602 checks, 0 failures**（Exit 0；`verify_onboarding_assets` 23、`verify_asset_integration` 192、`verify_onboarding` 163、`verify_bots` 91、`verify_base_regression` 133）。
  - Forward+ 實機視窗驗收（RTX 4060）：地下城第 2 格無木鎬、無工作台、點牆無挖掘、按 `C` 無合成視窗、商店移除火把與礦石且買賣小型生命藥水一致（`PR02_LIVE_SMOKE PASS`，2 張 1541×866 實機圖目視通過）。
  - 效能說明：2026-12-07 09:57 正常頻率複測（全套 65,119 ms、Exit 0、602 checks 0 failures）測得 `step_p50` 3.417 ms（區間 2.439～3.817 ms）、`switch_p50` 102.268 ms（快於 `PR-01` 基線 22%）、`village_p50` 38.443 ms（快於基線 22.6%）、`verify_onboarding.gd` 16,680 ms（快於基線），全項通過並已結案。

---

### 2026-12-06（民國 115-12-06）— 最終版企劃書定稿與 PR-01 基線鎖定（`AUD-001`、`AUD-002`、`V2-001`）
- **目標**：整合三份企劃文件並定稿《NewfoundExile》最終版企劃書（`DEC-301`～`DEC-309`），制定 21 個 PR 的系統製作計畫，並完成 `PR-01` 基線回歸與效能探針鎖定（不改動遊戲玩法）。
- **主要異動檔案**：
  - 新增：`../NewfoundExile_遊戲系統企劃書_最終版.md`、`docs/GAME_SPEC_FINAL.md`、`docs/SYSTEM_PRODUCTION_PLAN.md`、`tools/verify_base_regression.gd`、`tools/bench_baseline.gd`、`tools/run_all_checks.ps1`、`../開發日誌/115-12-06_開發日誌.md`。
  - 修改：`AGENTS.md`、`docs/DECISIONS.md`、`docs/TASK_BOARD.md`、`docs/PROGRESS_LOG.md`（`LOG-005`、`LOG-006`）、`DEVLOG.md`。
- **實作重點**：
  - 產出涵蓋 Phase 0 至 Phase 6 共 21 個獨立 PR 的執行與三層驗收（Unit／Live／Perf）清單 `docs/SYSTEM_PRODUCTION_PLAN.md`。
  - 建立 `verify_base_regression.gd` 逐項驗證 `BASE-01` 至 `BASE-11`（111 項檢查）、`bench_baseline.gd`（1 次暖身加 5 輪正式取樣，量測純物理幀 CPU 時間與切場耗時）與 Windows PowerShell 5.1 隔離執行器 `run_all_checks.ps1`。
- **驗證結果（Godot 4.7.2 無頭模式＋Forward+ 實機）**：
  - `tools/run_all_checks.ps1 -Suite all`：**579 checks, 0 failures**（68,202 ms，Exit 0；`verify_onboarding_assets` 23、`verify_asset_integration` 192、`verify_onboarding` 160、`verify_bots` 93、`verify_base_regression` 111）。
  - 效能基線（5 輪取樣，`errors=0`，`dungeon_enemies=42`、`dungeon_bots=5`、`dungeon_bosses=1`、`moved_entities=28`）：`dungeon_physics_step_ms` 中位數 2.719 ms（1.983～4.565 ms）、`scene_switch_ms` 中位數 131.281 ms（122.977～359.940 ms）、`village_switch_ms` 中位數 49.638 ms（46.661～51.314 ms）。
  - Forward+ 實機視窗驗收（RTX 4060）：星環原野、鐵誓營地與地下城 3 張 1541×866 實機畫面目視確認 0 破圖、0 腳本錯誤（`PR01_LIVE_SMOKE PASS`）。

---

### 2026-12-05（民國 115-12-05）— 素材全面盤點與整合：七張地圖完整美術與格網、教學方向圖示、M3-D 劍士武器、V2 初心者與立繪
- **目標**：比對 `AI專案/遊戲素材` 與 `CoreKeeperGodot/assets` 的所有缺口，將尚未匯入或已匯入但未接線的美術素材整合進遊戲，同時維持地下城、天空之城、存檔相容性與既有回歸測試全部通過。
- **主要異動檔案**：
  - 新增資產：
    - `assets/onboarding/`：替換 5 張原型圖並新增 `origin_edge_{e,n,ne,nw,s,se,sw,w}.png`、`origin_lantern.png`、`tutorial_move_{up,left,down,right}.png`（共 18 張 PNG）
    - `assets/villages/tiles/`：替換 12 張地磚／牆磚原型並新增 48 張六村八向邊界與 3 張 `village_mage_bridge_{start,middle,end}.png`（共 63 張 PNG）
    - `assets/villages/props/`：替換 6 位教官原型並新增 36 張六村專屬設施圖（祭壇、商人攤位、主題地標、燈籠、返回原野傳送門、前往地下城傳送門，共 42 張 PNG）
    - `assets/maps/layouts/*.json`：7 份場景對齊格網配置（`star_ring_origin` 與 6 座村莊）
    - `assets/weapons/swordsman/`：`long_sword.png`、`copper_sword.png`、`iron_sword.png`、`scimitar.png`、`battle_axe.png`、`round_shield.png` 與 `weapon_grips.json`
  - 新增腳本：`tools/verify_asset_integration.gd`、外部開發日誌副本 `../開發日誌/115-12-05_開發日誌.md`
  - 修改腳本：`scripts/pixel_art.gd`、`scripts/world_registry.gd`、`scripts/world.gd`、`scripts/item_db.gd`、`scripts/player.gd`、`scripts/hud.gd`、`scripts/loot_drop.gd`、`scripts/inventory_slot_button.gd`、`tools/verify_onboarding.gd`
  - 修改文件：`DEVLOG.md`、`docs/PROGRESS_LOG.md`、`docs/ART_PIPELINE.md`
- **實作重點**：
  - **七張地圖完整美術與資料驅動格網**：以 `WorldRegistry.get_map_layout()` 與 `world.gd` 的 `_build_layout_scene()` 取代原先矩形方塊生成。星環原野與六座教官村改依各自 `格網配置.json` 建構有機地形、不可破壞八向邊界、外層空氣牆、星塔村 35 格石橋、專屬主題地標、燈籠、商人攤位、轉職祭壇與雙向傳送門，地下城與天空之城維持不變。
  - **教學方向圖示**：將 4 張 `tutorial_move_*.png` 顯示於 `TutorialBadges`（`MoveUp`／`MoveLeft`／`MoveDown`／`MoveRight`），保留既有按鍵文字與完成勾號。
  - **M3-D 劍士第一批武器與副手圓盾**：`PixelArt` 載入 `weapon_grips.json`；`銅劍`、`鐵劍` 與 `class_sword`（長劍）改用 256×256 實裝圖，新增可於工作台合成的 `彎刀`（`scimitar`）、`單手戰斧`（`battle_axe`）與副手 `圓盾`（`round_shield`，攜帶提供防禦 +4 並顯示於角色副手側）；修正 `player.gd` 手持縮放與握點偏移，並修正 `loot_drop.gd` 掉落物縮放下限與 `inventory_slot_button.gd` 拖曳預覽比例。
  - **V2 初心者男女動畫與男女立繪**：`PixelArt` 將 `novice` 接入 `assets/characters/v2/novice/{male,female}/sprite_frames.tres`（40 組八方向動畫，按 `F` 可即時切換男女外觀），並將 `get_character_portrait(job_id, gender)` 接上 `assets/characters/v2/portraits/`（涵蓋 9 組職業男女立繪，`swordsman` 對應 `warrior`）。
  - **V2 道具圖示鍵值註冊**：於 `PixelArt` 註冊 `item_enhancement_stone`、`item_appraisal_magnifier`、`item_dungeon_atlas`，供後續 V2 強化／鑑定／輿圖系統直接取用。
- **驗證結果（2026-12-05 隔離存檔實測四套無頭測試＋Forward+ 實機視覺驗收全綠燈）**：
  - `tools/verify_onboarding_assets.gd`：**23 checks, 0 failures**（Exit 0）
  - `tools/verify_asset_integration.gd`：**192 checks, 0 failures**（Exit 0）
  - `tools/verify_onboarding.gd`：**160 checks, 0 failures**（Exit 0，含六座村莊實體 NPC 碰撞連通性 BFS 回歸）
  - `tools/verify_bots.gd`：**93 checks, 0 failures**（Exit 0）
  - Forward+ 實機畫面驗收（`tools/capture_visual_evidence.gd` → `tools/evidence/v20261205/*.png` 10 張）：實機檢出並修正 4 項問題——暮影聚落商人擋路（`[-5, 3]` → `[-2, 1]`）、銅輪工坊齒輪地標遮擋教官（`[0, 4]` → `[0, 1]`）、V2 頭像留白過大（`PixelArt._crop_bust_portrait()` 自動裁取上半身 `AtlasTexture`）、以及手持武器／圓盾偏小（`weapon_grips.json` 主手 `38–44`／圓盾 `26`），修正後已重拍並全數目視複驗通過。
  - 實機錄影（`tools/record_showcase_20261205.gd`）：以 Movie Maker 1280×720 @ 30 FPS 錄製並轉碼輸出 `D:\Gemini\遊戲製作\CoreKeeperGodot_全素材整合實機錄影_20261205.mp4`（35.73 秒、1,072 影格、H.264 `yuv420p`），完成 7 張等距成片影格抽檢通過。

---

### 2026-12-04 — V2 規格合併（文件）
- 已依原始增補更新 [遊戲規格](docs/GAME_SPEC.md)、[任務表](docs/TASK_BOARD.md)、[決策](docs/DECISIONS.md)、[美術](docs/ART_PIPELINE.md) 與接續指令。V2 涵蓋 150 級上限、四轉、六種職業武器分類及 26 招技能。
- 程式核對基線：現行 30 級上限、Lv.10 三職業、Q 主動技及 W／E／M 現有輸入。沿用下方 M1、M2、M3-A/B/C 驗收紀錄；本輪未執行 Godot 測試或實作 V2 玩法。
- 遷移、鍵位、第五招及平衡待決事項見 DEC-212～216。後續依 AUD-001、AUD-002、V2-001 與表列相依執行；細節見 `docs/PROGRESS_LOG.md` 的 LOG-001。

---

### 2026-12-03（民國 115-12-03）— M3-A / M3-B / M3-C：補給商人、職業主動技與史萊姆王 Boss 戰
- **目標**：以小步可驗證的方式一口氣推進三項核心 RPG 玩法——讓金幣有完整花費與變現循環、讓轉職後的四個職業擁有差異化主動技，並為兩張地圖各加入一位有階段機制與稀有戰利品的史萊姆王 Boss。
- **主要異動檔案**：
  - 新增：`scripts/slime_king.gd`、外部開發日誌副本 `../開發日誌/115-12-03_開發日誌.md`
  - 修改：`project.godot`、`scripts/item_db.gd`、`scripts/pixel_art.gd`、`scripts/player.gd`、`scripts/world.gd`、`scripts/main.gd`、`scripts/hud.gd`、`scripts/bot_adventurer.gd`
  - 刪除：無刪除任何既有功能或正式專案檔案
- **實作重點**：
  - **M3-A 金幣補給商人 NPC**：
    - `item_db.gd` 新增 8 項常駐補給商品（發光漿果、小型／精良生命藥水、火把×4、橡木短棒、見習短刀、銅礦、鐵礦）與完整物品回收售價表 `SELL_PRICES`。
    - `world.gd` 於地下城聖殿與天空之城中央廣場的 `CORE_TILE + (-3, 2)` 放置不可挖掘的「補給商人 [E]」（與轉職祭壇左右對稱），附程序化攤位精靈與小地圖翠綠標記。
    - `player.gd` 與 `hud.gd` 實作雙欄買賣面板：購買前先檢查金幣與背包容量（滿包不扣錢），出售支援單賣／全賣並嚴格保護第 1 欄職業武器不被售出。
  - **M3-B `Q` 鍵職業主動技**：
    - `project.godot` 新增 `use_active_skill`（綁定 `Q` 鍵），`item_db.gd` 定義四職業主動技參數：
      - 初心者「鼓舞衝刺」（CD 7s：立即回復 20 HP＋2.5s 移速 +38%）。
      - 劍士「旋風重斬」（CD 6s：360° 108px 重斬 1.85 倍傷害＋340 擊退＋四向金弧特效）。
      - 斥候「疾風連閃」（CD 5.5s：安全碰撞突進＋3.5s 移速 +32% 與 100% 必暴擊）。
      - 風術師「風暴新星」（CD 6.5s：360° 射出 6 道穿透風刃法球）。
    - `hud.gd` 於底部快捷欄右側新增 `[Q]` 技能框（支援滑鼠點擊或按 `Q` 施放，即時顯示就緒／增益／冷卻進度條），轉職時自動重置冷卻方便立即體驗。
  - **M3-C 史萊姆王 Boss 戰**：
    - 新增 `scripts/slime_king.gd` 與 `pixel_art.gd` 兩款 32×32 王冠史萊姆王精靈：地下城深層遺跡刷新 Lv.12「深淵史萊姆王」（680 HP）、天空之城北風晶祭壇島刷新 Lv.15「風晶史萊姆王」（920 HP）。
    - 階段與戰鬥機制：具備蓄力紅金預告＋高速衝撞；血量 ≤50% 進入狂暴階段並召喚 2 隻護衛史萊姆；獨立放置於 `world.boss_container`（不影響既有一般怪數量與補怪計算），並同時加入 `enemies` 與 `bosses` 群組。
    - 協戰與獎勵相容：`bot_adventurer.gd` 限制未組隊機器人不搶 Boss，入隊隊友可全力協戰；沿用單次結算鎖、360px 組隊經驗池加成與「玩家方造成傷害才掉落」規則，必掉核心碎片、史萊姆結晶、精良藥水與大量金幣。
    - `hud.gd` 新增頂部中央 Boss 血條（靠近 460px 或開戰自動顯示，狂暴切換紅框徽章，擊殺後自動隱藏）與小地圖紅金 Boss 圓點。
- **驗證結果（2026-12-03 實測四套無頭測試全綠燈）**：
  - `verify_m3.gd`（M3-A/B/C 專項自動化）：**40 checks, 0 failures**（Exit 0）
  - `tools/verify_bots.gd`（M2 機器人與組隊回歸）：**92 checks, 0 failures**（Exit 0）
  - `verify_game.gd`（M1 核心系統回歸）：**ALL_TESTS_PASSED**（Exit 0）
  - `verify_extra.gd`（M1 邊界案例回歸）：**ALL_EXTRA_TESTS_PASSED**（Exit 0）
- **下一步**：可接續進行 M3-D（劍士武器視覺素材接入）或 M3-E（復古程序化音效）。

---

### 2026-12-03 — M2 驗收補登：每張地圖 5 位可練等、可組隊的機器人系統
- **目標**：完成地下城與天空之城各 5 位可自主練等、自動轉職、可邀請組隊的 AI 冒險者系統，並確保換圖排重、窄橋尋路不互擋與舊存檔無痛遷移。
- **主要異動檔案**：
  - 新增：`scripts/bot_roster.gd`、`scripts/bot_adventurer.gd`、`tools/verify_bots.gd`
  - 修改：`project.godot`、`scripts/world.gd`、`scripts/main.gd`、`scripts/slime.gd`、`scripts/player.gd`、`scripts/wind_projectile.gd`、`scripts/save_manager.gd`、`scripts/hud.gd`
- **實作重點**：
  - **尋路與物理層**：新增 Physics Layer 6 (`Bot`, bit 32) 與 `P` 鍵（`toggle_party_panel`）；`world.gd` 維護共用 `AStarGrid2D`，天空之城依 `sky_walkable_cells` 支援 1 格浮空橋，挖牆/蓋牆/開關門皆增量更新尋路格；機器人不撞玩家且互不堵路。
  - **22 位持久化候選池**：地下城 11 位（Lv.1–3 初心者）與天空之城 11 位（Lv.8–11 混搭），換圖由未出場候選中隨機抽 5 位，達 Lv.10 自動轉職為預設進階職業。
  - **自主戰鬥、協戰與獎勵結算**：史萊姆多目標索敵並採單次結算鎖；未組隊獨殺不給玩家經驗與掉落且避開玩家已交戰怪物；組隊時 320px 內存活隊友平分帶組隊加成的經驗池；機器人風刃不掛光源、脫戰 5s 回血、倒地 6s 保留隊伍復活、過遠自動傳送拉回。
  - **UI 與存檔 v2**：`P` 鍵冒險者管理面板、右上小地圖下方精簡隊友列、小地圖機器人標記；`SaveManager` 支援 v1 舊檔自動遷移至 v2 與 2.5s 防抖存檔。
- **驗證結果（2026-12-03 實測全綠燈）**：
  - `tools/verify_bots.gd`：**92 checks, 0 failures**（Exit 0）
  - `verify_game.gd`（M1 核心回歸）：**ALL_TESTS_PASSED**（Exit 0）
  - `verify_extra.gd`（M1 戰鬥/合成/重開回歸）：**ALL_EXTRA_TESTS_PASSED**（Exit 0）
  - 專案內另已有實機錄影檔：`bots-party-playtest.mp4`、`bots-party-recording-20261202.mp4`。
- **下一步**：從 M3 候選項目中挑選一項小改動切分執行。

---

### 2026-12-02 — M1：初心者出生、Lv.10 轉職系統與獨立 24 格背包
- **目標**：將開局改為 Lv.1 初心者（僅保留第 1 欄空手與第 2 欄木鎬）、加入獨立 24 格全空背包、達 Lv.10 才可轉職為劍士／斥候／風術師，並補齊周邊 RPG 系統。
- **主要異動檔案**：
  - 新增：`scripts/wind_projectile.gd`、`scripts/floating_text.gd`、`scripts/save_manager.gd`、`scripts/inventory_slot_button.gd`
  - 修改：`project.godot`、`scripts/item_db.gd`、`scripts/pixel_art.gd`、`scripts/player.gd`、`scripts/slime.gd`、`scripts/loot_drop.gd`、`scripts/world.gd`、`scripts/main.gd`、`scripts/hud.gd`
- **實作重點**：
  - 初心者起點與 Lv.1–Lv.30 經驗成長曲線；地下城與天空之城中央廣場設置「轉職祭壇 [E]」。
  - 三職業差異化戰鬥：劍士寬弧重斬、斥候疾速高暴擊、風術師遠程穿透風刃。
  - 32 格欄位（快捷欄 8 + 背包 24），支援背包優先入包、拖曳／點選交換、右鍵喝水或快移、一鍵整理、丟棄防秒吸、滿包合成防呆。
  - 三階史萊姆（綠 / 橘 / 紫晶菁英）、地標寶箱防切場重刷、定時安全補怪與本機 `savegame.json` 存檔。
- **驗證結果**：
  - Godot 4.7.2 無頭自動化測試（`verify_game.gd`、`verify_extra.gd`、`--quit-after 10`）全部通過（0 Error / 0 Warning / 0 Leak）。
  - 實機錄製 1280×720 @ 30 FPS 演示影片保存至 `D:\Gemini\遊戲製作\CoreKeeperGodot_新機制測試錄影.mp4`（41.5 秒）並完成全段畫面抽檢。

---

### 2026-12-11 — WP-003：武器浮空修正（拳頭前景層＋手持武器圖）
- **目標**：空手角色拿武器時，武器不再浮在拳頭旁邊。
- **主要異動檔案**：新增 `scripts/equipment/fist_overlay.gd`、`tools/verify_fist_overlay.gd`；修改 `scripts/player.gd`、`scripts/equipment/weapon_hold_styles.gd`、`data/config/weapon_hold_styles.json`、`tools/verify_weapon_hold.gd`、`tools/run_all_checks.ps1`。
- **實作重點**：武器在身前時把角色當前格的拳頭再疊到武器上方，握柄藏進拳頭；握點對齊實際拳心；支援 Codex 原生解析度手持武器圖 `assets/weapons/v2/held/<icon>_held.png`（美術需求 A-041）。
- **驗證結果**：`verify_fist_overlay.gd` 46/46、`verify_weapon_hold.gd` 128/128；兩支效能門檻腳本在 master 同樣失敗（雲端主機效能）。詳見 PROGRESS_LOG LOG-019。

### 2026-12-11 — WP-004：持武器動作組（忍者短劍）
- **目標**：空手揮拳動畫配武器有違和感，改用「武器畫在身上」的整組動畫。
- **主要異動檔案**：新增 `tools/import_armed_sets.py`、`tools/verify_armed_sets.gd`、`assets/characters/v2/ninja/{male,female}_dagger/`（各 192 張＋`sprite_frames.tres`）；修改 `scripts/player.gd`、`scripts/bot_adventurer.gd`、`scripts/pixel_art.gd`、`scripts/equipment/weapon_hold_styles.gd`、`data/config/weapon_hold_styles.json`、`tools/verify_fist_overlay.gd`、`tools/run_all_checks.ps1`。
- **實作重點**：`armed_sets` 設定（職業 → 武器圖示 → 動作組）；忍者拿短劍時身體換成持劍動畫、隱藏浮動武器，揮砍特效依品質上色；選到藥水等非武器時切回原本動作。
- **驗證**：`verify_armed_sets.gd` 48/48；其餘 17 支中 15 支 Exit 0，2 支為雲端效能門檻（既有問題）。

---

### 2026-12-11 — SK-CORE-01＋SK-WER-01：W/E/R 接上 18 招新技能
- **目標**：六職業按 `W/E/R` 能實際施放二～四轉新技能（`skills_config.json` 的 26 招），而不是舊的 `Q` 主動技。
- **主要異動檔案**：新增 `scripts/skills/`（`skill_data.gd`、`skill_caster.gd`、`skill_executor.gd`、`skill_effect.gd`、`skill_summon.gd`、`enemy_skill_status.gd`）、`tools/verify_engine_skills.gd`；修改 `scripts/player.gd`、`scripts/hud.gd`、`scripts/slime.gd`、`scripts/slime_king.gd`、`scripts/bot_adventurer.gd`、`scripts/main.gd`、`data/config/skills_config.json`、`tools/run_all_checks.ps1`。
- **實作重點**：共用施放檢查與三種冷卻觸發；18 招各自的範圍、目標、集氣、長按、召喚、預警、束縛／冰凍／持續傷害；HUD 新增 `W/E/R` 三格冷卻狀態；所有時間與距離參數集中於 `skills_config.json` 的 `runtime`。`Q` 暫維持舊主動技。
- **驗證結果**：`verify_engine_skills.gd` 155/155，全套 18 支腳本 Exit 0；llvmpipe 截圖目視特效與 HUD。詳見 PROGRESS_LOG LOG-021，暫定規則見 DEC-315。

---

### 2026-12-11 — SK-QB-01：補齊 26 招（`Q` 改接新技能引擎＋魔法彈／冰霜彈）
- **目標**：26 招新技能全部接上：6 招一轉 `Q` 改走新技能引擎，德魯伊／魔法師普攻改讀 0 轉基礎技。
- **主要異動檔案**：`data/config/skills_config.json`、`scripts/player.gd`、`scripts/hud.gd`、`scripts/wind_projectile.gd`、`scripts/skills/skill_executor.gd`、`tools/verify_engine_skills.gd`。
- **實作重點**：`engine_slots` 加入 `Q`，初心者保留舊「鼓舞衝刺」；`Q` 與 `W/E/R` 共用施放檢查與冷卻；魔法彈／冰霜彈射程 280 px，冰霜彈 10% 冰凍 2 秒、BOSS 減半；HUD `Q` 面板顯示新技能冷卻；影分身依 `sync_slots` 協同普攻與 `Q`。
- **驗證結果**：`verify_engine_skills.gd` 206/206；全套 18 支腳本 17 支 Exit 0，`verify_combat_math.gd` 僅效能門檻浮動，單獨重跑 87/87。詳見 PROGRESS_LOG LOG-022，暫定規則見 DEC-316。

### 2026-12-12 — SK-VFX-01：26 招正式戰鬥特效
- **目標**：把 26 招技能的程式繪製圓圈／直線換成已完成的正式像素特效，不改傷害、冷卻與範圍。
- **主要異動檔案**：新增 `assets/vfx/skills/`（39 張圖集）、`data/config/skill_vfx.json`、`data/config/skill_vfx_clips.json`、`scripts/skills/skill_vfx.gd`、`tools/import_skill_vfx.py`、`tools/verify_skill_vfx.gd`、`tools/capture_skill_vfx.gd`；修改 `scripts/skills/skill_executor.gd`、`skill_effect.gd`、`skill_summon.gd`、`scripts/wind_projectile.gd`、`scripts/player.gd`、`tools/run_all_checks.ps1`。
- **實作重點**：特效大小跟著技能範圍縮放；轟炸、隕石、神聖之光的爆炸格對齊傷害時間；缺圖時退回原本繪製。
- **驗證結果**：詳見 PROGRESS_LOG LOG-023，暫定規則見 DEC-317。

### 2026-12-12 — PR-17：地上掉落 30 秒清理與玩家自動戰鬥
- **內容**：每件掉落各自 30 秒到期（最後 5 秒閃爍，任務物品豁免）；自動戰鬥含自動喝水、錨點範圍索敵＋普攻＋QWER 技能、自動拾取與七品質／非裝備篩選、HUD 開關與設定面板，切換地圖／倒下自動關閉、手動操作優先。
- **新檔**：`scripts/combat/auto_battle_controller.gd`、`scripts/ui/auto_battle_panel.gd`、`tools/verify_loot_and_auto.gd`。
- **驗證結果**：詳見 PROGRESS_LOG LOG-024，暫定規則見 DEC-318。

---

### 2026-12-12 — WP-005：隱藏浮動武器，改用角色美術內建武器；「戰士」改名「劍士」
- **目標**：解決武器飄浮——不再疊浮動武器圖，直接用素材庫中已畫好武器的角色動畫。
- **主要異動檔案**：`data/config/weapon_hold_styles.json`、`scripts/equipment/weapon_hold_styles.gd`、`scripts/player.gd`、`scripts/pixel_art.gd`、`tools/import_armed_sets.py`、`tools/import_v2_jobs.py`、`assets/characters/v2/{mage,druid}/{male,female}/`（768 張重新匯入）、新增 `assets/characters/v2/warrior/{male,female}_sword/`；改名涉及 `login_screen.gd`、`item_db.gd`、`world_registry.gd`、`jobs_config.json`；測試 `verify_weapon_hold.gd`、`verify_fist_overlay.gd`、`verify_armed_sets.gd`、`verify_asset_integration.gd`、`verify_ux_and_six_jobs.gd`、`verify_jobs_four_tiers.gd`、`verify_login_flow.gd`。
- **實作重點**：`show_held_overlay=0` 預設隱藏；魔法師持魔導書、德魯伊持法杖全動作；劍士揮劍持劍、待機取揮劍首格、走路／跳躍暫用空手版；職業 ID 不變以保存檔相容。
- **驗證**：三支武器相關測試 145/145、38/38、96/96；全套 20 支腳本 Exit 0；詳見 PROGRESS_LOG LOG-027，規則見 DEC-322／DEC-323。
- **合併衝突處理**：與 GitHub 主線 df17082 對齊，保留自動戰鬥、地下城怪物與星環城；本次未重跑 Godot 整合測試。

### 2026-12-12 — TOOL-001：素材庫路徑統一
- **目標**：素材庫維持放在專案外並同步雲端，匯入腳本只從一處取得它的位置。
- **主要異動檔案**：新增 `tools/art_library.json`、`tools/art_paths.py`、`tools/art_paths.gd`、`tools/verify_art_paths.gd`；修改 `tools/` 下 9 支匯入腳本與 `run_all_checks.ps1`；文件 `CLAUDE.md`、`docs/ART_PIPELINE.md`。
- **實作重點**：環境變數 `NEWFOUND_ART_ROOT` 優先，其次設定檔；輸出寫回目前專案；來源不齊時先停止，不刪除或覆蓋素材。
- **驗證結果**：`verify_art_paths.gd` 50/50；全套 24 支功能測試 23 支 Exit 0，`verify_combat_math.gd` 僅效能門檻浮動（50.4 ms／上限 50 ms），單獨重跑 5 次皆 87/87。詳見 PROGRESS_LOG LOG-028，規則見 DEC-324。

### 2026-12-12 — WP-006：劍士、槍騎兵、機械師持武器動作接線
- **目標**：把素材庫已完成的持武器動作接進遊戲，解決劍士走動變空手、槍騎兵與機械師看不到武器。
- **主要異動檔案**：`assets/characters/v2/warrior/{male,female}_sword/`、新增 `assets/characters/v2/lancer/{male,female}_spear/` 與 `mechanist/{male,female}_gun/`；`data/config/weapon_hold_styles.json`、`tools/import_armed_sets.py`、`tools/capture_weapon_poses.gd`；測試 `verify_armed_sets.gd`、`verify_weapon_hold.gd`、`verify_fist_overlay.gd`。
- **實作重點**：遊戲程式不需修改，只加設定與素材；匯入腳本支援持武器死亡圖與自選待機影格；缺圖的動作以測試固定其代用來源。
- **驗證結果**：三支武器相關測試 262/262、147/147、38/38；全套 23 支功能測試全部 Exit 0。 詳見 PROGRESS_LOG LOG-029，規則見 DEC-325（共用規則已獲負責人核准）。

### 2026-12-12 — ART-WILD-01：18 張野外地圖的生成提示詞
- **目標**：讓負責人交給 Codex 產生六區野外地圖，供現有怪物使用。
- **主要異動檔案**：新增 `docs/ART_PROMPTS_WILD_MAPS.md`；更新 `docs/ART_PIPELINE.md`（A-045）。
- **實作重點**：沿用星環城的整張地面圖做法；統一尺寸、鏡頭、格網格式與自我檢查；先做一張樣板。
- **驗證結果**：場景 ID 與名稱和設定檔一致；尚未生圖。詳見 PROGRESS_LOG LOG-030，規則見 DEC-326。

### 2026-12-13 — SK-WAR-HIT-01／WP-008：劍士命中時機與橫掃動作
- **目標**：傷害與畫面同步，橫掃不再打到背後。
- **主要異動檔案**：`scripts/skills/skill_executor.gd`、`skill_effect.gd`、`skill_vfx.gd`、`scripts/player.gd`、`scripts/pixel_art.gd`；`data/config/skills_config.json`、`skill_vfx.json`、`weapon_hold_styles.json`；`tools/import_armed_sets.py`；新增 `assets/characters/v2/warrior/{male,female}_sword_sweep/` 與 `tools/verify_warrior_strikes.gd`。
- **驗證結果**：全套 29 支全部通過。先前 6 支失敗是電腦降速造成：5 支只是計時超標；verify_bots 是切換場景超過測試等待的 3.5 秒，沒等切完就往下檢查。正常速度下切場約 1.3 秒，改動前後相同。 詳見 PROGRESS_LOG LOG-038、LOG-039，規則見 DEC-333。

### 2026-12-13 — COMBAT-HIT-01：近戰普攻命中時機與受擊回饋
- **目標**：傷害、數字、閃白、火花與武器接觸同時出現。
- **主要異動檔案**：新增 `scripts/combat/{delayed_hit,hit_feedback,hit_feedback_tuning,hit_numbers,hit_spark}.gd`、`assets/vfx/hit/`、`data/config/hit_spark_clips.json`、`tools/verify_basic_attacks.gd`、`tools/import_hit_sparks.py`；修改 `scripts/player.gd`、`bot_adventurer.gd`、`slime.gd`、`slime_king.gd`、`enemies/`、`floating_text.gd`、`data/config/combat_config.json`。
- **驗證結果**：全套 30 支全部通過。 詳見 PROGRESS_LOG LOG-040，規則見 DEC-334。

### 2026-12-13 — SK-WAR-SPIN-01：劍士 Q、W 對調，旋風斬改為按住持續旋轉
- **目標**：按住 `W` 持續旋轉、放開停止，最長 10 秒，冷卻 3 秒。
- **主要異動檔案**：`scripts/skills/skill_executor.gd`、`skill_vfx.gd`、`scripts/player.gd`、`scripts/core/job_system.gd`、`scripts/combat/auto_battle_controller.gd`；`data/config/jobs_config.json`、`skills_config.json`、`skill_vfx.json`；新增 `tools/import_layered_vfx.py`、`tools/verify_warrior_whirlwind.gd`、`assets/characters/v2/warrior/{male,female}_sword_whirl/`。
- **驗證結果**：全套 31 支全部通過。 詳見 PROGRESS_LOG LOG-041，規則見 DEC-335。

### 2026-12-13 — SK-WAR-QUAKE-01：震地改為蓄力 1 秒砸地
- **目標**：蓄力 1 秒，拳頭碰地的那一格才出現地裂和傷害。
- **主要異動檔案**：`scripts/skills/skill_executor.gd`、`skill_vfx.gd`、`skill_effect.gd`、`scripts/player.gd`、`scripts/combat/auto_battle_controller.gd`；`data/config/skills_config.json`、`skill_vfx.json`、`skill_vfx_layered_clips.json`；新增 `assets/characters/v2/warrior/{male,female}_sword_slam/` 與試玩捷徑 `tools/play_warrior.cmd`。
- **驗證結果**：全套 31 支中 29 支通過；另外 2 支只有計時項目超標，master 在同一台電腦上也超標。 詳見 PROGRESS_LOG LOG-042，規則見 DEC-336。

### 2026-12-14 — WILD-004A～006A：幽影林地、蒼風草原、齒輪荒原
- **目標**：九張新野外地圖可以從村莊一路走到 BOSS 場地，再走回來。
- **主要異動檔案**：`scripts/world_registry.gd`、`scripts/enemies/wild_enemy.gd`、`wild_boss.gd`；`data/config/enemies_config.json`、`enemy_clips.json`；`tools/import_wild_monsters.py`、`verify_wild_maps.gd`、`verify_wild_monsters.gd`；新增 `assets/maps/{layouts,wild}/wild_{shadow,azure,gear}_*`，更新 `assets/enemies/wild/{rogue_robot,masked_assassin}.png`。
- **驗證結果**：全套 30 支跑過兩輪：第一輪 26 支通過，4 支只超過計時標準；第二輪另有 `verify_wild_maps.gd` 1 項誤判，已修正測試。同一台電腦跑舊版 master 也一樣慢，原因是電腦降速。黑衣人動畫加入後沒有再跑全套，依負責人指示改由負責人試玩。 詳見 PROGRESS_LOG LOG-043，規則見 DEC-337。

### 2026-12-14 — SK-NIN-HIT-01：忍者四招改為揮到才命中
- **目標**：`Q`、`E`、`R` 的傷害與動作接觸同步，分身追擊跟著每一段命中。
- **主要異動檔案**：`scripts/skills/skill_executor.gd`、`skill_effect.gd`、`scripts/player.gd`、`scripts/combat/hit_feedback.gd`、`hit_numbers.gd`；`data/config/skills_config.json`、`skill_vfx.json`；新增 `tools/verify_ninja_skills.gd`、`tools/play_ninja.{gd,cmd}`。
- **驗證結果**：只跑 `verify_ninja_skills.gd`，26 項通過；全套與畫面未驗證，由負責人試玩。詳見 PROGRESS_LOG LOG-044，規則見 DEC-338。

### 2026-12-14 — WILD-002B：不死的骷髏魔法師
- **目標**：BOSS 進駐不死法師聖壇，三招各自可辨識、可閃避，死亡或離場後不留任何東西。
- **主要異動檔案**：新增 `scripts/enemies/{skeleton_mage,skeleton_apprentice,enemy_beam}.gd`、`tools/verify_skeleton_mage.gd`、`tools/play_skeleton_mage.cmd`、兩張怪物圖；修改 `wild_boss.gd`、`wild_enemy.gd`、`enemy_projectile.gd`、`telegraph_overlay.gd`、`enemy_data.gd`、`wild_spawner.gd`、`data/config/enemies_config.json`、`enemy_clips.json`、`tools/import_wild_monsters.py`。
- **驗證結果**：只跑 `verify_skeleton_mage.gd`，20 項通過；全套與畫面未驗證，由負責人試玩。詳見 PROGRESS_LOG LOG-045，規則見 DEC-339。

### 2026-12-14 — WP-009：忍者手里劍投擲八方向專用動作（對應項目 36）
- **目標**：將負責人核准的男女 8 方向忍者手里劍投擲動作匯入並接上 `SK-NIN-03`（`E` 連鎖手里劍），維持第 4 格於 0.08 秒離手，其他招式與職業不動。
- **主要異動檔案**：新增 `assets/characters/v2/ninja/{male,female}_dagger_shuriken/`（96 張 110×99 PNG 與 `sprite_frames.tres`）、`tools/verify_ninja_shuriken_art.gd`、`tools/play_ninja_shuriken.cmd`；修改 `data/config/weapon_hold_styles.json`、`data/config/skills_config.json`、`scripts/skills/skill_executor.gd`、`scripts/player.gd`、`tools/run_all_checks.ps1`、`tools/verify_warrior_strikes.gd`。
- **驗證結果**：依審查修正後執行 `verify_ninja_shuriken_art.gd`（19/19）與 `verify_warrior_strikes.gd`（181/181）皆通過，Godot 專案載入無腳本錯誤；其餘舊測試與實機畫面未驗證，由負責人試玩。詳見 PROGRESS_LOG LOG-046，規則見 DEC-340。

### 2026-12-16 — SAFE-001：有怪物的地方不放 NPC
- **目標**：依負責人新規則，天空之城改為純城鎮（不出怪、無 BOSS）；地下城中央保留 NPC 並設 9 格安全區，怪物不生成、不進入、不追擊；天空史萊姆王搬到地下城深處。
- **主要異動檔案**：`data/config/world_config.json`、`scripts/core/game_config.gd`、`scripts/world.gd`、`scripts/world_registry.gd`、`scripts/main.gd`、`scripts/slime.gd`、`scripts/slime_king.gd`、`scripts/enemies/wild_enemy.gd`、`wild_boss.gd`、`scripts/bot_adventurer.gd`；新增 `tools/verify_safe_zones.gd`，並更新 5 支既有測試的場景假設。
- **驗證**：`verify_safe_zones.gd` 21/21；全套 37 支中 34 支全過，其餘 3 支在 master 上同樣失敗。詳見 PROGRESS_LOG LOG-051，規則見 DEC-345。

## SAFE-001-FIX｜2026-12-16｜PR #36 安全區回歸（REVIEW）

- 安全區驗證在初始化時分開指定兩種測試存檔，逾時記為失敗。地下城野外 BOSS 套用安全區過濾。基準測試同步檢查地下城雙王與天空之城無怪、無 BOSS。
- Windows Godot 4.7.2 headless，tools/run_all_checks.ps1 -Only verify_safe_zones：半徑 59 格案例修正前失敗，修正後 23/23。暫將計時器縮至 0.001 秒驗證 exit 1，已恢復 90 秒。正常及逾時各保留隔離目錄中 6 個模擬檔案。實際帳號存檔及備份 SHA-256 前後相同。
- tools/run_all_checks.ps1 首輪 34/38 通過，含 verify_save_v3 52/52、verify_login_flow 62/62、verify_wild_maps 1520/1520。用 -Only 重跑 4 支，bench_baseline 更新過時預期後通過。
- 對照 978a0fd 與修正後的遊戲程式，兩邊皆重現 verify_warrior_flame_sweep 起手跟隨、verify_basic_attacks 影分身跟打及 verify_warrior_whirlwind 橫掃參數失敗。首輪火焰橫掃失敗點為 170 ms 結算。未修改戰鬥邏輯，尚待另查，未進行圖形介面試玩。

### 2026-12-20｜WILD-ANIM-07｜七隻怪物動作
七組圖集更新，名牌避開浮空特效，保留戰鬥節奏與舊倒下動畫。五組回歸均通過，實機待機與走路各顯示 210／210 格。循環換腳與測試範圍見 LOG-059。

### 2026-12-20｜SK-WAR-SPIN-02｜劍士冷卻與旋風斬

Q、W、E、R 冷卻依序改為 1.5、1.5、3.5、6 秒。W 點按後持續旋轉 7 秒，手動再按可停。自動施放持續追敵，停轉收劍後才接其他技能。首圈 1.8 倍、後續 0.7 倍。詳見 DEC-354 與 LOG-060。

### 2026-12-20｜PLAY-WAR-F6-07｜劍士試玩七怪
按 F6 分散召喚七種新版怪物各一隻，重召保留原生怪。Godot 回歸與旋風斬視窗截圖通過，見 LOG-061。

### 2026-12-20｜WP-013｜劍士動作修正版接入
逐格審查 `劍士動作修正版` 並於旁建立 `劍士動作修正版_v2` 修復女劍士 3 處異常（北向普攻第 3 段轉為正面、南向 Q 橫掃第 5 姿勢反手與殘留鞘口、東西向 Q 橫掃劍尖裁切與捲繞島），未覆寫原檔。透過 `tools/import_warrior_actions_v2.py` 匯入 4 組男女動作與 1:1 像素密度特效（`7.53 MB`），接線劍士粉紅三段連斬、Q 33 幀藍白橫掃、W 12 向金色旋風斬與 12 幀正反交替受擊斜斬，戰鬥數值、冷卻、命中時機與存檔格式不變。11 組自動化驗證與 Forward+ 12 張實機截圖全數通過，見 DEC-355、LOG-062。

### 2026-12-20｜WP-014｜劍士三組動作放慢、W 雙層特效與順時針旋轉
依實機試玩回饋調整新接入的三組劍士動作並同步判定節奏：Q 拔劍橫掃放慢至 `0.80 s`（`130/130/100/160/150/130 ms`，`0.36 s` 命中）使拔刀起手清晰可見；W 旋風斬放慢至 `0.48 s`/圈（蓄勢 `0.18 s`、收劍 `0.22 s`），角色 12 向動作、雙層特效與傷害掃描全數改為順時針，並同時保留 `216 px` 順時針外圈旋風（`spin_back`/`spin_front`，`flip_x: true`）與 2 倍解析度增亮放大（`scale: 0.65`）的金色內圈刀光（劍士特效總記憶體 `8.45 MB < 12 MB`）；劍士普攻間隔調為 `0.42 s`、命中 `0.15 s`、三段時長 `0.48/0.44/0.82 s`。E 躍擊與 R 震地維持原速。11 組自動化測試全數 0 failures 並以 Forward+ 實機截圖確認，見 DEC-356、LOG-063。

### 2026-12-20｜WP-015｜Q 拔刀橫掃 33 幀連續補間重做與 W 外圈火焰貼刃收束
依第二輪實機試玩回饋重做 Q 拔刀橫掃動作並收束 W 外圈火焰範圍：
- 於 `劍士動作修正版_v2`（原檔不動）為男女四向 `Q_拔劍橫掃_33幀` 補齊 6 組中間影格（含下蹲蓄勢、半拔刀出鞘、出鞘蓄勢、揮擊中段、雙手收勢與站定緩衝），共 12 組獨立動作搭配腳底對齊（`y=510`）微幅重心與衝刺漸變，消除 33 幀內靜止重複格，並清除女劍士東向原稿左側邊緣殘留劍尖。
- 更新 `tools/import_warrior_actions_v2.py` 匯入全部 33 幀（男女各 132 張 `110×99` PNG）與 `SK-WAR-02`（`body_clip_hit_frame = 12`、`body_clip_hit_hold_sec = 0.0`），讓角色身體與 33 幀藍白特效在 `0..800 ms` 全程 1:1 鎖步推進（`360 ms` 命中不卡停）。
- 將 `SK-WAR-01` 外圈火焰（`spin_back`、`spin_front`）加上 `scale: 0.48`，使火焰核心緊貼 36 px 刀鋒尖端與內圈金色刀光融合。11 組自動化回歸與 Forward+ 13 張實機截圖皆通過，見 DEC-357、LOG-064。
### 2026-12-21｜NIN-V78｜忍者 v78 技能與分身
普攻三連斬、Q 雙重打擊、W 分身斬、E 影刃突襲、R 閃現打擊依 v78 定案接入，含分身追擊、暴擊繼承、吸血上限、E 撞牆與刀痕、R 擊殺轉移。忍者測試與全套回歸通過，男女實機逐格截圖在 tools/evidence/ninja_v78。待試玩與美術校稿，見 DEC-358、LOG-065。

### 2026-12-21｜WP-NIN-01
男劍士四向三段普攻與忍者四技冷卻減半。Godot 4.7.2 七組測試共 1,067 項通過，待實機美術與手感確認。見 DEC-359、LOG-066。

### 2026-12-22｜TOOL-004｜AI 規則與素材庫路徑更新
素材庫路徑改為 `D:/dev/遊戲素材`，匯入工具恢復可找到素材；AI 必讀範圍縮小，證據改存 repo 外。未改遊戲程式。見 DEC-360、LOG-067。

### 2026-12-20｜MOTION-2｜槍騎兵動作時間軸
槍騎兵四招接上動作時間軸並換上 72 張新動作格：突刺提膝前衝、霸王槍兩段蓄力、龍捲風召風飄浮、槍連擊兩種刺姿輪替。命中時間、冷卻與自動戰鬥距離不變。詳見 DEC-361 與 LOG-068。
審查修正：突刺的貫穿線從施放位置算起，射程不因前衝變長；三招不再額外鎖走路（霸王槍只鎖集氣 1 秒，與原本相同）。

### 2026-12-22｜CLEAN-002｜證據截圖搬出 repo
`tools/evidence/` 的 234 個檔搬到 `D:/dev/NewfoundExile/evidence/` 並加入 `.gitignore`，截圖腳本改寫到 repo 外。遊戲程式、素材與存檔格式未改。見 DEC-362、LOG-069。

### 2026-12-22｜CLEAN-001｜精簡第一批：舊美術、死函式與退役工具
刪除 934 個沒有引用的檔（約 3.0 MB）、8 個死函式與 6 支退役工具；機器人用的舊職業圖與初心者舊圖保留。玩法、數值與存檔格式未改。見 DEC-363、LOG-070。

### 2026-12-14 — ENH-001～003：強化石掉落、強化交易與 `O` 鍛造介面
- **目標**：打怪掉強化石，按 `O` 用強化石與金幣強化裝備。
- **主要異動檔案**：新增 `scripts/equipment/enhancement.gd`、`scripts/ui/forge_panel.gd`、`tools/verify_enhancement.gd`、`tools/capture_forge_panel.gd`；修改 `scripts/item_db.gd`、`scripts/player.gd`、`scripts/hud.gd`、`scripts/slime.gd`、`scripts/slime_king.gd`、`scripts/enemies/wild_enemy.gd`、`scripts/enemies/wild_boss.gd`、`scripts/equipment/equipment_instance.gd`、`data/config/equipment_config.json`、`tools/verify_input_bindings.gd`、`tools/run_all_checks.ps1`。
- **實作重點**：掉率與費用全讀設定檔；交易先檢查後一次提交，重送與連點只算一次；倍率分段閉式計算（極大等級安全）；面板顯示目前／下一級屬性、需求與持有量、不足原因。
- **驗證**：`verify_enhancement.gd` 62/62；詳見 PROGRESS_LOG LOG-071，規則見 DEC-364。
- **2026-12-22 收尾**：合入最新 master；三條強化規則經負責人核准；新增 `tools/verify_forge_mid_cast.gd`（施放中按 `O` 強化，353/353）與試玩 `tools/play_forge.cmd`；截圖改存 repo 外。

## 2026-12-22｜SKY-DUAL-03｜天空之城雙城地圖（待確認）

- 沿用第一城存檔識別，建置四座練功浮島與第二城四座大型 Boss 扇區。廣場各 208 格可走，四區各 416／624 格。兩城合計 8 座斜橋，兩端各保留 8 × 6 格淨空。同步調整小地圖、碰撞、安全判定、投射物及機器人路徑。
- 日間及夕照背景搭配懸空花園、地標、瀑布與地紋。實機截圖在 `D:/dev/NewfoundExile/evidence/sky_dual_03/20261222_155231/`。透過 `$env:SKY_DUAL_CAPTURE="1"` 及 `./tools/run_all_checks.ps1 -Only verify_sky_dual` 重現。
- Godot 4.7.2 隔離存檔測試 12 組通過 11 組。雙城含截圖 8490/8490、無畫面 8486/8486。另通過 bots、base_regression、safe_zones、camera_portal_scale、asset_integration、ux_and_six_jobs、save_v3、wild_monsters、enhancement、skill_motion。
- verify_combat_math 86/87，唯一失敗為一萬次 resolve_hit 的中位時間 176.086 ms，單跑 106.018 ms，再測 164.797 ms，門檻 50 ms。未修改公式或門檻，未跑全套。
- 待負責人目視及試玩確認。僅由驗證場景切入第二城，風晶、復活標記目前只保留位置。未啟用雙城怪物、Boss、解鎖、跨城傳送及重登規則。

## 2026-12-22｜SKY-DUAL-04｜第一城練功與帳號解鎖

- 接續已核准的 PR #55 地圖。第一城四島各 6 隻一般怪、1 隻精英。以出生區限制追擊與補怪。一般怪脫戰回原位補滿，精英每秒回復 5%。實際平衡待試玩。
- 帳號層依四區記錄討伐並立即保存。沿用角色召喚物歸屬，不接受 AI 冒險者代打。中央風晶列出缺區、永久解鎖狀態及 Lv.60 需求。保留登入前舊模式的練功功能，只有帳號角色可記錄進度。
- Godot 4.7.2 透過 `./tools/run_all_checks.ps1 -Only` 分批通過 10 組。verify_sky_training 含截圖 160/160、無畫面 157/157，verify_sky_dual 8490/8490、無畫面 8486/8486，verify_save_v3 67/67。另通過 verify_safe_zones、verify_bots、verify_base_regression、verify_camera_portal_scale、verify_wild_monsters、verify_ux_and_six_jobs、verify_asset_integration。
- 初測修正型別、舊純城鎮斷言、測試載入時機及退橋後物理更新順序。實測隔離帳號換角、重建主場景從磁碟重讀、重複討伐、舊資料與獨立帳號，未手動重啟客戶端或跑全套。上階段戰鬥公式效能未重測。
- 設 `$env:SKY_DUAL_CAPTURE="1"` 再執行 `./tools/run_all_checks.ps1 -Only verify_sky_training`。截圖在 `D:/dev/NewfoundExile/evidence/sky_training_04/20261222_160545/`。未啟用跨城傳送、復活與重登新規則或第二城 Boss。

## 2026-12-23｜SKY-GARDEN-01｜天空之城皇家花園整合（待確認）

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

## 2026-12-23｜SKY-GARDEN-01｜負責人確認完成（LOG-076）

- 負責人試玩後同意合併，PR #58 已合併進 `master`（973abbe8），任務狀態改為 `DONE`。PR #55、#56、#57 的內容一併合併，`SKY-DUAL-04` 維持 `REVIEW`。
- 試玩視窗正常結束，沒有錯誤訊息。紀錄中沒有切換到第二城的訊息，第二城以自動測試與截圖為依據。
- 本次只改文件，未重跑測試。規格驗收清單中未勾選的項目維持原狀。

## LOG-077｜2026-12-23｜SKY-GARDEN-02｜雙城皇家花園第二輪修整規格（DEC-368、A-047）

依兩張定案圖、兩城全景及右椅近景整理五階段修整順序。先修平台與天馬，再調整花壇、噴泉和服務區，接著補光影、外緣與動態，最後比對同視角畫面及驗證動線。列明可沿用圖檔、隔離測試與交付證據。第一輪整合維持完成。本輪只更新文件，後續實作為 READY，未更動遊戲或素材，未執行遊戲回歸。

## 2026-12-23｜SKY-GARDEN-02｜雙城皇家花園第二輪美術修整（LOG-078、DEC-369）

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

## 2026-12-23｜SK-CD-HALF-02｜四職技能冷卻減半（LOG-079、DEC-370）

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

## 2026-12-24｜SK-CD-HALF-02｜審查後修正（LOG-079 補記、DEC-370）

- 蔓藤地獄對 BOSS 每次施放只束縛 3 秒（新設定 `boss_root_sec`），從施放起算，跳傷不延長。沿用 `bosses` 群組判定，精英與一般怪維持 10 秒。施放訊息在打到 BOSS 時加註「（BOSS 3 秒）」。
- 召喚物離場訊息改成與 HUD 同一規則（10 秒、1.25 秒，不再是 10.0 秒），取代 LOG-079 原寫的一位小數。
- 測試與工具：`verify_skill_cooldowns` 原本永遠通過的劍士、忍者檢查改為核對實際設定，並新增真實 BOSS 的束縛測試。`verify_engine_skills` 註解改新冷卻值。`bench_skill_balance` 寫檔失敗會回傳 1，零傷害場次不再產生 -1 秒樣本（只檢查語法，未重跑基準）。
- 更正 LOG-079：單片蔓藤 140 是推算值，不是實測。
- 測試（`run_all_checks.ps1 -Only`，Windows、Godot 4.7.2、存檔隔離）：`verify_skill_cooldowns` 60/60、`verify_engine_skills` 213/213。真實狂暴巨熊兩次施放各束縛 3 秒，之後恢復移動、可放必殺，兩片重疊時中間至少有 2.8 秒可行動。`verify_skill_cooldowns` 第一次有 4 項失敗，原因是測試沒有取得 BOSS 位置，修正測試後通過，遊戲程式未改。
- 未驗證：依負責人指示未跑全套與平衡基準。故意改錯設定的反向測試延到合併後。人工試玩未做。存檔格式未改。
- 證據：`D:/dev/NewfoundExile/evidence/skill_cooldown_half/20261224_review_fixes/`。

## 2026-12-24｜SHIELD-001｜所有角色基礎護盾（LOG-080、DEC-371）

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

## 2026-12-24｜SHIELD-001、SK-CD-HALF-02｜合併後整套測試與護盾驗收（LOG-081）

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

## 2026-12-24｜AI 冒險者受擊無敵與失敗測試修正（LOG-082、DEC-371～DEC-373）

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

## 2026-12-24｜PIXEL-SHARP-02、HD-CHAR-01｜畫質改善與男劍士高清試看

- 介面文字改平滑取樣，角色與怪物改用像素均勻的材質（DEC-385、LOG-097）。
- 持劍男劍士 684 張動作改用 220×198，可由 `data/config/hd_art.json` 關閉（DEC-386、A-HDCHAR-01、LOG-098）。待負責人實機確認。

## 2026-12-25｜HD-CHAR-01、HD-MON-01、HD-MAP-01｜角色、怪物高清圖與赤岩峽谷 I 試看

- 職業持武器動作、技能動作與野外怪物改用 2 倍圖，赤岩峽谷 I 改用高清地圖。三者可在 `data/config/hd_art.json` 分別關閉（DEC-386、DEC-387、LOG-099）。德魯伊等 PR #68 合併後處理。

## 2026-12-25｜HD-CHAR-01｜男德魯伊與各職業空手動作的高清圖

- 男德魯伊與五個職業的空手動作改用 2 倍圖，修正德魯伊副手物品量錯手的位置（DEC-386、LOG-108）。女德魯伊等新造型定案。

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

## 2026-12-25｜SHIELD-001｜護盾與受擊無敵的平衡模擬（LOG-100、DEC-388）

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

## 2026-12-25｜SHIELD-001｜護盾由 5 層改為 3 層（LOG-102、DEC-388）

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

## 2026-12-25｜HD-ART-01｜其餘圖片全部改用高清圖

- 全部地圖、村莊、主城、地磚、物件、NPC、召喚物、史萊姆、技能特效與女德魯伊改用高清圖，可在 `data/config/hd_art.json` 分別關閉（DEC-392、A-HDART-01、LOG-114）。

## 2026-12-26｜STAT-004｜角色能力值隨等級成長

- 各職業每升一級自動增加 HP、攻擊、防禦、命中與迴避，自由點數照舊。能力值表顯示「等級 +N」。數值在 `jobs_config.json` 的 `level_growth`（DEC-398、LOG-116）。
- 648 場模擬：Lv.60 與 Lv.100 單人戰倒下由 72 場中的 25 場降為 15 場。隊伍低等級打 BOSS 的時間幾乎不變。怪物數值未改。
- 全套 60 支測試通過。存檔格式未改。待負責人試玩。
- 試玩通過。追加 846 場模擬，每級 5 點配點維持不變；攻擊點數偏強、防禦點數偏弱是原有問題，尚未處理（LOG-117）。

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

- 素材前處理（素材庫 `角色/職業角色/劍士/走路/處理完成_2026-12-25/`，保留原檔未動）：從南／東／北三支 24 fps 步行影片各擷取一個完整兩步循環（各取 24 格），去除白底與邊緣殘留；北向影片原本的全紅外披風依 2K 原圖校色為白底金紋外披風（保留金邊、紅裡襯下擺與紅劍）；西向依指示由東向水平鏡像產生；同步產出四向待機圖與預覽 GIF。
- 遊戲整合：新增 `tools/import_warrior_royal_walk.py` 將 4 方向 24 格走路與 4 方向待機打包為 `assets/characters/v2/warrior/male_sword_motions/{walk.png,idle.png,sprite_frames.tres}`（140×139 格、統一身高 72 px、腳底對齊 y=108、頭部中心水平對齊、完整步態 0.6 秒）。`weapon_hold_styles.json` 新增 `motion_frames`，`pixel_art.gd` 載入持武器集時於複本覆蓋走路／待機（保留原 `male_sword` 6 格基底與 `resource_path`），`player.gd` 與 `bot_adventurer.gd` 同步傳入；女劍士與劍士攻擊／技能動作維持不變（待後續調整）。
- 測試（Windows 11、Godot 4.7.2、隔離存檔）：重錄 `tools/baselines/motion1_grip.json`（僅 `warrior_male_held_*` 55 筆副手微調，其餘 5 職業與女劍士 0 改動）。執行 `run_all_checks.ps1` 驗證 `verify_armed_sets`（354/354）、`verify_weapon_hold`（148/148）、`verify_motion_grip`（2496/2496）、`verify_movement_smoothness`（19/19）、`verify_asset_integration`（337/337）、`verify_warrior_actions_v2`（26/26）、`verify_warrior_strikes`（181/181）、`verify_warrior_whirlwind`（207/207）、`verify_art_paths`（125/125）、`verify_bots`（83/83）、`verify_pixel_sharp`（42/42），全數 PASS。
- 實機截圖：以 Vulkan Forward+ 執行 `tools/capture_warrior_royal_walk.gd` 拍攝鐵誓營地四向待機／走路實機畫面（證據存於 `D:/dev/NewfoundExile/evidence/warrior_royal_walk/20261225_105421/`），目視確認比例、接地、護盾置中、披風色調與去背均正常。狀態 REVIEW，待負責人實機確認後進行後續攻擊／技能調整。

### LOG-118｜2026-12-25｜WAR-ATK-01｜男劍士普攻三段連斬改用新版皇室劍士紅金烈焰斬（DEC-394、A-267）

- 素材前處理（素材庫 `角色/職業角色/劍士/動作/皇室劍士普攻_2026-12-25/`，原檔 `Gemini_Generated_Gif_74ad83b0d7bb61f9.gif` 保留未動）：拆解 30 格東向揮劍 GIF，以灰白底外圍 flood-fill＋暖色火焰半透明光暈反混合＋孤立抖動點清除完成去背（白披風零破洞、背景零微塵），依動作切分為三段連斬：`combo1`（11 格，index 5 橫劈爆發）、`combo2`（10 格，index 2 反手上挑星芒）、`combo3`（7 格，index 2 雙環 360° 迴旋斬），命中格 `[5, 2, 2]` 與既有 `MALE_COMBO_CONTACT` 完全一致；西向由東向水平鏡像產生；同步產出東／西向預覽 GIF 與分鏡圖。
- 遊戲整合：擴充 `tools/import_warrior_royal_walk.py`，以 240×139 寬幅格（統一身高 72 px、腳底 y=108、零裁邊）將三段連斬打包至 `assets/characters/v2/warrior/male_sword_motions/combo.png`（1680×1112，56 格）並寫入 `sprite_frames.tres` 覆蓋 `combo1..3_{e,w,n,s}`（依負責人決定，南／北向暫時沿用東向維持皇室劍士造型一致，待補齊南／北素材後替換）。`scripts/player.gd` 將男劍士第 3 段時長調為 `0.56` 秒以匹配 7 格俐落收招（女劍士維持 `0.82` 秒）；更新 `tools/verify_warrior_actions_v2.gd` 預期格數為 `[11, 10, 7]`。
- 測試與實機（Windows、Godot 4.7.2、`run_all_checks.ps1` 隔離存檔）：7 支測試全數 PASS（`verify_warrior_actions_v2` 26/26、`verify_basic_attacks` 209/209、`verify_armed_sets` 354/354、`verify_weapon_hold` 148/148、`verify_motion_grip` 2496/2496、`verify_asset_integration` 337/337、`verify_art_paths` 125/125）。Vulkan Forward+ 實機三段連斬截圖（`D:/dev/NewfoundExile/evidence/warrior_royal_walk/20261225_112837/實機三段連斬總覽.png`）目視確認火焰透明發光、比例與接地均正常，並已啟動試玩視窗供負責人體驗。狀態 REVIEW。

### LOG-119｜2026-12-25｜WAR-ATK-01｜劍士三段連斬結束後加入 1.6 秒中斷停頓（DEC-395）

- 依負責人試玩回饋，於 `data/config/combat_config.json` 新增 `basic_attack.warrior_combo_finish_cd_sec: 1.6`，並透過 `scripts/combat/delayed_hit.gd` 與 `scripts/player.gd` 套用至劍士三段連斬：第 1、2 段維持原攻速節奏（0.42 秒），第 3 段揮出後進入 1.6 秒普攻冷卻，在收招回到待機後形成約 1 秒的明確中斷停頓感再開始下一輪第 1 段（停頓期間仍可自由移動、跳躍或施放技能）。
- 順手修正 `scripts/pixel_art.gd` 複本 `SpriteFrames` 的虛擬 `resource_path` 加上快取序號，消除玩家與 AI 冒險者共用時 Godot 的重複路徑錯誤訊息。
- 測試（Windows、Godot 4.7.2、`tools/run_all_checks.ps1` 隔離存檔）：`verify_core_config`（67/67）、`verify_warrior_actions_v2`（27/27，含新增三段後中斷停頓驗證）、`verify_basic_attacks`（209/209）全數 PASS。狀態 REVIEW，待負責人實機確認三段節奏手感。

### LOG-120｜2026-12-25｜WAR-WALK-01、WAR-ATK-01｜三段連斬頓點調為 0.88 秒與 12 格備戰呼吸待機（DEC-396）

- **三段頓點手感微調**：依負責人回饋 `1.60 s` 停頓過久易有中斷感，將 `data/config/combat_config.json` 的 `basic_attack.warrior_combo_finish_cd_sec` 調整為 `0.88` 秒（第 3 段 0.56 秒收招後僅頓約 0.32 秒半拍再接下一輪第 1 斬，兼具三段節奏頓點與流暢連擊感）。
- **四方向 12 格備戰呼吸待機動畫**：將男劍士待機由單張靜態圖升級為 4 方向 × 12 格循環（10 fps / 1.2 秒循環，素材庫輸出至 `角色/職業角色/劍士/走路/處理完成_2026-12-25/待機動畫/` 與 `預覽/四向備戰待機總覽.gif`）。東／西向改採與三段連斬起手一致的戰鬥微蹲待命姿以達成待機接普攻無縫銜接；四方向皆鎖定鞋底不滑動，加入膝蓋微蹲起伏、身體前傾蓄勢、持劍微晃＋紅光呼吸微閃及披風微風波浪；以 `tools/import_warrior_royal_walk.py` 打包至 `assets/characters/v2/warrior/male_sword_motions/idle.png`（1680×556）。
- **測試與回歸（Windows、Godot 4.7.2、`run_all_checks.ps1` 隔離存檔）**：重錄 `tools/baselines/motion1_grip.json`（僅微調 `warrior_male_held_*` 5 筆待機副手點，其餘 5 職業與女劍士 0 改動）。7 支檢查全數 PASS：`verify_core_config`（67/67）、`verify_warrior_actions_v2`（27/27）、`verify_basic_attacks`（209/209，零引擎錯誤）、`verify_armed_sets`（354/354）、`verify_motion_grip`（2496/2496）、`verify_asset_integration`（337/337）、`verify_art_paths`（125/125）。狀態 REVIEW，待負責人實機確認。

### LOG-121｜2026-12-25｜WAR-ATK-01｜男劍士第三段收招殘心定格與移動打斷（DEC-397）

- 依負責人試玩意見，修正第 3 段動畫（0.56 秒）結束後到 0.88 秒頓點間會短暫閃回待機的問題：於 `scripts/player.gd` 將男劍士第 3 段動畫長度直接對齊 `_action_cd`（`0.88 s`），並在 `tools/import_warrior_royal_walk.py` 將 `combo3` 最後一格（收劍殘心姿勢）duration 權重設為 `16.0`（前 6 格維持高速 360° 烈焰迴旋，尾格自然定格約 0.36 秒至下一輪第 1 刀無縫銜接，0 幀閃回待機）。
- 同步於 `scripts/player.gd` 允許普攻連斬命中後的收勢定格期間一移動即打斷切回走路（零滑步），並清理 `combo3/05.png` 披風旁殘留白洞重包 `combo.png`。
- 測試（Windows、Godot 4.7.2、`tools/run_all_checks.ps1` 隔離存檔）：`verify_warrior_actions_v2`（27/27）、`verify_basic_attacks`（209/209）全數 PASS，零引擎錯誤。狀態 REVIEW。

### LOG-122｜2026-12-25｜WAR-ATK-01｜劍士第三段重斬放慢蓄力與 1.6 倍重擊傷害（DEC-399）

- 依負責人試玩回饋調整第三段連斬的份量感與傷害：
  - 於 `data/config/combat_config.json` 新增 `warrior_combo3_hit_sec: 0.24`（原本 `0.15 s`，放慢第三段旋身起手蓄力，消除接第三下突然太快的突兀感）、`warrior_combo_damage_mults: [1.0, 1.0, 1.6]`（第 3 刀造成 1.6 倍重斬傷害），並將 `warrior_combo_finish_cd_sec` 調為 `1.05` 秒。
  - `tools/import_warrior_royal_walk.py` 將 `combo3` 7 格時間權重調為 `[5, 5, 7, 6, 5, 5, 12]`，強化命中爆發格重擊頓感與雙環烈焰展開厚度，收尾穩穩定格約 0.28 秒再順接下一輪第 1 刀。
  - `scripts/player.gd` 套用第 3 刀 `1.6×` 傷害倍率、`1.25×` 擊退，並於命中敵人瞬間觸發微幅鏡頭震動（`shake_camera(3.2, 0.14, 24.0)`）。
- 測試（Windows、Godot 4.7.2、`tools/run_all_checks.ps1` 隔離存檔）：`verify_core_config`（67/67）、`verify_basic_attacks`（209/209）、`verify_warrior_actions_v2`（28/28，實測非暴擊傷害 `36 → 36 → 57`，倍率 `1.58×`）全數 PASS。
- 後續：已提供南向（`S_南`）與北向（`N_北`）三段紅金烈焰斬影片生成 Prompt 供負責人產出四方向正式揮劍素材。狀態 REVIEW。

### LOG-123｜2026-12-26｜WAR-WALK-01、WAR-ATK-01｜合入主線 2× 原生高清、皇室立繪與女劍士／AI 修正（DEC-400、A-268）

- **主線合併與編號順延**：合入 `origin/master`（`b599e92e`，含 3 層晶石護盾、`HD-CHAR-01`／`HD-ART-01`、`PIXEL-SHARP-02`），解完 11 檔衝突並將本分支舊編號順延至 `DEC-393..397, 399`、`LOG-117..122`（其中 `LOG-117` 後因與 PR #75 撞號，再改為 `LOG-124`）、`A-266..267`（避開主線與 PR #70／#72／#75）。
- **原生 2× 高清與皇室立繪**：`tools/import_warrior_royal_walk.py` 支援 `--hd-out` 由母圖產出 2× 圖集並打包至 `assets/characters/v2_hd/warrior/male_sword_motions/sprite_frames.res`（200 張）；`scripts/pixel_art.gd` 讓 `motion_frames` 走高清載入路徑；`tools/verify_hd_character.gd` 更新 `SETS=63` 並納檢 `motion_frames`；同步匯入去雜點之新版男劍士立繪至 `assets/characters/v2/portraits/warrior/male.png`。
- **一致性修正**：`scripts/player.gd` 對齊女劍士第 3 段收招時長消除閃回待機；`scripts/bot_adventurer.gd` 讓男劍士 AI 同伴普攻改用 `combo1_<dir4>` 不再變回舊藍背心；納入 `tools/capture_warrior_royal_walk.gd.uid` 並重錄 `motion1_grip.json`（僅 `warrior_male_held` 55 筆變更）。
- **測試與實機**：16 支測試全數 PASS（合計 6,037 項、0 失敗，含 `verify_hd_character` 1514/1514、`verify_warrior_actions_v2` 31/31、`verify_basic_attacks` 209/209、`verify_base_shield` 145/145），無頭 `--quit` Exit 0；Vulkan Forward+ 實機截圖存於 `D:/dev/NewfoundExile/evidence/warrior_royal_walk/20261226_234205/` 目視確認通過。狀態 REVIEW。
- **2026-12-28 補記**：合入 `origin/master`（`3cc24fd8`，含 PR #70 潛能重鑄與分解、PR #75 等級成長），解決 5 份文件衝突，兩邊內容都保留。走路紀錄由 `LOG-117` 改為 `LOG-124`。
- 補記測試（Linux 雲端容器、Godot 4.7.2、存檔隔離、最多 3 支同時執行）：合併後跑全套 61 支，60 支通過。`verify_warrior_flame_sweep` 2 項失敗，與 LOG-094 記錄的主線情況相同。未驗證：Windows、人工試玩、外部日誌鏡像同步。


## 2026-12-28｜STAT-005｜每點防禦由 +1 改為 +5

- 原本全點防禦和不配點差不多。改為每點 +5 後，Lv.60 與 Lv.100 單人戰全防禦的未獲勝場數由 72 場中的 29 場降為 21 場，和其他單一配法接近（DEC-401、LOG-125）。
- 只影響自由點數，存檔格式未改。待負責人試玩。

## LOG-126｜2026-12-28｜TOOL-005｜代理工作規則（REVIEW）

依任務區分唯讀、指定修改與自主開發。改按相依查閱文件，移除舊啟動指令與代理身分綁定，補上動畫連續動作驗收及鏡像工具例外。見 DEC-402。
文件驗收以 PowerShell 核對章節、引用、三種任務的行動邊界與鏡像內容，並執行 git diff --cached --check。未改遊戲或存檔，未跑 Godot 測試。實際任務成效待觀察。

TOOL-005／LOG-126 追加（2026-12-28，PR #77）。§1 定義長時間開發的里程碑、停點與交接，§2 加入隔離試玩、修正及回歸，§7 分配多代理責任並保留全機串行測試，§6 明確沿用現有 PR。文件驗收核對章節、行動邊界、鏡像及 Git 差異。未執行遊戲或多代理長跑。

TOOL-005／LOG-126（2026-12-28，PR #77）。AGENTS.md 按 L0 至 L3 分級，依目標整合相關 ID、沿用 PR。交付時統一記錄，只有實際衝突才暫停相關工作。README.md 同步修正。已核對分級、引用、權限及 Git 差異，未跑遊戲。

## LOG-127｜2026-12-28｜WAR-ATK-01｜男劍士四方向三段普攻統一重畫（DEC-403、A-269）

- 男劍士四個方向的三段普攻改用同一套畫風，各 16／16／18 格。南、北向不再借用東向圖，東向重畫，西向鏡像東向。命中時間與傷害不變。
- 修正高清角色圖重新載入後，畫面上的角色會縮成一半的錯誤。
- 測試與已知限制見 `docs/PROGRESS_LOG.md` 的 LOG-127。待負責人試玩。

## LOG-128｜2026-12-28｜WAR-ATK-01｜男劍士三刀重新設計、連段順暢度與新站姿（DEC-404、A-270）

- 三刀改為右到左、左到右、右到左大範圍橫掃（以角色自己的左右為準），第三刀收在攻擊姿勢，不再有多餘揮劍。命中時間與傷害不變。
- 修正追擊被擊退的怪物時，收勢被切成走路動畫造成的卡頓。停止攻擊才收劍。
- 四個方向的站姿改用與攻擊相同的畫風。走路圖尚未更換。

## LOG-143｜2026-12-29｜WAR-ATK-01｜男劍士四方向三刀統一、走路跳躍死亡重畫、第三刀後 0.3 秒接第一刀（DEC-421、A-271）

- 四個方向的三刀改為同一套動作，第三刀停在劍舉於角色左上方的姿勢，打中後約 0.3 秒接下一輪第一刀。傷害倍率不變，每秒傷害約多 35%。
- 走路、跳躍、死亡改用與攻擊相同的造型，四個方向都更換。
- 空手時的站、走、跳仍是舊造型，死亡已更換。

## LOG-129｜2026-12-28｜WILD-ANIM-09、A-265｜接入素材庫現成的圖（REVIEW）

- 受污染的小熊與梅花鹿有了待機、走路、攻擊、受擊動作與高清圖，戰鬥數值不變。
- 潛能重鑄石改用正式圖示。
- 兩隻另以 generate2dsprite 新增 6 格死亡動作與特效，其餘使用素材庫既有的圖。待負責人試玩。

## 2026-12-28｜DUN-001～004｜輿圖隨機副本（待試玩）

- **掉落**：怪物、BOSS 與史萊姆會掉「輿圖」，基本 2%，受物品掉落率加成。自動拾取的「輿圖」篩選可用。
- **開啟**：星環城中央傳送門按 F，確認後消耗 1 張。副本生成且載入成功才扣，生成失敗或連點都不會多扣。
- **地圖**：依種子生成 7～9 個房間與走道，七種外觀。同種子可重現。BOSS 房只連最近的房間，其他怪物不會被擋在 BOSS 後面。
- **等級**：怪物與 BOSS 固定為開啟時的玩家等級，途中升級不變。
- **離開**：打倒 BOSS 後從 BOSS 房離開。中途離開要按兩次。倒下會回星環城並關閉副本。
- 測試工具（F10，只在除錯版）加了「取得 5 張輿圖」，方便試玩。
- 測試結果見 LOG-130，暫定規則見 DEC-406。
- 劍士 Q「橫掃」先停用，等劍士技能改版。見 LOG-131、DEC-407。

## 2026-12-28｜AFX-005｜刪除沒有作用的潛能（REVIEW）

- 刪除火、冰、電、毒抗性，潛能剩 17 種。舊裝備上的抗性讀檔時換成另一種隨機潛能，條數不變。
- 能力值表拿掉抗性列。見 LOG-132、DEC-408。

## 2026-12-28｜SFX-001｜第一批音效（待試聽）

- 打擊、受擊、護盾擋下、走路、怪物與 BOSS 死亡、玩家倒下、升級都有聲音。
- 腳步跟著走路動畫落地，石地與草地不同聲。
- 系統選單新增音效音量，會存檔。音效為 CC0；人聲為 CC BY-SA 3.0，發布時須註明出處。
- 依試聽回饋改為砍擊聲，人物死亡改為人類叫聲。
- 見 LOG-134、DEC-410。

## 2026-12-28｜PROG-001、BOSS-RWD-001｜放慢升級、提高 BOSS 報酬（待試玩）

- 經驗曲線改為約 20 小時到 Lv.100，原本純戰鬥不到半小時。算式集中在 `scripts/core/exp_curve.gd`，AI 冒險者共用。
- BOSS 經驗改為同等級 25 隻怪，金幣約 8 倍，掉 2 件裝備且 1 件保證稀有以上，另有強化石與放大鏡。血量不變。
- 新增 `verify_leveling_rewards.gd` 與參考用的 `bench_leveling.gd`。
- 從 Lv.1 實際操作到 Lv.13，發現的問題列在 LOG-133（DEC-409、DEC-411）。

## 2026-12-28｜ENH-004｜強化上限等於裝備等級（待試玩）

- 低等裝備不能再一路強化到後期，換裝重新有意義。已超過上限的裝備保留原樣（DEC-412、LOG-135）。
- 升級速度幾乎不變，到 Lv.100 推算約 21 小時。

## 2026-12-28｜SHIELD-002、BOSS-FIGHT-001、ENH-005｜BOSS 至少 5 分鐘、護盾回復、一轉新手武器（待試玩）

- 護盾改為 10 秒沒被打中才補滿（DEC-413）。
- BOSS 戰拉長到 5 分鐘以上，有三階段、必殺與虛弱，報酬同步提高。數值在 `enemies_config.json` 的 `runtime.boss_fight`，算式在 `scripts/enemies/boss_fight.gd`（DEC-414）。
- 輿圖副本可復活 2 次。一轉前先確認，並退還舊存檔花在新手武器上的材料。
- 新增 `verify_boss_fight.gd` 與參考用的 `bench_boss_fight.gd`。見 LOG-136。

## 2026-12-28｜BAG-001、SHOP-001｜背包 240 格、5 分頁與批次販賣（待試玩）

- 背包由 24 格改為 240 格，分 5 頁。舊存檔自動擴充，原檔另存備份。
- 商店可勾選多件或按品質一次賣出，要按兩次確認。背包內可直接鎖定裝備。
- 測試與未驗證項目見 LOG-138，規則見 DEC-415。

## 2026-12-28｜AUTO-005～007｜自動戰鬥繞牆與主動找怪（待試玩）

- 自動戰鬥會繞牆走，走不到的怪會跳過，被牆擋住時不再空打。
- 在地下城與輿圖副本會自己走向下一隻怪，但不主動找 BOSS。
- 怪物與 BOSS 不再被奔跑的角色帶著走。
- 量測與測試見 LOG-140，規則見 DEC-419。

## LOG-141｜2026-12-29｜WILD-ANIM-10、HD-MON-02｜五隻小怪的死亡動作與六隻小怪的高清圖（REVIEW）

- 五隻小怪新增 6 格死亡動作與特效，以 generate2dsprite 生成。12 種一般怪至此都有死亡動作。
- 六隻小怪的高清圖改用素材庫原圖的顏色，細節比 AI 放大清楚。戰鬥數值不變，待負責人試玩。

## LOG-142｜2026-12-29｜BOSS-BANDIT-01｜山賊頭目的全套動作與必殺「狂風陀螺斬」（REVIEW）

- 山賊頭目五組動作與高清圖接入，在山賊頭目營寨與輿圖副本蒼風古寨登場。
- 必殺依規格分成吼叫、旋轉、虛弱三段，程式在 `scripts/enemies/bandit_chief.gd`。數值為暫定，待負責人試玩。

## LOG-144｜2026-12-30｜BOSS-MECH-01｜大型機器人的全套動作與必殺「機群與飛彈齊射」（REVIEW）

- 大型機器人五組動作與高清圖接入，在機樞反應廣場與輿圖副本齒輪機庫登場。
- 必殺召 5 隻機器人並射出 10 發飛彈，程式在 `scripts/enemies/mech_titan.gd`、`mech_missile.gd`、`mech_drone.gd`。數值為暫定，待負責人試玩。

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

- `scripts/core/account_save.gd`：將 `_INT_ITEM_KEYS` 提為常數、在 `normalize_account()` 略過空白格、僅於 `TYPE_FLOAT` 才轉型寫回，並僅在物品含 `affixes` 時才呼叫 `_Appraisal.replace_retired`，保留 `verify_save_v3` 10.0 ms 門檻不動。
- `scripts/world.gd` 與 `scripts/enemies/wild_enemy.gd`：新增上限各 4 張的手繪地圖貼圖與近期怪物圖表 LRU 快取（於 `_exit_tree()` 清空），並將 `rebuild_navigation()` 改為 `fill_solid_region` 搭配僅掃描可行走格，大幅減少村莊與野外往返切圖時的硬碟重讀與尋路重建耗時。
- 測試證據見 `LOG-146`；未改動任何存檔格式、遊戲數值或測試門檻。

## LOG-147｜2026-12-29｜ART-ITEM-HD-01｜11 項小道具 2× 高清手繪圖示換裝（待試玩）

- 全部 11 項小道具換上統一高清手繪風格：小型生命藥水、精良回復藥水（改為紅金生命藥劑視覺，避免與魔水混淆）、發光漿果（枝葉縫隙完整透底）、金幣、強化石、潛能重鑄石、鑑定放大鏡、地下城輿圖，以及原本為 16×16 程式繪製的史萊姆凝膠、史萊姆結晶與遠古核心碎片。
- 每項皆提供 1×（`256×256`、`assets/icons/v2/`）與 2× 高清（`512×512`、`assets/hd/icons/v2/*.res`），維持原本 256×256 邏輯尺寸，不影響背包、快捷欄、商店、掉落物或鍛造縮放。
- 測試證據見 `LOG-147`，設計與匯入紀錄見 `DEC-422`、`A-272`；4K 並列對照圖存於 repo 外 `evidence/hd_item_icons_11/`。待負責人實機試玩確認。

## LOG-148｜2026-12-29｜LOGIN-UI-02｜登入與創角介面升級（方案 B、警示紅刪角、系統設定，待試玩）

- **全螢幕主視覺標題頁（方案 B 第 1 頁）**：匯入 `assets/ui/title_backdrop.png`，完整展示天空島與 `NewfoundExile` 標誌，右下角提供「開始冒險（進入選角）」「系統設定」「離開遊戲」與 `Enter` 快速進場。
- **角色大廳升級（第 2 頁）**：改為自適應邊界佈局；頂部補上「返回標題」「設定」「離開遊戲」與「天空之城精英 X/4」進度；每張角色卡同時顯示半身立繪、動態待機像素精靈、轉職階級徽章與職業主色邊框，支援雙擊卡片直接進入遊戲、點擊空欄位直接創角與 `Enter`／`Esc`／`←` `→` 操作。
- **刪除角色防呆**：依核准改為警示紅色樣式，並對 Lv.10 以上或已轉職角色加重刪除確認提示。
- **創角頁升級**：加入「隨機名稱」與字數顯示、所選武器放大預覽與對應未來職業／村莊／近遠程定位說明，底部完整保留「返回選角 (Esc)」「建立並回大廳」「創角並立即出發」三顆按鈕。
- 測試證據見 `LOG-148`，設計決議見 `DEC-423`、`A-273`，4 張 Forward+ 截圖存於 repo 外 `evidence/login_ui_v2/`。待負責人實機試玩確認。

## LOG-149｜2026-12-30｜WAR-V2-01｜劍士新四招與四方向專用動作（REVIEW）

- 炎龍斬、次元裂斬、聖劍裁決與雷神劍取代舊四招，男劍士四方向都有專用動作與特效。
- 女劍士的四招圖之後另外接入。規則見 DEC-426。

## LOG-150｜2026-12-30｜WAR-FEM-01｜女劍士皇室全動作與四招（DONE）

- 女劍士四方向的基本動作與四招全部重畫，格數、節奏與命中格同男劍士，特效共用並對準她的劍尖。
- 普攻節奏改由圖組是否有 `comboend` 決定，男女與 AI 劍士走同一套程式。規則見 DEC-427，測試見 `LOG-150`。

## LOG-151｜2026-12-30｜TOOL-006｜素材庫索引與職業總覽圖（REVIEW）

- 素材庫新增 `素材索引.json` 與七個職業的 `總覽.png`，README 的現用清單由索引產生。沒有搬動或刪除素材。
- 劍士、忍者、德魯伊的四支匯入工具改用索引查路徑；男德魯伊走路保留遊戲現在的圖。規則見 DEC-428。

## LOG-152｜2026-12-31｜TOOL-007｜職業素材改用新資料夾分類（REVIEW）

- 素材庫七個職業的資料夾都改為 `1_現用`、`2_製作中`、`3_原稿`、`9_封存`，搬動 12,148 個檔案，內容不變，沒有刪除素材。
- 匯入工具改讀新位置，重新匯入的結果和遊戲現有圖相同。規則見 DEC-428。
