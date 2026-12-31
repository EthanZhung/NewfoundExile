# ChatGPT 美術生成與 Antigravity 整合規範

## A-047｜天空之城皇家花園（素材已接入，待美術確認）

2026-12-23：57 張圖已接入 `assets/sky_city/royal/`，見 LOG-075。坐姿為單張靜態圖，起身過渡動作尚未製作。

依[雙城定案圖與驗收規格](SKY_ROYAL_GARDEN.md)製作。先核對雙城既有地磚、風晶、燈具、植栽與角色動作，能沿用者優先沿用。參考圖不當作遊戲圖集。

| 組別 | 交付需求 |
|---|---|
| 共用場景 | 雙層噴泉與風晶分層，四向弧形花壇區分石槽與可穿越花草，涼亭拱門、長椅、左右天馬與基座 |
| 服務區 | 補給商人商品與招牌、旅行 NPC 地圖、望遠鏡、行李與路牌，小型道具避開名牌 |
| 角色 | 核對各可玩角色面向噴泉的坐姿、起身銜接及椅面對位 |
| 雙城變體 | 藍白與粉紫花材、燈光、水色、蝴蝶、花瓣與光粒。依專章核對水流、風晶、植物和天馬羽翼等 8 種動態 |

## 1. 分工與原則

- ChatGPT：依核准的風格基準與個別素材規格產生原創圖像、必要變體；不代替程式實作。每輪僅生成已確認的素材或批次。
- Antigravity：從實際專案確認尺寸、引擎匯入設定、透明背景、視角、碰撞與動畫規格；建立素材需求 ID、占位素材、UI/場景實作及驗收，提供給 ChatGPT。不可宣稱已獲得尚未交付的圖像。
- 專案負責人：核准風格、方向及每批素材；若圖像不合格，回到對應素材 ID 迭代，不任意修改程式結構。
- 美術生成與程式開發可並行；程式先採有辨識度的暫代圖（標 `PLACEHOLDER`），素材到位後依 ID 替換，不重寫遊戲邏輯。不能假定圖片可直接作為碰撞、導航、動畫或可編輯 UI。

## 2. 風格基準（ART-001 必須先完成）

從既有遊戲截圖與素材抽取下列規格。尚未確認者不得猜測後直接批量產圖：

| 項目 | 狀態 | 請 Antigravity 取得／填寫 |
|---|---|---|
| 2D/3D、視角、鏡頭 | 待確認 | 既有遊戲截圖、場景設定 |
| 美術風格 | 待確認 | 像素畫/手繪/其他、角色比例、線條及光影 |
| 目標解析度、UI 縮放 | 待確認 | 遊戲畫面與介面設計尺寸 |
| 道具圖示尺寸、邊界 | 待確認 | 實際像素尺寸、留白與透明背景規格 |
| 地圖與 tile 規格 | 待確認 | 地圖單位、格子尺寸、圖層、接縫與 anchor |
| 角色/怪物動畫 | 待確認 | 朝向、格數、每格尺寸、動作、pivot、畫格一致性 |
| 色盤、字體、品質表現 | 待確認 | 既有色盤、對比、古代效果減量模式 |
| 檔案格式及匯入流程 | 待確認 | 專案的 PNG/其他格式、縮放/壓縮/filter 及目錄規則 |

核准一張風格基準圖／參考截圖與色盤後再批次產圖。若現有遊戲已有合格素材，優先復用。風格基準的版本須與後續素材綁定。

## 3. 素材需求與交付

狀態 `TODO` 表示是否需新生成尚待盤點；若已有可用素材，改標 `REUSED` 並記錄路徑。地圖地名為建議暫名。實際像素尺寸需先完成 ART-001；素材數量為概念需求，非引擎規格。

