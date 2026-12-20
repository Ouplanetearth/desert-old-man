use bevy::audio::Volume;
use bevy::ecs::system::SystemParam;
use bevy::prelude::*;

use crate::data::GameDatabase;
use crate::plugins::assets_plugin::GameAssets;
use crate::state::{
    AppMode, InputState, NarrationDuckEvent, SaveData, SfxEvent, ZoneChangeEvent, ZoneId,
};

#[derive(Resource, Default)]
struct IntroState {
    scene_idx: usize,
    elapsed: f32,
    total_scene_time: f32,
    narration_entity: Option<Entity>,
    exiting: bool,
    exit_progress: f32,
}

#[derive(Component)]
struct IntroRoot;

#[derive(Component)]
struct IntroBgImage;

#[derive(Component)]
struct IntroKuisarShadow;

#[derive(Component)]
struct IntroTableOverlay;

#[derive(Component)]
struct IntroLogoOverlay;

#[derive(Component)]
struct IntroFlashPurple;

#[derive(Component)]
struct IntroLetterboxTop;

#[derive(Component)]
struct IntroLetterboxBottom;

#[derive(Component)]
struct IntroSubtitleText;

#[derive(Component)]
struct IntroSceneCounter;

#[derive(Component)]
struct IntroSkipBtn;

#[derive(Component)]
struct IntroParticle {
    vel: Vec2,
    phase: f32,
}

pub struct IntroCutscenePlugin;

impl Plugin for IntroCutscenePlugin {
    fn build(&self, app: &mut App) {
        app.insert_resource(IntroState::default())
            .add_systems(OnEnter(AppMode::IntroCutscene), enter_intro)
            .add_systems(
                Update,
                tick_intro.run_if(in_state(AppMode::IntroCutscene)),
            )
            .add_systems(OnExit(AppMode::IntroCutscene), exit_intro);
    }
}

