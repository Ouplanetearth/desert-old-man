use bevy::prelude::*;
use bevy::ui::widget::NodeImageMode;

use crate::data::GameDatabase;
use crate::plugins::assets_plugin::GameAssets;
use crate::state::{ActiveModal, InputState, SaveData, SfxEvent, UiState, ZoneChangeEvent, ZoneId};

#[derive(Resource)]
pub struct WorldMapState {
    pub open: bool,
    pub pan: Vec2,
    pub zoom: f32,
    pub target_zoom: f32,
    pub selected_zone: ZoneId,
}

impl Default for WorldMapState {
    fn default() -> Self {
        Self {
            open: false,
            pan: Vec2::ZERO,
            zoom: 1.0,
            target_zoom: 1.0,
            selected_zone: ZoneId::Town,
        }
    }
}

#[derive(Component)]
struct MapOverlayRoot;

#[derive(Component)]
struct MapCanvas;

#[derive(Component)]
struct MapBeaconBtn(ZoneId);

#[derive(Component)]
struct MapBeaconGlow;

#[derive(Component)]
struct MapCloudShadow {
    speed: f32,
    y_pct: f32,
}

#[derive(Component)]
struct MapCloseBtn;

#[derive(Component)]
struct MapZoomBtn(f32);

pub struct WorldMapPlugin;

impl Plugin for WorldMapPlugin {
    fn build(&self, app: &mut App) {
        app.insert_resource(WorldMapState::default())
            .add_systems(Update, (sync_map_modal, update_map_interaction));
    }
}

fn sync_map_modal(
    mut commands: Commands,
    ui: Res<UiState>,
    assets: Res<GameAssets>,
    db: Res<GameDatabase>,
    save: Res<SaveData>,
    mut st: ResMut<WorldMapState>,
    root_q: Query<Entity, With<MapOverlayRoot>>,
) {
    let should_open = ui.modal == ActiveModal::WorldMap;
    if should_open && !st.open {
        st.open = true;
        st.pan = Vec2::ZERO;
        st.zoom = 1.0;
        st.target_zoom = 1.0;
        spawn_map_ui(&mut commands, &assets, &db, &save);
    } else if !should_open && st.open {
        st.open = false;
        for e in &root_q {
            commands.entity(e).despawn_recursive();
        }
    }
}