| 素材 ID | 名稱/內容 | 對應任務 | 交付要求 | 狀態 |
|---|---|---|---|---|
| A-001 | 風格基準：遊戲場景＋道具＋UI 參考 | ART-001 | 一致視角、色盤、比例與線條 | TODO |
| A-010 | 戰士大劍（含大斧、大錘） | ART-002 | 獨立圖示、清楚剪影、透明背景 | INTEGRATED（`res://assets/weapons/v2/warrior_{greatsword,greataxe,warhammer}.png`＋`weapon_grips.json`） |
| A-011 | 忍者匕首（含飛鏢） | ART-002 | 同一視角與尺度 | INTEGRATED（`res://assets/weapons/v2/ninja_{dagger,shuriken}.png`＋`weapon_grips.json`） |
| A-012 | 槍騎兵長槍（含長矛） | ART-002 | 同一視角與尺度 | INTEGRATED（`res://assets/weapons/v2/lancer_{lance,spear}.png`＋`weapon_grips.json`） |
| A-013 | 機械師現代射擊武器（手槍、火炮、衝鋒槍） | ART-002 | 同一視角與尺度 | INTEGRATED（`res://assets/weapons/v2/mechanist_{pistol,cannon,smg}.png`＋`weapon_grips.json`） |
| A-014 | 德魯伊短杖與長杖 | ART-002 | 同一視角與尺度 | INTEGRATED（`res://assets/weapons/v2/druid_{wand,staff}.png`＋`weapon_grips.json`） |
| A-015 | 魔法師魔法書與魔法球 | ART-002 | 同一視角與尺度 | INTEGRATED（`res://assets/weapons/v2/mage_{grimoire,orb}.png`＋`weapon_grips.json`） |
| A-016 | 強化石 | ART-002 | 道具圖示，易與其他礦石區分 | INTEGRATED（`PixelArt` 鍵值 `item_enhancement_stone`；ENH-001 起作為道具「強化石」的圖示，用於地面掉落、背包與鍛造介面） |
| A-017 | 放大鏡 | ART-002 | 道具圖示，辨識度高 | INTEGRATED（`PixelArt` 鍵值 `item_appraisal_magnifier`；AFX-002 起作為道具「放大鏡」的圖示，用於地面掉落、背包與商店） |
| A-018 | 輿圖 | ART-002 | 原創卷軸/地圖道具圖示 | INTEGRATED（`PixelArt` 鍵值 `item_dungeon_atlas` 已註冊，已接入輿圖副本，LOG-130） |
| A-019 | 七品質框、圖示或特效參考 | ART-002 | 程式套色優先；古代含靜態及低動態方案 | INTEGRATED（`assets/icons/quality/`，ART-UI-01；古代漸層色帶與遮罩未使用） |
| A-020 | 大地圖底圖 | ART-003 | 中央主城、周邊六區、放射道路；不含烙印文字 | TODO |
| A-021 | 星環城主城 | ART-003 | 原創環形城牆及中心廣場概念／分層素材 | TODO |
| A-022 | 赤岩高原及鐵誓營地 | ART-003 | 戰士區域，岩石與鍛造 | TODO |
| A-023 | 幽影林地及暮影聚落 | ART-003 | 忍者區域，夜林與隱蔽道路 | TODO |
| A-024 | 蒼風草原及風矛前哨 | ART-003 | 槍騎兵區域，草原與旗幟 | TODO |
| A-025 | 齒輪荒原及銅輪工坊 | ART-003 | 機械師區域，工業遺跡與工坊 | TODO |
| A-026 | 翡翠森境及古木庇護所 | ART-003 | 德魯伊區域，古木與自然 | TODO |
| A-027 | 星輝群峰及星塔村 | ART-003 | 魔法師區域，星光、水晶、魔法塔 | TODO |
| A-028 | 地圖圖標 | ART-003 | 玩家、避難所、職業、主城、入口、道路標記；可由程式繪製 | TODO |
| A-041 | 手持版武器圖（`_held`） | WP-003 | 每把武器一張 96×96 透明 PNG，與 v2 角色同像素密度（不縮放）、1px 深色描邊、左上光源；朝上武器握柄中段在 (48,72)、槍械朝右握把在 (40,52)、法書／法球／飛鏢中心在 (48,64)；不畫手與陰影；放 `assets/weapons/v2/held/<icon_key>_held.png`，未提供時沿用背包圖示 | TODO |
| A-042 | 持武器動作組（第一組：忍者短劍） | WP-004 | 每職業每種武器類型一組：待機／走路／跳躍／揮砍 × 8 方向 × 6 格 × 男女，640×576 透明 PNG，腳底 y≈508～510、角色大小與舊版一致；放素材庫 `角色/職業角色/<職業>/動作/<武器><動作>/<男|女>/<方向>/01～06.png`，以 `tools/import_armed_sets.py` 匯入。忍者短劍已交付（384 格）；其餘職業待排程 | 部分 DONE |
| A-043 | 8 種一般怪的動畫 | WILD-MON-01 | 野猴兩種、魔法書、小精靈、梅花鹿、小熊、機器人、黑衣人目前各只有一張圖，以程式做跳動／飄浮／前撲代替。需比照蒙面刀客：待機／移動／攻擊／受擊／死亡各 4 格，朝右，透明 PNG | 部分完成：梅花鹿、小熊五組動作已接入（WILD-ANIM-09）；機器人與黑衣人（第二版）五組動作已接入（WILD-006A、WILD-005A）；野猴兩種、魔法書、小精靈的死亡動作已接入（WILD-ANIM-10），八種都已完成 |
| A-044 | 3 隻野外 BOSS 與學徒小骷髏的動畫 | WILD-MON-01 | 不死的骷髏魔法師、不受控的多功能大型機器人、可怕的山賊頭目與學徒小骷髏只有單張圖，尚未放進遊戲。需比照黑猩猩、巨熊、刀客 BOSS 的動作組，含必殺技動作 | 部分完成：骷髏魔法師六組動作已接入（WILD-002B）；學徒小骷髏先用素材庫單張專用圖；山賊頭目全套動作已接入（BOSS-BANDIT-01）；大型機器人全套動作已接入（BOSS-MECH-01）。全部完成 |
| A-045 | 六區 18 張野外地圖（每張 1664×928 地面圖＋前景遮擋＋格網 JSON） | PR-19 | 完整提示詞、尺寸、格網格式與自我檢查見 `docs/ART_PROMPTS_WILD_MAPS.md`；先做樣板「赤岩峽谷 I」，通過後再做其餘 17 張 | 交付中：素材庫已有赤岩峽谷 I、星輝群峰 3 張（2026-12-12 22:40），赤岩峽谷 I 已接入（WILD-001A），星輝群峰 3 張已接入（WILD-002A），翡翠森境 3 張已接入（WILD-003A），幽影林地、蒼風草原、齒輪荒原共 9 張已接入（WILD-004A～006A）；赤岩高原還缺 2 張 |
| ART-WP005-01 | 劍士持劍走路／跳躍／待機（男女 8 方向 × 6 格） | WP-005 | 素材庫劍士僅「揮劍」有劍，走路／跳躍為空手，遊戲中會在持劍與空手間切換；請依揮劍同一把劍補齊走路、跳躍（可另加待機），規格同 A-042（640×576 透明 PNG、腳底 y≈508～510）；放 `角色/職業角色/劍士/動作/<性別>/<動作>/<方向>/01～06.png`。另：槍騎兵（長槍）、機械師（槍械）尚無持武器素材，浮動圖層隱藏後看不到武器，建議一併規劃 | 已匯入（WP-006，2026-12-12），待實機目視 |
| ART-WP006-01 | 劍士持劍死亡（男女 8 方向 × 6 格） | WP-006 | 素材庫目前只有東向男女各 6 格樣板（`素材盤點/持武器檢查_2026-12-12/劍士持劍倒下樣板`），尚待負責人確認。遊戲倒下時仍為空手。規格同 A-042，放 `劍士/動作/<性別>/持劍死亡/<方向>/` | TODO |
| ART-WP006-02 | 槍騎兵、機械師持武器待機（男女 8 方向 × 6 格） | WP-006 | 素材庫沒有這兩組；目前以跳躍／射擊第 1 格靜態代替，站立時不會呼吸擺動。放 `<職業>/動作/<性別>/持槍待機/<方向>/` | TODO |
| ART-WP006-03 | 持武器動作的影格一致性修圖 | WP-006 | 目視發現，不影響使用：①女機械師東／西向的跳躍與死亡，槍比走路／射擊大且舉平，倒地後仍舉槍；②男槍騎兵北向突刺第 4 格整體偏淡；③女槍騎兵東南／西南向突刺第 4 格身形被橫向拉寬；④女槍騎兵東／西向死亡最後兩格比前面小 | TODO |
| ART-WP006-04 | 各武器專屬持武器動作組 | WP-006 | 劍士戰斧／戰鎚、槍騎兵長矛、機械師火炮／衝鋒槍目前都顯示同職業的共用武器外觀（`DEC-325`）。有專屬圖後在 `armed_sets` 新增項目即可 | TODO |
| ART-WP007-01 | 初心者持短刀死亡與待機（男女 8 方向 × 6 格） | WP-007 | 死亡仍是 12-04 空手版，倒下時短刀會消失；待機以跳躍第 1 格靜態代替。放 `初心者/動作/<性別>/{持刀死亡,持刀待機}/<方向>/` | TODO |
| ART-WP007-02 | 女初心者持刀修圖 | WP-007 | 目視發現，不影響使用：①朝西的走路／跳躍，刀尖朝後（男版朝前），攻擊時才轉向前；②正面揮砍第 4 格刀柄兩側都有尖端 | TODO |
| ART-WP007-03 | 初心者其他新手武器的持武器動作 | WP-007 | 大劍、長槍、手槍、法杖、法書目前都顯示短刀（`DEC-327`） | TODO |
| ART-WP008-01 | 劍士橫掃八方向動作（男女 8 方向 × 6 格） | WP-008 | 來源 `素材盤點/劍士橫掃_八方向_2026-12-13`，640×576，逐格 60／60／40／40／50／50 毫秒。匯入至 `assets/characters/v2/warrior/<性別>_sword_sweep/`（已由 DEC-341 取代，改用 `素材盤點/劍士火焰橫掃_男女四向全套_2026-12-15` 四向 48 格） | INTEGRATED（已由 DEC-341 取代） |
| ART-WP008-02 | 劍士橫掃修圖 | WP-008 | 交付清單註明、不影響使用：①東／西向第 3 格仍有前刺感；②北向第 2 格劍身部分被頭髮遮住，第 3 格較像直立舉劍；③東南／西南向第 3 到第 4 格轉身較快 | TODO |
| ART-FX-HIT-01 | 命中火花（普通、暴擊各 6 格） | COMBAT-HIT-01 | 來源 `素材盤點/命中火花小樣_2026-12-13`，每格 30 毫秒。匯入至 `assets/vfx/hit/`；缺圖時只顯示數字與閃白 | INTEGRATED |
| ART-FX-WAR01-01 | 旋風斬火焰特效（前後兩層；起手 16、循環 8、收尾 16 格） | SK-WAR-SPIN-01 | 來源 `素材盤點/劍士旋風斬火焰_循環版_2026-12-13/Q`，384×384，1:1 疊在角色上，錨點 (192,192)。以 `python tools/import_layered_vfx.py` 匯入至 `assets/vfx/skills/sk_war_01_spin_{back,front}.png` | INTEGRATED |
| ART-WP008-03 | 旋風斬動作（男女 8 方向蓄勢、收劍，加共用的 8 格旋轉） | SK-WAR-SPIN-01 | 來源 `素材盤點/劍士旋風斬與震地_全方向_2026-12-13/Q`，640×576。以 `import_armed_sets.py ... --whirl` 匯入至 `assets/characters/v2/warrior/<性別>_sword_whirl/` | INTEGRATED |
| ART-WP008-04 | 旋風斬修圖 | SK-WAR-SPIN-01 | 交付時註明、不影響使用：①北向收劍的劍尖跨過背後；②女角西、西南向收劍接回待機時站姿變窄；③旋轉由西南接回南時劍尖高度有落差 | TODO |
| ART-FX-WAR04-01 | 震地特效（前後兩層，各 15 格） | SK-WAR-QUAKE-01 | 來源 `素材盤點/劍士旋風斬與震地小樣_2026-12-13_v3/R`，384×384，中心 (192,192) 是拳頭接地點。與旋風斬火焰一起由 `tools/import_layered_vfx.py` 匯入，拳頭位置讀各方向的「逐格對位.csv」 | INTEGRATED |
| ART-WP008-05 | 震地動作（男女 8 方向 × 9 格） | SK-WAR-QUAKE-01 | 來源 `素材盤點/劍士旋風斬與震地_全方向_2026-12-13/R/八方向`（外層 `R/男`、`R/女` 是初稿，不用）。以 `import_armed_sets.py ... --slam` 匯入至 `assets/characters/v2/warrior/<性別>_sword_slam/` | INTEGRATED |
| ART-BG01-01 | 場景交界處修圖 | ART-BG-01 | 目視發現，不影響使用：星環原野下緣草地、鐵誓營地左側與崖邊看得出 32 px 方塊（舊邊界地磚透出），交界裝飾需蓋過這些格子 | TODO |
| A-030 | 地城地面/牆壁 tiles | ART-004 | 符合格尺寸、無縫、轉角一致，碰撞另由程式定義 | TODO |
| A-031 | 地城裝飾/障礙物 | ART-004 | 分離圖層、正確 pivot、與地形區分 | TODO |
| A-032 | 地城入口、出口、BOSS 區提示 | ART-004 | 入口出口易辨識，程式顯示動態狀態 | TODO |
| A-040 | 屬性/強化/鑑定/自動戰鬥 UI 素材 | ART-002 | 背景、按鈕/圖示可復用；文字與數值由 UI 渲染 | TODO |

若需新轉職 NPC、角色武器動作、怪物、BOSS 等素材，Antigravity 先盤點既有資產，建立新增 A-xxx 任務，不直接把整批既有美術替換。

### 3.1 第一批道具與 V2 新增美術

