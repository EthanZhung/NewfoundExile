# 持續開發任務表

## 雙城皇家花園文件

- SKY-GARDEN-SPEC｜REVIEW｜[正式專章與核准圖](SKY_ROYAL_GARDEN.md)已整理，待文件審查。DEC-367、A-047、LOG-074。遊戲素材、場景與互動另行實作，未列為完成。

初始版本：2026-12-03。每輪只更新實際處理的任務；狀態定義見根目錄 `AGENTS.md`。此表的相依 ID 需 DONE 才能解鎖；若某任務所需既有功能驗證失敗，先新增修正任務並將其設為硬相依。原有狀態以表格為準。M1、M2、M3-A/B/C 既有驗收請參照 `../DEVLOG.md`，可作為 AUD-002 的既有證據。P0 = 基礎/核心；P1 = 主要功能；P2 = 品質與美術。`—` 表示無表內硬相依。

## 0. 既有功能盤點（使用者回報完成，尚未驗證）

| ID | 功能 | 狀態 | 最低回歸驗收 |
|---|---|---|---|
| BASE-01 | V1 無上限等級／怪物成長（歷史回報） | DONE | 核對現行 30 級基線、升級及怪物成長（`verify_base_regression.gd` 10/10 PASS）；V2 角色 150 級與滿級驗收由 LV-150 追蹤 |
| BASE-02 | 組隊 | DONE | 建隊、成員加入/離開、等級門檻與解散（`verify_base_regression.gd` 10/10 PASS） |
| BASE-03 | AI 玩家 | DONE | 22 名單、每圖 5 唯一附著機器人、Lv.10 自動轉職與 Lv.30 上限（`verify_base_regression.gd` 7/7、`verify_bots.gd` 93/93 PASS） |
| BASE-04 | BOSS | DONE | 地下城與天空之城史萊姆王生成、半血狂暴召喚、擊殺訊號與掉落（`verify_base_regression.gd` 8/8 PASS） |
| BASE-05 | 掉落物 | DONE | 生成、拾取、32 格滿包拒絕與金幣直入（`verify_base_regression.gd` 5/5 PASS） |
| BASE-06 | 職業 | DONE | 現行三進階職業、Lv.10 門檻、第 1 欄職業武器與主動技（`verify_base_regression.gd` 14/14 PASS） |
| BASE-07 | 地圖設計 | DONE | 9 場景載入、合法可行走出生點與連通性（`verify_base_regression.gd` 28/28、`verify_onboarding.gd` 160/160 PASS） |
| BASE-08 | 一般怪物 | DONE | 綠／橘／紫史萊姆生成、受傷、擊殺經驗與掉落（`verify_base_regression.gd` 4/4 PASS） |
| BASE-09 | 物品欄位／倉庫 | DONE | 32 格背包堆疊、消耗與存檔重載保留（`verify_base_regression.gd` 11/11 PASS） |
| BASE-10 | 小地圖 | DONE | 121×121 紋理、切場標記更新與玩家定位像素（`verify_base_regression.gd` 9/9 PASS） |
| BASE-11 | 買賣 NPC | DONE | 買／賣、金幣不足、滿包拒買與第 1 欄鎖定保護（`verify_base_regression.gd` 5/5 PASS） |

## 1. 任務總表（按建議拓撲順序）

| ID | 優先級 | 小任務 | 硬相依 | 狀態 |
|---|---|---|---|---|
| AUD-001 | P0 | 專案與架構盤點、基線可執行 | — | DONE |
| AUD-002 | P0 | 既有 11 項回歸與缺口 | AUD-001 | DONE |
| CORE-001 | P0 | 資料配置及數值安全 | AUD-002 | DONE |
| CORE-002 | P0 | 實例 ID、存檔版本與遷移策略 | CORE-001 | DONE |
| CORE-003 | P0 | 輸入映射、視窗控制與可重綁定 | AUD-002 | DONE |
| LOGIN-001 | P0 | 登入選角（3 角色欄）、創角、Lv.0 武器與共用倉庫 | CORE-002, CORE-003 | DONE |
| STAT-001 | P0 | 統一角色屬性計算與上限 | CORE-001, CORE-002 | DONE |
| STAT-002 | P0 | 升級給點、分配點數及存檔 | STAT-001 | DONE |
| STAT-003 | P1 | 角色能力值 UI 與熱鍵 | STAT-002, CORE-003 | DONE |
| STAT-004 | P1 | 角色能力值隨等級成長 | STAT-002, STAT-003 | DONE |
| STAT-005 | P1 | 調高每點防禦的效果 | STAT-002 | DONE |
| EQ-001 | P0 | 六職業武器模板、分類基礎值及品質配置 | CORE-001, AUD-002 | DONE |
| EQ-002 | P0 | 裝備等級/品質生成與保存快照 | EQ-001, CORE-002 | DONE |
| EQ-003 | P0 | 裝卸裝備與角色數值整合 | EQ-002, STAT-001 | DONE |
| EQ-004 | P1 | 裝備提示、七品質與古代特效 | EQ-002, CORE-003 | DONE |
| ENH-001 | P1 | 強化石掉落及物品配置 | EQ-002, CORE-002 | REVIEW |
| ENH-002 | P1 | 強化成本、交易與數值計算 | ENH-001, EQ-003 | REVIEW |
| ENH-003 | P1 | 強化 UI、O 熱鍵與回饋 | ENH-002, CORE-003 | REVIEW |
| AFX-001 | P1 | 未鑑定生成、潛能池與鎖定結果 | EQ-002, STAT-001 | DONE |
| AFX-002 | P1 | 放大鏡取得及鑑定交易 | AFX-001, CORE-002 | DONE |
| AFX-003 | P1 | 鑑定/潛能 UI 與實戰效果 | AFX-002, EQ-003 | DONE |
| AFX-004 | P1 | 潛能重鑄與鎖詞（O 介面分頁二） | AFX-003, ENH-003 | REVIEW |
| AFX-005 | P1 | 刪除沒有作用的元素抗性潛能 | AFX-004 | REVIEW |
| DIS-001 | P1 | 裝備批量分解與鎖定（O 介面分頁三） | AFX-003, ENH-003 | REVIEW |
| LOOT-001 | P1 | 個別掉落 30 秒到期與競態處理 | CORE-002, AUD-002 | REVIEW |
| AUTO-001 | P1 | 自動喝水及設定保存 | STAT-001, CORE-002 | REVIEW |
| AUTO-002 | P1 | 自動索敵、攻擊、範圍與停止 | AUTO-001, AUD-002 | REVIEW |
| AUTO-003 | P1 | 自動拾取與七品質/非裝備篩選 | EQ-002, LOOT-001, AUTO-002 | REVIEW |
| AUTO-004 | P1 | 自動戰鬥設定 UI 及整合 | AUTO-003, CORE-003 | REVIEW |
| AUTO-005 | P1 | 自動戰鬥繞牆、跳過走不到的目標（DEC-419） | AUTO-002, AUTO-003 | REVIEW |
| AUTO-006 | P1 | 地下城與輿圖副本主動找怪（DEC-419） | AUTO-005 | REVIEW |
| AUTO-007 | P1 | 怪物不被移動中的角色帶著走（DEC-419） | AUTO-002 | REVIEW |
| WORLD-001 | P1 | 大地圖資料、主城及六區連接 | CORE-001, AUD-002 | READY |
| WORLD-002 | P1 | 地圖 UI、定位及熱鍵（暫建議 M） | WORLD-001, CORE-003 | TODO |
| WORLD-003 | P1 | 避難所、轉職 NPC 及既有職業流程基礎 | WORLD-001, EQ-001 | TODO |
| DUN-001 | P1 | 輿圖掉落、使用與實例快照 | EQ-002, CORE-002 | REVIEW |
| DUN-002 | P1 | 程序化地形、連通性及出生點 | DUN-001 | REVIEW |
| DUN-003 | P1 | 地城怪物/BOSS 等級鎖定 | DUN-002, AUD-002 | REVIEW |
| DUN-004 | P1 | 副本進出、失敗回復與消耗一致性 | DUN-003 | REVIEW |
| QA-001 | P0 | 存檔、經濟與跨系統完整回歸 | STAT-003, ENH-003, AFX-003, LOOT-001, AUTO-004, WORLD-002, WORLD-003, DUN-004 | TODO |
| QA-002 | P1 | 抽樣、數值邊界與效能檢查 | QA-001 | TODO |
| ART-001 | P2 | 建立並核准美術風格基準與規格 | AUD-001 | READY |
| ART-002 | P2 | 裝備、道具、品質/UI 美術整合 | ART-001, EQ-004, ENH-003, AFX-003 | TODO |
| ART-003 | P2 | 主城、六區、避難所與大地圖素材 | ART-001, WORLD-002, WORLD-003 | TODO |
| ART-004 | P2 | 地城地形、牆壁與介面素材 | ART-001, DUN-004 | TODO |
| QA-003 | P1 | 美術可讀性、效能及最終驗收 | QA-002, ART-002, ART-003, ART-004 | TODO |

註：EQ-004 的功能驗收應在美術整合前完成，可用暫代圖；若美術未交付，程式功能任務不必因此阻塞。WORLD-003 的轉職規則未明確時先完成可獨立的 NPC/地點驗證，再將依賴核准的子任務標為 BLOCKED。若全部硬相依均 DONE 但存在待決策風險，仍不得標 READY；可挑其他 READY 任務。

## 2. 逐項驗收清單

以下每個條目必須有實際證據才能將相應任務標 DONE。詳細需求與預設值參考 `GAME_SPEC.md`。

### AUD｜盤點
- [x] **AUD-001** 確認專案路徑、引擎/版本、執行方式、資料格式、場景/模組、存檔、輸入映射、測試工具、版本控制與既有素材規格；成功啟動或明確記錄阻塞。不修改玩法。（見 `PROGRESS_LOG.md` LOG-006）
- [x] **AUD-002** 逐項測試 BASE-01 至 BASE-11，更新實際狀態、結果、測試證據及修正任務；記錄可用基線與無法測試原因，不以使用者回報取代驗證。（`tools/verify_base_regression.gd` 111/111 PASS，見 LOG-006）

### CORE｜共通基礎
- [x] **CORE-001** 建立或擴充配置存取、範圍/權重驗證與安全數值運算；非法設定拒絕或安全回退，有日誌；測試極大等級、成本、無效機率。（`GameConfig` + `SafeMath` + 6 份 `data/config/*.json`，`verify_core_config.gd` 66/66 PASS，平均重載 2.3002 ms，見 LOG-008）
- [x] **CORE-002** 裝備/掉落/地城實例 ID 不重複；新欄位可序列化、舊存檔可遷移且不複製/重擲物品，遷移失敗保留原檔；測試資源交易重試。（`IdGenerator` + `AccountSave` v3 + `SaveManager` 依 `DEC-310` 直接轉換，`verify_save_v3.gd` 52/52 PASS）
- [x] **CORE-003** 盤點熱鍵衝突；M/O/S（若衝突採可重綁定替代）的輸入動作與分派機制可運作；新介面尚未完成時以測試回呼驗證，實際開關於對應 UI 任務驗收。文字輸入、既有移動與小地圖不受干擾；設定可保存。（`InputConfig`＋滑鼠移動／鎖怪＋方向鍵輔助＋`Q/W/E/R/S/O/M/I/F/P` 按鍵設定 UI 存檔至 Account Save v3，`verify_input_bindings.gd` 49/49 PASS，見 LOG-010）
- [x] **LOGIN-001** 登入與 3 角色欄狀態機（0/3、1～2/3、3/3）、二次確認刪除、V2 男女創角與 6 種 Lv.0 新手武器、帳號共用倉庫跨角色存取與滿包原子拒絕，啟動進場景耗時 `<= 600 ms`。（`scenes/login_screen.tscn`＋`LoginScreen`＋`StashPanel`，`verify_login_flow.gd` 62/62 PASS，無頭 244.14 ms／Forward+ 417.23 ms，見 LOG-011）

