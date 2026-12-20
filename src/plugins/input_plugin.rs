use bevy::input::mouse::MouseWheel;
use bevy::input::touch::{TouchInput, TouchPhase};
use bevy::prelude::*;
use bevy::window::PrimaryWindow;

use crate::state::{ActiveModal, AppMode, InputState, UiState};

pub struct InputPlugin;

impl Plugin for InputPlugin {
    fn build(&self, app: &mut App) {
        app.add_systems(PreUpdate, gather_input)
            .add_systems(Last, clear_edge_inputs);
    }
}

fn gather_input(
    mut input: ResMut<InputState>,
    keys: Res<ButtonInput<KeyCode>>,
    mouse_btn: Res<ButtonInput<MouseButton>>,
    mut touch_ev: EventReader<TouchInput>,
    mut wheel_ev: EventReader<MouseWheel>,
    mode: Res<State<AppMode>>,
    ui: Res<UiState>,
    win_q: Query<&Window, With<PrimaryWindow>>,
) {
    let win_size = win_q
        .get_single()
        .map(|w| Vec2::new(w.width().max(1.0), w.height().max(1.0)))
        .unwrap_or(Vec2::new(1280.0, 720.0));

    // Reset continuous analog keyboard vector (touches override below if active)
    let mut kb_move = Vec2::ZERO;
    if keys.pressed(KeyCode::KeyA) || keys.pressed(KeyCode::ArrowLeft) {
        kb_move.x -= 1.0;
    }
    if keys.pressed(KeyCode::KeyD) || keys.pressed(KeyCode::ArrowRight) {
        kb_move.x += 1.0;
    }
    if keys.pressed(KeyCode::KeyW) || keys.pressed(KeyCode::ArrowUp) {
        kb_move.y -= 1.0;
    }
    if keys.pressed(KeyCode::KeyS) || keys.pressed(KeyCode::ArrowDown) {
        kb_move.y += 1.0;
    }

    if keys.just_pressed(KeyCode::KeyJ) {
        input.attack_pressed = true;
    }
    if keys.just_pressed(KeyCode::KeyK) {
        input.parry_pressed = true;
    }
    if keys.just_pressed(KeyCode::KeyL) {
        input.gun_pressed = true;
    }
    if keys.just_pressed(KeyCode::Space) {
        input.dodge_pressed = true;
    }
    if keys.just_pressed(KeyCode::KeyE) {
        input.interact_pressed = true;
    }
    for (idx, code) in [
        KeyCode::Digit1,
        KeyCode::Digit2,
        KeyCode::Digit3,
        KeyCode::Digit4,
        KeyCode::Digit5,
    ]
    .iter()
    .enumerate()
    {
        if keys.just_pressed(*code) {
            input.skill_pressed = Some(idx);
        }
    }

    for w in wheel_ev.read() {
        input.map_zoom_delta += w.y * 0.14;
    }

    if mouse_btn.just_pressed(MouseButton::Left) {
        if let Ok(win) = win_q.get_single() {
            if let Some(pos) = win.cursor_position() {
                input.screen_tap = true;
                input.screen_tap_pos = pos;
            }
        }
    }

    // Native Android multi-touch tracked strictly by touch.id (no index=0 lock!)
    let analog_zone_max_x = win_size.x * 0.36;
    let analog_zone_min_y = win_size.y * 0.42;
    let max_radius = 68.0_f32;

    for ev in touch_ev.read() {
        match ev.phase {
            TouchPhase::Started => {
                input.active_touches.insert(ev.id, ev.position);
                input.screen_tap = true;
                input.screen_tap_pos = ev.position;

                // World map pinch start check
                if ui.modal == ActiveModal::WorldMap {
                    if input.active_touches.len() == 2 {
                        let pts: Vec<Vec2> = input.active_touches.values().copied().collect();
                        input.pinch_prev_dist = Some(pts[0].distance(pts[1]));
                    }
                    continue;
                }

                // Assign left-thumb analog stick independently by touch.id
                if *mode.get() == AppMode::Playing
                    && ui.modal == ActiveModal::None
                    && input.analog_touch_id.is_none()
                    && ev.position.x <= analog_zone_max_x
                    && ev.position.y >= analog_zone_min_y
                {
                    input.analog_touch_id = Some(ev.id);
                    input.analog_origin = ev.position;
                    input.analog_current = ev.position;
                }
            }
            TouchPhase::Moved => {
                let prev = input.active_touches.insert(ev.id, ev.position);

                if ui.modal == ActiveModal::WorldMap {
                    if input.active_touches.len() >= 2 {
                        let pts: Vec<Vec2> = input.active_touches.values().copied().collect();
                        let dist = pts[0].distance(pts[1]);
                        if let Some(prev_d) = input.pinch_prev_dist {
                            input.map_zoom_delta += (dist - prev_d) * 0.0045;
                        }
                        input.pinch_prev_dist = Some(dist);
                    } else if let Some(p) = prev {
                        input.map_pan_delta += ev.position - p;
                    }
                    continue;
                }

                if input.analog_touch_id == Some(ev.id) {
                    input.analog_current = ev.position;
                }
            }
            TouchPhase::Ended | TouchPhase::Canceled => {
                input.active_touches.remove(&ev.id);
                if input.active_touches.len() < 2 {
                    input.pinch_prev_dist = None;
                }
                if input.analog_touch_id == Some(ev.id) {
                    input.analog_touch_id = None;
                    input.analog_origin = Vec2::ZERO;
                    input.analog_current = Vec2::ZERO;
                }
            }
        }
    }

    // Compute final move vector
    if input.analog_touch_id.is_some() {
        let delta = input.analog_current - input.analog_origin;
        let clamped = if delta.length() > max_radius {
            delta.normalize() * max_radius
        } else {
            delta
        };
        let norm = clamped / max_radius;
        input.move_vec = if norm.length() < 0.14 {
            Vec2::ZERO
        } else {
            norm
        };
    } else if kb_move.length_squared() > 0.0 {
        input.move_vec = kb_move.normalize();
    } else {
        input.move_vec = Vec2::ZERO;
    }
}

fn clear_edge_inputs(mut input: ResMut<InputState>) {
    input.clear_edge_flags();
}
