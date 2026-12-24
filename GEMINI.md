# Desert Old Man (dom-godot4) — Quy chuẩn chung

Áp dụng đồng nhất cho OpenCode (`AGENTS.md`) và Antigravity (`.antigravity/rules.md`, `GEMINI.md`). Cập nhật cùng nội dung khi đổi quy chuẩn.

## Đồ họa
- Grimdark gothic 16-bit 2D pixel art (horizontal orthographic, `NEAREST`, `snap_2d_transforms_to_pixel=true`).
- 1 nhấn ấm + 1 nhấn lạnh theo chương; cấm chibi/cartoon.
- Sprite nền `#000000` -> alpha; hướng trái mặc định (`flip_h=(dir>0)`).
- Khung: `4x2` (8f) hoặc `2x2` (4f). Căn chung đáy chân (quái bay căn giữa thân).
- Tái sử dụng base silhouette cho biến thể quái Ch.4-20.

## Map & ảnh
- Ưu tiên 1 dải panorama `8:1` (`2160x270`) + 1 sàn phẳng liên tục; bệ trên `one_way_collision=true` dày 6px.
- Đo pixel thật từ ảnh; cấm mirror/ghép cứng gây lệch sàn.
- Ảnh tải nằm ở `/sdcard/Pictures/`.
- Khi ghi đè PNG: xóa sparkle góc dưới phải + xóa cả `.import` và `.godot/imported/<name>*` `.ctex`.

## Máu & Retry
- `MIN_START_POTIONS = 3`; `CHƠI LẠI` luôn >= 3 bình máu.
- `hp <= 0` ép `0` + emit HUD trước khi hiện bảng `THẤT BẠI`.
- `+X HP` phải khớp máu thực hồi; log nguồn sát thương khi debug.
- Đạn/bào tử trúng hoặc hết tầm: tắt collision + `queue_free()` ngay.
- Tỉ lệ rớt máu: Ch.1-2 ~25%, Ch.3+ ~15%.

## Âm thanh & Gameplay
- Nhạc đánh ải dùng chung `res://assets/audio/bgm_stage_combat.ogg` (riêng Menu/Hub).
- Separation steering nhẹ, telegraph rõ, cooldown cân đối.
- Cung thủ toàn game nhảy bệ linh hoạt (chuẩn Ch.2).
- Luồng ải: dọn sạch quái -> Mini-Boss (3 skill VFX) -> Cổng -> Boss Arena (4 skill VFX).
- Mọi sự kiện chính dùng chung `scripts/ui/cinematic_director.gd` (letterbox 22px, pan/zoom kẹp biên, shake, hitstop, thoại đá obsidian–viền đồng, nút `BỎ QUA` PROCESS_MODE_ALWAYS).
- I-frame người chơi >= 0.6s sau khi trúng đòn.

## UI
- Khung đá-đồng 100%; `mouse_filter=IGNORE` cho node trang trí (TextureRect/Label/viền).
- Không đè icon lên chữ/nút; vùng Hướng dẫn né cụm nút phải.
- Chỉ nút bấm thật giữ `STOP`.

## Tối ưu (Batch 9)
- Prefab VFX/đạn/hạt máu phẳng tối giản (1-2 node con: Sprite2D + Area2D), có `MAX_POOL`, dọn sạch khi hết hiệu ứng.
- Trần quái + projectile đồng thời trong stage; gom texture UI gọn, hạn chế state change trên `gl_compatibility`.
- Cấm `PointLight2D`, `WorldEnvironment` Glow, `GPUParticles2D`.

## Git
- `git pull --rebase --autostash` trước khi sửa; `git push` sau khi test PASS.
- Không sửa cùng 1 file `.tscn` trên 2 máy cùng lúc.
- Trước commit lớn: backup vào `_backup_ch3/`.

## Âm thanh & Kiến trúc (Đợt 11)
- Âm thanh: `scripts/audio/sfx_pool.gd` (autoload `SFXPool`), pool 8 `AudioStreamPlayer`, không tạo/xóa node khi đánh. Hàm `play_sfx(id, min_pitch, max_pitch, volume_db, cooldown)`. 12 SFX quái/boss trong `assets/audio/sfx/*.ogg`.
- Kiến trúc资源: `.tscn` giữ node/visual/hitbox; `JSON`/`cfg` giữ balance & save (ghi atomic `.tmp → rename`); `Resource` giữ thông số bất biến có kiểu.
- 4 lõi không đổi: `CombatProcessor`, `SaveSystem`, `balance_config`, `sfx_pool`.
- Cấm `PointLight2D`, `WorldEnvironment` Glow, `GPUParticles2D`.
