# 18 張野外地圖：給 Codex 的生成提示詞（A-045）

用途：產生六大區域各三張野外地圖，讓現有怪物從地下城搬到各自的區域。地圖名稱與場景 ID 取自 `data/config/world_config.json`。

## 使用方式

1. 開一個 Codex 工作階段，工作資料夾設為 `D:\Gemini\遊戲素材`。
2. 先貼「A. 共用規格」。
3. 再貼「B. 樣板」，只做第一張。看過風格、比例與格網後再繼續。
4. 樣板通過後，貼一次「C 段共用開頭」，再依序貼 C1～C6，一次一個區域。若中途換新的 Codex 工作階段，要重貼 A 與 C 段共用開頭。

做法沿用星環城：一張完整的地面圖，加上行走格線與前景遮擋，不拆成地磚。

---

## A. 共用規格（每個新的 Codex 工作階段先貼一次）

```text
你要為 Godot 像素風俯視角動作 RPG「NewfoundExile」製作野外戰鬥地圖。先讀完這份規格，不要開始生圖，等我貼出指定地圖再做。

【參考圖】
- 鏡頭、比例、像素質感一律以這張為準：地圖/星環城/精修/星環城場景_精修構圖.png
- 各區村莊的場景圖只參考配色與材質，不要沿用它的透視、遠山、天空或懸空構圖。
- 各區位置與地貌：地圖/世界大地圖/世界大地圖_構圖稿.png
- 怪物外觀在 怪物/ 資料夾，只用來確認怪物站在地面上看得清楚，不可畫進地圖。

【畫面規格】
- 成品為 1664 × 928 的 PNG、RGB、不透明，剛好是 52 × 29 格，每格 32 × 32 像素。生成較大的圖時只能裁切，不要縮放，以免像素大小和星環城不同。
- 高角度俯視，接近正上方。不可有地平線、天空、遠景或消失點，上緣與下緣的物件大小相同。
- 玩家身高約 59 像素，畫面上的門、樹、石階依此比例。一般樹木高約 100～140 像素。
- 左上方光源，清楚的像素色塊與深色輪廓，不要模糊、霧化或柔焦。
- 四邊以樹林、岩壁、牆面或懸崖封住，地圖邊緣不可看起來還能繼續走。

【地面與戰鬥可讀性】
- 可走地面要平坦，用低對比、中等明度的大塊材質，一眼能和障礙物分開。
- 地面不可用鮮紅、亮橘或大片發光圖樣。遊戲會在地上畫紅色圓圈預警 BOSS 招式，地面搶色會看不清楚。
- 通道至少寬 128 像素。不要做死路，也不要只容一人通過的窄縫。
- 障礙物集中在邊緣或成群放在空地之間，不要零散撒在戰鬥區。
- 野外 I、II：3～4 塊大空地，每塊至少 320 × 256 像素，以寬通道串成環狀路線。可走地面約占全圖 55%～65%。
- BOSS 領地：中央一塊至少 960 × 608 像素、完全淨空的場地。BOSS 招式半徑可達 220 像素，玩家需要空間閃避。

【傳送點】
- 在指定的入口、出口位置留一塊約 96 × 96 像素的平整空地，可用石圈、木樁或鋪面暗示位置。
- 不要畫出傳送門本體，遊戲會另外放上去。

【不可出現】
人物、怪物、動物、屍體、文字、符號文字、箭頭、介面、邊框、浮水印、格線。不要畫雨絲、落葉、飄霧這類應該會動的效果。不可模仿其他遊戲的地圖。

【每張地圖的交付檔案】
放在 地圖/野外地圖/<區域>/<地圖名稱>/：
1. <地圖名稱>_場景.png：1664 × 928 地面圖。
2. <地圖名稱>_前景遮擋.png：同尺寸透明 RGBA，只包含玩家可以走到後面的高物件（樹冠、石柱、拱門、建築上半部）。必須用程式從場景圖直接去背取出，保留的像素要和場景圖同位置完全相同，不可重新生圖。
3. 格網配置.json：格式見下方。
4. <地圖名稱>_格網疊圖.png：場景圖疊上半透明格網。綠色可走、紅色阻擋、藍色入口、黃色出口、紫色怪物出生區、白框標出每個前景物件。
5. 生成提示詞.txt：實際使用的提示詞。

【格網配置.json】
{
  "scene_id": "<指定的場景 ID>",
  "name": "<地圖名稱>",
  "tile_pixels": 32,
  "coordinate_origin": "CORE_TILE",
  "ground": { "origin": [848, 464], "size": [1664, 928] },
  "walkable": [[x, y], ...],
  "outer_barriers": [[x, y], ...],
  "boundary_tiles": [],
  "landmarks_and_interactions": { "spawn": [x, y], "return": [x, y], "next": [x, y] },
  "monster_spawns": [ { "center": [x, y], "radius_tiles": 4 } ],
  "lights": [[x, y], ...],
  "overlays": [ { "name": "tree_01", "rect": [左, 上, 寬, 高], "foot_y": 像素 } ]
}
- 格子座標以 (0, 0) 為中心，該格中心位於圖片像素 (848, 464)。格子 (x, y) 的左上角像素是 (832 + 32x, 448 + 32y)。x 為 -26～25，y 為 -14～14。
- 格子有 62% 以上是平坦地面才算 walkable。
- outer_barriers 是緊鄰可走格、含斜角的所有不可走格。
- return 是回到上一張圖的傳送點，next 是前往下一張圖的傳送點，spawn 是玩家出現的位置，在 return 旁邊 2 格。三者都必須可走。
- BOSS 領地沒有 next，改放 "boss": [x, y]，位於場地中央。
- monster_spawns 距離 spawn 至少 8 格，整個範圍都要在可走地面上。BOSS 領地可留空陣列。
- rect 與 foot_y 使用圖片像素。foot_y 是物件接觸地面的位置。

【完成前用程式檢查，並回報每項數字】
- 場景圖尺寸與色彩模式正確。
- 從 spawn 出發，以上下左右移動能走到每一個 walkable 格，也能到 return、next 或 boss。
- 前景遮擋的每個不透明像素都和場景圖相同。
- 可走格數與占全圖 1508 格的百分比。
- BOSS 領地中央有至少 30 × 19 格、沒有任何阻擋的矩形。
- 把該區怪物圖以約 58 像素高疊在空地上，另存一張檢查圖，確認看得清楚。這張檢查圖不算交付成品。
任何一項不合格就修正後再交付。無法達成時照實說明，不要略過。
```