### STAT｜屬性與升級
- [x] **STAT-001** 七項顯示屬性與吸血使用統一計算；暴擊率、抵抗、吸血上限各 100%，暴傷無玩法上限但安全；測試固定值、百分比、暴擊抵抗與有效傷害吸血。（`StatCalculator` + `CombatResolver`，`verify_combat_math.gd` 87/87 PASS，10,000 次結算 p50 46.838 ms，見 LOG-009）
- [x] **STAT-002** 升 N 級只發 5×N 點（核准預設或已設定規則），分配需有足夠點數；無重複分配，舊存檔及連升正確。（`player.gd` + `account_save.gd` + `save_manager.gd`，`verify_stats_and_lv150.gd` 52/52 PASS，見 LOG-013）
- [x] **STAT-003** 熱鍵及面板正確顯示基礎/最終數值、剩餘點數與合法分配操作；即時刷新並通過存檔重開測試。（`StatPanel` + `hud.gd` `S` 熱鍵，`verify_stats_and_lv150.gd` 52/52 + Forward+ `PR08_LIVE_SMOKE` 13/13 PASS，見 LOG-013）

### EQ｜裝備
- [x] **EQ-001** 六職業武器模板攻擊與暴擊率完全符合規格；七品質順序、機率、倍率配置通過驗證；保留既有職業規則。（14 把 V2 武器＋6 件全職通用防具／飾品模板集中於 `ItemDB`、`EquipmentInstance` 與 `equipment_config.json`／`jobs_config.json`，`verify_equipment_7slots.gd` 90/90 PASS，見 LOG-016）
- [x] **EQ-002** 10 級掉落裝備等級為 10、升 11 級後舊裝仍為 10；所有品質可抽中，權重邊界正確；背包、倉庫、交易、讀檔後實例不變。（`EquipmentInstance` + `EquipmentGenerator` 單次取整快照，50,000 次固定 seed 抽樣覆蓋七品質、10,000 件生成 `55.65 ms <= 120 ms`，跨 Lv.50／整理／丟棄拾取／共用倉庫／Account Save v3 零失真，見 LOG-016）
- [x] **EQ-003** 裝備/卸下/替換後角色及戰鬥數值一致，沒有重複加成或非法裝備；原有舊裝備相容。（`Player` 7 部位原子穿脫與替換、`StatCalculator`／`CombatResolver` 零重複加成整合、跨職與新手武器鎖定拒穿、滿包原子拒卸、舊圓盾＋快捷欄武器相容，`verify_equipment_7slots.gd` 90/90 PASS，見 LOG-016）
- [x] **EQ-004** 七品質在背包、掉落提示及裝備資訊一致；古代彩色效果清楚且有靜態模式；不依賴色彩辨識。（`EquipmentTooltip`＋`HUD` 7 格裝備欄與背包／地面掉落非色彩符號＋文字徽章、暫停選單「減少特效靜態模式」存檔持久化、Forward+ `PR10_LIVE_SMOKE` 21/21 與 4 張實機圖通過，古代漸層每幀開銷差 `0.8462 ms <= 1.0 ms`，見 LOG-016）

### ENH｜武器強化
- [ ] **ENH-001** 合格掉落依設定機率產生強化石，數量僅 1–3；可拾取/堆疊/保存（沿用既有規則）。（REVIEW：史萊姆、野怪、野外 BOSS、史萊姆王被玩家方擊殺時依 `loot_config.json` 15%／1～3 顆掉落；60,000 次擲骰 15.03%、1/2/3 顆各約 1/3；堆疊 999、Account Save v3 讀檔保留；`verify_enhancement.gd`，見 LOG-071）
- [ ] **ENH-002** 正確測 +9→+10、+10→+11、+19→+20、+20→+21；扣石/金及更新數值一次完成；不足或失敗不扣；極大等級安全。（REVIEW：四個邊界實測 1/100、2/200、2/200、4/400；`Player.enhance_equipment()` 先檢查後一次提交，重送請求以 `expected_level` 拒絕；+1,000,000,000,000 費用封頂安全拒絕；倍率改分段閉式計算，見 LOG-071）
- [ ] **ENH-003** O 熱鍵/可重綁定，選武器、目前/下級數值、成本/持有量、確認、錯誤提示及防連點正確；讀檔維持強化結果。（REVIEW：`scripts/ui/forge_panel.gd` 三分頁（重鑄／分解為暫代說明）；連點兩次只強化一次；改鍵 K 後可開關；待負責人實機目視，見 LOG-071）

### AFX｜鑑定與潛能
- [x] **AFX-001** 依設定生成未鑑定裝備，潛能結果或種子固定；所有 12 類可生成，1–6 條且無重複類型，未鑑定不套用隱藏潛能。（DONE：負責人 2026-12-24 試玩通過；依 `DEC-305` 條數由品質決定、允許重複，取代本列「無重複類型」；掉落當下擲定；見 LOG-088）
- [x] **AFX-002** 合法取得放大鏡；鑑定消耗一次、已鑑定或不足不扣，讀檔/交易/倉庫不重擲；顯示正確結果。（DONE：負責人 2026-12-24 試玩通過；商店 50 G、怪物 3%；`Player.appraise_equipment()` 先檢查後一次提交；見 LOG-088）
- [x] **AFX-003** 背包顯示未鑑定標記、鑑定後顯示全部潛能；逐類測屬性及戰鬥效果、百分比與固定值、上限；未鑑定裝卸遵守已核准規則。（DONE：負責人 2026-12-24 試玩通過；21 個詞綴項目逐一驗證；目前沒有怪物使用元素攻擊，抗性只在數值上有效；見 LOG-088）
- [ ] **AFX-004** 已鑑定裝備花潛能重鑄石重抽未鎖定潛能，費用 1/2/6/18/54/162，至少留一條不鎖；連點、重送、石頭不足不多扣。（REVIEW：`Player.reforge_equipment()`；待負責人試玩，見 LOG-094）
- [ ] **DIS-001** 批量分解背包裝備，可依品質勾選，穿戴中與鎖定的不分解，兩種石頭各 1～64 顆；背包放不下時整批不動。（REVIEW：`Player.dismantle_equipment()`；待負責人試玩，見 LOG-094）

### LOOT｜清理
- [ ] **LOOT-001** 兩件不同時間產生的掉落各自滿 30 秒清除；拾取/到期同時發生不複製、不刪背包；測區域切換、滿背包、任務物件保護及大量掉落。

### AUTO｜自動戰鬥
- [ ] **AUTO-001** 低於設定 HP 門檻才喝合法藥水；無藥、滿 HP、冷卻時不消耗；開關與設定可保存。
- [ ] **AUTO-002** 偵測半徑內有效目標才進行正常戰鬥；遠處不動，不跨區追怪；無效目標、碰撞、死亡、關閉與手動優先行為正確；既有 AI 玩家正常。
- [ ] **AUTO-003** 七品質開關逐一驗證，其他物品可獨立篩選；距離、歸屬、到期及背包容量與既有拾取一致；不死循環或複製。
- [ ] **AUTO-004** UI 具自動戰鬥、喝水、門檻、索敵、拾取、七品質與非裝備設定；明確顯示運行狀態，重開、死亡和轉場後行為符合規格。
- [ ] **AUTO-005** 牆後走得到的怪會繞路去打，走不到的不追；沒有清楚視線不出手；沒有進展時換目標。
- [ ] **AUTO-006** 只在設定的地圖主動找怪；不找 BOSS 與高出等級上限的怪；手動操作後以新位置為中心。
- [ ] **AUTO-007** 史萊姆、史萊姆王、野外怪與野外 BOSS 都不隨角色移動。

### WORLD｜大地圖與轉職
- [ ] **WORLD-001** 原創主城與周邊區域資料、路徑、避難所及職業對應；所有區域可達，既有場景可復用且碰撞正確。
- [ ] **WORLD-002** M 熱鍵/可重綁定，地圖位置與區域切換即時、標記清楚，關閉後恢復遊戲，小地圖不受影響；不自動傳送。 現有 M 已切換既有地圖；V2 大地圖的綁定與衝突處理由 DEC-212 確認。
- [ ] **WORLD-003** 各區避難所/轉職 NPC 位置與職業匹配；使用核准轉職條件，不能重複取得未授權職業、技能或獎勵；未核准規則單列阻塞。 沿用已驗收祭壇作回歸對照；四階轉職整合與核准規則由 JOB-002 驗收。

### DUN｜隨機地城
- [ ] **DUN-001** 合格怪物按設定掉落輿圖；開啟生成唯一 ID、seed 及玩家等級快照，成功只消耗一次、失敗不消耗。
- [ ] **DUN-002** 同 seed/版本可重現地形、不同 seed 有變化；至少 100 組種子通過入口、出口、BOSS 區、有效出生及連通性檢查；有限次重試後安全回退或取消。
- [ ] **DUN-003** 10 級開啟副本後升 11 級，副本現存/後生成一般怪/BOSS 均維持 10 級；新副本為 11 級；原世界成長不受影響。
- [ ] **DUN-004** 安全進出、建立失敗、重複開啟、死亡/重入（依核准規則）正確；輿圖不重扣不複製；組隊與多人規則未核准不得假裝完成。
- `DUN-001`～`004` 自動測試通過（`verify_atlas_dungeons.gd`，LOG-130），待負責人試玩並確認 DEC-406 的暫定規則。

### QA 與 ART｜完整驗收
- [ ] **QA-001** 執行規格第 10 節完整跨系統流程與全部既有功能回歸；新舊存檔、經濟與重複操作均通過；缺口列修正任務。 重用 V1 回歸證據與測試；V2 共通相容驗收須與 SK-QA-01／02 同步。
- [ ] **QA-002** 固定 seed 及抽樣驗證品質/潛能/掉落分布，確認高等級數值安全、地城生成與大量掉落效能；記錄實測及基線，不杜撰數據。 增加 149→150、滿級反覆經驗、大量技能週期事件及召喚效能驗收。
- [ ] **ART-001** 從專案取得解析度、視角、角色比例及既有風格；核准風格參考圖/色盤/素材規範，確認原創性；建立素材 ID。
- [ ] **ART-002** 六武器、強化石、放大鏡、輿圖、品質提示及 UI 素材依規格生成/匯入；可讀性、透明邊與尺寸檢查，功能不被素材替換破壞。 A-016／017／018 已交付 Drive 且已通過 Godot 紋理載入驗證，遊戲呈現與功能接入仍待驗收；武器分類缺口銜接 A-SK-09。
- [ ] **ART-003** 大地圖、主城、各區與避難所視覺素材核准及匯入；標記與路徑以程式 UI 對齊，避免生成圖的假文字或不可用碰撞。
- [ ] **ART-004** 地城地形/牆壁/地面、入口出口與 UI 圖像核准；平鋪、接縫、碰撞遮罩由程式驗證，至少測多組隨機地城。
- [ ] **QA-003** 最終畫面、不同解析度、原創素材、古代特效減量、效能與所有流程人工驗收；保留測試證據、問題清單與版本識別。 與 SK-QA-02 同步記錄四槽及正式美術回歸。