原對話交付紀錄：[AI 美術第一批道具](https://drive.google.com/drive/folders/1MdjNE9Qt9-P40-us6Us3ww76u4SaEGud)。
- A-016 [強化石.png](https://drive.google.com/file/d/1MRgfBQSaFa_FBp_NbDDoB137nI6ndtV0/view)
- A-017 [鑑定放大鏡.png](https://drive.google.com/file/d/1jwWq-zVRcjKCpXIt6iNnr-84gZpS5lXG/view)
- A-018 [地下城輿圖.png](https://drive.google.com/file/d/1ophB_T7GQtfQWwLQBo6FedO6LKFJ9rgq/view)

第一批道具 A-016～018 已於 `PixelArt` 註冊為 `item_enhancement_stone`、`item_appraisal_magnifier`、`item_dungeon_atlas`（來源 `res://assets/icons/v2/*.png`）並通過 `tools/verify_asset_integration.gd` 載入與像素檢查；對應 V2 強化、鑑定與隨機輿圖副本系統仍待後續任務實作。

角色素材位於 `res://assets/characters/v2/`。`portraits/<職業 ID>/<male|female>.png` 9 組男女立繪與 `novice/{male,female}/sprite_frames.tres`（各 40 組八方向動畫）已於 2026-12-05 接入 `PixelArt.get_character_portrait()` 與 `PixelArt.get_character_sprite_frames()`，初心者按 `F` 鍵可即時切換男女外觀與頭像。

[建議] 優先小批生圖：先做戰士四招技能圖示，與原有像素素材的色塊、深色輪廓、左上光源、透明背景一致；確認實際 UI 尺寸後再逐批製作其餘職業。可先使用 256×256 RGBA 圖示作為素材工作預設，實際匯入規格以現有專案為準。每個技能獨立透明 PNG，不含技能名稱/數值（由 UI 顯示）；中文檔名，如 `戰士_旋風斬.png`。依使用者要求放入既有 Drive 遊戲素材資料夾中的分類子資料夾，保留原檔，不覆蓋現有素材；記錄技能 ID 及實際路徑。

| 美術批次 ID | 工作內容 | 建議優先級 | 狀態 |
|---|---|---|---|
| A-SK-01 | 戰士四招圖示；旋風斬、橫掃、躍擊、震地 | 先行 | INTEGRATED（`res://assets/icons/skills/sk_war_01..04.png`，`PixelArt.get_skill_icon()`） |
| A-SK-02 | 忍者四招圖示；雙重打擊、分身斬、連鎖手里劍、閃現打擊 | 後續 | INTEGRATED（`res://assets/icons/skills/sk_nin_01..04.png`，`PixelArt.get_skill_icon()`） |
| A-SK-03 | 槍騎兵四招圖示；突刺、霸王槍、龍捲風、槍連擊 | 後續 | INTEGRATED（`res://assets/icons/skills/sk_lan_01..04.png`，`PixelArt.get_skill_icon()`） |
| A-SK-04 | 機械師四招圖示；雙重射擊、手榴彈、小型機器人、呼叫支援轟炸 | 後續 | INTEGRATED（`res://assets/icons/skills/sk_mec_01..04.png`，`PixelArt.get_skill_icon()`） |
| A-SK-05 | 德魯伊五招圖示；魔法彈、治療術、神聖守護、天使長、神聖之光 | 後續 | INTEGRATED（`res://assets/icons/skills/sk_dru_01..05.png`，`PixelArt.get_skill_icon()`） |
| A-SK-06 | 魔法師五招圖示；冰霜彈、連鎖閃電、蔓藤地獄、三重攻擊、火隕石 | 後續 | INTEGRATED（`res://assets/icons/skills/sk_mag_01..05.png`，`PixelArt.get_skill_icon()`） |
| A-SK-07 | 共用狀態/VFX：冰凍、束縛、燒傷、中毒、無敵、治療、暴擊 | 依實作需求 | TODO（`SK-WER-01` 先以程式繪製暫代：冰凍藍圈、束縛藤環、燒傷／中毒色點；技能範圍圈、扇形、直線、投射物、龍捲風、預警紅圈由 `scripts/skills/skill_effect.gd` 繪製，顏色集中於 `skills_config.json` 的 `runtime.vfx_colors`。交付正式圖後替換繪製函式即可，不影響判定） |
| A-SK-08 | 小型機器人、天使長四向站姿與攻擊精靈（影分身採程式著色） | 已完成匯入 | INTEGRATED（`res://assets/characters/summons/{mechanist_bot,druid_archangel}/`，`PixelArt.get_summon_sprite_frames()`） |
| A-SK-09 | 六職業 14 件 V2 武器＋6 防具飾品欄＋4 基礎道具圖示 | 已完成匯入 | INTEGRATED（`assets/weapons/v2/`、`assets/icons/equipment/`、`assets/icons/v2/`，6 把新手武器與 4 道具已實裝） |
| A-SK-10 | 26 招戰鬥特效（施放 26 組＋循環 8 組，共 488 格） | 已匯入待驗收 | INTEGRATED（來源 `遊戲素材/技能/戰鬥特效`；以 `tools/import_skill_vfx.py` 打包為 `res://assets/vfx/skills/`，擺放參數在 `data/config/skill_vfx.json`，播放由 `scripts/skills/skill_vfx.gd` 負責）。仍缺正式圖：天使長的光彈、燒傷／中毒／束縛狀態 |

本批只新增美術工作清單，不宣稱任何新技能圖或動畫已生成。方向、影格數、畫布與 pivot 應參考既有角色素材，尤其原角色八方向動畫與裝備握點資料；若需新增動畫，先由 Antigravity 交付實際規格與動畫事件，再由 ChatGPT 生圖。禁止直接以 VFX 覆蓋現有角色、地圖或武器素材。

### 3.2 星環原野與六村莊原型

本批為新手教學的 23 張原創像素圖。位圖沿用專案 nearest 取樣，深色輪廓為 `#0f172a`，高光朝左上方。店員、轉職祭壇、傳送門與其他村莊裝飾可沿用既有圖。顯示名稱可調整，素材以職業鍵定位。

| 路徑 | 尺寸 | 內容 |
|---|---|---|
| `assets/onboarding/star_guide_npc.png` | 48 × 56 | 星環引導者，深藍星紋斗篷與金藍法杖 |
| `assets/onboarding/star_guide_portrait.png` | 96 × 96 | 對話頭像 |
| `assets/onboarding/star_ring_circle.png` | 96 × 96 | 傳送符文陣 |
| `assets/onboarding/origin_floor.png`、`origin_wall.png` | 32 × 32 | 星環原野地磚與石垣 |
| `assets/villages/tiles/village_{warrior,ninja,lancer,mechanist,druid,mage}_{floor,wall}.png` | 32 × 32 | 六村莊各有地磚與牆磚，共 12 張 |
| `assets/villages/props/instructor_{warrior,ninja,lancer,mechanist,druid,mage}.png` | 48 × 56 | 六位教官，各有不同配色與裝備剪影 |

角色、頭像與符文陣 PNG 有透明背景，地磚及整格牆磚為不透明。原 23 張 Pillow 原型圖已於 2026-12-05 替換為「七張地圖完整美術」實裝 PNG，並同步擴充 96 張邊界、燈籠、祭壇、商人、地標、雙向傳送門與星塔石橋，以及 4 張教學方向圖示（`assets/onboarding/tutorial_move_*.png`）與 7 份場景對齊格網 JSON（`assets/maps/layouts/*.json`）。

六位教官於 2026-12-19 換成去半透修正版（`DEC-352`）：來源 `D:/Gemini/遊戲素材/` 下 `角色/NPC/村莊導師/村莊導師透明修正_2026-12-19/`，直接複製到 `assets/villages/props/`，檔案 SHA-256 與來源一致；48×56、alpha 只有 0/255、腳底下緣 y=54。由 `verify_asset_integration.gd` 檢查。

| 檔名 | 村莊 | SHA-256 |
|---|---|---|
| `instructor_druid.png` | 古木庇護所 | `ac11d010397d5b95de6d4e2af1192e51fb5b9225c391b272185a919ca44c14dd` |
| `instructor_lancer.png` | 風矛前哨 | `5822d7223e27d4013d50e8c7a3d0150ffe66c6ab39e7831e9176791aef31fbf0` |
| `instructor_mage.png` | 星塔村 | `10fa2285106ad219851610521de2a72c9dd293424c86c65d943b9422e25204e4` |
| `instructor_mechanist.png` | 銅輪工坊 | `bb0d39aa5ce04dd7eed2bd255f7386b1d93dd7a1703ee99c332e94f0851de801` |
| `instructor_ninja.png` | 暮影聚落 | `5811075051a18713c5d072d89380080fb4daaf82f214738c5adbb12307c15762` |
| `instructor_warrior.png` | 鐵誓營地 | `4ee4c2af063b7e0a65db9440d28349e14a08568eff0ef55db9b554c73ad9df05` |

### 3.3 劍士第一批裝備（M3-D，2026-12-05 已整合）

| 路徑 | 尺寸 | 內容與狀態 |
|---|---|---|
| `assets/weapons/swordsman/{long_sword,copper_sword,iron_sword,scimitar,battle_axe}.png` | 256 × 256 | 主手裝備，握點 `(128, 208)`，透過 `weapon_grips.json` 對齊手持與縮放，已整合 |
| `assets/weapons/swordsman/round_shield.png` | 256 × 256 | 副手圓盾，握點 `(128, 128)`，攜帶時顯示於副手並提供防禦 +4，已整合 |
| `assets/weapons/swordsman/weapon_grips.json` | JSON | 單一握點與世界顯示尺寸設定表，由 `PixelArt.get_weapon_grip()` 讀取 |

## 4. Antigravity → ChatGPT 需求單（每件或同規格批次）

```text
素材 ID／對應任務：
資產用途（畫面位置、顯示比例、互動）：
現有截圖或已核准的風格基準圖：
美術風格版本：
圖像類型（圖示／背景／tile／精靈圖／概念圖）：
像素尺寸、長寬比、格數、留白、朝向：
背景（透明／指定色／完整場景）：
構圖、材質、光源、色盤、視角：
必須保留的辨識特徵：
避免事項（文字、浮水印、邊框、額外元素等）：
產出數量與檔名：
引擎匯入規格、pivot 或對齊基準：
驗收方式：
```

### 可直接貼給 ChatGPT 的生圖提示詞模板

> 你是此 RPG 專案的美術設計師。請依我提供的風格基準圖、現有遊戲截圖與下列素材需求，生成可整合到遊戲的原創圖像。嚴格遵守素材 ID、圖像類型、目標尺寸比例、背景、視角、留白與色盤。不可抄用其他遊戲的角色、商標、地圖或素材；除非需求明確指定，圖中不要任何文字、數值、浮水印或 UI 假標籤。保持同系列圖示大小、光源、線條與輪廓一致，不額外加入非需求元素。如果是 sprite/tile，需保持每格一致尺寸和對齊，不能將素材畫成無法拆分的展示海報。請逐件交付圖像，方便以素材 ID 檔名保存。
>
> 素材需求：[貼上上方需求單]

### 大地圖概念圖範例（完成風格基準後）

> 以原創 RPG 世界設計一張可作為遊戲大地圖底圖的鳥瞰構圖，中央為醒目的環形主城，放射道路連接六個明確區域：岩石鍛造高原、幽暗森林、風旗草原、機械工業荒原、古木自然森林、星光水晶山區。各區留出避難所／村莊的位置及乾淨的標記空間，區域地形有自然過渡，主城和道路容易辨識。畫面維持既有遊戲的核准美術風格。不要任何地名文字、職業文字、箭頭、介面框、浮水印，也不要直接模仿任何既有商業遊戲地圖。請依附件所指定的長寬比、視角及畫面尺寸交付。

## 5. 檔名、版本、驗收與匯入

新交付 PNG 採繁體中文檔名並依素材類型分類，例如 `戰士_旋風斬.png`；交付表記錄素材 ID、版本及路徑。既有引擎資產沿用專案路徑。素材狀態：TODO → REQUESTED → GENERATED → APPROVED → INTEGRATED（或 REUSED）；不合格標 REVISION_NEEDED。程式任務與素材狀態分開。

每張交付檢查：實際像素尺寸與格式、透明區邊緣、裁切、留白、色彩、輪廓、同系列一致性、圖像原創性、無非必要文字與浮水印。若生成工具輸出尺寸與目標不同，進行可接受的無失真裁切/縮放或要求重新生成；不可宣稱生成時已達指定像素尺寸。像素畫不得用會破壞像素的縮放方式。

Antigravity 匯入時以實際專案設定檢查路徑、filter、壓縮、圖集、pivot、圖層、透明、UI 九宮格（如適用）、實際遊戲內大小。圖像不決定可走區域；碰撞、導航、交互區域、地名與職業標籤由程式資料/文字元件處理。古代裝備效果由程式 UI 產生緩慢彩色漸層／發光，保留靜態模式，不需生成閃爍 GIF。

### 素材庫位置與匯入腳本（DEC-324）

原始素材庫「遊戲素材」放在專案外並同步雲端，不進 Git，也不要放進 `main_project/`（Godot 會把原稿全部匯入）。遊戲只使用匯入後的 `assets/`。

素材庫位置只在一處設定，依序採用：
1. 環境變數 `NEWFOUND_ART_ROOT`（換電腦或臨時改位置時使用）
2. `tools/art_library.json` 的 `default_root`（目前為 `D:/dev/遊戲素材`；較早紀錄中的 `D:/Gemini/遊戲素材` 是搬移前的位置）

哪一版是遊戲現用、放在哪裡，看素材庫根目錄的 `素材索引.json`（DEC-428）。新增圖片、換圖或搬資料夾後修改索引，再跑 `python tools/check_art_index.py --readme` 檢查並更新素材庫 README；職業圖有變時跑 `python tools/build_art_overview.py <職業>` 更新 `總覽.png`。新的匯入工具用 `art_item("<編號>", "<原路徑>")` 取得路徑。

| 腳本 | 讀取的子資料夾 | 狀態 |
|---|---|---|
| `import_v2_jobs.py` | `角色/職業角色/<職業>/1_現用/<男\|女>/動作` | 從素材庫只能匯入魔法師全套和忍者死亡（`--motion die ninja`），其他職業的圖都拿著武器，會在寫檔前停止。用 `--src` 指定其他來源時不限制 |
| `import_armed_sets.py` | 由參數指定，例如 `角色/職業角色/忍者/1_現用` | 可用 |
| `import_skill_vfx.py` | `技能/戰鬥特效`（或 `--clip` 指定單招原生圖資料夾，如 2026-12-15 劍士火焰橫掃） | 可用 |
| `import_wild_monsters.py` | `怪物` | 可用 |
| `build_star_ring_city.py` | `地圖/星環城`、`地圖/世界大地圖`、`角色/NPC` | 可用 |
| `import_scene_backdrops.py` | `地圖/原野與教官村莊背景美化` | 可用；出生點、教官等座標與遊戲不符時會停止 |
| `import_wild_maps.py` | `地圖/野外地圖` | 可用；以場景 ID 指定要匯入的地圖，格網、連通、怪物區或前景不符規格時會停止 |
| `import_all_assets.gd` | `地圖/地下城/透明素材`、`地圖/天空之城/透明素材`、`角色/職業角色` | `--dungeon-only`、`--sky-only` 可用；完整匯入與 `--update-new` 缺舊版劍士／初心者圖，會停止 |

來源不齊時，腳本會列出缺少的路徑並以 exit 1 結束，不會先刪除或覆蓋專案素材。

2026-12-22（`CLEAN-001`、`DEC-363`）刪除原始檔已不在素材庫、無法再執行的 `generate_unarmed_attacks.gd`、`slice_assets.gd` 與 `import_novice_hd.gd`；另刪除 `build_novice_sprites.py`，它以程式繪製舊版初心者、不讀來源圖，因初心者已改用 `assets/characters/v2` 的圖而退役。`assets/characters/tool_swing_poses.json` 原由 `generate_unarmed_attacks.gd` 產生，現在是手動維護的靜態資料，遊戲仍會讀取，不要刪。`import_all_assets.gd` 不再產生 `assets/icons/class_sword.png`（遊戲的長劍圖示用 `assets/weapons/swordsman/long_sword.png`）。

### 持武器動作組匯入指令（WP-006）

以下 `$L` 為素材庫的 `角色/職業角色` 資料夾；輸出寫回 `assets/characters/v2/`，之後需執行 Godot `--import`。

```powershell
# 劍士早期持劍組的來源資料夾已不在素材庫，下一行只留作參數紀錄
python tools/import_armed_sets.py "$L/劍士/動作" warrior sword --layout gender-first --motion idle=持劍待機 --motion walk=持劍走路 --motion jump=持劍跳躍 --motion attack=揮劍 --attack-durations "12,14,10,7,10,27" --durations "idle=15,15,15,15,15,15"
python tools/import_armed_sets.py "$L/槍騎兵/1_現用" lancer spear --layout gender-first --motion walk=動作/走路 --motion jump=動作/跳躍 --motion attack=動作/普攻_長槍突刺 --motion die=動作/死亡 --idle-from jump:0
python tools/import_armed_sets.py "$L/機械師/1_現用" mechanist gun --layout gender-first --motion walk=動作/走路 --motion jump=動作/跳躍 --motion attack=動作/普攻_槍械射擊 --motion die=動作/死亡 --idle-from attack:0
python tools/import_armed_sets.py "$L/初心者/1_現用" novice dagger --layout gender-first --motion walk=動作/走路 --motion jump=動作/跳躍 --motion attack=動作/普攻_短刀揮砍
```

單一技能的專用動作以 `--clip` 匯入到獨立資料夾，不會改動走路、跳躍、攻擊等其他圖（WP-008／DEC-341）：

```powershell
python tools/import_armed_sets.py "素材盤點/劍士火焰橫掃_男女四向全套_2026-12-15" warrior sword --clip sweep --dirs e,w,s,n --durations sweep=9,8,9,6,6,4
python tools/import_skill_vfx.py --clip SK-WAR-02 once "素材盤點/劍士火焰橫掃_男女四向全套_2026-12-15/火焰" --starts-ms 0,90,170,260,320,380,420
python tools/import_armed_sets.py "角色/職業角色/忍者/9_封存/2026-12-16_舊技能動作/手里劍投擲" ninja dagger --clip shuriken --durations shuriken=3,2.5,2.5,6,5,5
python tools/import_armed_sets.py "角色/職業角色/忍者/1_現用" ninja dagger --clip doublestrike --clip-folder 技能/Q_雙重打擊 --dirs e,w,n,s --durations doublestrike=3,3,5,4,7,4,2,2
python tools/import_armed_sets.py "角色/職業角色/忍者/9_封存/2026-12-16_舊技能動作/分身斬" ninja dagger --clip bunshin --dirs e,w,n,s --durations bunshin=3.5,4,2.5,4.5,4.5,5
python tools/import_armed_sets.py "角色/職業角色/忍者/9_封存/2026-12-16_舊技能動作/閃現打擊" ninja dagger --clip blink --dirs e,w,n,s --durations blink=4,4,4,5,3.5,3.5
```

忍者四招美化特效（DEC-346）來自 `技能/戰鬥特效/忍者/<SK-NIN-0N_名稱>/美化版_2026-12-16/`（後景／後景_v2、殘影、命中），每方向各一張圖，不旋轉。`tools/import_skill_polish_vfx.py ninja` 把 384×384（命中 144×144）縮為人物 110×99 的比例（×110/160），打包成 `assets/vfx/skills/sk_nin_0N_{back,flight,ghost_<性別>,hit}_<方向>.png` 與 `data/config/skill_vfx_ninja_clips.json`（產生檔，勿手改）。`連鎖手里劍` 動作與既有 `手里劍投擲` 東西南北逐格相同，不重新匯入。

```powershell
python tools/import_skill_polish_vfx.py ninja
```

槍騎兵四招美化版（DEC-347）：動作來自 `角色/職業角色/槍騎兵/1_現用/<男|女>/技能/<Q_突刺|W_霸王槍|E_龍捲風|R_槍連擊>/<方向>/`，各 6 格、只有東西南北；特效來自 `技能/戰鬥特效/槍騎兵/<SK-LAN-0N_名稱>/美化版_2026-12-16/`（後景、殘影、命中），縮放與忍者相同。`SK-LAN-03` 的後景是綠色風柱，跟著龍捲風而不是人物。逐格時間依 `素材盤點/槍騎兵四技美化_2026-12-16_重製01/交付規格_2026-12-16.md`（GIF 不用於量時間），原稿不匯入。

```powershell
python tools/import_armed_sets.py "角色/職業角色/槍騎兵/1_現用" lancer spear --clip pierce --clip-folder 技能/Q_突刺 --dirs e,w,n,s --durations pierce=4,4,4,6,6,6
python tools/import_armed_sets.py "角色/職業角色/槍騎兵/1_現用" lancer spear --clip overlord --clip-folder 技能/W_霸王槍 --dirs e,w,n,s --durations overlord=10,15,75,8,6,6
python tools/import_armed_sets.py "角色/職業角色/槍騎兵/1_現用" lancer spear --clip tornado --clip-folder 技能/E_龍捲風 --dirs e,w,n,s --durations tornado=5,5,18,4,4,4
python tools/import_armed_sets.py "角色/職業角色/槍騎兵/1_現用" lancer spear --clip rush --clip-folder 技能/R_槍連擊 --dirs e,w,n,s --durations rush=2,2,2,4,4,4
python tools/import_skill_polish_vfx.py lancer
```

槍騎兵四招動作時間軸（DEC-361）的姿勢格來自同一資料夾的子目錄 `<招名>/<姿勢>/<男|女>/<方向>/01～02.png`（`突刺/伸展` 只有 01），腳底 y=507、圖上沒有位移或特效；各自匯入成獨立動作，不改上面四組舊圖，由 `weapon_hold_styles.json` 的 `skill_frames` 合併、`body_clip_frames` 的 `[秒, 格, 動作名]` 取用。逐格時間由 `skills_config.json` 決定，`--durations` 只是預設值。

```powershell
python tools/import_armed_sets.py "角色/職業角色/槍騎兵/1_現用" lancer spear --clip piercestretch --clip-folder 技能/Q_突刺_伸展 --dirs e,w,n,s --durations piercestretch=10
python tools/import_armed_sets.py "角色/職業角色/槍騎兵/1_現用" lancer spear --clip overlordcharge --clip-folder 技能/W_霸王槍_蓄力 --dirs e,w,n,s --durations overlordcharge=10,10
python tools/import_armed_sets.py "角色/職業角色/槍騎兵/1_現用" lancer spear --clip tornadosummon --clip-folder 技能/E_龍捲風_召風 --dirs e,w,n,s --durations tornadosummon=10,10
python tools/import_armed_sets.py "角色/職業角色/槍騎兵/1_現用" lancer spear --clip tornadofloat --clip-folder 技能/E_龍捲風_飄浮 --dirs e,w,n,s --durations tornadofloat=10,10
python tools/import_armed_sets.py "角色/職業角色/槍騎兵/1_現用" lancer spear --clip rushalt --clip-folder 技能/R_槍連擊_刺姿2 --dirs e,w,n,s --durations rushalt=2,4
```

上列相對路徑依 `tools/art_library.json` 的素材庫根目錄解析（目前 `D:/dev/遊戲素材`，DEC-360），不需再寫絕對路徑。

持續旋轉的動作（每方向的蓄勢、收劍，加共用的一圈）以 `--whirl` 匯入，震地以 `--slam` 匯入：

```powershell
python tools/import_armed_sets.py "素材盤點/劍士旋風斬與震地_全方向_2026-12-13/Q" warrior sword --whirl
python tools/import_armed_sets.py "素材盤點/劍士旋風斬與震地_全方向_2026-12-13/R/八方向" warrior sword --slam
```

圖以整張畫布等比縮小，靴底位置與原稿一致。不要改成依最低像素對齊，因為東南、西南第 4 格的劍尖低於腳底。

**注意**：素材庫在 2026-12-12 已把忍者、劍士、槍騎兵、機械師的預設 `走路`／`跳躍`／`攻擊`／`死亡` 資料夾換成持武器版（當時的空手原稿 `替換前空手版.zip` 已不在素材庫，空手圖只剩專案 `assets/characters/v2/` 內的版本）。若把這些圖匯入成空手圖，切換藥水、材料時會仍拿著武器，所以 `import_v2_jobs.py` 會拒絕從素材庫匯入；要重做時，用 `--src` 指定新的空手原稿。

### 商人統一重畫 v2（DEC-351，2026-12-19）

來源（正式歸檔，只從這裡取）：`角色/NPC/補給商人/商人統一重畫_2026-12-19_v2/`，對照表 `對照_2026-12-19_v2.csv`。9 張 64×72 透明 PNG，實心高（Alpha≥128）60 px 與玩家同高，腳底下緣 y=66，錨點 (32, 66)，遊戲內 1.0× 顯示。以新檔名複製，不覆寫舊圖（舊的 `assets/villages/props/village_*_merchant.png` 攤棚組合與 `assets/star_ring_city/supply_merchant.png` 保留但不再使用）。

| 來源檔 | 專案路徑 | 貼圖鍵 | SHA-256 |
|---|---|---|---|
| `星環城_2026-12-19.png` | `assets/npc_merchants/merchant_v2_star_ring_city.png` | `star_ring_supply_merchant` | `69d7997240485b83a06802bf150bb91ec71c2ccef0169a4002241c30ce8c3c30` |
| `地下城_2026-12-19.png` | `assets/npc_merchants/merchant_v2_dungeon.png` | `dungeon_supply_merchant` | `474b20313bc793a2fd8d69c804b1f61082f9a9e4aa7d091ba3c6fbe001de7088` |
| `天空之城舊區_2026-12-19.png` | `assets/npc_merchants/merchant_v2_sky_city.png` | `sky_city_supply_merchant` | `7364138603e454db5455001acd9b459d3c440c8764adca7b90dfe6da3ee8706c` |
| `鐵誓營地_2026-12-19_v2.png` | `assets/npc_merchants/merchant_v2_village_warrior.png` | `village_warrior_merchant` | `51168cd59e24c69d9d5d7c4f7727e87ea4432842719f1a232bd7be50d88f686b` |
| `風矛前哨_2026-12-19.png` | `assets/npc_merchants/merchant_v2_village_lancer.png` | `village_lancer_merchant` | `b889ffcb60455a77f97d2879aec8f8ff17b0a655741918264c1ed6c0c2a32552` |
| `星塔村_2026-12-19.png` | `assets/npc_merchants/merchant_v2_village_mage.png` | `village_mage_merchant` | `72578531c6516e6c5f21a596297c0d6d0436b890a36a596662f79850e03fab0f` |
| `暮影聚落_2026-12-19_v2.png` | `assets/npc_merchants/merchant_v2_village_ninja.png` | `village_ninja_merchant` | `930c76e1dd564b48f59901d15a3c3f51fd2f9ad776c35943abdd504dac3432c1` |
| `古木庇護所_2026-12-19.png` | `assets/npc_merchants/merchant_v2_village_druid.png` | `village_druid_merchant` | `a51803a7c7a7775546565bda01f433a79008f788da96901cdd8a6d5e4122c5f4` |
| `銅輪工坊_2026-12-19.png` | `assets/npc_merchants/merchant_v2_village_mechanist.png` | `village_mechanist_merchant` | `ae9b8a23a90f5b895bcd0625818a6fc55eb55833d18302e9061ea0c1f2c11b02` |

`tools/build_star_ring_city.py` 仍會重產舊的 `supply_merchant.png`，遊戲已不讀它。

### 單件素材交付紀錄模板

| 欄位 | 填寫 |
|---|---|
| 素材 ID／版本 | |
| 風格基準版本 | |
| 原始檔／整合檔路徑 | |
| 實際尺寸／格式／透明 | |
| 生成／核准日期 | |
| 核准人及狀態 | |
| 匯入設定與場景 | |
| 驗收結果／證據位置 | |
| 待修正項目 | |

## WILD-ANIM-07｜2026-12-20｜A-043、A-044 進度

微笑面具野猴、兇狠面具持刀猴、失控魔法書、憤怒小精靈、不受控機器人、蒙面黑衣人與學徒小骷髏已接入四組動作。機器人與黑衣人另沿用舊倒下動畫，其餘依 DEC-353。未涵蓋其他一般怪或首領。從素材庫重製時執行：

    python tools/import_wild_monsters.py "D:\dev\遊戲素材\怪物" --motion-only

需 NumPy、Pillow、同一素材庫下的「素材盤點／七隻怪物動作_2026-12-19」及版控內現有兩張含倒下動畫的圖集與 enemy_clips.json。立繪朝右，母檔保持 640 × 360。只在匯入時依身高與腳底縮小一次。

## WP-013｜2026-12-20｜ART-WP013-01 劍士動作修正版 v2 四組動作與特效

來源位於素材庫 `角色/職業角色/劍士/9_封存/2026-12-20_劍士動作修正版_v2`（原始 `劍士動作修正版` 完整保留未動；v2 修復女劍士北向普攻第 3 段背影、南向 Q 橫掃右向收招與去鞘口、東西向 Q 橫掃劍尖邊界裁切與捲繞島）。重製遊戲內圖資時執行：

    python tools/import_warrior_actions_v2.py

產出項目（身體圖與技能特效均為 640×576 縮放至 110×99 的 1:1 像素密度，僅需 Pillow）：
- 普攻三段連斬：`assets/characters/v2/warrior/{male,female}_sword_combo/`（男女各 32 張去重 PNG + `sprite_frames.tres`）＋`assets/vfx/skills/sk_war_basic_{front_e,front_w,front_s,back_n}.png`。
- Q 拔劍橫掃：`assets/characters/v2/warrior/{male,female}_sword_sweep/`（WP-015 升級為男女各 132 張 33 幀連續補間 `110×99` PNG + `sprite_frames.tres`，與 33 幀藍白特效 `0..800 ms` 1:1 鎖步，第 12 格 `360 ms` 命中）＋`assets/vfx/skills/sk_war_02_sweep_{front_e,front_w,front_s,back_n}.png`。
- W 金色旋風斬：`assets/characters/v2/warrior/{male,female}_sword_whirl/`（更新 8 向蓄勢／旋轉／收劍並新增 `whirl12_0..11`）＋`assets/vfx/skills/sk_war_01_gold_{back,front}.png`（WP-015 同步於 `skill_vfx.json` 將外圈 `spin_back`/`spin_front` 收束至 `scale: 0.48` 緊貼刀尖）。
- 怪物受擊斜斬：`assets/vfx/hit/{normal,normal_flipped,crit,crit_flipped}.png`（400×400 縮至 200×200，12 幀 × 30 ms）＋`data/config/hit_spark_clips.json`。
- 劍士特效索引：`data/config/skill_vfx_warrior_clips.json`（總 RGBA 記憶體 `8.45 MB`；WP-014 將 W 金色內圈刀光改為水平鏡射順時針、`220×198` 2 倍解析度增亮，W 12 向身體圖同步鏡射為順時針；WP-015 將 Q 拔劍橫掃身體圖全面重做為 33 幀連續動作並於 `劍士動作修正版_v2` 重建預覽）。
## NIN-V78｜2026-12-21｜忍者 v78 動作與特效匯入（A-046）

依素材庫 `角色/職業角色/忍者/1_現用/忍者_素材索引.json`（2026-12-31 搬動前為 `忍者_素材索引_v78.json`）匯入 504 張人物序列與 `sourceFiles`，`previewOnly` 的 GIF 與對位圖只供比對，未放進遊戲。原檔保留在素材庫，專案內只有打包結果 `assets/ninja_v78/`：

- 人物（男女各一張，列序 E、S、W、N、SE、SW、NW、NE，640 × 576 母檔縮為 V2 格）：`*_basic`（8 向 × 11 格）、`*_q`（4 向 × 8）、`*_idle`／`*_walk`（8 向 × 6，分身用）、`*_e`（4 向 × 4）、`*_r`（4 向 × 5）、`*_outline`（E 輪廓光 4 向 × 4）。
- 特效：`slash`（普攻.png，前 51 格）、`hit`（擊中.png，前 12 格）、`fang`（twin-fang-x-sheet，6 欄 26 格，本體染紫、分身染青綠）、`smoke`（shadow-clone-sheet，8 欄 60 格，只取光暈與煙霧並轉青綠發光）、`A_dash`／`B_rift`／`X_cut`／`mark`（E v2 圖層）、`thousand-cuts_1/2`（R 兩張 36 格，依 frameDelaysMs 播放）。

重製指令（需 Pillow 與素材庫）：

    python tools/import_ninja_v78.py

**A-046｜待美術校稿**：遊戲端已依刀尖、腳底對位，男女八向普攻、四向 Q／E／R 的新繪格仍需美術確認比例與服裝細節；分身的幽影輪廓目前由角色待機／走路圖以著色器即時產生，若要逐格手繪需另出素材。證據見 `tools/evidence/ninja_v78/`。

### WP-NIN-01｜男劍士普攻匯入
執行 `python tools/import_warrior_actions_v2.py --male-combo-project "<劍士動作修正版_v2>/男/swordsman-godot-project"` 可單獨更新男劍士普攻。四張 attack 方向圖各取前 51 格，依序切成 12、10、29 幀。每格以固定腳底基準縮放，保留內嵌斬光，勿疊加 effect_slash 或 SK-WAR-BASIC。女劍士仍沿用獨立斬光。

### 2026-12-22｜天空之城雙城地圖素材

參照核准構圖生成日間及夕照雲海、地標與花園圖集，來源與提示詞保存在 `D:/dev/遊戲素材/素材盤點/2026-12-22_天空之城雙城審查/階段3_造景`。遊戲使用 `assets/sky_city/dual/`，保留原地磚、燈具及風晶。外緣造景與可行走格網分離。已擷取兩城全景與廣場近景，待負責人確認。

## A-047 續記｜2026-12-23｜SKY-GARDEN-02

依[第二輪修整規格](SKY_ROYAL_GARDEN.md)優先沿用已接入的 57 張皇家花園圖、既有地磚、植栽、地標及燈具。先試排再列缺件。補件須說明用途與現有圖無法滿足的原因，保留原始檔，新增候選圖先進日期標記的素材盤點，確認後再歸檔。本輪文件未新增素材。

## A-047 續記｜2026-12-23｜SKY-GARDEN-02 實作

第二輪沒有缺件，也沒有新增圖片。涼亭階梯、垂吊岩壁與瀑布裁自 `dual/gardens.png`，外緣花簇與燈座裁自花盆圖，垂吊花藤裁自拱門花藤，影子由原圖輪廓產生。見 LOG-078。

## A-SHIELD-01～03｜2026-12-23｜基礎護盾特效（SHIELD-001、DEC-371）

三張單排橫向透明 PNG 已完成並匯入 `res://assets/vfx/shield/`，沒有新畫圖。玩家與 AI 冒險者共用，1x 繪製、z 5，匯入設定和其他特效一致（無損、無 mipmap）。

| 編號 | 檔案 | 格數與尺寸 | 錨點／偏移 | 用途 |
|---|---|---|---|---|
| A-SHIELD-01 | `shield_layers.png` | 5 格 96×96 | (48,48)／(0,-25) | 常駐層數圈，第 N 格 = N 層，0 層隱藏 |
| A-SHIELD-02 | `shield_break.png` | 8 格 256×256 | (128,128)／(0,0) | 破盾衝擊波，對應半徑 120 px，留在破盾位置 |
| A-SHIELD-03 | `shield_refill.png` | 8 格 160×160 | (80,80)／(0,-25) | 補滿動畫，跟隨角色，播放時先隱藏層數圈 |
| A-SHIELD-04 | `shield_layers_3.png` | 3 格 96×96 | 同 01 | 2026-12-25 起使用（DEC-388）。3 顆晶石，第 N 格 = N 層 |
| A-SHIELD-05 | `shield_refill_3.png` | 8 格 160×160 | 同 03 | 2026-12-25 起使用（DEC-388）。補滿動畫的 3 顆晶石版 |

A-SHIELD-04、05 由 `tools/make_shield_layers_3.py` 從 01、03 去掉左右兩顆晶石產生，沒有新畫圖。01、03 是 5 層版本，保留但目前未使用。

檔名、格數、尺寸、錨點、偏移與秒數在 `combat_config.json` 的 `shield.vfx`，換圖只要覆蓋同名檔案並重新匯入。缺圖時 `base_shield_vfx.gd` 會畫可辨識的暫代圈。

### A-257｜德魯伊四向施法與野狼

DRU-VIS-01 · [視覺規格 §4.3](GAME_SPEC_FINAL.md#43-德魯伊四招動作與戰鬥特效) · 待製作／驗收

- 沿用男角 Q 舉杖、W 聚光、E 落杖、R 展臂。女角四招 × 東西南北共 16 組待補，核對握點、腳底、角色比例、起手與收招。檢查男女受擊姿勢。R 部分原圖獸角在畫布邊緣截斷，正式遊戲用圖需核對完整輪廓。
- Q 沿用 02 治療，E 沿用 03 守護生成與循環，R 沿用 05 光柱。綠葉、綠色地陣與獸首若已畫入角色，勿重複疊加。
- W 合成使用新生成的灰狼站姿與示意印記。正式野狼與召喚特效尚未交付，待確認戰鬥規則再列所需動作。不可沿用天使長羽翼或將示意圖標成已整合。

### A-258｜野狼移動與攻擊

DRU-VIS-02 · [W 召喚野狼](GAME_SPEC_FINAL.md#w-召喚野狼) · 規格示意已交付，遊戲用圖待驗收

延續 A-257 的灰狼外觀，保留銀白頸毛、肩部綠紋與蓬尾。已提供右向六格奔跑、六格撲咬、踏葉、咬合弧光與命中火花示意。正式圖需確認方向、腳掌接地、咬合位置與動作切換。受擊、死亡及其他方向尚未製作。

### A-259｜德魯伊透明特效對照

DRU-VIS-03 · [W 與四招視覺規格](GAME_SPEC_FINAL.md#43-德魯伊四招動作與戰鬥特效) · 文件示意已更新，尚未接入遊戲。

下表取代 A-257、A-258 的舊特效搭配。來源為素材庫 `素材盤點/2026-12-24_德魯伊特效補幀`，各組使用 `透明序列` 的編號 PNG。除高清光柱 30 格外，其餘各 24 格。圖層依合成時點重排，單次命中效果不循環。

| 情境 | 資料夾與序列 | 疊放方式 |
| --- | --- | --- |
| Q 治療術 | 治療術／natureRegrowth、greenHealBurst | 自然再生在身後，瞬間回復覆於胸口與腳底。 |
| W 召喚 | 召喚野狼／Pixel Art Summon Circle、leafDashBurst | 陣心對齊狼腳，飛葉在後側。 |
| 野狼移動 | 野狼移動／pixelArtFootstepDust、windTrail | 足下塵土與尾後風痕跟隨位移。 |
| 野狼命中 | 野狼攻擊／pixelArtBiteAttack、攻擊命中／yellowHitSpark | 銀白獠牙與金色星芒在同一接觸點合攏。 |
| 野狼撲空與落地 | 攻擊落空／missWhiff、撲咬落空／lightLandingDust | 弧光只用於撲空。兩種落地都使用揚塵。 |
| E 神聖守護 | 神聖守護／holyPillar、invincibleBuff | 光柱只在起手播放一次，無敵期間以流光跟隨。 |
| R 神聖之光 | 神聖之光／pixelHolySmite、holy-pillar-sheet | 地面符文與高清光柱同心，保留人物原圖獸首。 |

### A-260｜女德魯伊造型與動作

DRU-VIS-04 · REVIEW。接續 A-257，女角四招展示已補齊。以男角原始逐格身體為底，合成新製女角頭部與髮辮。沿用握杖手、腰包、披風、靴子和人物內建光效。側面頭像採左右鏡像，身體依各方向原圖。見 [主規格對照](GAME_SPEC_FINAL.md#男女德魯伊造型與八向動作)。

素材庫位置為 `素材盤點/2026-12-24_女德魯伊動作`，透明 PNG 共 1,528 張，獨立特效共用 A-259。

| 序列 | 每方向格數 | 單格尺寸 | 張數 |
| --- | --- | --- | --- |
| Q、W、E、R 各東西南北 | 75、84、75、100 | 480 × 480 | 1,336 |
| 基礎動作下的行走、跳躍、普攻、倒地，各八向 | 6 | 110 × 99 | 192 |

入庫前逐向檢查髮辮是否遮住手和杖尖，尤其是 R 北向獸首疊色及原圖角尖裁切。待機先取站定格，獨立受擊尚缺。展示版未替換遊戲圖集。

### A-261｜女德魯伊全身版

DRU-VIS-05 · REVIEW。取代 A-260 的拼接展示。八向基礎動作沿用 `assets/characters/v2/druid/female` 的 192 張全身圖。施法以原有女角和男角四招關鍵動作為參考，生成兩組各 15 張的完整人物，分別呈現主要姿勢及過渡姿勢。西向鏡像東向。Q、W 依杖尖及掌心配置綠光，E、R 沿用原有法陣與獸首光效，合成共用 A-259。

新序列在素材庫 `素材盤點/2026-12-24_女德魯伊全身版`。基礎圖 110 × 99，施法圖 480 × 480。1,336 格施法序列包含停格及光效變化。檢查低頭、抬臂時的肩頸連接，另核對鏡像持杖、普攻收勢與 R 獸首上緣。舊盤點保留，請勿以舊版入庫。

### A-262｜男德魯伊四招與野狼遊戲用圖

DRU-SK-01 · REVIEW。由 `tools/import_druid_skills.py [body] [wolf] [fx]` 產生，素材庫位置經 `tools/art_paths.py` 取得。

| 素材 | 遊戲路徑 | 來源與說明 |
| --- | --- | --- |
| 男角四招 | `assets/characters/v2/druid/male_skills/` | 角色素材的 Q、W、E、R 原圖，每方向 10 格。西向由東向鏡像。 |
| 野狼 | `assets/characters/summons/druid_wolf/` | 由 `docs/druid-visual/W-wolf-move.gif`、`W-wolf-attack.gif` 去背。只有側面，左向鏡像。 |
| 14 組特效 | `assets/vfx/skills/sk_dru_02..05_*.png` | A-259 的補幀序列。切格資料在 `data/config/skill_vfx_druid_clips.json`。 |
| W 圖示 | `assets/icons/skills/sk_dru_wolf.png` | 取自撲咬圖的狼頭，暫代。E 沿用原神聖守護圖示。 |

待補：野狼透明原圖與南北向、受擊及死亡動作，R 鹿首超出原圖邊界的部分（現以光焰散開處理，需上方與左方各加大約 120 px 重新輸出），女角四招（A-261）。神聖之光法陣原圖 160 px，放大到 165 px 半徑後像素較粗，如需更細可另製大圖。

### A-263｜男女德魯伊共用施法特效

DRU-VIS-06 · REVIEW。§4.3 施法展示改用素材庫「角色/職業角色/德魯伊/1_現用/女/技能」四招，男版在 `1_現用/男/技能`。每向依序 75、84、75、100 格，480 × 480 透明 PNG。女角由全身姿勢分段切換，從男版合成圖依色彩和位置擷取光效，非原始分層檔。核對 Q 杖尖、W 掌心轉杖尖、E 綠環和 R 獸首邊緣。A-259 由戰場另播，勿烘入人物圖。女版合成沿用男版右側畫面，左側 Q、E 重新疊加同套透明序列。

### A-264｜德魯伊新版動作圖

來源為素材庫 `角色/職業角色/德魯伊/1_現用/<男|女>/動作` 與 `技能`，以 `tools/import_druid_skills.py body motions portrait` 匯入到 `assets/characters/v2/druid/{male,female}_motions` 與 `female_skills`，見 DEC-382。

| 仍缺 | 說明 |
|---|---|
| 跳躍、斜向 | 男女都沒有新圖。跳躍沿用舊圖，斜向使用側面圖。 |
| 女角走路 | 身形比她的其他動作修長，正面的手杖拿在另一手，建議重出。側面原圖偏淡。 |
| 男角背面走路 | 原圖偏暗、髮色偏棕，匯入時逐格校色（DEC-389）。上衣下襬比站姿短，重出時請對齊站姿。 |
| 女角造型 | 站姿已取自走路圖（DEC-390），其他動作由匯入工具修成相同身形與顏色（DEC-391）。以走路圖為準重出全部動作可得到最佳效果。 |
| R 獸首 | 上緣與左緣超出原圖，需加大畫布重新輸出，男女相同。女角南向已由定稿解決（LOG-104）。 |

### 女德魯伊南向四招定稿（DRU-VIS-07，2026-12-25）

本次僅更新 A-263、A-264 的女角南向施法來源。素材庫「角色/職業角色/德魯伊/1_現用/女/技能」各技能的「南」下，Q、W、E、R 依序為 75、84、75、100 張 480 × 480 透明 PNG。每招 16 個全身關鍵姿勢。Q 綠葉對齊杖尖，W 綠光由掌心移向杖尖，E 落杖時綠環展開，R 獸首已補全並合成在人物後方。A-264 的獸首裁切提醒仍適用於未更新的方向與遊戲舊圖集。其餘方向與男角維持原檔。

## A-HDCHAR-01｜2026-12-25｜角色高清動作（HD-CHAR-01、DEC-386）

沒有新畫圖，全部由素材庫 `角色/職業角色` 的 640×576 原圖（男劍士三連斬為 384×384）重新縮放。

1. `python tools/import_hd_character.py <專案外的資料夾>`：每張原圖先縮成 110×99，和遊戲現有圖逐像素相同才會採用，並輸出 220×198。初心者死亡動作的邊緣存檔略有不同，改依檔名配對。
2. `godot --headless --path . --script res://tools/pack_hd_character.gd -- --src=<同一資料夾>`：打包成 `assets/characters/v2_hd/<職業>/<動作組>/sprite_frames.res`，動畫名稱與時間沿用原本的動作組。

更換 `v2/` 的角色圖之後，兩步都要重跑，否則畫面會停在舊的高清圖。
德魯伊的動作與施法是合併圖，由 `tools/import_druid_skills.py` 以同樣的取格與位置輸出 2 倍大。只做男角時加 `--druid male`。
缺件：各職業空手的走路、跳躍、攻擊，以及男德魯伊的單張舊動作，沒有同一版原圖。加上 `--models <模型資料夾>` 會用 AI 放大現有圖。

## A-HDMON-01｜2026-12-25｜怪物高清圖（HD-MON-01、DEC-386）

`python tools/import_hd_monsters.py <專案外的資料夾> <模型資料夾>`，再執行 `tools/pack_hd_monsters.gd`。每一格先找素材庫原圖，縮小後和現有圖相同才採用，否則用 AI 放大現有圖。
缺件：`素材盤點/七隻怪物動作_2026-12-19` 的去背動作圖已不在素材庫，七隻怪物（微笑面具野猴、兇狠面具持刀猴、魔法書、小精靈、機器人、蒙面黑衣人、小骷髏）全部是 AI 放大。補回後重跑即可換成原圖。

## A-HDMAP-01｜2026-12-25｜高清地圖（HD-MAP-01、DEC-387）

`python tools/upscale_map.py <模型資料夾> wild_red_rock_1`，輸出到 `assets/maps/wild_hd/`。前景由放大後的地面裁出，兩張完全對齊。模型取得方式寫在程式開頭。

## A-HDART-01｜2026-12-25｜其餘高清圖（HD-ART-01、DEC-392）

更換 `assets/` 內任何地磚、物件、NPC、召喚物、特效或村莊外圍的原圖後，要重做對應的高清圖，否則畫面停在舊圖。

1. `python tools/upscale_art.py <專案外資料夾> <模型資料夾> small effects scenes`，可加 `--only <路徑片段>` 只做一部分。`scenes` 直接輸出到 `assets/maps/scenes_hd/`。
2. `python tools/draw_slimes.py <同一資料夾>` 重畫史萊姆。
3. `godot --headless --path . --script res://tools/pack_hd_art.gd -- --src=<同一資料夾>` 打包到 `assets/hd/`。
4. 執行 `verify_hd_character`。圖片數量有變時，更新其中的 `SMALL_PICTURES`。

野外地圖用 `tools/upscale_map.py`（A-HDMAP-01）。女德魯伊用 `tools/import_hd_character.py --only druid --druid female`，會套用 DEC-391 的修形。

## A-265｜2026-12-24｜潛能重鑄石圖示（AFX-004、DIS-001）

| ID | 素材 | 規格 | 狀態 |
|---|---|---|---|
| A-265 | 潛能重鑄石 | 道具圖示，規格比照強化石，紫色系，與強化石一眼可分；貼圖鍵 `item_reforge_stone`，檔名 `assets/icons/v2/reforge_stone.png` | 已接入（LOG-129）。來源 `道具/潛能重鑄石.png`，256×256。實圖是暗紫灰八角石配橘銅色箭頭，縮小後以橘色為主，與藍紫色強化石可區分，待負責人確認 |

### A-266｜男劍士皇室劍士新版走路與待機

WAR-WALK-01 · REVIEW（LOG-124、DEC-393；避開 PR #70 已用之 A-265）。

- 原始檔位於素材庫 `角色/職業角色/劍士/走路/{S_南,E_東,W_西,N_北}`（保留未動）；去背、北向白金披風校色、西向鏡像東向與 24 格單循環前處理結果存於 `角色/職業角色/劍士/走路/處理完成_2026-12-25/`（含四向 720×720 透明 PNG 序列、待機圖與預覽 GIF）。
- 遊戲用圖集位於 `assets/characters/v2/warrior/male_sword_motions/{walk.png,idle.png,sprite_frames.tres}`（140×139 格、身高 72 px、腳底 y=108、頭部中心對齊、24 格 / 0.60 秒）。
- 重製指令（僅需 Pillow 與素材庫）：

    python tools/import_warrior_royal_walk.py

- 待補／後續：女劍士新版走路與待機、劍士新版攻擊與技能動作（負責人指示後續另行調整）。

### A-267｜男劍士皇室劍士紅金三段連斬

WAR-ATK-01 · REVIEW（LOG-118、DEC-394）。

- 原檔：`角色/職業角色/劍士/Gemini_Generated_Gif_74ad83b0d7bb61f9.gif`（30 格，640×360，保留未動）。
- 前處理透明序列與預覽 GIF：`角色/職業角色/劍士/動作/皇室劍士普攻_2026-12-25/{E_東,W_西}/{combo1,combo2,combo3}/`（11／10／7 格，640×420 透明 PNG，西向鏡像東向）。
- 遊戲圖集：`assets/characters/v2/warrior/male_sword_motions/combo.png`（240×139 格、1680×1112、56 格，身高 72 px、腳底 y=108，重製指令同 `python tools/import_warrior_royal_walk.py`）。
- 待補：女劍士新版普攻與劍士 Q/W/E/R 新版技能動作。
- 2026-12-25 備戰待機升級（LOG-120、DEC-396）：`角色/職業角色/劍士/走路/處理完成_2026-12-25/待機動畫/{S_南,E_東,W_西,N_北}/01..12.png` 與 `預覽/四向備戰待機總覽.gif` 已產出並打包至 `assets/characters/v2/warrior/male_sword_motions/idle.png`（1680×556，4 方向 × 12 格，10 fps 備戰微蹲呼吸循環）。

### A-268｜男劍士皇室劍士 2× 原生高清圖集與立繪

WAR-WALK-01、WAR-ATK-01 · REVIEW（LOG-123、DEC-400）。

- **2× 原生高清圖集**：`assets/characters/v2_hd/warrior/male_sword_motions/sprite_frames.res`（200 張裁切精靈，對齊 `HD-CHAR-01`）。直接由 720×720 走路／待機母圖與 640×420 連斬母圖輸出 2×（280×278、480×278，身高 144 px），重製指令：

    python tools/import_warrior_royal_walk.py --hd-out <專案外暫存資料夾>
    Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/pack_hd_character.gd -- --src=<同一資料夾> --only=warrior/male_sword_motions

- **新版男劍士立繪**：來源 `角色/職業角色/劍士/1_現用/男/立繪.png`（2048×2048，原檔保留不動），清除 `alpha <= 8` 邊緣微塵後以 `1199×1312`（實景 `906×1230`、`bbox=(146, 46, 1052, 1276)`）匯入覆蓋 `assets/characters/v2/portraits/warrior/male.png`。
- **仍缺（P2）**：皇室版跳躍／死亡／天空之城長椅坐姿／Q/W/E/R 技能本體、以及女劍士皇室版全套。

### A-269｜男劍士四方向三段普攻

WAR-ATK-01 · REVIEW（LOG-127、DEC-403）。取代 A-267 的圖，原檔保留。

- 南、北向：`角色/職業角色/劍士/動作/皇室劍士普攻_2026-12-25/{S_南,N_北}/{combo1,combo2,combo3}/`。
- 東、西向：`角色/職業角色/劍士/動作/皇室劍士普攻_2026-12-28_東西重畫/{E_東,W_西}/{combo1,combo2,combo3}/`，西向鏡像東向。
- 規格：16／16／18 格，640×520 透明 PNG。各方向的 `meta.json` 記錄身高、腳底、命中格與每格時間比例。
- 製作：以 agent-sprite-forge 經 Codex 生圖（東向 6 次），再去背、對齊與調色。提示詞、原圖與腳本在 `D:/dev/NewfoundExile/evidence/warrior_ns_combo_trial_v3/`。
- 遊戲圖集：`combo.png`（240×139 格、200 格）與高清 `sprite_frames.res`（344 張）。重製指令同 A-268。
- 未採用：`皇室劍士普攻_2026-12-28_東西清理/`（舊東、西向的清理版），保留備查。
- 待補：東、西向待機圖已於 A-270 更換。南向第 1 刀部分格的劍鞘偏短。

### A-270｜男劍士三刀、收劍與站姿

WAR-ATK-01 · REVIEW（LOG-128、DEC-404）。取代 A-269 的動作與 A-268 的待機圖，原檔保留。

- 素材：`角色/職業角色/劍士/動作/皇室劍士三刀_2026-12-28/{S_南,N_北,E_東,W_西}/`。`格/` 為攻擊用圖，`待機/` 為 12 格站姿，`meta.json` 記錄每段動作的格子順序、每格時間與命中格。
- 動作：`combo1`、`combo2`、`combo3`、`combo1back`（第三刀後接第一刀）、`comboend`（收劍）。640×520 透明 PNG，西向鏡像東向。
- 製作：以 agent-sprite-forge 經 Codex 生圖 5 次，其餘沿用 A-269。東向新火焰依既有火焰重新上色。提示詞、原圖與腳本在 `D:/dev/NewfoundExile/evidence/warrior_combo_flow_v4/`。
- 遊戲圖集：`combo.png`（240×139 格、163 格）、`idle.png` 與高清 `sprite_frames.res`（307 張）。重製指令同 A-268。
- 走路圖已於 A-271 重畫。

### A-271｜男劍士全動作（第三刀收尾、走路、跳躍、死亡）

WAR-ATK-01 · REVIEW（LOG-143、DEC-421）。取代 A-268 的走路圖與 A-270 的第三刀收勢，原檔保留。

- **畫圖規則**：所有畫圖一律使用 `generate2dsprite`，包含它的去背、切格與檢查（DEC-421）。
- **生圖來源**：先用已登入的 Codex CLI。Codex 回報額度用完時改用 Antigravity CLI，先出一張比對畫風，一致才繼續（DEC-421）。
- 素材：`角色/職業角色/劍士/1_現用/男/動作/{S_南,N_北,E_東,W_西}/`。`格/` 為所有動作的圖，`meta.json` 記錄每段動作的格子順序、時間與命中格。640×520 透明 PNG，西向鏡像東向。
- 動作：`idle`、`walk`、`combo1`、`combo2`、`combo3`、`combo1back`、`comboend`、`jump`、`die`。
- 製作：Codex 生圖 23 次（14＋3＋6），三刀的提示詞、原圖與腳本在 `D:/dev/NewfoundExile/evidence/warrior_ew_redraw_v6/` 與 `warrior_sn_redraw_v7/`，其餘動作的提示詞、原圖、檢查結果與腳本在 `D:/dev/NewfoundExile/evidence/warrior_full_redraw_v5/`。
- 遊戲圖集：`idle.png`、`walk.png`、`combo.png`、`action.png`（跳躍、死亡）與高清 `sprite_frames.res`（308 張）。匯入腳本 `tools/import_warrior_royal_walk.py`。
- 待補（P2）：空手的站、走、跳仍為舊造型，需要沒有拿劍的皇室劍士圖。

## WILD-ANIM-09｜2026-12-28｜小熊與梅花鹿四組動作（A-043）

來源是素材庫的 `怪物/monster_翡翠森境_受污染小熊` 與 `_受污染梅花鹿`（640×360，白底加灰色地面陰影）。匯入時自動去掉白底與陰影，再依身高縮小。這四組沒有生成新圖。重做：

1. `python tools/import_wild_monsters.py --only corrupted_deer corrupted_cub`
2. `python tools/import_hd_monsters.py <專案外的資料夾> <模型資料夾> --only corrupted_deer corrupted_cub`（全部由原圖縮小，不需要 AI 模型）
3. `godot --headless --path . --script res://tools/pack_hd_monsters.gd -- --src=<同一資料夾>`

採用的格號在匯入工具的 `KEYED`。梅花鹿待機的 PNG 只有 22 格，缺前 8 格，因此改用同名 GIF。
原圖限制：梅花鹿抬頭的攻擊與受擊格，鹿角頂端有少許超出原圖上緣而被裁掉。

死亡動作在同資料夾的 `倒下/`，以 generate2dsprite 生成，各 6 格、512×512 透明圖，地面線 y=480。原始圖與提示詞是 `raw.png`、`prompt.txt`。畫得比其他動作大，縮放倍率在 `KEYED_FALL`。

## WILD-ANIM-10、HD-MON-02｜2026-12-29｜五隻小怪死亡動作與六隻小怪高清圖

死亡動作在各怪物資料夾的 `倒下/`（清單見匯入工具的 `FALL_DIRS`），規格與上一節相同。這些怪物其他動作的去背原圖已不在素材庫，因此只能加死亡動作，不能整隻重匯。重做：

1. 先從 `assets/enemies/wild_hd/<id>.res` 匯出現有高清圖為 PNG，並保留當時的 `enemy_clips.json`
2. `python tools/import_wild_monsters.py --fall-only`
3. `python tools/refine_hd_monsters.py <現有高清 PNG 資料夾> <當時的 enemy_clips.json> <專案外的輸出資料夾>`
4. `godot --headless --path . --script res://tools/pack_hd_monsters.gd -- --src=<輸出資料夾>`

步驟 3 的動作原圖是素材庫 `素材盤點/小怪動作拼圖_20261229/`，由各怪物資料夾的 640×360 PNG 無損拼成。微笑面具野猴的攻擊缺編號 1 到 8。學徒小骷髏只有 GIF，高清圖沒有更新，只加死亡動作。

## BOSS-BANDIT-01｜2026-12-29｜可怕的山賊頭目

原圖在 `怪物/monster_蒼風草原_可怕的山賊頭目/總圖.png`：每格 768×768、腳底 (384, 704)，由上而下為待機 4、走路 6、攻擊 4、必殺 8（吼叫 2、旋轉 4、虛弱 2）、倒下 6。各列的人物大小不同，倍率在 `import_wild_monsters.py` 的 `ROW_SCALE`。重做：

1. `python tools/import_wild_monsters.py --only boss_bandit_chief`
2. `python tools/import_hd_monsters.py <專案外的輸出資料夾> <模型資料夾> --only boss_bandit_chief`（全部由原圖縮放，不會用到模型）
3. `godot --headless --path . --script res://tools/pack_hd_monsters.gd -- --src=<輸出資料夾>`

## BOSS-MECH-01｜2026-12-30｜不受控的多功能大型機器人

原圖在 `怪物/monster_齒輪荒原_不受控的多功能大型機器人/總圖.png`，格子與列的排法和山賊頭目相同，必殺 8 格為開艙 2、連射 4、散熱 2。飛彈在同資料夾的 `飛彈/`，匯入時一併產生 `assets/enemies/effects/mech_missile.png`。重做方式同 BOSS-BANDIT-01，把 ID 換成 `boss_mech_titan`。

## BOSS-MECH-02｜2026-12-30｜機器人普攻的飛彈與爆炸

原圖在 `怪物/monster_齒輪荒原_不受控的多功能大型機器人/普攻飛彈/普攻飛彈總圖.png`，每格 384 px，三列為大型飛彈 2 格、小型飛彈 2 格、爆炸 6 格。執行 `python tools/import_rocket_fx.py` 產生 `assets/enemies/effects/rocket_{big,small,blast}.png`。彈體必須在格子正中央，爆心在格子寬 0.5、高 0.625 處。

## A-272｜2026-12-29｜11 項小道具 2× 高清手繪圖示（ART-ITEM-HD-01）

| 素材 ID | 範圍 | 1× 遊戲路徑（256×256） | 2× 高清路徑（512×512，`density=2`） | 狀態 |
|---|---|---|---|---|
| `A-272` | 11 項小道具（3 補給消耗品＋5 功能／鍛造／終局＋3 遺留材料） | `assets/icons/v2/{hp_potion,high_potion,berry,gold_coin,enhancement_stone,reforge_stone,appraisal_magnifier,dungeon_atlas,slime_gel,slime_core,core_shard}.png` | `assets/hd/icons/v2/*.res` | INTEGRATED（`REVIEW`，待實機確認） |

- 製作重點：分兩張 3×2 高清圖集切分、四向連通去背與去白邊（含小型生命藥水瓶耳與發光漿果 5 處封閉枝葉縫隙透底），輸出 512×512 透明 RGBA；1× 檔以 2×2 Box 縮圖至 256×256（確保與 2× 檔 `used_rect` 對齊誤差 `< 1 px`），再以 `tools/pack_hd_art.gd` 打包至 `assets/hd/icons/v2/*.res`。
- 4K 審閱對照圖存於 repo 外 `D:/dev/NewfoundExile/evidence/hd_item_icons_11/`。外部素材庫 `D:/dev/遊戲素材/` 原檔未覆蓋。

## A-273｜2026-12-29｜登入主視覺標題底圖（LOGIN-UI-02）

| 素材 ID | 來源（素材庫，未覆蓋） | 專案路徑 | 尺寸與用途 | 狀態 |
|---|---|---|---|---|
| `A-273` | `介面/NewfoundExile-pixel-title.png` | `assets/ui/title_backdrop.png` | `1672×941` RGB；登入標題主畫面與角色大廳滿版底圖（`STRETCH_KEEP_ASPECT_COVERED`＋漸層遮罩） | INTEGRATED（`REVIEW`，待實機確認） |

### A-274｜2026-12-30｜劍士新四招動作與特效

以 generate2dsprite、已登入的 Codex 生成，負責人已定稿。原始素材包在素材庫 `角色/職業角色/劍士/1_現用/男/技能/`：`body/<clip>/<dir>/NN.png`（480×278、腳底 240,216、2 倍）、`fx/`、`manifest.json`（每個效果的時間、錨點與圖層）。西向是東向鏡像。重做：

1. `python tools/import_warrior_v2_skills.py --hd-out <專案外的輸出資料夾>`
2. `godot --headless --path . --script res://tools/pack_hd_character.gd -- --src=<輸出資料夾> --only=warrior/male_sword_skills`

女劍士用同一格式的素材包，加 `--gender female --src <解開的素材包>`。她的 `manifest.json` 只列和男劍士不同的效果，以 `id` 取代，其餘共用。

已知小瑕疵：頭部比例檢查沒過；炎龍斬第一段南向第 9、15 格披風會閃；雷神劍南向第 13 到 15 格手臂擋臉。

### A-275｜2026-12-30｜女劍士皇室全動作與四招

以 generate2dsprite、已登入的 Codex 生成，共 39 次。來源在素材庫 `角色/職業角色/劍士/1_現用/女/`：`動作`（格式同男劍士，三刀已合成火焰）與 `技能`（`body_*.zip`、`manifest.json`）。立繪為同資料夾的 `立繪.png`。重做：

1. `python tools/import_warrior_royal_walk.py --gender female --hd-out <專案外的輸出資料夾>`
2. `python tools/import_warrior_v2_skills.py --gender female --src <解開的素材包> --hd-out <同一個資料夾>`
3. `godot --headless --path . --import`
4. `godot --headless --path . --script res://tools/pack_hd_character.gd -- --src=<輸出資料夾> --only=warrior/female_sword_motions`，再以 `--only=warrior/female_sword_skills` 跑一次

`manifest.json` 的 `blade_tips_all` 記錄男女每一格的劍尖，第 2 步用它移動劍上的特效，結果寫入 `data/config/skill_vfx_warrior_v2_female_clips.json`。同一步也用她的次元裂斬第 3、4 格上色，做成她自己的紫色殘影（`assets/vfx/skills/warrior_v2_female/w.webp`）。男劍士的特效設定重新匯入後，要再跑一次第 2 步。