## B. 樣板（先做這一張）

```text
依共用規格製作第一張樣板：赤岩高原的「赤岩峽谷 I」。完成後停下來等我確認，不要接著做其他地圖。

場景 ID：wild_red_rock_1
配色參考：地圖/原野與教官村莊場景/鐵誓營地/鐵誓營地_場景.png
怪物：戴微笑面具的野猴、戴兇狠面具的持刀猴
動線：入口 return 在左側中央，出口 next 在右上。三塊空地繞著中央一座赤岩台地形成環狀路線。

Image prompt:
Use case: stylized-concept. One full-bleed landscape 16:9 playable ground map for an original 2D pixel-art action RPG, matching the camera, object scale and pixel treatment of the Star Ring City reference. Near-vertical high overhead view, constant scale from top to bottom, no horizon, no sky, no vanishing point. A sun-baked canyon floor enclosed on all four edges by tall iron-red layered sandstone walls. Three large open clearings form a loop around one solid red mesa in the middle, joined by broad corridors. The walkable floor is flat packed sand in muted pale ochre and dusty tan with sparse hairline cracks, clearly lighter and less saturated than the red rock. Cliff bases carry small groups of dry orange shrubs, boulders, bleached branches and a few crude timber climbing posts with plain rope. A worn flat stone ring marks an empty landing spot at the middle left edge and another at the upper right. Upper-left sunlight, crisp dark contours, visible hard pixel clusters. Keep the clearings completely empty for combat. No characters, monsters, animals, portals, text, glyphs, arrows, UI, frame, grid, watermark, or painted weather.
```

---

## C. 其餘 17 張（樣板通過後，一次貼一個區域）

以下每段 Image prompt 都要接在這段共用開頭之後：

```text
【C 段共用開頭：以下每張圖的 Image prompt 前面都先加上這一段】
Use case: stylized-concept. One full-bleed landscape 16:9 playable ground map for an original 2D pixel-art action RPG, matching the camera, object scale and pixel treatment of the Star Ring City reference and the approved 赤岩峽谷 I map. Near-vertical high overhead view, constant scale from top to bottom, no horizon, no sky, no vanishing point. Upper-left light, crisp dark contours, visible hard pixel clusters. All four edges are sealed by solid terrain. Combat floors are flat, mid-value, low-contrast and completely empty. No characters, monsters, animals, portals, text, glyphs, arrows, UI, frame, grid, watermark, or painted weather.
```

### C1. 赤岩高原（戰士區，接續樣板）