## 3. V2 增量任務與逐項驗收

以下 43 項依原始增補任務表登錄。`V2-001` 已有本輪文件盤點紀錄，仍待 AUD-001／AUD-002 的完整驗證。各招共通驗收見 `GAME_SPEC.md` 第 11 節；未核准的實作細節參照 DEC-212 至 DEC-216。

| ID | 優先級 | 小任務 | 硬相依 | 狀態 | 最低驗收 |
|---|---|---|---|---|---|---|
| V2-001 | P0 | 盤點本次變更及原任務影響 | AUD-001, AUD-002 | DONE | 核對等級/職業/輸入/技能/裝備實作及進度；寫回規格、決策與 `SYSTEM_PRODUCTION_PLAN.md`，不覆蓋使用者檔案（見 LOG-006） |
| LV-150 | P0 | 角色等級 150 上限與存檔 | V2-001, CORE-002, STAT-002 | DONE | 149→150、連升累計 745 點、滿級 `EXP MAX` 與百萬經驗鎖定、Account Save v3 與舊檔遷移保留配點（`verify_stats_and_lv150.gd` 52/52 PASS，見 LOG-013） |
| WP-001 | P0 | 六職業武器分類與資料驗證 | V2-001, EQ-001 | DONE | `JobSystem` + `ItemDB` 收斂至 `jobs_config.json` 單一來源；保留 `bot_roster.gd` 舊三職相容至 `PR-16`（`verify_jobs_four_tiers.gd` 137/137 PASS，見 LOG-015） |
| WP-002 | P1 | 武器手持優化：逐格手部錨點＋七種握法 | WP-001, EQ-001 | REVIEW | V2 七職男女 × 8 向 × idle/walk/attack/jump 逐格錨點（`hand_anchors.json`，`tools/gen_hand_anchors.gd` 自動產生、`hand_anchor_overrides.json` 手調）；武器依 `data/config/weapon_hold_styles.json` 分單手/重武器/突刺/法杖/法書/槍械/投擲；`verify_weapon_hold.gd` 128/128；待負責人實機目視驗收 |
| JOB-001 | P0 | 四轉門檻及解鎖狀態 | LV-150, WP-001, CORE-002 | DONE | 10/30/60/100 四階順序推進、禁跳轉與禁重複解鎖、保留低階技能與 Account Save v3 持久化（`verify_jobs_four_tiers.gd` 137/137 PASS，見 LOG-015） |
| JOB-002 | P1 | 轉職 NPC 及四轉流程整合 | JOB-001, WORLD-001 | DONE | 六村教官單職一至四轉對話卡、技能解鎖預覽、跨職教官拒轉與 Lv.0 新手武器禁穿提示（`verify_jobs_four_tiers.gd` + Forward+ `PR09_LIVE_SMOKE` 11/11 PASS，見 LOG-015） |
| SK-CORE-01 | P0 | 技能資料、共用施放與冷卻 | JOB-001, STAT-001 | DONE | 解鎖/武器/目標檢查、資料合法、冷卻、基礎傷害及時間管理（`SkillData`＋`SkillCaster`＋`SkillExecutor`，`verify_engine_skills.gd` 155/155、全套 18 支腳本中 17 支 Exit 0、`verify_combat_math.gd` 僅效能門檻浮動，見 LOG-021） |
| SK-WER-01 | P0 | W/E/R 接上 18 招新技能（初版可實際施放） | SK-CORE-01 | REVIEW | 六職業 `W/E/R` 依轉職解鎖施放各自二～四轉技能，含冷卻、集氣、長按、召喚物、預警、束縛／冰凍／持續傷害與 HUD 三格狀態；`verify_engine_skills.gd` 逐招驗證；待負責人實機手感與特效目視驗收，暫定規則見 `DEC-315`。各招個別任務（`SK-WAR-02` 等）與 `SK-CORE-03`～`06` 的完整驗收仍分開進行 |
| SK-QB-01 | P0 | `Q` 改接新技能引擎＋德魯伊／魔法師基礎普攻技（補齊 26 招中其餘 8 招） | SK-CORE-01, SK-WER-01 | REVIEW | 六職業 `Q` 改施放一轉技能（旋風斬／雙重打擊／突刺／雙重射擊／治療術／連鎖閃電），初心者保留舊「鼓舞衝刺」；德魯伊普攻改讀 `SK-DRU-01 魔法彈`（射程 280、1.0x、依攻速），魔法師普攻改讀 `SK-MAG-01 冰霜彈`（另 10% 冰凍 2 秒、BOSS 減半）；HUD `Q` 面板顯示新技能冷卻；影分身依 `sync_slots` 協同 `Q`。`verify_engine_skills.gd` 206/206、全套 18 支腳本見 LOG-022；待負責人實機手感驗收，暫定規則見 `DEC-316` |
| SK-VFX-01 | P1 | 26 招正式戰鬥特效接入（`ART-SK-02` 的特效部分） | SK-WER-01, SK-QB-01 | REVIEW | 26 招施放、飛行、命中、持續與預警改播正式像素特效；只換畫面，傷害／冷卻／範圍不變；缺圖或關閉時退回程式繪製；`verify_skill_vfx.gd` 通過；待負責人實機目視驗收 |
| WILD-MON-01 | P1 | 通用怪物框架＋11 種一般怪＋3 隻野外 BOSS（`PR-19` 的怪物部分，先放進地下城） | CORE-002, STAT-001 | REVIEW | 怪物資料全在 `enemies_config.json`；白／藍／黃變異、出手前搖、遠程彈、紅圈預警與三種必殺技；`verify_wild_monsters.gd` 59/59；待負責人實機試玩手感與數值。18 張野外圖、骷髏魔法師／大型機器人／山賊頭目尚未做，暫定規則見 `DEC-321` |
| WORLD-HUB-01 | P0 | 星環城與 `M` 大地圖（`PR-18`，`WORLD-001`～`003` 初版） | CORE-003, WP-001 | REVIEW | 可行走的星環城、六座城門雙向連通六村、共用倉庫管理員、補給商人、`M` 大地圖標出目前位置；`verify_world_map_and_hub.gd` 142/142；待負責人審視廣場配置與大地圖介面。輿圖傳送門已接上副本（`DUN-001`～`004`）。暫定規則見 `DEC-320` |
| SK-CORE-02 | P0 | 技能輸入與四槽 UI | SK-CORE-01, CORE-003 | READY | Q/W/E/R 解鎖與冷卻提示；現有移動、UI 焦點與 M 地圖不衝突（E 互動及既有 Q 也須回歸；正式鍵位待 DEC-212） |
| SK-CORE-03 | P0 | 多段、範圍、投射與連鎖 | SK-CORE-01 | READY | 各次命中唯一、範圍/敵我、一次連鎖與無次要目標 |
| SK-CORE-04 | P0 | Buff、減益、治療及週期結算 | SK-CORE-01 | READY | 狀態生命週期、固定 tick、治療上限、無敵、清理 |
| SK-CORE-05 | P0 | 位移、集氣、長按施放 | SK-CORE-01 | READY | 有效落點、1 秒集氣、按住/放開、取消及死亡/轉場 |
| SK-CORE-06 | P0 | 召喚物生命週期及死亡冷卻 | SK-CORE-01, SK-CORE-04 | TODO | 主人、敵我、獨立召喚物、最後死亡才冷卻且僅一次 |
| SK-WAR-01 | P1 | 旋風斬 | SK-CORE-01, SK-CORE-03 | TODO | 一圈周圍斬擊，範圍內合法目標受擊 |
| SK-WAR-02 | P1 | 橫掃 | SK-CORE-01, SK-CORE-03 | TODO | 前方 135 度範圍（`DEC-333`）；不誤擊背後目標 |
| SK-WAR-03 | P1 | 躍擊 | SK-CORE-01, SK-CORE-05 | TODO | 跳向有效怪物及合法落點，無效目標安全取消 |
| SK-WAR-04 | P1 | 震地 | SK-CORE-01, SK-CORE-03 | TODO | 地面範圍攻擊、碰撞與視覺提示對齊 |
| SK-NIN-01 | P1 | 雙重打擊 | SK-CORE-01, SK-CORE-03 | TODO | 合格目標確實受兩段攻擊，不多打 |
| SK-NIN-02 | P1 | 分身斬 | SK-CORE-01, SK-CORE-04 | TODO | 影子位於背後，傷害 50%，300 秒 Buff；重施放政策待核准 |
| SK-NIN-03 | P1 | 連鎖手里劍 | SK-CORE-01, SK-CORE-03 | TODO | 初擊後最多一次跳轉，不重複命中同怪 |
| SK-NIN-04 | P1 | 閃現打擊 | SK-CORE-01, SK-CORE-05 | TODO | 有效瞬身及命中必暴；抗性優先順序待核准 |
| SK-LAN-01 | P1 | 突刺 | SK-CORE-01, SK-CORE-03 | TODO | 向前刺擊、長型武器合法性 |
| SK-LAN-02 | P1 | 霸王槍 | SK-CORE-01, SK-CORE-05 | TODO | 集氣 1 秒、單一目標、必暴；中斷規則待核准 |
| SK-LAN-03 | P1 | 龍捲風 | SK-CORE-01, SK-CORE-03, SK-CORE-04 | TODO | 追蹤、10 秒、2 次/秒，施放起算 CD 11 秒 |
| SK-LAN-04 | P1 | 槍連擊 | SK-CORE-01, SK-CORE-05 | TODO | 長按連刺、放開停止、固定攻擊頻率 |
| SK-MEC-01 | P1 | 雙重射擊 | SK-CORE-01, SK-CORE-03 | TODO | 正常射擊造成兩次攻擊 |
| SK-MEC-02 | P1 | 手榴彈 | SK-CORE-01, SK-CORE-03 | TODO | 範圍命中、CD 2 秒 |
| SK-MEC-03 | P1 | 小型機器人 | SK-CORE-01, SK-CORE-06, SK-MEC-01 | TODO | 恰兩隻，每隻 50% 傷害/HP、雙重射擊；第二隻死亡才 CD 20 秒 |
| SK-MEC-04 | P1 | 呼叫支援轟炸 | SK-CORE-01, SK-CORE-03 | TODO | 天空轟炸範圍傷害、CD 30 秒 |
| SK-DRU-01 | P1 | 魔法彈 | SK-CORE-01, SK-CORE-03 | TODO | 魔法彈投射、有效敵人受擊 |
| SK-DRU-02 | P1 | 治療術 | SK-CORE-01, SK-CORE-04 | TODO | 友軍回血量等於玩家攻擊力，不超過最大 HP、不治療敵人 |
| SK-DRU-03 | P1 | 神聖守護 | SK-CORE-01, SK-CORE-04 | TODO | 友軍無敵 3 秒，CD 20 秒；目標規則待核准 |
| SK-DRU-04 | P1 | 天使長 | SK-CORE-01, SK-CORE-06 | TODO | 召喚大天使、死亡才 CD 20 秒，存活不能重複召喚 |
| SK-DRU-05 | P1 | 神聖之光 | SK-CORE-01, SK-CORE-03 | TODO | 大範圍聖光、CD 5 秒；正式槽位及解鎖另行決策 |
| SK-MAG-01 | P1 | 冰霜彈 | SK-CORE-01, SK-CORE-03, SK-CORE-04 | TODO | 固定 RNG 測 10% 冰凍；媒介、冰凍時長待核准 |
| SK-MAG-02 | P1 | 連鎖閃電 | SK-CORE-01, SK-CORE-03 | TODO | 合格第二目標最多連鎖一次 |
| SK-MAG-03 | P1 | 蔓藤地獄 | SK-CORE-01, SK-CORE-04 | TODO | 束縛 10 秒、每秒 0.5 倍攻擊力、CD 12 秒 |
| SK-MAG-04 | P1 | 三重攻擊 | SK-CORE-01, SK-CORE-04 | TODO | 單體、燒傷/中毒各 5 秒每秒 0.5 倍攻擊力、冰凍 5 秒、CD 10 秒 |
| SK-MAG-05 | P1 | 火隕石 | SK-CORE-01, SK-CORE-03 | TODO | 落下火焰隕石造成範圍傷害、CD 5 秒；正式槽位及解鎖另行決策 |
| SK-EXTRA-01 | P1 | 額外兩招正式解鎖與技能槽 | SK-CORE-02, SK-DRU-05, SK-MAG-05 | TODO | `DEC-304`（2026-12-06）已解除阻塞：德魯伊「魔法彈」（`SK-DRU-01`）與魔法師「冰霜彈」（`SK-MAG-01`）改列 0 轉基礎普攻技不佔 `Q/W/E/R`；餘四招依序接上四槽 |
| SK-QA-01 | P0 | 四轉、武器、26 招整合回歸 | LV-150, WP-001, JOB-002, SK-CORE-02, 全部 26 項職業技能（下方清單）, SK-EXTRA-01 | TODO | 六職業可用、各槽解鎖、正確敵我、時間/狀態/死亡、存檔、裝備數值、既有戰鬥與 UI；不得因未核准事項宣稱整體驗收完成 |
| SK-AI-01 | P1 | AI 玩家與自動戰鬥技能相容 | SK-CORE-02, AUTO-002, SK-QA-01 | TODO | AI/掛機不繞過解鎖、冷卻、消耗；新技能自動施放策略需核准 |
| ART-SK-01 | P2 | 技能圖示批次及遊戲匯入 | ART-001, SK-CORE-02 | TODO | 26 招圖示 ID 對應，先小批核准風格；已生成/核准/匯入分開記錄 |
| ART-SK-02 | P2 | 技能動畫、VFX 與召喚物素材 | ART-001, SK-CORE-03, SK-CORE-04, SK-CORE-05, SK-CORE-06 | TODO | 逐招素材規格、透明度、時間/pivot/方向、命中對齊及引擎匯入；依每招程式完成狀態分批 |
| SK-QA-02 | P1 | 新版完整驗收 | SK-QA-01, SK-AI-01, ART-SK-01, ART-SK-02, QA-003 | TODO | 與 V1 QA-001/002/003 的全系統測試同步；滿級、26 招、武器、特效與效能 |

