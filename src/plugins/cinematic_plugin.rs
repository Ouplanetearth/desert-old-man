use bevy::prelude::*;

use crate::data::GameDatabase;
use crate::plugins::assets_plugin::GameAssets;
use crate::state::{
    AppMode, BossIntroEvent, CinematicState, PlayerRuntime, RefreshShopTableEvent, SaveData,
    SaveNowEvent, SfxEvent, UiState, ZoneChangeEvent,
};
use crate::MainCamera3d;

#[derive(Component)]
struct CinematicOverlayRoot;

#[derive(Component)]
struct CineTopBar;

#[derive(Component)]
struct CineBottomBar;

#[derive(Component)]
struct CineBossBanner;

#[derive(Component)]
struct CineBossTitle;

#[derive(Component)]
struct CineBossSub;

#[derive(Component)]
struct CineFlashOverlay;

#[derive(Component)]
struct CineFadeOverlay;

#[derive(Component)]
struct EndingOverlayRoot;

#[derive(Component)]
struct EndingImage;

#[derive(Component)]
struct EndingText;

pub struct CinematicPlugin;

impl Plugin for CinematicPlugin {
    fn build(&self, app: &mut App) {
        app.add_systems(Startup, spawn_cinematic_overlays.after(crate::spawn_main_camera))
            .add_systems(
                Update,
                (
                    handle_zone_change_events,
                    handle_boss_intro_events,
                    tick_cinematics,
                    apply_camera_cinematics,
                ),
            )
            .add_systems(OnEnter(AppMode::EndingCutscene), enter_ending_cutscene)
            .add_systems(
                Update,
                update_ending_cutscene.run_if(in_state(AppMode::EndingCutscene)),
            )
            .add_systems(OnExit(AppMode::EndingCutscene), exit_ending_cutscene);
    }
}

fn spawn_cinematic_overlays(mut commands: Commands, assets: Res<GameAssets>) {
    commands
        .spawn((
            CinematicOverlayRoot,
            Node {
                position_type: PositionType::Absolute,
                width: Val::Percent(100.0),
                height: Val::Percent(100.0),
                ..default()
            },
            GlobalZIndex(80),
            PickingBehavior::IGNORE,
        ))
        .with_children(|parent| {
            // Top letterbox bar (Boss intro)
            parent.spawn((
                CineTopBar,
                Node {
                    position_type: PositionType::Absolute,
                    top: Val::Px(0.0),
                    left: Val::Px(0.0),
                    width: Val::Percent(100.0),
                    height: Val::Percent(0.0),
                    ..default()
                },
                BackgroundColor(Color::srgb(0.03, 0.02, 0.03)),
                PickingBehavior::IGNORE,
            ));
            // Bottom letterbox bar (Boss intro)
            parent.spawn((
                CineBottomBar,
                Node {
                    position_type: PositionType::Absolute,
                    bottom: Val::Px(0.0),
                    left: Val::Px(0.0),
                    width: Val::Percent(100.0),
                    height: Val::Percent(0.0),
                    ..default()
                },
                BackgroundColor(Color::srgb(0.03, 0.02, 0.03)),
                PickingBehavior::IGNORE,
            ));
            // Boss intro banner
            parent
                .spawn((
                    CineBossBanner,
                    Node {
                        position_type: PositionType::Absolute,
                        bottom: Val::Percent(14.0),
                        left: Val::Percent(18.0),
                        width: Val::Percent(64.0),
                        padding: UiRect::all(Val::Px(14.0)),
                        flex_direction: FlexDirection::Column,
                        align_items: AlignItems::Center,
                        ..default()
                    },
                    BackgroundColor(Color::srgba(0.08, 0.04, 0.12, 0.86)),
                    BorderColor(Color::srgb(0.85, 0.65, 0.25)),
                    Visibility::Hidden,
                    PickingBehavior::IGNORE,
                ))
                .with_children(|bp| {
                    bp.spawn((
                        CineBossTitle,
                        Text::new(""),
                        TextFont {
                            font: assets.font_bold.clone(),
                            font_size: 28.0,
                            ..default()
                        },
                        TextColor(Color::srgb(0.98, 0.84, 0.45)),
                    ));
                    bp.spawn((
                        CineBossSub,
                        Text::new(""),
                        TextFont {
                            font: assets.font.clone(),
                            font_size: 16.0,
                            ..default()
                        },
                        TextColor(Color::srgb(0.92, 0.86, 0.76)),
                    ));
                });

            // Screen flash (Parry / lightning / critical)
            parent.spawn((
                CineFlashOverlay,
                Node {
                    position_type: PositionType::Absolute,
                    width: Val::Percent(100.0),
                    height: Val::Percent(100.0),
                    ..default()
                },
                BackgroundColor(Color::srgba(1.0, 0.95, 0.75, 0.0)),
                PickingBehavior::IGNORE,
            ));

            // Full scene fade transition (0.8s death / zone swap)
            parent.spawn((
                CineFadeOverlay,
                Node {
                    position_type: PositionType::Absolute,
                    width: Val::Percent(100.0),
                    height: Val::Percent(100.0),
                    ..default()
                },
                BackgroundColor(Color::srgba(0.02, 0.01, 0.02, 0.0)),
                PickingBehavior::IGNORE,
            ));
        });
}