```text
依共用規格與已通過的樣板，製作赤岩高原剩下兩張。配色參考鐵誓營地場景圖，沙地要和樣板一致。

1.「赤岩部落外圍 II」，場景 ID：wild_red_rock_2
怪物：野猴、持刀猴。入口 return 在左下，出口 next 在右側中央。四塊空地，部落木柵把路線分成上下兩條，在右側會合。
Image prompt: The outskirts of an abandoned canyon tribe settlement. Four open clearings of packed pale ochre sand, split into an upper and a lower route by long runs of sharpened timber palisade and low red rock shelves, rejoining on the right. Along the walls only: hide tents, drying racks, stacked clay jars, rope bridges that lie flat against cliffs, unlit stone fire pits, tall carved wooden posts with simple geometric monkey-mask shapes. Iron-red cliffs around the outside. Flat empty stone rings at the lower left and the middle right.

2.「赤岩巨猩領地」，場景 ID：wild_red_rock_boss
BOSS：巨大肌肉黑猩猩，招式會重擊地面。入口 return 在下方中央，boss 在正中央。
Image prompt: A vast natural canyon amphitheatre, the lair of a giant ape. One enormous unobstructed oval arena of compacted pale sandy ground fills the center, with only faint shallow ripples and hairline fractures. Around its rim: tiered red sandstone ledges, snapped tree trunks, piles of huge boulders, torn vines, a few oversized broken mask totems leaning on the cliffs. A single wide ramp opens at the bottom center with a flat empty stone ring.
```

### C2. 星輝群峰（魔法師區）

```text
依共用規格製作星輝群峰三張。配色參考：地圖/原野與教官村莊場景/星塔村/星塔村_場景.png。
地面用灰藍或淡紫灰石板，避免大片高彩度紫色，發光只用在邊緣裝飾。

1.「星霧林徑 I」，場景 ID：wild_starlight_1
怪物：飛行失控的魔法書、憤怒的小精靈（兩者都會遠程攻擊，空地要寬）。入口 return 在下方偏左，出口 next 在上方偏右。三塊空地呈彎月形相連。
Image prompt: A high mountain forest at dusk. Three wide clearings in a crescent, floor of short blue-grey grass and worn slate paving, linked by broad curving stone paths. Dense indigo and blue-violet conifers close every edge, with clusters of small pale cyan crystals, low broken observatory walls and a few brass lanterns along the tree line. Banks of still pale cloud sit only beyond the outer cliff edge, never over the floor. Flat empty star-shaped paving marks at the lower left and the upper right.

2.「浮空學院外廊 II」，場景 ID：wild_starlight_2
怪物：魔法書、小精靈。入口 return 在左側中央，出口 next 在右側中央。四座石造平台由寬橋連成環狀，橋面至少寬 160 像素。
Image prompt: The outer galleries of a floating academy of magic. Four broad terraces of muted lavender-grey flagstone joined in a ring by very wide stone bridges with low balustrades, around a central void of soft deep-blue cloud. Along terrace edges: tall bookcases built into walls, fallen columns, brass armillary spheres, navy-tiled gatehouse roofs, potted silver trees. Restrained silver geometric inlay in the paving, no glowing floor. The void and the outside cloud read clearly as not walkable. Flat empty circular paving at the middle left and the middle right.

3.「不死法師聖壇」，場景 ID：wild_starlight_boss
BOSS：不死的骷髏魔法師，會同時召喚最多 15 隻小骷髏，場地要特別空。入口 return 在下方中央，boss 在正中央。
Image prompt: A ruined ritual sanctum on a mountain summit. One enormous unobstructed circular arena of worn blue-grey stone, with a single thin, dim ring inlay near its outer edge and nothing in the middle. The rim holds broken bookshelves, cracked obelisks, unlit candle stands, tattered navy drapes on leaning pillars, and pale violet crystals growing from the surrounding rock. Cold subdued light. A wide stair opens at the bottom center with a flat empty landing.
```

### C3. 翡翠森境（德魯伊區）