fn spawn_map_ui(commands: &mut Commands, assets: &GameAssets, db: &GameDatabase, save: &SaveData) {
    commands
        .spawn((
            MapOverlayRoot,
            Node {
                position_type: PositionType::Absolute,
                width: Val::Percent(100.0),
                height: Val::Percent(100.0),
                overflow: Overflow::clip(),
                ..default()
            },
            BackgroundColor(Color::srgba(0.08, 0.05, 0.03, 0.94)),
            GlobalZIndex(70),
        ))
        .with_children(|root| {
            // Interactive panning/zooming map parchment canvas
            root.spawn((
                MapCanvas,
                Node {
                    position_type: PositionType::Absolute,
                    left: Val::Percent(0.0),
                    top: Val::Percent(0.0),
                    width: Val::Percent(100.0),
                    height: Val::Percent(100.0),
                    ..default()
                },
            ))
            .with_children(|canvas| {
                canvas.spawn((
                    ImageNode::new(assets.map_tex("maps/bg_world_map_hormaruin.png")),
                    Node {
                        position_type: PositionType::Absolute,
                        width: Val::Percent(100.0),
                        height: Val::Percent(100.0),
                        ..default()
                    },
                ));

                // Sand Fog of War patches on locked zones
                for n in &db.world_nodes {
                    let locked = !n.unlock_flag.is_empty() && !save.flag(&n.unlock_flag);
                    if locked && n.fog_radius > 0.0 {
                        canvas.spawn((
                            ImageNode::new(assets.vfx["fog_sand_patch"].clone()),
                            Node {
                                position_type: PositionType::Absolute,
                                left: Val::Percent((n.map_x - n.fog_radius * 0.65) * 100.0),
                                top: Val::Percent((n.map_y - n.fog_radius * 0.55) * 100.0),
                                width: Val::Percent(n.fog_radius * 130.0),
                                height: Val::Percent(n.fog_radius * 110.0),
                                ..default()
                            },
                            PickingBehavior::IGNORE,
                        ));
                    }
                }

                // Drifting cloud / sandstorm shadows
                for i in 0..4 {
                    let y = 14.0 + i as f32 * 22.0;
                    canvas.spawn((
                        MapCloudShadow {
                            speed: 2.2 + i as f32 * 0.9,
                            y_pct: y,
                        },
                        ImageNode::new(assets.vfx["cloud_shadow"].clone()),
                        Node {
                            position_type: PositionType::Absolute,
                            left: Val::Percent((i * 29) as f32),
                            top: Val::Percent(y),
                            width: Val::Px(220.0),
                            height: Val::Px(120.0),
                            ..default()
                        },
                        PickingBehavior::IGNORE,
                    ));
                }

                // Interactive zone beacons & Fast Travel buttons
                for n in &db.world_nodes {
                    let zid = ZoneId::from_str_lossy(&n.zone_id);
                    let unlocked = n.unlock_flag.is_empty() || save.flag(&n.unlock_flag);
                    let is_here = save.zone == zid;
                    canvas
                        .spawn((
                            Node {
                                position_type: PositionType::Absolute,
                                left: Val::Percent(n.map_x * 100.0 - 5.5),
                                top: Val::Percent(n.map_y * 100.0 - 4.0),
                                flex_direction: FlexDirection::Column,
                                align_items: AlignItems::Center,
                                ..default()
                            },
                        ))
                        .with_children(|holder| {
                            if unlocked {
                                holder.spawn((
                                    MapBeaconGlow,
                                    ImageNode::new(assets.vfx["beacon_glow"].clone()),
                                    Node {
                                        position_type: PositionType::Absolute,
                                        top: Val::Px(-12.0),
                                        width: Val::Px(46.0),
                                        height: Val::Px(46.0),
                                        ..default()
                                    },
                                    PickingBehavior::IGNORE,
                                ));
                            }
                            holder
                                .spawn((
                                    MapBeaconBtn(zid),
                                    Button,
                                    ImageNode::new(assets.ui_tex(if is_here {
                                        "btn_teal_normal"
                                    } else if unlocked {
                                        "btn_brass_normal"
                                    } else {
                                        "btn_wood_pressed"
                                    }))
                                    .with_mode(NodeImageMode::Sliced(TextureSlicer {
                                        border: BorderRect::square(10.0),
                                        ..default()
                                    })),
                                    Node {
                                        padding: UiRect::axes(Val::Px(8.0), Val::Px(3.0)),
                                        ..default()
                                    },
                                ))
                                .with_children(|b| {
                                    let lbl = if unlocked {
                                        format!("{}{}", if is_here { "● " } else { "" }, n.name)
                                    } else {
                                        format!("🔒 {}", n.name)
                                    };
                                    b.spawn((
                                        Text::new(lbl),
                                        TextFont {
                                            font: assets.font_bold.clone(),
                                            font_size: 11.0,
                                            ..default()
                                        },
                                        TextColor(if unlocked {
                                            Color::srgb(0.16, 0.09, 0.04)
                                        } else {
                                            Color::srgb(0.75, 0.68, 0.56)
                                        }),
                                    ));
                                });
                        });
                }
            });

            // Top bar overlay
            root.spawn((
                ImageNode::new(assets.ui_tex("panel_wood_brass"))
                    .with_mode(NodeImageMode::Sliced(TextureSlicer {
                        border: BorderRect::square(14.0),
                        ..default()
                    })),
                Node {
                    position_type: PositionType::Absolute,
                    top: Val::Px(10.0),
                    left: Val::Px(14.0),
                    right: Val::Px(14.0),
                    height: Val::Px(50.0),
                    justify_content: JustifyContent::SpaceBetween,
                    align_items: AlignItems::Center,
                    padding: UiRect::horizontal(Val::Px(18.0)),
                    ..default()
                },
            ))
            .with_children(|bar| {
                bar.spawn((
                    Text::new("BẢN ĐỒ HORMARUIN — Kéo/Chụm để Zoom · Chạm vùng đã mở để Dịch Chuyển"),
                    TextFont {
                        font: assets.font_bold.clone(),
                        font_size: 14.0,
                        ..default()
                    },
                    TextColor(Color::srgb(0.98, 0.88, 0.62)),
                ));
                bar.spawn(Node {
                    column_gap: Val::Px(8.0),
                    ..default()
                })
                .with_children(|btns| {
                    for (lbl, d) in [("−", -0.25), ("+", 0.25)] {
                        btns.spawn((
                            MapZoomBtn(d),
                            Button,
                            ImageNode::new(assets.ui_tex("btn_wood_normal"))
                                .with_mode(NodeImageMode::Sliced(TextureSlicer {
                                    border: BorderRect::square(10.0),
                                    ..default()
                                })),
                            Node {
                                padding: UiRect::axes(Val::Px(12.0), Val::Px(5.0)),
                                ..default()
                            },
                        ))
                        .with_children(|b| {
                            b.spawn((
                                Text::new(lbl),
                                TextFont {
                                    font: assets.font_bold.clone(),
                                    font_size: 15.0,
                                    ..default()
                                },
                                TextColor(Color::srgb(0.98, 0.88, 0.62)),
                            ));
                        });
                    }
                    btns.spawn((
                        MapCloseBtn,
                        Button,
                        ImageNode::new(assets.ui_tex("btn_danger_normal"))
                            .with_mode(NodeImageMode::Sliced(TextureSlicer {
                                border: BorderRect::square(10.0),
                                ..default()
                            })),
                        Node {
                            padding: UiRect::axes(Val::Px(14.0), Val::Px(5.0)),
                            ..default()
                        },
                    ))
                    .with_children(|b| {
                        b.spawn((
                            Text::new("ĐÓNG"),
                            TextFont {
                                font: assets.font_bold.clone(),
                                font_size: 13.0,
                                ..default()
                            },
                            TextColor(Color::srgb(1.0, 0.94, 0.88)),
                        ));
                    });
                });
            });
        });
}