fn handle_zone_change_events(
    mut evs: EventReader<ZoneChangeEvent>,
    mut cine: ResMut<CinematicState>,
    mut sfx: EventWriter<SfxEvent>,
) {
    for ev in evs.read() {
        let spawn = ev.spawn.unwrap_or_else(|| ev.zone.default_spawn());
        cine.pending_zone = Some((ev.zone, spawn));
        cine.pending_revive = ev.is_revive;
        cine.transition_dir = 2.6; // smooth ~0.38s fade out (slower on revive)
        if ev.is_revive {
            cine.transition_dir = 1.25; // 0.8s dramatic fade!
        } else {
            sfx.send(SfxEvent("door_creak"));
        }
    }
}

fn handle_boss_intro_events(
    mut evs: EventReader<BossIntroEvent>,
    mut cine: ResMut<CinematicState>,
    mut sfx: EventWriter<SfxEvent>,
) {
    for ev in evs.read() {
        cine.boss_intro_timer = 1.8;
        cine.boss_intro_name = ev.name.clone();
        cine.boss_intro_sub = ev.subtitle.clone();
        cine.camera_zoom_offset = -120.0;
        cine.shake_mag = 6.0;
        cine.shake_timer = 0.55;
        sfx.send(SfxEvent("boss_roar"));
    }
}