```text
依共用規格製作翡翠森境三張。配色參考：地圖/原野與教官村莊場景/古木庇護所/古木庇護所_場景.png。
三張由明亮逐漸變成受污染。污染用暗紫褐色的樹根與枯木表現，只出現在邊緣，不可鋪滿地面。

1.「翡翠草原 I」，場景 ID：wild_emerald_1
怪物：受污染的梅花鹿、受污染的小熊。入口 return 在右側中央，出口 next 在左上。三塊草地繞著一個小池塘。
Image prompt: A sunny jade meadow in an old forest. Three wide clearings of short even grass in soft sage green loop around one small clear pond with reed banks. Broad oaks, mossy boulders, fallen logs, fern beds and low wildflowers stay along the edges and the pond shore. A few trees at the far left show dull purple-brown roots as the first sign of blight. Flat empty rings of mossy stones at the middle right and the upper left.

2.「暗蝕古林 II」，場景 ID：wild_emerald_2
怪物：梅花鹿、小熊。入口 return 在右下，出口 next 在左側中央。四塊空地由巨樹根隔開。
Image prompt: A deep ancient forest half taken by blight. Four clearings of muted moss and leaf-litter earth, separated by groups of giant tree trunks and thick raised roots, joined by broad paths. Healthy dark green canopy on the right side gradually changes to bare grey trees, purple-brown thorned roots and dull fungus shelves on the left. The floor stays an even muted olive-brown all the way through and is never darker than the characters need. Small hollow stumps and broken druid stone markers without writing at the edges. Flat empty mossy stone rings at the lower right and the middle left.

3.「狂暴巨熊秘境」，場景 ID：wild_emerald_boss
BOSS：受污染的狂暴巨熊，吼叫半徑 220 像素。入口 return 在右側中央，boss 在正中央。
Image prompt: The hidden den of a blighted giant bear. One enormous unobstructed oval arena of trampled earth and thin muted grass. Its rim is a wall of colossal oak roots, torn trunks with deep claw marks, heaps of broken branches, a dark cave mouth at the top set into rock and not enterable, and patches of purple-brown thorns. Shafts of plain daylight fall evenly, with no bright spots on the floor. A wide gap opens at the middle right with a flat empty ring of stones.
```

### C4. 齒輪荒原（機械師區）

```text
依共用規格製作齒輪荒原三張。配色參考：地圖/原野與教官村莊場景/銅輪工坊/銅輪工坊_場景.png。
主題是陰雨中的蒸汽工業都市。用潮濕的深色地面與小水窪表現雨天，不要畫雨絲。爐火與燈光只放在邊緣。
散落的機械零件不可看起來像機器人，避免和怪物混淆。

1.「蒸汽外區 I」，場景 ID：wild_gear_1
怪物：不受控的機器人（遠程射擊，需要一些可躲的掩體）。入口 return 在左側中央，出口 next 在右下。三塊空地，中間以兩組大型鍋爐隔開。
Image prompt: The rain-soaked outskirts of a steam-powered factory city. Three wide yards of damp grey-brown cobblestone and riveted steel plate, divided by two solid groups of large copper boilers that serve as cover, joined by broad service roads. Brick workshops, pipe racks, coal bins, chimneys seen from above and amber gas lamps line the outer edges. Small flat puddles with dull reflections, none larger than a doorway. Flat empty round steel plates at the middle left and the lower right.

2.「鋼鐵廢廠 II」，場景 ID：wild_gear_2
怪物：不受控的機器人。入口 return 在左上，出口 next 在右側中央。四塊廠區，以停擺的輸送帶與鋼架分隔，形成兩條路線。
Image prompt: An abandoned steelworks with its roof gone. Four open factory floors of scuffed blue-grey steel plate and stained concrete, split into two routes by stopped conveyor lines, gantry crane legs and stacks of rusted beams, rejoining on the right. Huge still gears, cold furnaces, slag heaps and broken riveted walls fill the edges. Muted rust, brown and slate colors, only tiny amber lights by the walls. Flat empty round steel plates at the upper left and the middle right.

3.「機樞反應廣場」，場景 ID：wild_gear_boss
BOSS：不受控的多功能大型機器人，會在地上同時出現 10 個紅圈。地面必須非常乾淨。入口 return 在下方中央，boss 在正中央。
Image prompt: The central reactor plaza of a steam city. One enormous unobstructed square arena with cut corners, paved in large plain matte grey steel panels with thin seams, no vents, lights, rails or markings inside it. Around the rim: four massive dormant copper reactor towers at the corners, thick pipe bundles, pressure tanks, catwalks and brick walls with small teal gauges. Damp surfaces with a dull sheen. A wide gate opening at the bottom center with a flat empty round plate.
```

### C5. 蒼風草原（槍騎兵區）

