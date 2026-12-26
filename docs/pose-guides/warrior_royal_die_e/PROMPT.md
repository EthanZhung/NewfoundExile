# 給 Codex：皇室男劍士持劍死亡，朝東 6 格

在專案根目錄開 Codex，貼上這一句：

> 讀 `docs/pose-guides/warrior_royal_die_e/PROMPT.md`，照「Codex 的工作」做完，最後回報檢查結果。

## Codex 的工作

1. 看過本資料夾的 `guide.png`（姿勢圖）與 `character.png`（人物造型）。
2. 用你的圖片生成功能畫一張圖。附上這兩張參考圖，第 1 張是 `guide.png`，第 2 張是 `character.png`，提示詞用下方「繪圖提示詞」全文。不要用程式拼貼、變形或描圖代替繪圖。
3. 素材庫位置讀 `tools/art_library.json`。把原圖存到素材庫的 `角色/職業角色/劍士/動作/皇室劍士死亡_朝東試作/原圖_01.png`。檔名已存在就用下一個號碼，不覆寫、不刪除任何檔案。
4. 執行（`<素材夾>` 是上一步的資料夾，`<號碼>` 與原圖相同）：

   ```
   python tools/cut_pose_sheet.py docs/pose-guides/warrior_royal_die_e "<素材夾>/原圖_<號碼>.png" "<素材夾>/檢查_<號碼>"
   ```

5. 出現 `[FAIL]` 時，把英文原因加到提示詞最後，再附上失敗的那張圖重畫。最多重畫 2 次。
6. 程式通過後，自己看 `check.png` 與 `preview.gif`：是否為同一個人、手腳與劍的數量是否正確、六格的服裝是否一致。有錯也算在 2 次重畫內。
7. 回報最好的一次在哪個資料夾、`report.txt` 內容與你看到的缺點。不要改遊戲的 `assets/`、`data/`，不要提交或推送。

## 繪圖提示詞

```text
Image 1 is a POSE SHEET: a plain mannequin shown 6 times, in 2 rows of 3, read left to right, top row first. They are 6 moments of one move: a knight is struck, staggers, falls on his back and lies still. The mannequin only shows the POSE. Its RIGHT arm is red, its RIGHT leg yellow, its LEFT arm blue, its LEFT leg green. The small black dot is its eye. The flat magenta shape is his SWORD.

Image 2 is the CHARACTER: the large figure on the left is the design to follow. The small figures show the same man from other sides.

Draw the character of image 2 six times on ONE sheet, 3:2 landscape, 1536x1024, one in place of each mannequin of image 1: at the same place, the same size and in exactly the same pose. Each arm, leg, foot and the head is where the mannequin has it and bent as it is bent. Keep the mannequin's proportions: a large head on a small body. He faces RIGHT in the first three.

The same man in all six: tousled brown hair, white and silver plate armour with gold trim, white coat with gold embroidery, dark red belt, black trousers, silver greaves, dark gauntlets, and a white cape with gold embroidery and a deep red lining. Same face, colours, line and shading as image 2: detailed game sprite art with clean dark outlines.

The sword is the one of image 2: ornate gold guard with a red gem, a pale steel blade with a red glowing edge. Exactly ONE sword in each frame, in place of the magenta shape, with the same angle and length.

Frame 1 (top left): struck, still standing, the sword in his RIGHT hand pointing forward and down.
Frame 2 (top middle): bent forward in pain, knees bending, the sword still in his right hand.
Frame 3 (top right): losing his balance backwards, knees bent, the sword in his right hand rising.
Frame 4 (bottom left): falling on his back, seat near the ground, the sword in his right hand pointing up.
Frame 5 (bottom middle): his back hits the ground, right arm straight up, the sword just leaving his open right hand.
Frame 6 (bottom right): lying still on his back, eyes closed, both hands empty, the sword lying flat on the ground in front of him. No blood.

The cape is behind him: hanging in frames 1 and 2, flying up a little as he falls in frames 3 and 4, spread flat under him in frames 5 and 6. It stays close to the body and never covers the face, the right arm or the sword.

Background: one flat pure green, #00FF00, everywhere, also between the arms and legs. No ground, shadow, glow around the figure, lines, frames, numbers or text. Nothing of the mannequin is left: no red, yellow, blue or green limbs, no magenta, no bare body. No figure touches another one or crosses into the next cell; the cells are 512x512.
```

## 來源

姿勢圖以 [spritecast](https://github.com/Sunghwan0112/spritecast)（MIT）的 3D 假人算出，動作為 Quaternius Universal Animation Library 的 `Death01`（CC0）。頭部放大到接近本角色的比例，劍的位置另外畫上。人物圖取自 PR #74 的立繪與高清影格。