fn enter_intro(
    mut commands: Commands,
    assets: Res<GameAssets>,
    db: Res<GameDatabase>,
    mut st: ResMut<IntroState>,
    mut duck: EventWriter<NarrationDuckEvent>,
) {
    st.scene_idx = 0;
    st.elapsed = 0.0;
    st.exiting = false;
    st.exit_progress = 0.0;
    st.total_scene_time = db
        .intro_scenes
        .first()
        .map(|s| s.duration)
        .unwrap_or(10.0);
    duck.send(NarrationDuckEvent(true));

    let first_bg = db
        .intro_scenes
        .first()
        .map(|s| assets.map_tex(&s.bg))
        .unwrap_or_else(|| assets.map_tex("maps/bg_town_hormaruin.png"));
    let first_sub = db
        .intro_scenes
        .first()
        .map(|s| s.subtitle.clone())
        .unwrap_or_default();

    commands
        .spawn((
            IntroRoot,
            Node {
                position_type: PositionType::Absolute,
                width: Val::Percent(100.0),
                height: Val::Percent(100.0),
                overflow: Overflow::clip(),
                ..default()
            },
            BackgroundColor(Color::srgb(0.03, 0.02, 0.02)),
            GlobalZIndex(90),
        ))
        .with_children(|parent| {
            // Ken Burns panning background
            parent.spawn((
                IntroBgImage,
                ImageNode::new(first_bg),
                Node {
                    position_type: PositionType::Absolute,
                    left: Val::Percent(-8.0),
                    top: Val::Percent(-8.0),
                    width: Val::Percent(116.0),
                    height: Val::Percent(116.0),
                    ..default()
                },
            ));

            // Scene 2 Kuisar Obsidian Silhouette
            parent.spawn((
                IntroKuisarShadow,
                ImageNode::new(assets.vfx["intro_kuisar_shadow"].clone()),
                Node {
                    position_type: PositionType::Absolute,
                    right: Val::Percent(12.0),
                    top: Val::Percent(16.0),
                    width: Val::Px(260.0),
                    height: Val::Px(300.0),
                    ..default()
                },
                Visibility::Hidden,
            ));

            // Scene 4 & 5 shop table overlay
            parent.spawn((
                IntroTableOverlay,
                ImageNode::new(assets.props["shop_table_12slots"].clone()),
                Node {
                    position_type: PositionType::Absolute,
                    left: Val::Percent(29.0),
                    bottom: Val::Percent(24.0),
                    width: Val::Px(420.0),
                    height: Val::Px(196.0),
                    ..default()
                },
                Visibility::Hidden,
            ));

            // Scene 6 D O M Logo
            parent.spawn((
                IntroLogoOverlay,
                ImageNode::new(assets.ui_tex("logo_dom")),
                Node {
                    position_type: PositionType::Absolute,
                    left: Val::Percent(37.0),
                    top: Val::Percent(18.0),
                    width: Val::Px(280.0),
                    height: Val::Px(280.0),
                    ..default()
                },
                Visibility::Hidden,
            ));

            // Floating foreground sand / ember particles
            for i in 0..18 {
                let is_ember = i % 3 == 0;
                let tex = if is_ember {
                    assets.vfx["particle_ember"].clone()
                } else {
                    assets.vfx["particle_sand"].clone()
                };
                parent.spawn((
                    IntroParticle {
                        vel: Vec2::new(38.0 + (i as f32) * 5.5, -14.0 + ((i % 5) as f32) * 6.0),
                        phase: i as f32 * 0.7,
                    },
                    ImageNode::new(tex),
                    Node {
                        position_type: PositionType::Absolute,
                        left: Val::Percent(((i * 37) % 100) as f32),
                        top: Val::Percent(((i * 53) % 100) as f32),
                        width: Val::Px(if is_ember { 10.0 } else { 14.0 }),
                        height: Val::Px(if is_ember { 10.0 } else { 6.0 }),
                        ..default()
                    },
                    PickingBehavior::IGNORE,
                ));
            }

            // Vignette
            parent.spawn((
                ImageNode::new(assets.ui_tex("vignette_radial")),
                Node {
                    position_type: PositionType::Absolute,
                    width: Val::Percent(100.0),
                    height: Val::Percent(100.0),
                    ..default()
                },
                PickingBehavior::IGNORE,
            ));

            // Purple lightning flash (Scene 2)
            parent.spawn((
                IntroFlashPurple,
                Node {
                    position_type: PositionType::Absolute,
                    width: Val::Percent(100.0),
                    height: Val::Percent(100.0),
                    ..default()
                },
                BackgroundColor(Color::srgba(0.62, 0.25, 0.92, 0.0)),
                PickingBehavior::IGNORE,
            ));

            // Top Letterbox 2.35:1
            parent
                .spawn((
                    IntroLetterboxTop,
                    Node {
                        position_type: PositionType::Absolute,
                        top: Val::Px(0.0),
                        left: Val::Px(0.0),
                        width: Val::Percent(100.0),
                        height: Val::Percent(13.5),
                        justify_content: JustifyContent::SpaceBetween,
                        align_items: AlignItems::Center,
                        padding: UiRect::horizontal(Val::Px(24.0)),
                        ..default()
                    },
                    BackgroundColor(Color::srgb(0.02, 0.015, 0.02)),
                ))
                .with_children(|top| {
                    top.spawn((
                        IntroSceneCounter,
                        Text::new("HORMARUIN · 1 / 6"),
                        TextFont {
                            font: assets.font.clone(),
                            font_size: 13.0,
                            ..default()
                        },
                        TextColor(Color::srgb(0.84, 0.72, 0.48)),
                    ));
                    top.spawn((
                        IntroSkipBtn,
                        Button,
                        Node {
                            padding: UiRect::axes(Val::Px(14.0), Val::Px(6.0)),
                            border: UiRect::all(Val::Px(1.5)),
                            ..default()
                        },
                        BackgroundColor(Color::srgba(0.28, 0.17, 0.10, 0.92)),
                        BorderColor(Color::srgb(0.85, 0.65, 0.28)),
                    ))
                    .with_children(|b| {
                        b.spawn((
                            Text::new("BỎ QUA >>"),
                            TextFont {
                                font: assets.font_bold.clone(),
                                font_size: 13.0,
                                ..default()
                            },
                            TextColor(Color::srgb(0.98, 0.88, 0.62)),
                        ));
                    });
                });

            // Bottom Letterbox 2.35:1 with crisp Vietnamese subtitles
            parent
                .spawn((
                    IntroLetterboxBottom,
                    Node {
                        position_type: PositionType::Absolute,
                        bottom: Val::Px(0.0),
                        left: Val::Px(0.0),
                        width: Val::Percent(100.0),
                        height: Val::Percent(18.0),
                        justify_content: JustifyContent::Center,
                        align_items: AlignItems::Center,
                        padding: UiRect::horizontal(Val::Px(48.0)),
                        ..default()
                    },
                    BackgroundColor(Color::srgb(0.02, 0.015, 0.02)),
                ))
                .with_children(|bot| {
                    bot.spawn((
                        IntroSubtitleText,
                        Text::new(first_sub),
                        TextFont {
                            font: assets.font.clone(),
                            font_size: 19.0,
                            ..default()
                        },
                        TextColor(Color::srgb(0.97, 0.93, 0.84)),
                        TextLayout::new_with_justify(JustifyText::Center),
                    ));
                });
        });

    // Play narration clip 0
    if let Some(clip) = assets.narration.first() {
        let ent = commands
            .spawn((
                AudioPlayer::new(clip.clone()),
                PlaybackSettings::DESPAWN.with_volume(Volume::new(1.0)),
            ))
            .id();
        st.narration_entity = Some(ent);
    }
}