```text
依共用規格製作蒼風草原三張。主題是深山竹林與武道高地，不是開闊草原。
配色可參考 地圖/原野與教官村莊場景/風矛前哨/風矛前哨_場景.png，但那張有遠山與地平線，鏡頭不可沿用。
旗幟一律空白，不要有文字或徽記。

1.「深山竹林 I」，場景 ID：wild_azure_1
怪物：蒙面的黑衣人、蒙面的刀客。入口 return 在上方中央，出口 next 在下方偏右。三塊空地由竹叢隔開。
Image prompt: A quiet mountain bamboo forest. Three wide clearings of packed pale earth and short sage grass, separated by dense solid groves of tall bamboo seen from above, joined by broad winding paths. Mossy granite boulders, a narrow stream with a wide flat timber bridge near the left edge, bundles of cut bamboo and two plain stone lanterns stay at the borders. Cool sage and grey-green palette, the floor clearly lighter than the bamboo. Flat empty rings of flat stones at the top center and the lower right.

2.「武道高地 II」，場景 ID：wild_azure_2
怪物：黑衣人、刀客。入口 return 在左上，出口 next 在右下。四塊不同用途的練武場，高低差只用低矮石階表現，全部可走。
Image prompt: A martial arts highland on a rocky plateau. Four broad training courts on gently stepped ground, floors of swept pale sand, grey flagstone and worn timber decking, joined by very wide shallow stone steps. Wooden training posts, weapon racks, straw targets, blank cream banners, low dark-tiled walls and wind-bent pines stand only along the court edges. Outer cliffs drop away and are clearly not walkable. Flat empty stone circles at the upper left and the lower right.

3.「山賊頭目營寨」，場景 ID：wild_azure_boss
BOSS：可怕的山賊頭目，會旋轉大刀橫掃。入口 return 在左側中央，boss 在正中央。
Image prompt: A bandit stronghold in a mountain hollow. One enormous unobstructed oval arena of hard trodden tan earth. The rim is a ring of rough log palisades, two low watchtowers seen from above, patched canvas tents, stolen crates and barrels, a cold cooking hearth, blank torn dark-green banners and bamboo behind the wall. A wide broken gate opens at the middle left with a flat empty ring of stones.
```

### C6. 幽影林地（忍者區）

```text
依共用規格製作幽影林地三張。配色參考：地圖/原野與教官村莊場景/暮影聚落/暮影聚落_場景.png。
主題是終年漆黑的密林，但可走地面要維持中等明度，讓深色怪物仍看得清楚。黑暗只用在邊緣樹林。
這一區的怪物就是會動的雕像。背景石像必須殘破、長滿青苔或只剩半身，而且只放在不可走的邊緣，不可和怪物混淆。

1.「漆黑密林 I」，場景 ID：wild_shadow_1
怪物：會移動的雕像、會移動的持刀雕像。入口 return 在右下，出口 next 在左上。三塊空地呈 S 形相連，另有一條外側通道形成環狀路線。
Image prompt: A forest where daylight never arrives. Three wide clearings in an S shape plus one broad outer path that closes the loop. The floor is even grey-lilac gravel and pale dry earth, clearly lighter than everything around it. Near-black indigo trees with dim violet foliage, twisted roots, black pools and low ruined stone walls seal the edges, with a few small teal paper lanterns on posts. Flat empty rings of pale stones at the lower right and the upper left.

2.「詭譎石像道 II」，場景 ID：wild_shadow_2
怪物：會移動的雕像、會移動的持刀雕像。入口 return 在左下，出口 next 在上方中央。兩條寬闊石道在中央與上方廣場交會。
Image prompt: An ancient processional way lost in a dark forest. Two very wide avenues of worn grey-violet flagstone meet at a central square and again at an upper square, giving four open fighting areas. Outside the paving only: rows of crumbled, headless, moss-covered stone figures sunk into the undergrowth, toppled pedestals, cracked stone lanterns with faint teal light, black-violet trees. The avenues themselves stay completely empty. Flat empty round paving at the lower left and the top center.

3.「妖刀幽谷」，場景 ID：wild_shadow_boss
BOSS：持妖刀的蒙面刀客，會瞬移到紅圈位置拔刀斬。入口 return 在下方中央，boss 在正中央。
Image prompt: A silent gorge where a cursed sword was kept. One enormous unobstructed oval arena of smooth pale grey-lilac gravel raked in very faint broad curves. The rim holds dark violet cliffs, a ruined open shrine against the top wall, broken wooden gate posts with plain frayed rope, old blades rusted into the rocks far outside the arena, black pines and dim teal lanterns. No red anywhere. A wide stone path opens at the bottom center with a flat empty round landing.
```

---

## 驗收時看什麼

- 和 `星環城場景_精修構圖.png` 並排，樹木、石塊與像素大小要一致。
- 地面夠平、夠亮，怪物與紅圈放上去看得清楚。
- 畫面裡沒有人物、怪物、傳送門本體、文字或格線。
- 格網疊圖的綠色範圍和眼睛看到的地面相符。
- 同一區三張看得出是同一個地方。

匯入遊戲前的程式工作（新場景、傳送連接、怪物出生、大地圖開放）屬於 `PR-19`，不需要 Codex 處理。
