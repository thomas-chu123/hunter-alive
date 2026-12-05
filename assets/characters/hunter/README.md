# 獵人動作圖集

| 路徑 | 用途 |
| --- | --- |
| `hunter_knife/<動作>.png` | 短刀動作。爬梯和攀牆也共用 `climb.png`。 |
| `clay_body/<動作>.png` | 其他武器共用的黏土身體動作。`rope.png` 供所有武器攀繩時使用。 |
| `hunter_knife/atlas.png` | 對照用總覽。遊戲和裝備肖像讀取各動作的獨立圖檔。 |

每張動作圖使用 416×320 px 格子，四欄，從左至右、由上而下讀取。短刀站姿與蹲姿攻擊各 16 幀，短刀跑步與衝刺各 8 幀，兩套翻滾各 6 幀，其餘動作各 4 幀。翻滾第二列的最後兩格留空。角色往左時，遊戲會鏡射朝右的同一幀。

圖格以 (208, 300) 作為繪製原點。共用身體會在遊戲中疊合裝備圖，逐幀握點及繩索接觸點在 `data/characters/hunter_clay_hands.json`。編修人物幀時應同步核對握點，短刀總覽圖也應隨短刀動作圖更新。

```sh
godot --headless --path . --import
godot --headless --path . --script tests/character/hunter_sprite_library_smoke.gd
```