fn switch_scene(
    idx: usize,
    commands: &mut Commands,
    assets: &GameAssets,
    db: &GameDatabase,
    st: &mut IntroState,
    sfx: &mut EventWriter<SfxEvent>,
    bg_q: &mut Query<(&mut ImageNode, &mut Node), With<IntroBgImage>>,
    sub_q: &mut Query<&mut Text, (With<IntroSubtitleText>, Without<IntroSceneCounter>)>,
    cnt_q: &mut Query<&mut Text, (With<IntroSceneCounter>, Without<IntroSubtitleText>)>,
    k_q: &mut Query<&mut Visibility, (With<IntroKuisarShadow>, Without<IntroTableOverlay>, Without<IntroLogoOverlay>)>,
    t_q: &mut Query<&mut Visibility, (With<IntroTableOverlay>, Without<IntroKuisarShadow>, Without<IntroLogoOverlay>)>,
    l_q: &mut Query<&mut Visibility, (With<IntroLogoOverlay>, Without<IntroKuisarShadow>, Without<IntroTableOverlay>)>,
) {
    let Some(scene) = db.intro_scenes.get(idx) else {
        st.exiting = true;
        return;
    };
    st.scene_idx = idx;
    st.elapsed = 0.0;
    st.total_scene_time = scene.duration;

    if let Some(old) = st.narration_entity.take() {
        if let Some(ec) = commands.get_entity(old) {
            ec.despawn_recursive();
        }
    }
    if let Some(clip) = assets.narration.get(idx) {
        let ent = commands
            .spawn((
                AudioPlayer::new(clip.clone()),
                PlaybackSettings::DESPAWN.with_volume(Volume::new(1.0)),
            ))
            .id();
        st.narration_entity = Some(ent);
    }

    if idx == 1 {
        sfx.send(SfxEvent("thunder"));
    } else if idx == 2 {
        sfx.send(SfxEvent("sword_1"));
    } else if idx == 3 || idx == 5 {
        sfx.send(SfxEvent("door_creak"));
    } else if idx == 4 {
        sfx.send(SfxEvent("parry"));
    }

    if let Ok((mut img, _)) = bg_q.get_single_mut() {
        img.image = assets.map_tex(&scene.bg);
        img.color = Color::srgb(scene.tint[0], scene.tint[1], scene.tint[2]);
    }
    if let Ok(mut sub) = sub_q.get_single_mut() {
        **sub = scene.subtitle.clone();
    }
    if let Ok(mut cnt) = cnt_q.get_single_mut() {
        **cnt = format!("HORMARUIN · {} / {}", idx + 1, db.intro_scenes.len());
    }
    if let Ok(mut vis) = k_q.get_single_mut() {
        *vis = if scene.show_kuisar_shadow {
            Visibility::Visible
        } else {
            Visibility::Hidden
        };
    }
    if let Ok(mut vis) = t_q.get_single_mut() {
        *vis = if scene.show_table_overlay {
            Visibility::Visible
        } else {
            Visibility::Hidden
        };
    }
    if let Ok(mut vis) = l_q.get_single_mut() {
        *vis = if scene.show_logo {
            Visibility::Visible
        } else {
            Visibility::Hidden
        };
    }
}

