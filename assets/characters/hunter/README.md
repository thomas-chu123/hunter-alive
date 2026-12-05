# 獵人動作圖集

| 檔案 | 遊戲用途 |
| --- | --- |
| `hunter_knife/atlas.png` | 短刀專用 8×12 圖集。站姿與蹲姿攻擊各占一個 4×4 區塊。爬梯和攀牆也共用這張圖集的攀爬列。 |
| `clay_body.png` | 共用的 8×10 黏土人物圖集，包含其他武器的持握、攻擊、移動與翼魂，以及所有武器共用的攀繩幀。 |

兩張圖集皆使用 416×320 px 的格子，動作以四欄為一組，從左到右逐列讀取。格子座標和錨點定義在 `scripts/character/hunter_sprites.gd` 與 `scripts/character/hunter_clay_art.gd`。

其他武器的畫面由 Godot 疊合身體幀與裝備圖。武器來源由 `data/equipment/equipment.json` 指定，逐幀握點和繩索接觸點放在 `data/characters/hunter_clay_hands.json`。編修人物幀時應一併核對握點。

```sh
godot --headless --path . --import
godot --headless --path . --script tests/character/hunter_sprite_library_smoke.gd
```