fn update_map_interaction(
    time: Res<Time>,
    input: Res<InputState>,
    db: Res<GameDatabase>,
    save: Res<SaveData>,
    mut st: ResMut<WorldMapState>,
    mut ui: ResMut<UiState>,
    mut zone_ev: EventWriter<ZoneChangeEvent>,
    mut sfx: EventWriter<SfxEvent>,
    mut canvas_q: Query<&mut Node, (With<MapCanvas>, Without<MapCloudShadow>)>,
    mut cloud_q: Query<(&MapCloudShadow, &mut Node), Without<MapCanvas>>,
    mut glow_q: Query<&mut ImageNode, With<MapBeaconGlow>>,
    close_q: Query<&Interaction, (Changed<Interaction>, With<MapCloseBtn>)>,
    zoom_q: Query<(&MapZoomBtn, &Interaction), Changed<Interaction>>,
    beacon_q: Query<(&MapBeaconBtn, &Interaction), Changed<Interaction>>,
) {
    if !st.open {
        return;
    }
    let dt = time.delta_secs();
    let t = time.elapsed_secs();

    // Close
    for inter in &close_q {
        if *inter == Interaction::Pressed {
            ui.close_modal();
            sfx.send(SfxEvent("ui_click"));
            return;
        }
    }

    // Zoom buttons + Pinch/Wheel Lerp Zoom + Clamp Bounds
    for (zb, inter) in &zoom_q {
        if *inter == Interaction::Pressed {
            st.target_zoom = (st.target_zoom + zb.0).clamp(1.0, 2.2);
        }
    }
    if input.map_zoom_delta.abs() > 0.001 {
        st.target_zoom = (st.target_zoom + input.map_zoom_delta).clamp(1.0, 2.2);
    }
    st.zoom += (st.target_zoom - st.zoom) * (dt * 9.0).min(1.0);
    st.pan += input.map_pan_delta * 0.14;
    let max_pan = (st.zoom - 1.0) * 50.0;
    st.pan.x = st.pan.x.clamp(-max_pan, max_pan);
    st.pan.y = st.pan.y.clamp(-max_pan, max_pan);

    if let Ok(mut c) = canvas_q.get_single_mut() {
        let wp = 100.0 * st.zoom;
        let hp = 100.0 * st.zoom;
        c.width = Val::Percent(wp);
        c.height = Val::Percent(hp);
        c.left = Val::Percent(-(wp - 100.0) * 0.5 + st.pan.x);
        c.top = Val::Percent(-(hp - 100.0) * 0.5 + st.pan.y);
    }

    // Cloud shadows drift smoothly
    for (cs, mut n) in &mut cloud_q {
        let cur = match n.left {
            Val::Percent(v) => v,
            _ => 0.0,
        };
        let next = (cur + cs.speed * dt + 120.0) % 130.0 - 20.0;
        n.left = Val::Percent(next);
        n.top = Val::Percent(cs.y_pct + (t * 0.4 + cs.speed).sin() * 1.5);
    }

    // Pulsing beacons
    let pulse = 0.55 + 0.45 * (t * 4.2).sin().abs();
    for mut img in &mut glow_q {
        img.color = Color::srgba(1.0, 0.90, 0.52, pulse);
    }

    // Fast travel beacon clicks
    for (btn, inter) in &beacon_q {
        if *inter == Interaction::Pressed {
            let unlocked = db
                .world_nodes
                .iter()
                .find(|n| n.zone_id == btn.0.as_str())
                .map(|n| n.unlock_flag.is_empty() || save.flag(&n.unlock_flag))
                .unwrap_or(true);
            if unlocked {
                ui.close_modal();
                sfx.send(SfxEvent("door_creak"));
                zone_ev.send(ZoneChangeEvent {
                    zone: btn.0,
                    spawn: None,
                    is_revive: false,
                });
            } else {
                ui.toast("Khu vực còn bị sương mù cát phong tỏa!");
                sfx.send(SfxEvent("ui_click"));
            }
        }
    }
}