#[derive(SystemParam)]
struct IntroQueries<'w, 's> {
    skip_q: Query<'w, 's, &'static Interaction, (Changed<Interaction>, With<IntroSkipBtn>)>,
    bg_q: Query<'w, 's, (&'static mut ImageNode, &'static mut Node), With<IntroBgImage>>,
    sub_q: Query<'w, 's, &'static mut Text, (With<IntroSubtitleText>, Without<IntroSceneCounter>)>,
    cnt_q: Query<'w, 's, &'static mut Text, (With<IntroSceneCounter>, Without<IntroSubtitleText>)>,
    k_q: Query<'w, 's, &'static mut Visibility, (With<IntroKuisarShadow>, Without<IntroTableOverlay>, Without<IntroLogoOverlay>)>,
    t_q: Query<'w, 's, &'static mut Visibility, (With<IntroTableOverlay>, Without<IntroKuisarShadow>, Without<IntroLogoOverlay>)>,
    l_q: Query<'w, 's, &'static mut Visibility, (With<IntroLogoOverlay>, Without<IntroKuisarShadow>, Without<IntroTableOverlay>)>,
    flash_q: Query<'w, 's, &'static mut BackgroundColor, With<IntroFlashPurple>>,
    top_q: Query<'w, 's, &'static mut Node, (With<IntroLetterboxTop>, Without<IntroLetterboxBottom>, Without<IntroBgImage>, Without<IntroParticle>)>,
    bot_q: Query<'w, 's, &'static mut Node, (With<IntroLetterboxBottom>, Without<IntroLetterboxTop>, Without<IntroBgImage>, Without<IntroParticle>)>,
    part_q: Query<'w, 's, (&'static IntroParticle, &'static mut Node), (Without<IntroBgImage>, Without<IntroLetterboxTop>, Without<IntroLetterboxBottom>)>,
}

