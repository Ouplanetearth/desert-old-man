# Quy Tắc Chuẩn — Desert Old Man (Godot 4.8.stable Android)

## 1. Xưng hô & Phong cách làm việc
- Trả lời ngắn gọn, thẳng thắn bằng tiếng Việt, xưng `tôi` và gọi người dùng là `cậu chủ`.
- Không bịa đặt, không giấu lỗi, báo rõ nguyên nhân gốc và đúng dòng đã sửa.
- Không in API key, token hay secret ra terminal/log.

## 2. Chuẩn Kỹ Thuật & Hiệu Năng Android (Bắt buộc)
- Viewport: `480x270` (`21:9` horizontal strip `630x270`), `canvas_items`, `keep_height`, `gl_compatibility`, `max_fps = 60`, `TEXTURE_FILTER_NEAREST`, `snap_2d_transforms_to_pixel = true`.
- TUYỆT ĐỐI KHÔNG dùng `PointLight2D`, `WorldEnvironment` Glow, hay `GPUParticles2D`. Chỉ dùng `CPUParticles2D` nhẹ, `Line2D`, additive `Sprite2D`, `Tween` và `ColorRect` nhẹ.
- Tối ưu GPU Android TBDR (từ @toanlb.dev):
  - Thanh máu quái siêu nhẹ (`ColorRect`/`_draw()`), `visible = false` khi đầy HP.
  - Dirty-check HUD: chỉ gán lại `Label.text` khi giá trị thực sự đổi.
  - Diệt Overdraw: mọi overlay/fade/vignette/flash phải `visible = false` ngay khi `alpha <= 0.01`.
  - Pool chọn lọc: chỉ pool tên, đạn, tia lửa, damage popup, decal (`<= 12`). Không pool boss hay UI hiếm.
- Camera2D luôn khóa cứng trong biên ảnh nền (`limit_top = 0`, `limit_bottom = 270`, `limit_left = 0`, `limit_right = <map_width>`). Shake nhẹ `<= 3px`, reset `offset = Vector2.ZERO` khi dừng.

## 3. Khung Màn Chơi Bắt Buộc (Chương 3–20)
1. Cutscene mở đầu: letterbox `22px`, zoom Ông Lão + chó, thoại ngắn tiếng Việt, nút `BỎ QUA` (`PROCESS_MODE_ALWAYS`).
2. Không spawn sẵn Mini-Boss/Boss. HUD hiện `Quái: còn X`. Dọn sạch quái thường mới chạy cutscene triệu hồi (zoom + VFX + rung + flash + thoại) rồi mới bật thanh máu boss.
3. AI & Vật lý quái chuẩn:
   - Quái bay (dơi): tắt gravity, kẹp độ cao bay an toàn cách mặt sàn `>= 36px`, lao xuống phải kéo lên lại.
   - Quái mặt đất (bọ, nấm, slime, rễ trườn, xạ thủ): bật gravity, raycast snap chân chạm sàn khi spawn, có `RayCast2D` tránh rơi mép, tách nhẹ khi gần nhau (`dist < 22px`).
   - Xạ Thủ: đặt trên bệ rộng `>= 120px`, tuần tra & giữ khoảng cách `85..170px`, khớp frame kéo cung -> bắn tên.
   - **Cung thủ nhảy bậc (BẮT BUỘC cho mọi cung thủ Chương 3–20, cùng tinh thần `skeleton_archer.gd` Chương 2):** khi Ông Lão áp sát `< 85px` hoặc cung thủ đứng cùng bệ quá lâu (`> ~2.8s`), cung thủ tự chọn bệ cao/xa gần nhất trong tầm nhảy (quét group `one_way_platform` + meta `top_y/left_x/right_x`), chạy ra mép -> nhún `0.16s` -> nhảy parabol (`vy` tính từ độ cao, `vx` theo tổng thời gian bay, có nudge giữa không trung) -> tiếp đất, xoay mặt về Ông Lão, gồng sáng mũi tên `0.4s` rồi bắn. Không bao giờ đứng chôn chân 1 chỗ.
   - Quái Chương 3+ dùng sheet `4x2` (8 frame, hàng trên đi/bay, hàng dưới gồng/tung chiêu/thu hồi), có fallback `Image.load_from_file` nếu thiếu `.import`.