fn tick_cinematics(
    time: Res<Time>,
    mut cine: ResMut<CinematicState>,
    mut save: ResMut<SaveData>,
    mut player: ResMut<PlayerRuntime>,
    mut ui: ResMut<UiState>,
    mut save_ev: EventWriter<SaveNowEvent>,
    mut refresh_ev: EventWriter<RefreshShopTableEvent>,
    mut top_q: Query<&mut Node, (With<CineTopBar>, Without<CineBottomBar>)>,
    mut bot_q: Query<&mut Node, (With<CineBottomBar>, Without<CineTopBar>)>,
    mut banner_q: Query<&mut Visibility, With<CineBossBanner>>,
    mut btitle_q: Query<&mut Text, (With<CineBossTitle>, Without<CineBossSub>)>,
    mut bsub_q: Query<&mut Text, (With<CineBossSub>, Without<CineBossTitle>)>,
    mut flash_q: Query<&mut BackgroundColor, (With<CineFlashOverlay>, Without<CineFadeOverlay>)>,
    mut fade_q: Query<&mut BackgroundColor, (With<CineFadeOverlay>, Without<CineFlashOverlay>)>,
) {
    let dt = time.delta_secs();
    if cine.hitstop_timer > 0.0 {
        cine.hitstop_timer = (cine.hitstop_timer - dt).max(0.0);
    }
    if cine.shake_timer > 0.0 {
        cine.shake_timer = (cine.shake_timer - dt).max(0.0);
    } else {
        cine.shake_mag = 0.0;
    }
    if cine.flash_alpha > 0.0 {
        cine.flash_alpha = (cine.flash_alpha - dt * 3.8).max(0.0);
    }
    cine.camera_zoom_offset += (0.0 - cine.camera_zoom_offset) * (dt * 3.2).min(1.0);

    // Boss intro letterbox
    let bar_pct = if cine.boss_intro_timer > 0.0 {
        cine.boss_intro_timer = (cine.boss_intro_timer - dt).max(0.0);
        9.5
    } else {
        0.0
    };
    if let Ok(mut n) = top_q.get_single_mut() {
        let cur = match n.height {
            Val::Percent(v) => v,
            _ => 0.0,
        };
        n.height = Val::Percent(cur + (bar_pct - cur) * (dt * 7.0).min(1.0));
    }
    if let Ok(mut n) = bot_q.get_single_mut() {
        let cur = match n.height {
            Val::Percent(v) => v,
            _ => 0.0,
        };
        n.height = Val::Percent(cur + (bar_pct - cur) * (dt * 7.0).min(1.0));
    }
    if let Ok(mut vis) = banner_q.get_single_mut() {
        *vis = if cine.boss_intro_timer > 0.15 {
            Visibility::Visible
        } else {
            Visibility::Hidden
        };
    }
    if let Ok(mut t) = btitle_q.get_single_mut() {
        if cine.boss_intro_timer > 0.0 {
            **t = cine.boss_intro_name.clone();
        }
    }
    if let Ok(mut t) = bsub_q.get_single_mut() {
        if cine.boss_intro_timer > 0.0 {
            **t = cine.boss_intro_sub.clone();
        }
    }

    // Flash
    if let Ok(mut bg) = flash_q.get_single_mut() {
        let srgba = cine.flash_color.to_srgba();
        bg.0 = Color::srgba(srgba.red, srgba.green, srgba.blue, cine.flash_alpha);
    }

    // Scene transition fade
    if cine.transition_dir != 0.0 {
        cine.transition_fade = (cine.transition_fade + cine.transition_dir * dt).clamp(0.0, 1.0);
        if cine.transition_dir > 0.0 && cine.transition_fade >= 1.0 {
            if let Some((zone, spawn)) = cine.pending_zone.take() {
                save.zone = zone;
                player.pos = spawn;
                player.dog_pos = spawn + Vec2::new(-48.0, 12.0);
                player.iframe_timer = 1.0;
                if cine.pending_revive {
                    // Safe non-crash revival in Shop at 50% HP, keep equipped gear, drop small portion of unbanked loot
                    save.hp = (save.max_hp * 0.50).max(50.0);
                    save.stamina = save.max_stamina;
                    save.remove_item("raw_meat", 1);
                    save.remove_item("firewood", 1);
                    ui.close_modal();
                    ui.toast("Ngất giữa hầm ngục — tỉnh lại ở Tiệm (50% HP).");
                    cine.pending_revive = false;
                }
                refresh_ev.send(RefreshShopTableEvent);
                save_ev.send(SaveNowEvent);
            }
            cine.transition_dir = -2.2;
        } else if cine.transition_dir < 0.0 && cine.transition_fade <= 0.0 {
            cine.transition_dir = 0.0;
        }
    }

    if let Ok(mut bg) = fade_q.get_single_mut() {
        bg.0 = Color::srgba(0.02, 0.01, 0.02, cine.transition_fade);
    }
}

fn apply_camera_cinematics(
    time: Res<Time>,
    mode: Res<State<AppMode>>,
    save: Res<SaveData>,
    player: Res<PlayerRuntime>,
    cine: Res<CinematicState>,
    mut cam_q: Query<&mut Transform, With<MainCamera3d>>,
) {
    let Ok(mut tf) = cam_q.get_single_mut() else {
        return;
    };
    let dt = time.delta_secs();
    let t = time.elapsed_secs();

    let (target_x, target_y, base_z) = if *mode.get() == AppMode::Playing {
        let msize = save.zone.map_size();
        let wx = player.pos.x - msize.x * 0.5;
        let wy = msize.y * 0.5 - player.pos.y;
        let clamp_x = (msize.x * 0.5 - 380.0).max(0.0);
        let clamp_y = (msize.y * 0.5 - 210.0).max(0.0);
        let z = if save.zone == crate::state::ZoneId::Shop {
            880.0
        } else {
            920.0
        };
        (
            wx.clamp(-clamp_x, clamp_x),
            wy.clamp(-clamp_y, clamp_y),
            z + cine.camera_zoom_offset,
        )
    } else {
        (0.0, 0.0, 960.0)
    };

    let shake_x = if cine.shake_timer > 0.0 {
        (t * 73.0).sin() * cine.shake_mag
    } else {
        0.0
    };
    let shake_y = if cine.shake_timer > 0.0 {
        (t * 91.0).cos() * cine.shake_mag * 0.75
    } else {
        0.0
    };

    let goal = Vec3::new(target_x + shake_x, target_y - 190.0 + shake_y, base_z);
    tf.translation = tf.translation.lerp(goal, (dt * 6.5).min(1.0));
    let look = Vec3::new(target_x + shake_x * 0.5, target_y + shake_y * 0.5, 0.0);
    tf.look_at(look, Vec3::Y);
}