SK-QA-01 所需的 26 項職業技能：
- `SK-WAR-01`、`SK-WAR-02`、`SK-WAR-03`、`SK-WAR-04`
- `SK-NIN-01`、`SK-NIN-02`、`SK-NIN-03`、`SK-NIN-04`
- `SK-LAN-01`、`SK-LAN-02`、`SK-LAN-03`、`SK-LAN-04`
- `SK-MEC-01`、`SK-MEC-02`、`SK-MEC-03`、`SK-MEC-04`
- `SK-DRU-01`、`SK-DRU-02`、`SK-DRU-03`、`SK-DRU-04`、`SK-DRU-05`
- `SK-MAG-01`、`SK-MAG-02`、`SK-MAG-03`、`SK-MAG-04`、`SK-MAG-05`

SK-QA-02 待 V1 QA-003 及表列 V2 相依通過後執行，合併保存當前版本的完整測試證據。
| SMOOTH-001 | P2 | 角色移動與動畫流暢度（物理插值、加減速、八向防抖、走路步伐連續、按住滑鼠死區） | — | REVIEW | `verify_movement_smoothness.gd` 19/19 PASS、全套 13 支腳本 Exit 0（見 LOG-018）；待負責人高刷新率螢幕實機手感驗收 |
| WP-003 | P1 | 武器浮空修正：拳頭前景層＋原生解析度手持武器圖（`_held`） | WP-002 | REVIEW | 武器在身前時，從當前角色格切出握拳那一小塊再疊到武器上方，握柄藏進拳頭；武器錨點對齊實際拳心（最多 3px）；支援 `assets/weapons/v2/held/<icon>_held.png`（96×96、與角色同像素密度）取代背包圖示；`verify_fist_overlay.gd` 46/46、`verify_weapon_hold.gd` 128/128；待負責人實機目視與 Codex 手持圖（A-041） |
| WP-004 | P1 | 持武器動作組：忍者拿短劍改用「短劍畫在身上」的待機／走路／跳躍／揮砍 | WP-003 | REVIEW | 負責人以 Codex 產生忍者男女 8 方向 × 6 格短劍待機／走路／跳躍／揮砍（384 格，640×576）；`tools/import_armed_sets.py` 縮為 110×99 並產生 `assets/characters/v2/ninja/<性別>_dagger/sprite_frames.tres`（死亡沿用空手版）；`weapon_hold_styles.json` 新增 `armed_sets`，忍者顯示武器圖示為短劍時切換動作組並隱藏浮動武器；揮砍特效依裝備品質上色；`verify_armed_sets.gd` 48/48；待負責人實機目視 |
| WP-005 | P1 | 隱藏浮動手持武器圖層，改用角色美術內建武器；「戰士」顯示名稱改為「劍士」 | WP-004 | REVIEW | 負責人要求（跨工作階段轉達）：武器仍會飄浮，先隱藏另外疊上去的手持武器圖層，直接用角色美術裡的武器；並找出素材庫中已配好武器的角色素材改用。`weapon_hold_styles.json` 新增 `follow.show_held_overlay=0`（預設隱藏、測試可強制開啟）；從雲端硬碟「遊戲素材／角色／職業角色」重新匯入魔法師（魔導書）、德魯伊（法杖）男女 8 方向走路／跳躍／攻擊／死亡共 768 格；劍士新增 `male_sword`／`female_sword` 揮劍動作組（待機取揮劍第 1 格，走路／跳躍暫用空手版）；「戰士」顯示名稱全面改「劍士」，職業 ID 仍為 `warrior`（存檔相容）。`verify_weapon_hold.gd` 145/145、`verify_fist_overlay.gd` 38/38、`verify_armed_sets.gd` 96/96，全套見 LOG-027；待負責人實機目視，規則見 `DEC-322`／`DEC-323` |
| TOOL-001 | P2 | 素材庫路徑統一：所有匯入腳本共用一個設定 | — | REVIEW | 負責人於對話中要求。新增 `tools/art_library.json`、`tools/art_paths.py`、`tools/art_paths.gd`，環境變數 `NEWFOUND_ART_ROOT` 優先；9 支匯入腳本不再寫死路徑，來源不齊時不動專案素材。`verify_art_paths.gd` 50/50；全套 24 支功能測試 23 支 Exit 0，`verify_combat_math.gd` 僅效能門檻浮動（50.4 ms／上限 50 ms），單獨重跑 5 次皆 87/87。見 LOG-028、`DEC-324`；待負責人審查 PR |
| ART-WILD-01 | P1 | 18 張野外地圖的 Codex 生成提示詞 | — | REVIEW | `docs/ART_PROMPTS_WILD_MAPS.md`：共用規格、1 張樣板與六區提示詞；地圖名稱與場景 ID 對應 `world_config.json`；格網格式對應 `star_ring_city.json`。尚未生成任何地圖，待負責人交給 Codex，見 LOG-030、`DEC-326` |
| WP-006 | P1 | 持武器動作接線：劍士持劍待機／走路／跳躍、槍騎兵持槍、機械師持槍（含死亡） | WP-005 | REVIEW | 素材庫男女 8 方向 × 6 格逐檔盤點齊全後匯入 1,152 格：補齊 `warrior/<性別>_sword`（待機／走路／跳躍，揮劍改由 PNG 原稿重匯）、新增 `lancer/<性別>_spear`、`mechanist/<性別>_gun`（走路／跳躍／攻擊／死亡）。`import_armed_sets.py` 支援持武器死亡（`--motion die=`）、`--idle-from`、`--durations`；三職業所有職業武器各共用一組（`DEC-325`，負責人已核准）。仍缺：劍士持劍死亡、槍騎兵／機械師持武器待機（`ART-WP006-01`～`04`）。`verify_armed_sets.gd` 262/262、`verify_weapon_hold.gd` 147/147、`verify_fist_overlay.gd` 38/38，全套見 LOG-029；待負責人實機目視 |
| WP-007 | P1 | 初心者持短刀動作接線 | WP-006 | REVIEW | 負責人反映初心者仍為空手。匯入 `novice/<性別>_dagger` 走路／跳躍／攻擊共 288 格，六種新手武器共用；創角預覽與立繪同步更換。`verify_armed_sets.gd` 354/354。 待負責人實機目視，見 LOG-031、`DEC-327` |
| ART-BG-01 | P1 | 星環原野與六村的背景美化接入 | WP-007 | REVIEW | 新增 `tools/import_scene_backdrops.py`；7 場景各 3 層圖，原有地磚、碰撞、互動點不變。`verify_scene_art.gd` 76/76（含 ART-UI-01）。待負責人實機目視，見 LOG-032、`DEC-328` |
| ART-UI-01 | P2 | 七品質外框與徽記接入背包、快捷欄、裝備欄 | EQ-003 | REVIEW | 12-08 交付、先前未接入。古代漸層色帶與遮罩未使用，沿用既有程式變色。見 LOG-032 |
| ART-AUDIT-01 | P1 | 素材庫與遊戲內美術全面比對 | — | REVIEW | 重跑所有可用匯入腳本並逐像素比對；魔法師、德魯伊 768 格改用 PNG 原稿；未接入項目清單見 LOG-032 |
| TOOL-002 | P2 | 測試工具：一鍵 Lv.100 與四轉 | PR-09 | REVIEW | 負責人要求。F10 或左上角「測試」按鈕開啟；只在測試版（debug build）出現。`verify_debug_tools.gd` 51/51，見 LOG-033 |
| TOOL-003 | P2 | 讓專案可交給 Orca 多副本並行開發 | TOOL-001 | REVIEW | 負責人要求。`orca.yaml` 與 `.worktreeinclude` 讓新副本自動複製 Godot 快取並匯入；`run_all_checks.ps1` 全機同時只跑一組並支援 `-Only`；日誌鏡像改由 `sync_devlog_mirror.py` 複製；`AGENTS.md` §7 多代理規則；`.gitattributes` 消除約 3,900 個 `.import` 假修改。見 LOG-037、`DEC-332` |
| WILD-001A | P1 | 赤岩峽谷 I 可進入並有怪物（`PR-19` 第 1 張野外圖） | ART-WILD-01, WILD-MON-01 | REVIEW | 鐵誓營地東側傳送門進出；三區共 12 隻野猴 Lv.10～25，擊倒後補回。`verify_wild_maps.gd` 91/91。待負責人實機試玩密度與難度，見 LOG-034、`DEC-329` |
| WILD-002A | P1 | 星輝群峰三張野外圖（`PR-19` 第 2～4 張） | WILD-001A | REVIEW | 星塔村 → 星霧林徑 I → 浮空學院外廊 II → 不死法師聖壇，雙向傳送；前兩張有魔法書與小精靈。聖壇只開放場地，骷髏魔法師待動畫（`A-044`）與召喚技能。`verify_wild_maps.gd` 328/328，見 LOG-035、`DEC-330` |
| WILD-003A | P1 | 翡翠森境三張野外圖、走動動畫與巨熊 BOSS（`PR-19` 第 5～7 張） | WILD-002A | REVIEW | 古木庇護所 → 翡翠草原 I → 暗蝕古林 II → 狂暴巨熊秘境，雙向傳送；梅花鹿、小熊與巨熊有 10 格走動動畫；巨熊 Lv.66～85，擊敗後 120 秒重生。`verify_wild_maps.gd` 583/583、`verify_wild_monsters.gd` 68/68，見 LOG-036、`DEC-331` |
| WILD-004A | P1 | 幽影林地三張野外圖與蒙面刀客 BOSS（`PR-19` 第 8～10 張） | WILD-003A | REVIEW | 暮影聚落 → 漆黑密林 I → 詭譎石像道 II → 妖刀幽谷，雙向傳送；持妖刀的蒙面刀客 Lv.126～150，擊敗後 120 秒重生。見 LOG-043、`DEC-337` |
| WILD-005A | P1 | 蒼風草原三張野外圖（`PR-19` 第 11～13 張） | WILD-004A | REVIEW | 風矛前哨 → 深山竹林 I → 武道高地 II → 山賊頭目營寨，雙向傳送；營寨只開放場地，山賊頭目待動畫（`A-044`）。黑衣人換上核准的第二版五組動作。見 LOG-043、`DEC-337` |
| WILD-006A | P1 | 齒輪荒原三張野外圖與機器人動畫（`PR-19` 第 14～16 張） | WILD-005A | REVIEW | 銅輪工坊 → 蒸汽外區 I → 鋼鐵廢廠 II → 機樞反應廣場，雙向傳送；機器人換上核准的五組動作；廣場只開放場地，大型機器人待動畫（`A-044`）。見 LOG-043、`DEC-337` |
| SK-WAR-HIT-01 | P1 | 劍士旋風斬、橫掃、震地改為揮到時命中，橫掃改 135 度 | SK-WER-01, SK-QB-01 | REVIEW | 負責人核准（`DEC-333`）。三招分別於 0.08／0.12／0.24 秒命中；地面提示、特效亮峰與傷害同一時刻、同一中心；中斷不補傷害。新增 `verify_warrior_strikes.gd`。待負責人實機手感驗收，見 LOG-038 |
| WP-008 | P1 | 劍士橫掃八方向專用動作 | SK-WAR-HIT-01 | REVIEW | 負責人核准的男女 8 向 × 6 格已匯入，只有橫掃使用；缺圖時退回揮劍動作。待負責人實機目視，見 LOG-039 |
| COMBAT-HIT-01 | P1 | 近戰普攻改為碰到才命中，並加強受擊回饋（數字、閃白、命中火花） | SK-WAR-HIT-01 | REVIEW | 負責人核准（`DEC-334`）。玩家與 AI 隊友的近戰普攻在接觸影格結算；新增 `verify_basic_attacks.gd`。待負責人實機手感驗收，見 LOG-040 |
| SK-WAR-SPIN-01 | P1 | 劍士 `Q`、`W` 對調，旋風斬改為按住持續旋轉 | COMBAT-HIT-01 | REVIEW | 負責人核准（`DEC-335`）。火焰特效與男女 8 方向動作已匯入；新增 `verify_warrior_whirlwind.gd`。待負責人實機驗收畫面與手感，見 LOG-041 |
| SK-WAR-QUAKE-01 | P1 | 劍士震地改為蓄力 1 秒砸地 | SK-WAR-SPIN-01 | REVIEW | 負責人核准（`DEC-336`）。男女 8 方向動作、兩層特效與拳頭接地點已匯入；測試在 `verify_warrior_strikes.gd`。待負責人實機驗收，見 LOG-042 |
| SK-NIN-HIT-01 | P1 | 忍者四招改為揮到才命中 | SK-WAR-QUAKE-01 | REVIEW | 負責人核准（`DEC-338`），其中兩點待試玩確認。測試在 `verify_ninja_skills.gd`，試玩用 `tools/play_ninja.cmd`。其餘測試未跑，見 LOG-044 |
| WILD-002B | P1 | 不死的骷髏魔法師進駐不死法師聖壇 | WILD-002A, WILD-006A | REVIEW | 魔法彈、魔力束、亡靈召喚三招；Lv.56～75，擊敗後 120 秒重生；子彈從手掌／砲口畫出。`verify_skeleton_mage.gd` 20/20，其他測試未跑；試玩用 `tools/play_skeleton_mage.cmd`。見 LOG-045、`DEC-339` |
| WP-009 | P1 | 忍者手里劍投擲八方向專用動作（項目 36） | SK-NIN-HIT-01, WP-004 | REVIEW | 負責人核准的男女 8 向 × 6 格（96 格）已匯入並接上 `SK-NIN-03`（僅第 3、4 格新圖，第 5 格＝第 2 格，第 4 格 0.08 秒離手）；缺圖退回 `attack_<dir>`，W 分身延後同步支援 `shuriken_`。`verify_ninja_shuriken_art.gd` 19/19、`verify_warrior_strikes.gd` 181/181，其餘舊測試未跑；試玩用 `tools/play_ninja_shuriken.cmd`。見 LOG-046、`DEC-340` |
| SK-WAR-FLAME-01 | P1 | 劍士 270° 火焰橫掃完整實作（`SK-WAR-02`，取代已關閉 PR #30，項目 19） | SK-WAR-SPIN-01, WP-008 | REVIEW | 2026-12-28 依負責人決定停用，等劍士技能改版（`DEC-407`）。負責人核准（`DEC-341`）。角度 135°→270°、半徑 125→145 px、全程 420 ms 共用時鐘（170 ms F3 命中）；匯入男女四向 48 格（90/80/90/60/60/40 ms）並移除舊斜向圖，連續向量最近正向選圖不改原始 `θ`；匯入 320×320 火焰 6 格圖集（`starts_ms=[0,90,170,260,320,380,420]`），僅 `SK-WAR-02.once` 禁用左向 Y 鏡射保持全方向順時針與 270° 凹扇形裁切。`verify_warrior_flame_sweep.gd` 60/60、headless `--quit` 通過，其餘舊測試未跑；試玩用 `tools/play_warrior_sweep.cmd`。見 LOG-047 |
| CAM-PORTAL-01 | P1 | 全地圖鏡頭縮放（`2.4→2.8`）、傳送點放大／點擊區修正與站點 NPC 放大至玩家 1.2×（方案 C，項目 42） | — | REVIEW | 負責人核准方案 C 並補充站點 NPC 放大至玩家 1.2×（`DEC-342`）。全地圖 `Camera2D.zoom`、`DRAW_ZOOM`、`LABEL_ZOOM` 調至 `2.8`（不動玩家 `0.84`、AI 同伴、怪物、技能與 HUD）；主題傳送門 `1.30×`、水晶傳送門 `1.35×`/`1.45×` 維持 `±6%` 脈動與 `24×20` 碰撞盒，標籤 `0.60×` 置中且上移清出 `+6%` 峰頂間距；全地圖站點 NPC 放大至 `72–75.4 px`（村莊攤位商人 `72.6–89.8 px`），同步腳底、頭頂標籤、`click_area` 與 `tag_rect` 精準點選。`verify_camera_portal_scale.gd` 476/476、headless `--quit` 通過，其餘舊測試未跑；試玩用 `tools/play_camera_portal.cmd`。見 LOG-048 |
| WP-010 | P1 | 忍者雙重打擊四向專用動作（`SK-NIN-01`） | SK-NIN-HIT-01, WP-004 | REVIEW | 負責人核准（`DEC-344`）。男女 4 向 × 8 格（64 格）匯入 `{male,female}_dagger_doublestrike/`，每格 30/30/50/40/70/40/20/20 ms，第 3 格 60 ms、第 6 格 220 ms 命中；斜向取最近 4 方位，紫刃對準出刀方向，缺圖退回 `attack_<dir>`。`verify_ninja_double_strike.gd` 17/17，`verify_ninja_skills`／`verify_ninja_shuriken_art`／`verify_engine_skills`／`verify_warrior_strikes` 通過，headless `--quit` 無錯誤；截圖 `tools/evidence/ninja_double_strike/`，試玩用 `tools/play_ninja_double_strike.cmd`。見 LOG-050 |
| SAFE-001 | P1 | 有怪物的地方不放 NPC：天空之城改純城鎮、地下城中央安全區、天空史萊姆王移至地下城深處 | CAM-PORTAL-01 | REVIEW | 負責人核准（`DEC-345`）。天空之城不再出怪與 BOSS；地下城中央 9 格安全區內不生成、不進入、不追擊；`sky_king` 與原天空史萊姆移到地下城深處。新增 `tools/verify_safe_zones.gd`，並更新 `verify_input_bindings`、`verify_bots`、`verify_base_regression`、`verify_onboarding`、`verify_wild_monsters` 的場景假設（見 LOG-051）。 |
| WP-011 | P1 | 忍者四招美化版接入（`SK-NIN-01`～`04`） | WP-010 | REVIEW | 負責人核准（`DEC-346`）。`Q` 兩道反向紫斬後景、`W` 分身騰空動作＋青綠影霧與殘影（本體命中後 100 ms 追擊）、`E` 冰藍飛行拖尾、`R` 撐地落地動作＋金紅疾光與殘影；四招命中光點畫在敵人身上（含斜向），只用東西南北。`verify_ninja_skills_polish.gd` 31/31，`verify_ninja_double_strike`／`verify_ninja_skills`／`verify_ninja_shuriken_art`／`verify_skill_vfx`／`verify_warrior_strikes`／`verify_engine_skills` 通過，headless `--quit` 無錯誤；截圖 `tools/evidence/ninja_skills_polish/`，試玩用 `tools/play_ninja_skills_polish.cmd`。見 LOG-052 |
| WP-012 | P1 | 槍騎兵四招美化版接入（`SK-LAN-01`～`04`） | WP-011 | REVIEW | 負責人核准（`DEC-347`）。`Q` 青藍雙流線（120 ms 命中）、`W` 冠形金光（集氣滿 1000 ms 命中）、`E` 綠色風柱（100 ms 生成、每 500 ms 命中 20 次）、`R` 紅色三道速度線（每輪 60 ms 刺擊）；四招專用動作、男女殘影、命中光點畫在敵人身上，只用東西南北。`verify_lancer_skills_polish.gd` 110/110，`verify_engine_skills`／`verify_skill_vfx`／`verify_ninja_skills_polish` 通過，headless 載入無腳本錯誤；截圖在 `tools/evidence/lancer_skills_polish/`。待負責人試玩（`tools/play_lancer_skills_polish.cmd`）。 2026-12-20 已合併 master（#41～#44）並重測通過，合併後截圖在 repo 外 `evidence/lancer_skills_polish/`（LOG-053 補充）。2026-12-20 負責人試玩後 `R` 改切換式：按一下開始、再按停止、至少刺一次（`DEC-347` ⑧、LOG-053 補充），槍騎兵測試與 `verify_engine_skills` 通過，截圖在 repo 外 `evidence/lancer-r-toggle/`，待負責人再試玩。同日合併 master（含 #39 動作時間軸），身體圖層改跟 `BodyRoot`；`R` 冷卻改 4 秒（`DEC-347` ⑨），槍騎兵、引擎、動作時間軸與自動戰鬥測試通過。 |
| MOTION-1 | P1 | 技能動作時間軸引擎（方案 B 第一階段）：`skill_motion.gd`、BodyRoot、`plan_dash` 卡位、驗證、自動戰鬥距離；樣本躍擊與雙重打擊 | WP-011 | REVIEW | 負責人選定方案 B（`DEC-348`）。新增 `verify_skill_motion.gd` 104/104、`verify_motion_grip.gd`（六職業 2496 個姿勢與 origin/master 座標一致）；截圖 `tools/evidence/motion1/sheet.png`；試玩 `tools/play_skill_motion.cmd`。2026-12-20 審查修正三項必修（落點保護、開介面中止躍擊、弱參照）＋鏡頭跟隨，合併 #41～#46，`verify_skill_motion` 133/133。待負責人實機手感驗收，見 LOG-054 |
| MOTION-2 | P1 | 槍騎兵四招接上動作時間軸（方案 B 第二階段）＋ 72 張新動作格 | MOTION-1、WP-012 | REVIEW | 負責人核准（`DEC-361`）。Q 提膝伸展前衝、W 兩段蓄力、E 召風飄浮、R 兩種刺姿輪替；前搖、傷害、冷卻、自動戰鬥距離不變。`verify_lancer_skills_polish` 93＋60、`verify_skill_motion` 133、`verify_motion_grip`、新增 `verify_lancer_motion` 37 全過；截圖在 repo 外 `evidence/lancer-motion/`；試玩 `tools/play_lancer_motion.cmd`。見 LOG-068 |
| INPUT-F-01 | P1 | NPC 與傳送門改為「靠近按 F」互動，取消滑鼠點擊與右鍵互動 | — | REVIEW | 負責人拍板方案 1（`DEC-349`，修訂 `DEC-302` 操作表）。左鍵點 NPC／傳送門只移動；`F` 取角色身邊最近目標（`world_config.json` `interaction`：NPC 64、傳送門 72、距離差 < 8 px NPC 優先），範圍外只提示、不喝藥；只有焦點名牌顯示「[F] 動作」，木門／寶箱／核心祭壇用泡泡；右鍵不互動。新增 `tools/verify_f_key_interact.gd`，更新 `verify_input_bindings`、`verify_onboarding`、`verify_ux_and_six_jobs`、`verify_world_map_and_hub`、`verify_wild_maps`、`verify_camera_portal_scale`；試玩用 `tools/play_f_key_interact.cmd`。見 LOG-055 |
| PIXEL-SHARP-01 | P1 | 畫面清晰：整數倍率鏡頭與 2D 像素對齊（方案 A） | CAM-PORTAL-01 | REVIEW | 負責人拍板（`DEC-350`）。新增 `scripts/core/pixel_camera.gd`：zoom 依視窗算成整數倍率（1280×720 為 2 倍、1920×1080 為 3 倍，zoom 都是 3.0），改視窗或全螢幕時重算；開啟 2D 位置與頂點對齊；鏡頭依玩家內插位置取整並自帶平滑，走動不抖。頭頂文字、傷害數字、浮動文字、標籤底板改跟實際 zoom，改視窗或全螢幕時既有標籤與怪物名稱也會重繪。`verify_pixel_sharp.gd` 42/42（含 F 鍵泡泡與 BOSS 名稱）、`verify_camera_portal_scale.gd` 476/476、`verify_wild_monsters` 96/96、`verify_input_bindings` 53/53、`verify_onboarding` 163/163；`verify_basic_attacks` 216/217（影分身那項 master 同樣失敗）。試玩用 `tools/play_pixel_sharp.cmd`／`play_pixel_sharp_1080.cmd`。見 LOG-056 |
| MERCHANT-V2 | P2 | 商人統一重畫 v2 接入，商人改為與玩家同高（1.0×） | CAM-PORTAL-01 | REVIEW | 負責人核准（`DEC-351`）。9 張新圖（SHA-256 與正式歸檔一致）複製為 `assets/npc_merchants/merchant_v2_*.png`；星環城、地下城、天空之城、六村商人全數換圖（六村攤棚組合不再使用），1.0×、錨點 (32, 66) 對齊玩家腳底，名牌改用 DEC-349 格式、站在商人旁按 F 可選中；其他 NPC 不動。`verify_camera_portal_scale` 503/503、`verify_asset_integration` 319/319、`verify_onboarding` 163/163、`verify_world_map_and_hub` 143/143、`verify_safe_zones` 23/23，headless 載入無錯誤；截圖 `D:\dev\NewfoundExile\evidence\merchant_v2\`（repo 外），試玩用 `tools/play_merchant_v2.cmd`。見 LOG-057 |
| INSTRUCTOR-ALPHA-01 | P1 | 六村教官換成去半透修正版貼圖 | CAM-PORTAL-01 | REVIEW | 負責人核准（`DEC-352`）。六張 `instructor_*.png` 換成素材庫 `角色/NPC/村莊導師/村莊導師透明修正_2026-12-19/`，雜湊與來源一致；倍率、腳底、名牌、互動範圍不動。`verify_asset_integration` 337/337（新增 18 項：六張 48×56、半透明像素 0、腳底下緣 y=54；換回舊德魯伊圖時該項失敗 1225 px）、`verify_camera_portal_scale` 443/443（六村教官高度、腳底、名牌、碰撞盒）、`verify_ux_and_six_jobs` 17/17（教官轉職）、`verify_onboarding_assets` 23/23、`verify_f_key_interact` 43/43、`verify_pixel_sharp` 42/42（合併 master 28ff1053 後），headless `--quit` 與 `--import` 無錯誤；截圖（含舊圖對照）在 repo 外 `D:/dev/NewfoundExile/evidence/instructor_alpha/`，試玩用 `tools/play_instructor_alpha.cmd`。見 LOG-058 |

## 4. 星環新手教學

| ID | 優先級 | 交付 | 硬相依 | 狀態 | 驗收 |
|---|---|---|---|---|---|
| ONB-000 | P0 | 原型像素素材 | — | DONE | 23 張已由 Godot 讀取並與 PNG 比對 |
| ONB-001 | P0 | 場景資料、原野與六村 | ONB-000 | DONE | 九場景、碰撞、出生點、教官與傳送門 |
| ONB-002 | P0 | 點擊、移動與模態鎖定 | ONB-001 | DONE | 遠近點擊、按住左鍵、四方向與輸入鎖 |
| ONB-003 | P0 | 教學、對話、六村選單及黑幕 | ONB-002 | DONE | 操作、情境、動畫和小地圖 |
| ONB-004 | P0 | 轉場、生成與存檔 | ONB-003 | DONE | 傳送防連點、安全區、舊檔與重新開始 |
| ONB-005 | P0 | 教學與原玩法回歸 | ONB-004 | DONE | Godot 場景驗收及實際畫面 |

沿用 WORLD-001／003、ART-003 的長期規劃。各村可先介紹職業，轉職仍採既有祭壇規則。

## 5. 任務新增／拆分模板

```text
ID：<模組>-<編號>
優先級：P0/P1/P2
任務：一個可獨立驗收的交付
硬相依：
狀態：TODO / READY / IN_PROGRESS / REVIEW / BLOCKED / DONE
需求來源：GAME_SPEC.md 章節或 DEC-xxx
驗收：
- [ ] 正常流程
- [ ] 邊界或失敗流程
- [ ] 相關回歸／存檔
阻塞與解除條件：
實際證據：PROGRESS_LOG.md 紀錄 ID、測試路徑／commit（如有）
```

### SAFE-001-FIX｜2026-12-16｜REVIEW
PR #36：隔離測試存檔、逾時回報失敗、地下城野外 BOSS 排除安全區。 相關驗證通過，3 支既有戰鬥測試失敗，詳見 PROGRESS_LOG.md 的 SAFE-001-FIX。

### WILD-ANIM-07｜2026-12-20｜IN_PROGRESS
整合七隻怪物的待機、移動、攻擊與受擊，保留命中時間與死亡效果，驗證渲染及動作銜接。

### WILD-ANIM-07｜2026-12-20｜REVIEW
七隻動作已接入，五組回歸與視窗渲染通過。待負責人確認步態循環觀感。詳見 LOG-059、DEC-353。

### SK-WAR-SPIN-02｜2026-12-20｜IN_PROGRESS
劍士四技冷卻、旋風斬切換與自動施放實測。

### SK-WAR-SPIN-02｜2026-12-20｜REVIEW
六組分項共 779 項及視窗按鍵複測通過，待負責人確認手感。見 LOG-060、DEC-354。

### PLAY-WAR-F6-07｜2026-12-20｜IN_PROGRESS
劍士試玩 F6 一次召喚新版七種怪物各一隻，驗證技能命中與重召。

### PLAY-WAR-F6-07｜2026-12-20｜REVIEW
七怪召喚、重召、受擊及 W 提前停止驗證通過，待試玩確認。見 LOG-061。

### WP-013｜2026-12-20｜IN_PROGRESS
審查 `劍士動作修正版` 並於旁建立 `劍士動作修正版_v2` 修復女劍士 3 處姿勢與裁切問題，匯入普攻粉紅三段連斬、Q 藍白 33 幀橫掃、W 12 向金色旋風斬與 12 幀怪物受擊特效並完成遊戲內接線與實機截圖驗證。

### WP-013｜2026-12-20｜REVIEW
女劍士 3 處異常已於 `劍士動作修正版_v2` 修復並覆查通過（原檔未動），4 組動作與特效完整匯入並通過 11 組回歸驗證與 Forward+ 12 張實機截圖目視驗收，待負責人試玩確認手感。見 LOG-062、DEC-355、ART-WP013-01。

### WP-014｜2026-12-20｜IN_PROGRESS
依實機試玩回饋放慢劍士普攻三段、Q 拔劍橫掃與 W 旋風斬節奏（同步命中與判定），將 W 旋風斬全面轉為順時針並恢復 216 px 外圈旋風疊加 2 倍增亮金色內圈刀光。

### WP-014｜2026-12-20｜REVIEW
劍士三組動作放慢、W 雙層順時針旋風特效與判定同步皆已完成，11 組回歸測試全數 0 failures 並通過 `wild_red_rock_1` Forward+ 8 張實機截圖目視驗證，待負責人實機試玩複驗。見 LOG-063、DEC-356。

### WP-015｜2026-12-20｜IN_PROGRESS
重做男女劍士四向 Q 拔刀橫掃 33 幀連續補間動作（消除靜止重複格，補齊拔刀出鞘至揮擊收招過程）並將 W 外圈 216 px 火焰收束至貼近刀鋒位置。

### WP-015｜2026-12-20｜REVIEW
`劍士動作修正版_v2` 男女四向 Q 拔刀橫掃已升級為 12 組完整姿勢＋33 幀連續補間並與 33 幀藍白特效 1:1 鎖步（`body_clip_hit_frame = 12`、`body_clip_hit_hold_sec = 0.0`），W 外圈火焰已收束為 `scale: 0.48` 緊貼刀尖；11 組回歸測試全數 0 failures 並通過 Forward+ 13 張實機截圖目視驗證，待負責人試玩確認。見 LOG-064、DEC-357。
### NIN-V78｜2026-12-21｜REVIEW
忍者 v78 普攻、Q、W、E、R 與分身連動 11 組演出接入，自動測試與男女實機逐格截圖通過，待負責人試玩確認與美術校稿（A-046）。見 DEC-358、LOG-065。

### WP-NIN-01｜2026-12-21｜REVIEW｜男劍士普攻與忍者冷卻
男劍士四向三段普攻與忍者四技冷卻減半。Godot 4.7.2 七組測試共 1,067 項通過，待實機美術與手感確認。見 DEC-359、LOG-066。

### TOOL-004｜2026-12-22｜REVIEW｜AI 規則與素材庫路徑更新
素材庫路徑改為 `D:/dev/遊戲素材`，修正 `CLAUDE.md` 過時說明，必讀文件改為只讀相關段落，證據改存 repo 外。見 DEC-360、LOG-067。

### MOTION-2｜2026-12-20｜IN_PROGRESS
槍騎兵四招接上動作時間軸（方案 B 第二階段），匯入 72 張新動作格。

### MOTION-2｜2026-12-20｜REVIEW
槍騎兵、動作時間軸、握持與新增 verify_lancer_motion 測試通過，實機截圖在 repo 外。待負責人試玩手感（tools/play_lancer_motion.cmd）。見 LOG-068、DEC-361。

### MOTION-2｜2026-12-20｜REVIEW（審查修正）
Q 手動射程與 Q/E/W 走路鎖時序改回與 base 相同，W 命中後前衝保留；測試補齊。見 LOG-068、DEC-361。

### CLEAN-002｜2026-12-22｜REVIEW｜精簡第二批：證據截圖搬出 repo
`tools/evidence/` 234 個檔（約 103 MiB）搬到 `D:/dev/NewfoundExile/evidence/`，雜湊全部相符後從 repo 移除；三支截圖腳本的預設輸出改到同一處。待負責人確認。見 DEC-362、LOG-069。

### CLEAN-001｜2026-12-22｜REVIEW｜精簡第一批：舊美術、死函式與退役工具
刪除 934 個沒有引用的檔（約 3.0 MB）與 8 個死函式，機器人用的舊職業圖保留。全套測試沒有新增失敗。待負責人確認。見 DEC-363、LOG-070。

### ENH-001～003｜2026-12-22｜REVIEW｜強化石掉落、強化交易與 `O` 鍛造介面
三條強化規則已由負責人核准（BOSS 不保底、單格 999 顆、+31 起每級 +10% 不設上限）；分解另案處理。施放中開視窗強化已有自動測試。待負責人試玩 `tools/play_forge.cmd`。見 DEC-364、LOG-071。

### SKY-DUAL-03｜2026-12-22｜REVIEW｜單人雙城地圖
已建置對角浮島與環城水道，格網與橋口驗證通過。待負責人確認兩城畫面與動線，停在階段 3。見 DEC-365、LOG-072。

### SKY-DUAL-03｜2026-12-22｜DONE｜負責人確認雙城地圖
### SKY-DUAL-04｜2026-12-22｜REVIEW｜第一城練功與帳號解鎖
區號 5～8 的出生與脫戰、擊殺歸屬、風晶提示、帳號保存與隔離已驗證。待確認後才開始階段 5。見 LOG-073、DEC-366。

### SKY-GARDEN-01｜2026-12-23｜DONE｜雙城皇家花園整合（A-047、DEC-367）
噴泉與花壇碰撞、長椅坐下、橋口淨空、雙城花色與 8 種動態已接入並通過自動測試。負責人已試玩並確認完成。見 LOG-075、LOG-076。

### SKY-GARDEN-02｜2026-12-23｜READY｜雙城皇家花園第二輪美術修整

第一輪 SKY-GARDEN-01 維持 DONE。Claude 依[正式規格第二輪美術修整](SKY_ROYAL_GARDEN.md)依序處理平台與天馬、花壇與服務區、雙城光影、外緣與動態，最後提交同視角對照及回歸結果。先沿用 A-047。見 DEC-368、LOG-077。

### SKY-GARDEN-02｜2026-12-23｜REVIEW｜第二輪美術修整已實作
五階段完成，自動測試與同視角對照已交付，待負責人試玩及美術確認。見 LOG-078、DEC-369。

### SK-CD-HALF-02｜2026-12-23｜REVIEW｜四職技能冷卻減半
槍騎兵、機械師、德魯伊、魔法師 16 招冷卻減半，26 招冷卻有自動測試核對。待負責人試玩確認平衡。召喚物在場率與前後實測傷害未量測。見 LOG-079、DEC-370。

### SK-CD-HALF-02｜2026-12-24｜REVIEW｜審查後修正
蔓藤地獄對 BOSS 每次施放只束縛 3 秒，並修正審查提出的測試、訊息與基準工具。待負責人試玩確認。見 LOG-079 補記、DEC-370。

### SHIELD-001｜2026-12-24｜REVIEW｜所有角色基礎護盾
玩家與 AI 冒險者各 5 層護盾，相關測試 13 支通過。整套測試沒跑完、獨立驗收沒做，負責人同意先合併。待負責人試玩確認手感與平衡。見 LOG-080、DEC-371。

### SHIELD-001、SK-CD-HALF-02｜2026-12-24｜REVIEW｜合併後驗證
兩項都已合併。整套 56 支中 51 支通過，5 支失敗是已知項目或計時波動。護盾依 DEC-371 自訂的 8 項驗收通過，原規劃清單未核對。待負責人試玩，並決定 AI 冒險者要不要也有 0.72 秒受擊無敵。見 LOG-081。

### SHIELD-001、PERF-TEXT-01、TEST-PERF-01｜2026-12-24｜REVIEW｜AI 冒險者受擊無敵與失敗測試修正
冒險者擋下一擊後有 0.72 秒無敵。登記系統中文字型，介面大幅加快。計時測試改為換算基準電腦時間。待在 Windows 確認字型外觀與測試結果。見 LOG-082、DEC-372、DEC-373。

### AFX-001～003｜2026-12-24｜REVIEW｜未鑑定裝備、放大鏡與潛能
怪物掉落的裝備帶有潛能，部分需用放大鏡鑑定。`verify_appraisal` 64 項通過，整套 58 支中 57 支通過，另 1 支在未修改的 master 上同樣失敗。待負責人試玩並確認平衡。潛能重鑄與裝備分解尚未實作。見 LOG-088、DEC-379。

### DRU-VIS-01｜2026-12-24｜REVIEW｜德魯伊四招視覺規格
依技能動作資料夾逐招核對四向動作、獨立特效、合成示意與分鏡。
規格 §4.3 的 16 個圖檔已通過解碼與引用檢查。待人工確認演出與野狼規則。程式尚未切換 W、E。見 LOG-083、DEC-374、A-257。

### DRU-VIS-02｜2026-12-24｜REVIEW｜W 野狼移動、攻擊與特效
已補野狼移動、攻擊、踏葉、咬合與合成示意及分鏡，待確認正式方向與戰鬥規則。見 LOG-084、DEC-375、A-258。

### DRU-VIS-03｜2026-12-24｜REVIEW｜德魯伊透明特效重新合成
四招與野狼追擊、移動、命中、撲空共 8 段示意及 8 張分鏡。28 項媒體檢查通過，待人工確認視覺效果。見 LOG-085、DEC-376、A-259。

### DRU-VIS-04｜2026-12-24｜REVIEW｜女德魯伊造型與動作對照
女角四向施法、八向基礎動作及造型對照已納入 §4.3。待確認髮辮遮擋與 R 北向獸首邊緣。見 LOG-086、DEC-377、A-260。

### DRU-VIS-05｜2026-12-24｜REVIEW｜女德魯伊全身一體化修正
改用全身圖完成八向動作與四招示意，待確認造型與動作連貫性。見 LOG-087、DEC-378、A-261。

### DRU-SK-01｜2026-12-24｜REVIEW｜男德魯伊四招實作

硬相依 DRU-VIS-03。W 召喚野狼、E 神聖守護對調，接上男角四向動作、14 組特效與野狼追擊、撲咬、撲空。DEC-381、A-262、LOG-091。測試 `verify_druid_skills.gd`。野狼依試玩意見改為一次 3 隻、最多 12 隻並提高 HP（DEC-389、LOG-103、LOG-105），待確認 HP 與攻擊數值。女角四招已由 DRU-WALK-01 接入。本項取代第 1 節 `SK-DRU-03`、`SK-DRU-04` 的舊技能內容。

### DRU-VIS-06｜2026-12-24｜REVIEW｜男女德魯伊共用特效
四招共用男版人物光效與 A-259，待審杖尖、掌心和獸首邊緣。見 LOG-089、DEC-380、A-263。

### DRU-WALK-01｜2026-12-24｜REVIEW｜德魯伊動作改用素材庫新版

走路由每方向 6 格改為 21 至 34 格。同時更新男角普攻，以及女角普攻、倒地、待機、立繪與四招。試玩後統一身高並放大，男角背面走路的顏色對齊站姿。女角南向四招已換成定稿圖，女角站姿改用走路圖的風格（DEC-390、LOG-106），四招、普攻、跳躍與倒地修成相同造型（DEC-391、LOG-107、LOG-113）。見 LOG-092、LOG-093、LOG-103、LOG-104、DEC-382、DEC-383、DEC-389、A-264。待負責人在 Windows 確認動作手感與女角走路造型。

### DRU-VIS-07｜2026-12-25｜DONE｜女德魯伊南向施法定稿
負責人已確認南向四招。素材庫與 §4.3 同步完成，遊戲圖集的南向已在 LOG-104 換成定稿。見 LOG-101。

### SHIELD-001｜2026-12-25｜REVIEW｜護盾與受擊無敵的平衡模擬
3,504 場模擬顯示 Lv.10～60 偏簡單，受擊無敵影響很小，層數影響較大。負責人選擇護盾 5 層改 3 層，無敵維持 0.72 秒，已套用。待負責人試玩確認難度。Lv.10～30 隊伍太簡單需另外調整怪物，尚未開始。見 LOG-100、LOG-102、DEC-388。

### PIXEL-SHARP-02｜2026-12-24｜REVIEW｜介面文字缺筆畫與角色像素不均

介面文字改平滑取樣，角色、怪物、NPC 改用像素均勻的材質（`DEC-385`）。待負責人在 Windows 上實機確認。見 LOG-097。

### HD-CHAR-01、HD-MON-01｜2026-12-25｜REVIEW｜角色與怪物高清圖

六職業與初心者的持武器動作、技能動作，以及 16 種野外怪物與 BOSS 改用 2 倍圖（`DEC-386`、A-HDCHAR-01、A-HDMON-01）。男德魯伊與各職業空手動作已補上，女德魯伊已補上（LOG-114）。待負責人實機確認。見 LOG-098、LOG-099、LOG-108。

### HD-MAP-01｜2026-12-25｜REVIEW｜赤岩峽谷 I 高清地圖試看

負責人已決定全部地圖都換，其餘見 HD-ART-01（`DEC-387`、A-HDMAP-01）。見 LOG-099。

### HD-ART-01｜2026-12-25｜REVIEW｜其餘圖片全部改用高清圖

全部野外地圖、村莊、主城、地磚、物件、NPC、召喚物、史萊姆與技能特效改用高清圖（`DEC-392`、A-HDART-01）。待負責人在 Windows 確認畫面與流暢度。見 LOG-114。

### STAT-004｜2026-12-26｜DONE｜角色能力值隨等級成長

各職業每級自動增加五項能力值，自由點數不變，能力值表顯示等級加成。負責人試玩通過。見 LOG-116、LOG-117、DEC-398。

### AFX-001～003｜2026-12-24｜DONE｜負責人試玩通過
負責人試玩後表示「測試完畢，潛能可以合併」，PR #67 已合併。平衡未另外討論。

### AFX-004、DIS-001｜2026-12-24｜REVIEW｜潛能重鑄與裝備分解
`O` 鍛造介面後兩個分頁可用。規格沒寫明的做法列在 DEC-384，待負責人確認。可用 `tools/play_forge.cmd` 試玩。見 LOG-094。

### WAR-WALK-01｜2026-12-25｜REVIEW｜男劍士走路與待機改用新版皇室劍士

由素材庫新版皇室劍士走路影片與 2K 靜態圖產出四向 24 格透明走路與待機（北向披風校色為白底金紋、西向鏡像東向），打包至 `assets/characters/v2/warrior/male_sword_motions/` 並透過 `weapon_hold_styles.json` 的 `motion_frames` 接入。女劍士及劍士普攻／技能動作暫維持現況，待後續另行調整。見 LOG-124、DEC-393、A-266。待負責人在 Windows 實機確認走路手感與外觀。

### WAR-ATK-01｜2026-12-25｜REVIEW｜男劍士普攻三段連斬改用皇室劍士紅金烈焰斬

參考 `Gemini_Generated_Gif_74ad83b0d7bb61f9.gif` 完成去背、火焰半透明反混合與三段切分（11／10／7 格，命中格 `[5, 2, 2]`），打包至 `assets/characters/v2/warrior/male_sword_motions/combo.png` 接入男劍士普攻。西向鏡像東向，南／北向原暫用東向，2026-12-28 已換上專屬圖。見 LOG-118、DEC-394、A-267。待負責人實機確認連斬節奏與特效。

- 2026-12-25 追加（LOG-119、DEC-395）：第 3 段連斬後新增 `combat_config.json` 可調停頓冷卻 `warrior_combo_finish_cd_sec: 1.6`，形成明確三段中斷感；`verify_core_config`、`verify_warrior_actions_v2`、`verify_basic_attacks` 全過，待負責人實機確認。

- 2026-12-25 追加（LOG-120、DEC-396）：三段連斬頓點由 `1.60 s` 調為 `0.88 s`（收招後頓約 0.32 秒），並將男劍士四方向待機升級為 12 格戰鬥待命微蹲呼吸＋持劍微晃＋披風微風動畫（東／西向無縫銜接普攻起手）；7 支驗證測試全數 PASS，待負責人實機確認。

- 2026-12-25 追加（LOG-121、DEC-397）：男劍士第 3 段動畫時長對齊 0.88 秒頓點、尾格定格約 0.36 秒不閃回待機，且命中後收勢期間移動可即時打斷轉入走路；`verify_warrior_actions_v2`（27/27）與 `verify_basic_attacks`（209/209）全過，待負責人實機確認。

- 2026-12-25 追加（LOG-122、DEC-399）：第 3 段重斬起手放慢至 `0.24 s`、總長 `1.05 s`、影格權重 `[5, 5, 7, 6, 5, 5, 12]`、傷害倍率調為 **1.6 倍**（擊退 1.25 倍＋命中微震動）；三項測試全數 PASS，待負責人實機確認並補齊南／北向揮劍素材。

- 2026-12-26 追加（LOG-123、DEC-400、A-268）：合併最新 `origin/master`（含 3 層護盾與全高清系統 `HD-CHAR-01`/`HD-ART-01`），修正撞號編號；補齊 `male_sword_motions` 2× 原生高清圖集（200 張、`SETS=63`）、匯入新版男劍士皇室立繪、修正女劍士第 3 段收招閃回待機與男劍士 AI 冒險者普攻切回舊造型；16 支測試（含 `verify_hd_character` 1,514/1,514、合計 6,037 項）0 失敗，Forward+ 實機截圖目視通過，待負責人實機確認並補齊後續 P2 新美術。

- 2026-12-28 追加（LOG-127、DEC-403、A-269）：四個方向的三刀統一為同一套畫風（南、北向專屬圖，東向重畫、西向鏡像），並修正高清角色圖重新載入後縮小的錯誤。待負責人試玩四個方向的手感。
- 2026-12-28 再追加（LOG-128、DEC-404、A-270）：三刀改為右到左、左到右、右到左大範圍橫掃，修正追擊時的卡頓，站姿改用與攻擊相同的畫風。待負責人試玩手感。走路圖畫風不同，列為待補。
- 2026-12-29 追加（LOG-143、DEC-421、A-271）：四方向三刀統一、第三刀後約 0.3 秒接第一刀，走路、跳躍、死亡重畫成同一造型。待負責人試玩。空手的站、走、跳仍為舊造型，列為待補。


### STAT-005｜2026-12-28｜DONE｜每點防禦由 +1 改為 +5

讓防禦值得配點。負責人於 2026-12-28 同意合併。見 LOG-125、DEC-401。

## TOOL-005｜代理工作規則（2026-12-28）

IN_PROGRESS → REVIEW。驗收唯讀不寫入、指定修改不自選題、自主接續依相依與優先級選題。見 LOG-126、DEC-402。

- TOOL-005 追加（IN_PROGRESS）。在 PR #77 補上多代理分工、自主試玩修正與長時間任務交接。
- TOOL-005 追加（REVIEW）。三項規則已寫入，見 LOG-126 與 DEC-402 補記。
- TOOL-005（REVIEW）。PR #77 已納入 L0 至 L3 分級與同一目標跨 ID 規則，見 DEC-402、LOG-126。

### WILD-ANIM-09｜2026-12-28｜REVIEW｜小熊、梅花鹿動作與重鑄石圖示

兩隻的待機、走路、攻擊、受擊、死亡與高清圖已接入，A-265 圖示已接入。待負責人試玩。見 LOG-129。

### AFX-005｜2026-12-28｜REVIEW｜刪除沒有作用的潛能

四種元素抗性已刪除，舊裝備讀檔時換成其他潛能。待負責人確認舊裝備的處理方式。見 LOG-132、DEC-408。

### SFX-001｜2026-12-28｜REVIEW｜第一批音效

打擊、受擊、護盾、走路、死亡、升級有聲音，系統選單可調音量。待負責人試聽。見 LOG-134、DEC-410。

### PROG-001、BOSS-RWD-001｜2026-12-28｜REVIEW｜升級速度與 BOSS 報酬

升級改為約 20 小時到 Lv.100。BOSS 血量與報酬已由 BOSS-FIGHT-001 重新調整。待負責人試玩。強化累積過快已由 ENH-004 處理，Lv.126 以上缺少練功圖待決定。見 LOG-133、DEC-409、DEC-411。

### ENH-004｜2026-12-28｜REVIEW｜強化上限等於裝備等級

已超過上限的舊裝備保留原樣。待負責人試玩。見 LOG-135、DEC-412。

### SHIELD-002、BOSS-FIGHT-001、ENH-005｜2026-12-28｜REVIEW｜護盾回復、BOSS 戰長度、一轉新手武器

護盾要 10 秒沒被打中才補滿。BOSS 至少打 5 分鐘。一轉前先確認並退還舊存檔的強化材料。待負責人試玩。見 LOG-136、DEC-413、DEC-414。

### BAG-001、SHOP-001｜2026-12-28｜REVIEW｜背包 240 格、5 分頁與批次販賣

驗收：舊存檔道具不遺失、5 頁可搬移、批次販賣不重複結算、鎖定的不會賣掉。自動測試通過，待負責人試玩（`tools/play_bag.cmd`）。取代 BASE-09 的 32 格。見 LOG-138、DEC-415。

### WILD-ANIM-10、HD-MON-02｜2026-12-29｜REVIEW｜五隻小怪死亡動作、六隻小怪高清圖

野猴兩種、魔法書、小精靈、小骷髏的死亡動作已接入，六隻小怪的高清圖改用原圖細節。待負責人試玩。見 LOG-141。

### BOSS-BANDIT-01｜2026-12-29｜REVIEW｜山賊頭目全套動作與必殺

可怕的山賊頭目已在營寨與輿圖副本蒼風古寨登場，必殺「狂風陀螺斬」依規格完成。待負責人試玩手感與數值。見 LOG-142、DEC-420。大型機器人等負責人看過效果再決定。

### BOSS-MECH-01｜2026-12-30｜REVIEW｜大型機器人全套動作與必殺

不受控的多功能大型機器人已在機樞反應廣場與輿圖副本齒輪機庫登場，必殺「機群與飛彈齊射」依規格完成。待負責人試玩手感與數值。見 LOG-144、DEC-424。

### BOSS-MECH-02｜2026-12-30｜REVIEW｜機器人的普攻改成飛彈（試做）

大型機器人與不受控的機器人的普攻改為會飛行、會爆炸的飛彈，看得到落點，走開就能避開。待負責人看過試做效果。見 LOG-145、DEC-425。

### ART-ITEM-HD-01｜2026-12-29｜REVIEW｜11 項小道具 2× 高清手繪圖示正式換裝與補齊

全部 11 項小道具（3 補給消耗品、5 功能／鍛造／終局道具、3 舊版程式佔位材料）換裝為統一高清手繪風格，同步提供 1×（`256×256`）與 2× 高清（`512×512`，`assets/hd/icons/v2/*.res`）並通過全套回歸與高清對齊測試。待負責人實機試玩目視確認。見 `LOG-147`、`DEC-422`、`A-272`。

### LOGIN-UI-02｜2026-12-29｜REVIEW｜登入與創角介面全面升級（方案 B、警示紅刪角、系統設定）

導入像素主視覺 `assets/ui/title_backdrop.png`，改為兩段式「標題主畫面 → 三格角色大廳」（方案 B），刪除角色按鈕改為警示紅色並加強高階角色刪除確認警示；新增共用系統設定視窗（按鍵重綁、減少特效靜態模式、全螢幕）、動態角色卡精靈、天空之城進度徽章、雙擊／鍵盤操作，以及創角頁放大武器預覽、職業定位與三按鈕保留（返回選角／建立並回大廳／創角並立即出發）。待負責人實機體驗確認。見 `LOG-148`、`DEC-423`、`A-273`。

### WAR-V2-01｜2026-12-30｜REVIEW｜劍士新四招（炎龍斬、次元裂斬、聖劍裁決、雷神劍）

男劍士四方向專用動作與特效已接入。合併前要有 Codex 程式碼審查與負責人試玩同意（`tools/play_warrior_v2.cmd`）。女劍士的四招圖另外接入，在那之前沿用普攻動作。見 LOG-149、DEC-426、A-274。

### WAR-FEM-01｜2026-12-30｜DONE｜女劍士皇室全動作與四招

女劍士四方向的基本動作與四招已接入，節奏與特效同男劍士（LOG-150、DEC-427、A-275）。Codex 額度用完，依負責人指示由 Antigravity 審查，發現已核對並修正；負責人 2026-12-30 同意合併（PR 93）。試玩：`tools/play_warrior_v2.cmd`，F7 換性別。

### TOOL-006｜2026-12-30｜REVIEW｜素材庫索引與職業總覽圖

素材庫用 `素材索引.json` 標示遊戲現用的圖，四支職業匯入工具改用它查路徑（LOG-151、DEC-428）。待程式碼審查。搬動素材庫資料夾是下一階段，要先得到負責人同意。