4. Rương máu parkour: spawn ngẫu nhiên 1/4 bệ cao mỗi lượt.
5. Tử vong & UI kết thúc: khi `hp <= 0`, lập tức đặt `hp = 0` và emit HUD `0/...` ngay TRƯỚC khi chạy `anim_oldman_death_4f.png` + zoom camera. Cả 3 nút `CHƠI LẠI`, `VỀ TIỆM THUỐC`, `VỀ MENU` phải dùng chung `StyleBoxTexture` từ `sheet_victory_panel.png`, `PROCESS_MODE_ALWAYS`.
6. Bệ cao/cầu treo/ban công: bắt buộc `one_way_collision = true` mỏng `6-8px`.

## 4. Game Feel 5 Trụ Cột (@anhdev.dongcon & @pt.game91)
- Chém cận chiến: hit-stop `0.04s`, nháy trắng `0.06s`, đẩy lùi, micro zoom `1.04`, tia lửa + vệt kiếm `Line2D`, quái squash & rebound.
- Nhảy/parkour: nhún lấy đà, vươn người, bụi chân 2 đầu, bẹp đàn hồi khi đáp, bóng tròn dưới chân co giãn theo `RayCast2D`.
- Phản đòn (Parry): hit-stop `0.06s`, cả 2 nháy trắng, tia lửa + vòng sóng, zoom `1.08`, tối nền tích tắc `alpha 0.35`, chữ `"PHẢN ĐÒN!"`.
- Lướt (Dash): ép dẹt frame đầu, vòng sóng đạp chân, 3-4 afterimage xanh lam cổ, vệt trắng xé gió.
- Lên cấp: tinh tế, gọn đẹp (vòng elip mỏng dưới chân + 8-10 đốm sáng `2x2px` + chữ `"LÊN CẤP!"` phía trên đầu, KHÔNG vẽ khối tròn/Pac-Man vàng che nhân vật).

## 5. Vệ sinh code, Asset & Kiểm tra bắt buộc
- Khi thay file PNG: luôn xóa cả `.import` lẫn `.godot/imported/<ten>*`.
- Trước khi gọi `.connect(...)` signal trên UI động: luôn kiểm tra `if not sig.is_connected(...)`.
- Trước khi báo hoàn thành: kiểm tra không duplicate `var`, không undeclared identifier, chạy validator:
  `python3 tools/validate_stage.py`
  và chạy kiểm tra thật bằng Godot 4.8 headless:
  `proot-distro login debian --bind /sdcard/dom-godot4:/proj -- env GODOT_SILENCE_ROOT_WARNING=1 godot4 --headless --audio-driver Dummy --path /proj --quit-after 120 res://scenes/Chapter3SporeForest.tscn`
- Chỉ báo xong khi log sạch `ERROR:`.