fn enter_ending_cutscene(
    mut commands: Commands,
    assets: Res<GameAssets>,
    mut cine: ResMut<CinematicState>,
    mut save: ResMut<SaveData>,
    mut save_ev: EventWriter<SaveNowEvent>,
    mut sfx: EventWriter<SfxEvent>,
) {
    cine.ending_timer = 0.0;
    cine.ending_step = 0;
    save.unlock_memory("mem_ending");
    save_ev.send(SaveNowEvent);
    sfx.send(SfxEvent("quest_chime"));

    commands
        .spawn((
            EndingOverlayRoot,
            Node {
                position_type: PositionType::Absolute,
                width: Val::Percent(100.0),
                height: Val::Percent(100.0),
                flex_direction: FlexDirection::Column,
                align_items: AlignItems::Center,
                justify_content: JustifyContent::Center,
                padding: UiRect::all(Val::Px(32.0)),
                row_gap: Val::Px(20.0),
                ..default()
            },
            BackgroundColor(Color::srgba(0.06, 0.05, 0.11, 0.96)),
            GlobalZIndex(95),
        ))
        .with_children(|parent| {
            parent.spawn((
                Text::new("TRUE ENDING — KUISAR THANH KHIẾT"),
                TextFont {
                    font: assets.font_bold.clone(),
                    font_size: 28.0,
                    ..default()
                },
                TextColor(Color::srgb(0.98, 0.85, 0.52)),
            ));
            parent.spawn((
                EndingImage,
                ImageNode::new(assets.kuisar_pure["body_calm"].clone()),
                Node {
                    width: Val::Px(220.0),
                    height: Val::Px(220.0),
                    ..default()
                },
            ));
            parent.spawn((
                EndingText,
                Text::new("Ba di vật ánh sáng đặt đủ. Lớp tro tím rạn ra rồi tan dần vào gió sáng."),
                TextFont {
                    font: assets.font.clone(),
                    font_size: 20.0,
                    ..default()
                },
                TextColor(Color::srgb(0.96, 0.91, 0.80)),
                TextLayout::new_with_justify(JustifyText::Center),
            ));
            parent.spawn((
                Text::new("(Chạm màn hình để tiếp tục tại Hormaruin)"),
                TextFont {
                    font: assets.font.clone(),
                    font_size: 14.0,
                    ..default()
                },
                TextColor(Color::srgb(0.75, 0.68, 0.55)),
            ));
        });
}

fn update_ending_cutscene(
    time: Res<Time>,
    assets: Res<GameAssets>,
    _db: Res<GameDatabase>,
    input: Res<crate::state::InputState>,
    mut cine: ResMut<CinematicState>,
    mut next_mode: ResMut<NextState<AppMode>>,
    mut zone_ev: EventWriter<ZoneChangeEvent>,
    mut img_q: Query<&mut ImageNode, With<EndingImage>>,
    mut txt_q: Query<&mut Text, With<EndingText>>,
) {
    cine.ending_timer += time.delta_secs();
    let lines = [
        (
            "body_struggle",
            "Bảy năm dài, ta cứ tưởng khóa chặt tám cánh cổng là giữ được ốc đảo này...",
        ),
        (
            "body_sad",
            "Nhưng trời thì đứng lại, còn gió cát vẫn lạnh tới tận cửa tiệm của ông.",
        ),
        (
            "body_calm",
            "Cảm ơn đã cầm kiếm xuống tận đây lần nữa, ông bạn già.",
        ),
        (
            "body_farewell",
            "Sáng nay Hormaruin sạch bão rồi. Đẩy cửa tiệm ra bán hàng đi.",
        ),
    ];
    let step = ((cine.ending_timer / 4.2) as usize).min(lines.len() - 1);
    if step != cine.ending_step {
        cine.ending_step = step;
        if let Ok(mut im) = img_q.get_single_mut() {
            im.image = assets.kuisar_pure[lines[step].0].clone();
        }
        if let Ok(mut tx) = txt_q.get_single_mut() {
            **tx = lines[step].1.to_string();
        }
    }
    if (input.screen_tap && cine.ending_timer > 1.2) || cine.ending_timer > 18.0 {
        next_mode.set(AppMode::Playing);
        zone_ev.send(ZoneChangeEvent {
            zone: crate::state::ZoneId::Shop,
            spawn: None,
            is_revive: false,
        });
    }
}

fn exit_ending_cutscene(mut commands: Commands, q: Query<Entity, With<EndingOverlayRoot>>) {
    for e in &q {
        commands.entity(e).despawn_recursive();
    }
}