fn tick_intro(
    mut commands: Commands,
    time: Res<Time>,
    assets: Res<GameAssets>,
    db: Res<GameDatabase>,
    input: Res<InputState>,
    mut st: ResMut<IntroState>,
    mut next_mode: ResMut<NextState<AppMode>>,
    mut save: ResMut<SaveData>,
    mut zone_ev: EventWriter<ZoneChangeEvent>,
    mut sfx: EventWriter<SfxEvent>,
    mut q: IntroQueries,
) {
    let dt = time.delta_secs();
    let elapsed_all = time.elapsed_secs();

    // Animate foreground particles
    for (p, mut n) in &mut q.part_q {
        let cur_l = match n.left {
            Val::Percent(v) => v,
            _ => 0.0,
        };
        let cur_t = match n.top {
            Val::Percent(v) => v,
            _ => 0.0,
        };
        let nl = (cur_l + p.vel.x * dt * 0.16) % 106.0;
        let nt = (cur_t + (p.vel.y + (elapsed_all * 2.1 + p.phase).sin() * 12.0) * dt * 0.14 + 100.0) % 100.0;
        n.left = Val::Percent(nl - 3.0);
        n.top = Val::Percent(nt);
    }

    // Skip button
    for inter in &q.skip_q {
        if *inter == Interaction::Pressed {
            st.exiting = true;
            sfx.send(SfxEvent("ui_click"));
        }
    }

    if st.exiting {
        st.exit_progress = (st.exit_progress + dt * 1.6).min(1.0);
        if let Ok(mut top) = q.top_q.get_single_mut() {
            top.height = Val::Percent(13.5 * (1.0 - st.exit_progress));
        }
        if let Ok(mut bot) = q.bot_q.get_single_mut() {
            bot.height = Val::Percent(18.0 * (1.0 - st.exit_progress));
        }
        if st.exit_progress >= 1.0 {
            save.zone = ZoneId::Shop;
            next_mode.set(AppMode::Playing);
            zone_ev.send(ZoneChangeEvent {
                zone: ZoneId::Shop,
                spawn: None,
                is_revive: false,
            });
        }
        return;
    }

    st.elapsed += dt;

    // Tap anywhere to advance quickly after 0.35s guard
    if input.screen_tap && st.elapsed > 0.35 {
        let next = st.scene_idx + 1;
        if next >= db.intro_scenes.len() {
            st.exiting = true;
        } else {
            switch_scene(
                next,
                &mut commands,
                &assets,
                &db,
                &mut st,
                &mut sfx,
                &mut q.bg_q,
                &mut q.sub_q,
                &mut q.cnt_q,
                &mut q.k_q,
                &mut q.t_q,
                &mut q.l_q,
            );
        }
        return;
    }

    // Auto advance after duration
    if st.elapsed >= st.total_scene_time {
        let next = st.scene_idx + 1;
        if next >= db.intro_scenes.len() {
            st.exiting = true;
        } else {
            switch_scene(
                next,
                &mut commands,
                &assets,
                &db,
                &mut st,
                &mut sfx,
                &mut q.bg_q,
                &mut q.sub_q,
                &mut q.cnt_q,
                &mut q.k_q,
                &mut q.t_q,
                &mut q.l_q,
            );
        }
        return;
    }

    // Ken Burns pan/zoom (1.0 -> 1.12) + subtle Scene 2 shake & purple lightning
    if let Some(scene) = db.intro_scenes.get(st.scene_idx) {
        let t = (st.elapsed / st.total_scene_time.max(0.1)).clamp(0.0, 1.0);
        let zoom = scene.zoom_start + (scene.zoom_end - scene.zoom_start) * t;
        let w_pct = 100.0 * zoom;
        let h_pct = 100.0 * zoom;
        let shake = if scene.flash_purple && st.elapsed < 1.8 {
            (st.elapsed * 42.0).sin() * 1.1
        } else {
            0.0
        };
        if let Ok((mut img, mut node)) = q.bg_q.get_single_mut() {
            node.width = Val::Percent(w_pct);
            node.height = Val::Percent(h_pct);
            node.left = Val::Percent(-(w_pct - 100.0) * 0.5 + scene.pan_x * 100.0 * (t - 0.5) + shake);
            node.top = Val::Percent(-(h_pct - 100.0) * 0.5 + scene.pan_y * 100.0 * (t - 0.5));
            let fade_in = (st.elapsed / 0.55).clamp(0.0, 1.0);
            let fade_out = ((st.total_scene_time - st.elapsed) / 0.45).clamp(0.0, 1.0);
            let alpha = fade_in.min(fade_out);
            img.color = Color::srgba(
                scene.tint[0] * alpha + 0.04 * (1.0 - alpha),
                scene.tint[1] * alpha + 0.03 * (1.0 - alpha),
                scene.tint[2] * alpha + 0.04 * (1.0 - alpha),
                1.0,
            );
        }

        if let Ok(mut fl) = q.flash_q.get_single_mut() {
            let a = if scene.flash_purple && (st.elapsed < 0.35 || (st.elapsed > 2.2 && st.elapsed < 2.45)) {
                0.38
            } else {
                0.0
            };
            fl.0 = Color::srgba(0.62, 0.25, 0.92, a);
        }
    }
}

fn exit_intro(
    mut commands: Commands,
    mut st: ResMut<IntroState>,
    mut duck: EventWriter<NarrationDuckEvent>,
    q: Query<Entity, With<IntroRoot>>,
) {
    duck.send(NarrationDuckEvent(false));
    if let Some(old) = st.narration_entity.take() {
        if let Some(ec) = commands.get_entity(old) {
            ec.despawn_recursive();
        }
    }
    for e in &q {
        commands.entity(e).despawn_recursive();
    }
}
