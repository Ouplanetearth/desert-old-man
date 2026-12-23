# Desert Old Man - Godot 4 Rules
- Engine: Godot 4.x (GDScript), Android landscape, `gl_compatibility`, max 60 FPS + VSync (mát máy, mượt 60fps).
- Viewport: 480x270 (16:9), stretch mode `canvas_items`, aspect `keep_height`, default texture filter Nearest (`0`, pixel-perfect).
- **LUẬT TUYỆT ĐỐI**: CẤM 100% tự vẽ nhân vật, quái, boss, kiếm, nút bấm, icon, thanh máu, rương hay vật phẩm bằng code Python/Godot (chỉ được phép dùng hình ảnh vẽ đàng hoàng cắt từ 5 sheet trong `/sdcard/dom-godot4/assets/dark_sheets/` bằng `Image.NEAREST` + flood-fill xóa nền đen `#000000`).
- Tuyệt đối không mixels, không viền hồng `#FF00FF`, không hở dải đen dưới đáy màn hình.
- Cảm ứng Android dùng `TouchScreenButton` (hỗ trợ multi-touch ăn 100%, không dùng UI Button cho di chuyển/chém/nhảy).
- Hiệu ứng ánh sáng trên Android dùng `Sprite2D` (`CanvasItemMaterial` `blend_mode = ADD`) + `CPUParticles2D` (không dùng `PointLight2D` / `WorldEnvironment Glow` / `GPUParticles2D` gây nóng máy).