## 6. Luật Bổ Sung (Khôi phục từ bản cũ)
# Desert Old Man - Godot 4 Rules
- Engine: Godot 4.x (GDScript), Android landscape, `gl_compatibility`, max 60 FPS + VSync (mát máy, mượt 60fps).
- Viewport: 480x270 (16:9), stretch mode `canvas_items`, aspect `keep_height`, default texture filter Nearest (`0`, pixel-perfect).
- **LUẬT TUYỆT ĐỐI**: CẤM 100% tự vẽ nhân vật, quái, boss, kiếm, nút bấm, icon, thanh máu, rương hay vật phẩm bằng code Python/Godot (chỉ được phép dùng hình ảnh vẽ đàng hoàng cắt từ 5 sheet trong `/sdcard/dom-godot4/assets/dark_sheets/` bằng `Image.NEAREST` + flood-fill xóa nền đen `#000000`).
- Tuyệt đối không mixels, không viền hồng `#FF00FF`, không hở dải đen dưới đáy màn hình.
- Cảm ứng Android dùng `TouchScreenButton` (hỗ trợ multi-touch ăn 100%, không dùng UI Button cho di chuyển/chém/nhảy).
- Hiệu ứng ánh sáng trên Android dùng `Sprite2D` (`CanvasItemMaterial` `blend_mode = ADD`) + `CPUParticles2D` (không dùng `PointLight2D` / `WorldEnvironment Glow` / `GPUParticles2D` gây nóng máy).

## 7. Chuẩn Đồng Bộ Art & Quy Tắc Xuyên Suốt (KHÓA CỨNG)
1. **Grimdark gothic 16-bit 2D pixel art** (Blasphemous / Salt and Sanctuary), góc nhìn ngang phẳng tuyệt đối: `Image.NEAREST`, `TEXTURE_FILTER_NEAREST`, `snap_2d_transforms_to_pixel = true`. CẤM nét hoạt hình dễ thương/chibi.
2. Nền đá/sắt/gỗ mục trầm tối; mỗi chương 1 màu nhấn ấm (lửa/đồng cổ) + 1 màu nhấn lạnh riêng (Chương 3: xanh ngọc bào tử).
3. Sprite `#000000` -> alpha 0, mặc định quay trái (`flip_h = dir > 0`), lưới `4x2` (`192x96`) hoặc `2x2`; quái mặt đất căn chung 1 đường đáy chân, quái bay căn giữa.
4. Địa hình là mặt phẳng ngang rõ nét, móng đá nhiều lớp. CẤM dải gạch đen lặp rẻ tiền, CẤM cầu thang chéo/lan can chồng chéo.
5. UI obsidian tối + viền đồng cổ (`assets/dark_sheets/` hoặc `assets/ui/`), font pixel tiếng Việt sắc nét. CẤM `ColorRect` xanh/đen phẳng và CẤM kéo 9-slice rách vạch dọc qua chữ.
6. Quy tắc xuyên suốt game: MỌI cung thủ (Chương 3–20) đều phải nhảy qua lại giữa các bệ cao thấp linh hoạt như Chương 2.
7. Nhạc ải: MainMenu và Hub (ApothecaryShop, VillageStreet, VillageMarket) giữ nhạc menu/làng cũ. MỌI ải chiến đấu Chương 1–20 (kể cả `Chapter3SporeForest.tscn` và template chương mới) gọi `GameState.enter_stage_music()` ngay khi vào ải để crossfade ~0.6s sang `res://assets/audio/bgm_stage_combat.ogg` (loop = true). Boss có track riêng khi triệu hồi; xong trận/chết quay lại track ải; về Menu trả nhạc Menu. TUYỆT ĐỐI không chồng 2 nhạc khi CHƠI LẠI hay chuyển cảnh. Chương 4–20 dùng chung file này, không tạo track ải riêng trừ khi có yêu cầu.
8. Nền nhiều segment: CẤM ghép thẳng các ảnh nền rời cạnh cứng. Mọi màn nhiều segment BẮT BUỘC chọn 1 trong 2: (a) seamless blend + color match vùng nối (feather 48–64px, cân sàn/trần, xoá `.import`/`.ctex` cũ để reimport) — xem `tools/stitch_ch3_background.py`; hoặc (b) background parallax liền mạch + platform/prop modular. Ranh giới nối phải được `tools/validate_stage.py` kiểm tra luma (WARN nếu chênh quá ngưỡng). Nếu chi tiết còn chênh, che khéo bằng prop kiến trúc/cột đá/mảng rêu tiền cảnh đúng phong cách pixel art.
