use bevy::prelude::*;
use std::f32::consts::FRAC_PI_8;

use crate::data::GameDatabase;
use crate::plugins::assets_plugin::GameAssets;
use crate::state::{
    ActiveModal, AppMode, BossIntroEvent, InputState, PlayerRuntime, RefreshShopTableEvent,
    SaveData, SfxEvent, StageMechanics, UiState, ZoneChangeEvent, ZoneId, SHOP_TABLE_SLOTS,
};

#[derive(Component)]
pub struct ZoneEntity;

#[derive(Component)]
pub struct SunLight;

#[derive(Component)]
pub struct FlickerTorchLight {
    pub base_intensity: f32,
    pub phase: f32,
}

#[derive(Component)]
pub struct HeroEntity;

#[derive(Component)]
pub struct DogEntity;

#[derive(Component)]
pub struct NpcEntity {
    pub npc_id: String,
    pub pos: Vec2,
    pub sprite_a: String,
    pub sprite_b: String,
}

#[derive(Component)]
pub struct ShopTableSlotSprite(pub usize);

#[derive(Component)]
pub struct EnemyEntity {
    pub pos: Vec2,
    pub hp: f32,
    pub max_hp: f32,
    pub dmg: f32,
    pub speed: f32,
    pub is_boss: bool,
    pub boss_id: String,
    pub attack_cd: f32,
    pub telegraph_timer: f32,
    pub stun_timer: f32,
    pub phase2: bool,
    pub sprite_prefix: String,
    pub anim_t: f32,
}

#[derive(Component)]
pub struct InteractableEntity {
    pub id: String,
    pub label: String,
    pub kind: InteractKind,
    pub pos: Vec2,
    pub radius: f32,
}

#[derive(Clone)]
pub enum InteractKind {
    ShopTable,
    ShopBed,
    ShopStove,
    Portal { target: ZoneId, spawn: Vec2 },
    Harvest { item: &'static str, qty: i32 },
    SpringSpot(usize),
    GateRune(usize),
    Lv1Trap(usize),
    Lv23Relic(usize),
    Lv4Brazier,
    Lv57Stele(usize),
    KuisarLightRelic(usize),
    SecretTablet,
    SecretChest,
}

#[derive(Component)]
pub struct WeatherParticle {
    pub vel: Vec2,
    pub pos: Vec2,
    pub map_size: Vec2,
}

#[derive(Resource, Default)]
pub struct BuiltZoneTracker {
    pub current: Option<ZoneId>,
    pub was_playing: bool,
}

pub struct WorldPlugin;

impl Plugin for WorldPlugin {
    fn build(&self, app: &mut App) {
        app.insert_resource(BuiltZoneTracker::default())
            .add_systems(Startup, setup_lighting.after(crate::spawn_main_camera))
            .add_systems(OnEnter(AppMode::Playing), force_rebuild_world)
            .add_systems(OnExit(AppMode::Playing), despawn_zone_entities)
            .add_systems(
                Update,
                (
                    sync_zone_build,
                    update_day_night_lighting,
                    animate_npcs_and_dog,
                    refresh_shop_table_sprites,
                    handle_interact_button,
                    update_weather_particles,
                )
                    .run_if(in_state(AppMode::Playing)),
            );
    }
}

pub fn game_to_world(pos: Vec2, map_size: Vec2, z_bias: f32) -> Vec3 {
    let wx = pos.x - map_size.x * 0.5;
    let wy = map_size.y * 0.5 - pos.y;
    let wz = 1.0 + (pos.y / map_size.y.max(1.0)) * 38.0 + z_bias;
    Vec3::new(wx, wy, wz)
}

fn setup_lighting(mut commands: Commands) {
    commands.insert_resource(AmbientLight {
        color: Color::srgb(1.0, 0.92, 0.80),
        brightness: 480.0,
    });
    commands.spawn((
        SunLight,
        DirectionalLight {
            color: Color::srgb(1.0, 0.94, 0.82),
            illuminance: 3200.0,
            shadows_enabled: false,
            ..default()
        },
        Transform::from_xyz(0.0, -280.0, 720.0).looking_at(Vec3::ZERO, Vec3::Y),
    ));
}

fn force_rebuild_world(mut tracker: ResMut<BuiltZoneTracker>) {
    tracker.current = None;
    tracker.was_playing = true;
}

fn despawn_zone_entities(
    mut commands: Commands,
    q: Query<Entity, With<ZoneEntity>>,
    mut tracker: ResMut<BuiltZoneTracker>,
) {
    for e in &q {
        commands.entity(e).despawn_recursive();
    }
    tracker.current = None;
    tracker.was_playing = false;
}

fn spawn_quad_mat(
    meshes: &mut Assets<Mesh>,
    mats: &mut Assets<StandardMaterial>,
    w: f32,
    h: f32,
    tex: Handle<Image>,
    emissive: LinearRgba,
) -> (Handle<Mesh>, Handle<StandardMaterial>) {
    let mesh = meshes.add(Rectangle::new(w, h));
    let mat = mats.add(StandardMaterial {
        base_color_texture: Some(tex),
        alpha_mode: AlphaMode::Blend,
        unlit: false,
        perceptual_roughness: 0.95,
        metallic: 0.0,
        reflectance: 0.04,
        emissive,
        double_sided: true,
        cull_mode: None,
        ..default()
    });
    (mesh, mat)
}

fn sync_zone_build(
    mut commands: Commands,
    mut tracker: ResMut<BuiltZoneTracker>,
    save: Res<SaveData>,
    assets: Res<GameAssets>,
    db: Res<GameDatabase>,
    mut meshes: ResMut<Assets<Mesh>>,
    mut mats: ResMut<Assets<StandardMaterial>>,
    existing: Query<Entity, With<ZoneEntity>>,
    mut boss_ev: EventWriter<BossIntroEvent>,
    mut stage: ResMut<StageMechanics>,
    mut player: ResMut<PlayerRuntime>,
) {
    if tracker.current == Some(save.zone) {
        return;
    }
    for e in &existing {
        commands.entity(e).despawn_recursive();
    }
    tracker.current = Some(save.zone);
    let zone = save.zone;
    let msize = zone.map_size();

    // Background 2.5D floor plane
    let (bg_m, bg_mat) = spawn_quad_mat(
        &mut meshes,
        &mut mats,
        msize.x,
        msize.y,
        assets.map_tex(zone.bg_path()),
        LinearRgba::BLACK,
    );
    commands.spawn((
        ZoneEntity,
        Mesh3d(bg_m),
        MeshMaterial3d(bg_mat),
        Transform::from_xyz(0.0, 0.0, 0.0),
    ));

    // Hero sprite (bottom-tilted HD-2D billboard)
    let (hm, hmat) = spawn_quad_mat(
        &mut meshes,
        &mut mats,
        54.0,
        68.0,
        assets.hero["hero_idle"].clone(),
        LinearRgba::BLACK,
    );
    commands.spawn((
        ZoneEntity,
        HeroEntity,
        Mesh3d(hm),
        MeshMaterial3d(hmat),
        Transform::from_translation(game_to_world(player.pos, msize, 4.0))
            .with_rotation(Quat::from_rotation_x(FRAC_PI_8 * 0.5)),
    ));

    // Companion Dog (ONLY visible after rescuing!)
    if save.flag("dog_rescued") {
        let (dm, dmat) = spawn_quad_mat(
            &mut meshes,
            &mut mats,
            40.0,
            34.0,
            assets.dog["dog_sit"].clone(),
            LinearRgba::BLACK,
        );
        commands.spawn((
            ZoneEntity,
            DogEntity,
            Mesh3d(dm),
            MeshMaterial3d(dmat),
            Transform::from_translation(game_to_world(player.dog_pos, msize, 3.5))
                .with_rotation(Quat::from_rotation_x(FRAC_PI_8 * 0.5)),
        ));
    }

    // Per-zone layout, lights, interactables, enemies & boss
    match zone {
        ZoneId::Shop => {
            // Warm fireplace & oil lantern PointLights
            for (lx, ly, col, inten, ph) in [
                (290.0, 225.0, Color::srgb(1.0, 0.62, 0.22), 2_800_000.0, 0.0),
                (540.0, 200.0, Color::srgb(1.0, 0.72, 0.34), 1_600_000.0, 1.3),
                (800.0, 200.0, Color::srgb(1.0, 0.72, 0.34), 1_600_000.0, 2.5),
                (1180.0, 260.0, Color::srgb(1.0, 0.70, 0.32), 1_200_000.0, 3.7),
            ] {
                let p = game_to_world(Vec2::new(lx, ly), msize, 75.0);
                commands.spawn((
                    ZoneEntity,
                    FlickerTorchLight {
                        base_intensity: inten,
                        phase: ph,
                    },
                    PointLight {
                        color: col,
                        intensity: inten,
                        range: 420.0,
                        shadows_enabled: false,
                        ..default()
                    },
                    Transform::from_translation(p),
                ));
            }

            // ONE SINGLE BIG CENTRAL 12-SLOT WOODEN TABLE (NO 12 scattered shelves!)
            let table_pos = Vec2::new(672.0, 405.0);
            let table_w = 340.0;
            let table_h = 160.0;
            let (tm, tmat) = spawn_quad_mat(
                &mut meshes,
                &mut mats,
                table_w,
                table_h,
                assets.props["shop_table_12slots"].clone(),
                LinearRgba::BLACK,
            );
            commands.spawn((
                ZoneEntity,
                Mesh3d(tm),
                MeshMaterial3d(tmat),
                Transform::from_translation(game_to_world(table_pos, msize, 1.5)),
            ));

            // 12 live miniature item sprites right on top of the 6x2 bays
            for i in 0..SHOP_TABLE_SLOTS {
                let col = (i % 6) as f32;
                let row = (i / 6) as f32;
                let sx = table_pos.x - table_w * 0.5 + 42.0 + col * 51.0;
                let sy = table_pos.y - table_h * 0.5 + 46.0 + row * 56.0;
                let slot = &save.shop_slots[i];
                let tex = db
                    .items
                    .get(&slot.item_id)
                    .map(|it| assets.item_icon(&it.icon))
                    .unwrap_or_else(|| assets.ui_tex("icon_moli"));
                let (sm, smat) = spawn_quad_mat(
                    &mut meshes,
                    &mut mats,
                    30.0,
                    30.0,
                    tex,
                    LinearRgba::BLACK,
                );
                let vis = if slot.item_id.is_empty() {
                    Visibility::Hidden
                } else {
                    Visibility::Visible
                };
                commands.spawn((
                    ZoneEntity,
                    ShopTableSlotSprite(i),
                    Mesh3d(sm),
                    MeshMaterial3d(smat),
                    Transform::from_translation(game_to_world(Vec2::new(sx, sy), msize, 3.0)),
                    vis,
                ));
            }

            // Interactables inside Shop
            spawn_interact(&mut commands, "shop_table", "Bàn 12 ô", InteractKind::ShopTable, table_pos + Vec2::new(0.0, 56.0), 108.0);
            spawn_interact(&mut commands, "shop_stove", "Bếp nấu", InteractKind::ShopStove, Vec2::new(290.0, 290.0), 95.0);
            spawn_interact(&mut commands, "shop_bed", "Giường (Ngủ)", InteractKind::ShopBed, Vec2::new(1080.0, 340.0), 95.0);
            spawn_interact(
                &mut commands,
                "exit_town",
                "Ra Hormaruin",
                InteractKind::Portal {
                    target: ZoneId::Town,
                    spawn: Vec2::new(960.0, 620.0),
                },
                Vec2::new(672.0, 665.0),
                110.0,
            );
        }
        ZoneId::Town => {
            // Spawn all 22 English-named NPCs distributed wide across Hormaruin!
            for npc in &db.npcs {
                let (nm, nmat) = spawn_quad_mat(
                    &mut meshes,
                    &mut mats,
                    48.0,
                    64.0,
                    assets.npc_tex(&npc.sprite),
                    LinearRgba::BLACK,
                );
                commands.spawn((
                    ZoneEntity,
                    NpcEntity {
                        npc_id: npc.id.clone(),
                        pos: Vec2::new(npc.x, npc.y),
                        sprite_a: npc.sprite.clone(),
                        sprite_b: npc.sprite_alt.clone(),
                    },
                    Mesh3d(nm),
                    MeshMaterial3d(nmat),
                    Transform::from_translation(game_to_world(Vec2::new(npc.x, npc.y), msize, 3.0))
                        .with_rotation(Quat::from_rotation_x(FRAC_PI_8 * 0.5)),
                ));
            }
            // Town lantern PointLights
            for (lx, ly, ph) in [(760.0, 440.0, 0.2), (1180.0, 440.0, 1.4), (820.0, 740.0, 2.2), (1250.0, 740.0, 3.1)] {
                commands.spawn((
                    ZoneEntity,
                    FlickerTorchLight {
                        base_intensity: 1_900_000.0,
                        phase: ph,
                    },
                    PointLight {
                        color: Color::srgb(1.0, 0.72, 0.30),
                        intensity: 1_900_000.0,
                        range: 460.0,
                        shadows_enabled: false,
                        ..default()
                    },
                    Transform::from_translation(game_to_world(Vec2::new(lx, ly), msize, 70.0)),
                ));
            }
            // Portals out of town
            spawn_interact(&mut commands, "enter_shop", "Vào Cửa Tiệm", InteractKind::Portal { target: ZoneId::Shop, spawn: Vec2::new(672.0, 560.0) }, Vec2::new(960.0, 515.0), 90.0);
            spawn_interact(&mut commands, "to_forest", "Tới Rừng Suối", InteractKind::Portal { target: ZoneId::Forest, spawn: Vec2::new(220.0, 420.0) }, Vec2::new(105.0, 540.0), 100.0);
            spawn_interact(&mut commands, "to_desert", "Ra Cổng Sa Mạc", InteractKind::Portal { target: ZoneId::Desert, spawn: Vec2::new(240.0, 620.0) }, Vec2::new(1820.0, 540.0), 100.0);
            spawn_interact(&mut commands, "h_town_wood", "Nhặt củi gai", InteractKind::Harvest { item: "firewood", qty: 1 }, Vec2::new(340.0, 780.0), 80.0);
        }
        ZoneId::Forest => {
            spawn_interact(&mut commands, "back_town", "Về Hormaruin", InteractKind::Portal { target: ZoneId::Town, spawn: Vec2::new(210.0, 540.0) }, Vec2::new(100.0, 420.0), 95.0);
            spawn_interact(&mut commands, "h_chili", "Hái ớt đỏ", InteractKind::Harvest { item: "desert_chili", qty: 1 }, Vec2::new(420.0, 290.0), 75.0);
            spawn_interact(&mut commands, "h_water", "Lấy nước suối", InteractKind::Harvest { item: "spring_water", qty: 1 }, Vec2::new(640.0, 340.0), 80.0);
            spawn_interact(&mut commands, "h_wood_f", "Chặt củi khô", InteractKind::Harvest { item: "firewood", qty: 2 }, Vec2::new(820.0, 560.0), 80.0);

            if !save.flag("has_secret_tablet") {
                spawn_interact(&mut commands, "secret_tablet", "Bia rêu mật ngữ", InteractKind::SecretTablet, Vec2::new(980.0, 240.0), 85.0);
            }
            // Special quest: purify 3 spring spots before dusk
            if !save.flag("forest_spring_purified") {
                for (i, pt) in [(540.0, 320.0), (690.0, 410.0), (770.0, 290.0)].iter().enumerate() {
                    if !stage.spring_spots_cleared.contains(&i) {
                        spawn_interact(&mut commands, &format!("spring_{i}"), "Thanh tẩy mạch nước", InteractKind::SpringSpot(i), Vec2::new(pt.0, pt.1), 70.0);
                    }
                }
            }
            // Enemies (and night dog rescue wave)
            spawn_enemy(&mut commands, &mut meshes, &mut mats, &assets, "snake", Vec2::new(560.0, 520.0), msize, 45.0, 9.0, 72.0);
            spawn_enemy(&mut commands, &mut meshes, &mut mats, &assets, "bandit", Vec2::new(940.0, 490.0), msize, 60.0, 11.0, 82.0);
            if !save.flag("dog_rescued") {
                spawn_enemy(&mut commands, &mut meshes, &mut mats, &assets, "scarab", Vec2::new(1080.0, 560.0), msize, 50.0, 10.0, 90.0);
            }
        }
        ZoneId::Desert => {
            spawn_interact(&mut commands, "d_town", "Về Hormaruin", InteractKind::Portal { target: ZoneId::Town, spawn: Vec2::new(1720.0, 540.0) }, Vec2::new(105.0, 620.0), 95.0);
            spawn_interact(&mut commands, "p_d1", "Hầm LV1 Sa Thạch", InteractKind::Portal { target: ZoneId::DungeonEasy, spawn: Vec2::new(672.0, 610.0) }, Vec2::new(390.0, 300.0), 90.0);
            spawn_interact(&mut commands, "p_d4", "Hầm LV4 Lò Rèn", InteractKind::Portal { target: ZoneId::DungeonNormal, spawn: Vec2::new(672.0, 610.0) }, Vec2::new(720.0, 290.0), 90.0);
            spawn_interact(&mut commands, "p_d8", "Hầm LV8 Hắc Diện", InteractKind::Portal { target: ZoneId::DungeonHard, spawn: Vec2::new(672.0, 610.0) }, Vec2::new(1040.0, 295.0), 90.0);
            if save.flag("has_secret_tablet") {
                spawn_interact(&mut commands, "p_secret", "Ốc Đảo Ngầm Ẩn", InteractKind::Portal { target: ZoneId::DungeonSecret, spawn: Vec2::new(672.0, 610.0) }, Vec2::new(1360.0, 360.0), 90.0);
            }
            if save.flag("seal3_cleared") {
                spawn_interact(&mut commands, "p_boss", "Đền Cổ Kuisar", InteractKind::Portal { target: ZoneId::DungeonBoss, spawn: Vec2::new(672.0, 610.0) }, Vec2::new(1040.0, 385.0), 75.0);
            }
            // Special quest: 3 rune pillars (must activate 2 -> 1 -> 0!)
            if !save.flag("gates_runes_decoded") {
                for (i, rx) in [(520.0, "Trụ Tây"), (820.0, "Trụ Giữa"), (1140.0, "Trụ Đông")].iter().enumerate() {
                    spawn_interact(&mut commands, &format!("rune_{i}"), rx.1, InteractKind::GateRune(i), Vec2::new(rx.0, 560.0), 72.0);
                }
            }
            spawn_enemy(&mut commands, &mut meshes, &mut mats, &assets, "vulture", Vec2::new(620.0, 680.0), msize, 55.0, 11.0, 96.0);
            spawn_enemy(&mut commands, &mut meshes, &mut mats, &assets, "mummy_0", Vec2::new(980.0, 650.0), msize, 80.0, 13.0, 65.0);
            if !save.flag("beast_defeated") {
                if let Some(b) = db.bosses.get("boss_beast") {
                    spawn_boss(&mut commands, &mut meshes, &mut mats, &assets, b, Vec2::new(1320.0, 690.0), msize);
                    boss_ev.send(BossIntroEvent { name: b.name.clone(), subtitle: b.subtitle.clone() });
                }
            }
        }
        ZoneId::DungeonEasy | ZoneId::DungeonNormal | ZoneId::DungeonHard | ZoneId::DungeonSecret | ZoneId::DungeonBoss => {
            spawn_interact(&mut commands, "d_exit", "Rời hầm ngục", InteractKind::Portal { target: ZoneId::Desert, spawn: Vec2::new(720.0, 440.0) }, Vec2::new(672.0, 685.0), 95.0);
            for (lx, ly, ph) in [(320.0, 260.0, 0.5), (1024.0, 260.0, 2.0)] {
                commands.spawn((
                    ZoneEntity,
                    FlickerTorchLight {
                        base_intensity: 2_300_000.0,
                        phase: ph,
                    },
                    PointLight {
                        color: if zone == ZoneId::DungeonHard || zone == ZoneId::DungeonBoss {
                            Color::srgb(0.66, 0.40, 0.96)
                        } else {
                            Color::srgb(1.0, 0.62, 0.25)
                        },
                        intensity: 2_300_000.0,
                        range: 520.0,
                        shadows_enabled: false,
                        ..default()
                    },
                    Transform::from_translation(game_to_world(Vec2::new(lx, ly), msize, 75.0)),
                ));
            }

            // Unique handcrafted special mechanics per floor!
            if zone == ZoneId::DungeonEasy {
                if !save.flag("lv1_merchant_saved") {
                    spawn_interact(&mut commands, "trap_0", "Phá bẫy đất nung (1)", InteractKind::Lv1Trap(0), Vec2::new(420.0, 410.0), 75.0);
                    spawn_interact(&mut commands, "trap_1", "Phá bẫy đất nung (2)", InteractKind::Lv1Trap(1), Vec2::new(920.0, 410.0), 75.0);
                }
                if !save.flag("lv23_relic_saved") {
                    stage.lv23_timer = 60.0;
                    spawn_interact(&mut commands, "rel_0", "Cổ vật nứt (1)", InteractKind::Lv23Relic(0), Vec2::new(310.0, 500.0), 70.0);
                    spawn_interact(&mut commands, "rel_1", "Cổ vật nứt (2)", InteractKind::Lv23Relic(1), Vec2::new(1030.0, 500.0), 70.0);
                }
                spawn_enemy(&mut commands, &mut meshes, &mut mats, &assets, "skeleton", Vec2::new(490.0, 340.0), msize, 50.0, 10.0, 74.0);
            } else if zone == ZoneId::DungeonNormal {
                stage.lv4_brazier_fuel = 100.0;
                if !save.flag("lv4_brazier_lit") {
                    spawn_interact(&mut commands, "brazier", "Châm lò rèn cổ", InteractKind::Lv4Brazier, Vec2::new(672.0, 390.0), 90.0);
                }
                spawn_enemy(&mut commands, &mut meshes, &mut mats, &assets, "golem", Vec2::new(440.0, 380.0), msize, 95.0, 14.0, 58.0);
            } else if zone == ZoneId::DungeonHard {
                if !save.flag("lv57_steles_decoded") {
                    spawn_interact(&mut commands, "stele_0", "Bia đá Hắc Diện (1)", InteractKind::Lv57Stele(0), Vec2::new(360.0, 360.0), 78.0);
                    spawn_interact(&mut commands, "stele_1", "Bia đá Hắc Diện (2)", InteractKind::Lv57Stele(1), Vec2::new(980.0, 360.0), 78.0);
                }
                spawn_enemy(&mut commands, &mut meshes, &mut mats, &assets, "wraith", Vec2::new(460.0, 420.0), msize, 105.0, 16.0, 88.0);
            } else if zone == ZoneId::DungeonSecret {
                if !save.flag("secret_chest_opened") {
                    spawn_interact(&mut commands, "secret_chest", "Rương cổ tự ẩn", InteractKind::SecretChest, Vec2::new(672.0, 320.0), 90.0);
                }
                spawn_enemy(&mut commands, &mut meshes, &mut mats, &assets, "archer_0", Vec2::new(420.0, 360.0), msize, 70.0, 12.0, 68.0);
                spawn_enemy(&mut commands, &mut meshes, &mut mats, &assets, "slime", Vec2::new(910.0, 390.0), msize, 65.0, 11.0, 74.0);
            } else if zone == ZoneId::DungeonBoss {
                // 3 Light Relics inside Kuisar arena for True Ending!
                for (i, pt) in [(320.0, 410.0), (672.0, 210.0), (1024.0, 410.0)].iter().enumerate() {
                    if !stage.kuisar_light_relics.contains(&i) {
                        spawn_interact(&mut commands, &format!("lrel_{i}"), "Di vật ánh sáng", InteractKind::KuisarLightRelic(i), Vec2::new(pt.0, pt.1), 80.0);
                    }
                }
            }

            if let Some(b) = db.boss_for_zone(zone.as_str()) {
                if !save.flag(&b.flag) || zone == ZoneId::DungeonBoss {
                    spawn_boss(&mut commands, &mut meshes, &mut mats, &assets, b, Vec2::new(672.0, 290.0), msize);
                    boss_ev.send(BossIntroEvent { name: b.name.clone(), subtitle: b.subtitle.clone() });
                }
            }
        }
    }

    // Seasonal weather particles
    let p_tex = match save.season_index() {
        1 => assets.vfx["particle_sand"].clone(),
        2 => assets.vfx["particle_rain"].clone(),
        3 => assets.vfx["particle_snow"].clone(),
        _ => assets.vfx["particle_dust"].clone(),
    };
    let count = if zone == ZoneId::Shop { 8 } else { 20 };
    for i in 0..count {
        let px = ((i * 197) as f32) % msize.x;
        let py = ((i * 131) as f32) % msize.y;
        let (pm, pmat) = spawn_quad_mat(
            &mut meshes,
            &mut mats,
            if save.season_index() == 2 { 10.0 } else { 12.0 },
            if save.season_index() == 2 { 18.0 } else { 8.0 },
            p_tex.clone(),
            LinearRgba::BLACK,
        );
        let vel = match save.season_index() {
            1 => Vec2::new(115.0 + (i % 5) as f32 * 18.0, 22.0),
            2 => Vec2::new(-50.0, 280.0),
            3 => Vec2::new(18.0, 62.0),
            _ => Vec2::new(26.0, -8.0),
        };
        commands.spawn((
            ZoneEntity,
            WeatherParticle {
                vel,
                pos: Vec2::new(px, py),
                map_size: msize,
            },
            Mesh3d(pm),
            MeshMaterial3d(pmat),
            Transform::from_translation(game_to_world(Vec2::new(px, py), msize, 45.0)),
        ));
    }

    player.dog_pos = player.pos + Vec2::new(-46.0, 14.0);
}

fn spawn_interact(commands: &mut Commands, id: &str, label: &str, kind: InteractKind, pos: Vec2, radius: f32) {
    commands.spawn((
        ZoneEntity,
        InteractableEntity {
            id: id.to_string(),
            label: label.to_string(),
            kind,
            pos,
            radius,
        },
    ));
}

fn spawn_enemy(
    commands: &mut Commands,
    meshes: &mut Assets<Mesh>,
    mats: &mut Assets<StandardMaterial>,
    assets: &GameAssets,
    sprite_key: &str,
    pos: Vec2,
    msize: Vec2,
    hp: f32,
    dmg: f32,
    speed: f32,
) {
    let tex = assets
        .monsters
        .get(sprite_key)
        .cloned()
        .unwrap_or_else(|| assets.monsters["bandit"].clone());
    let (m, mat) = spawn_quad_mat(meshes, mats, 54.0, 54.0, tex, LinearRgba::BLACK);
    commands.spawn((
        ZoneEntity,
        EnemyEntity {
            pos,
            hp,
            max_hp: hp,
            dmg,
            speed,
            is_boss: false,
            boss_id: String::new(),
            attack_cd: 1.2,
            telegraph_timer: 0.0,
            stun_timer: 0.0,
            phase2: false,
            sprite_prefix: sprite_key.to_string(),
            anim_t: 0.0,
        },
        Mesh3d(m),
        MeshMaterial3d(mat),
        Transform::from_translation(game_to_world(pos, msize, 3.0))
            .with_rotation(Quat::from_rotation_x(FRAC_PI_8 * 0.5)),
    ));
}

fn spawn_boss(
    commands: &mut Commands,
    meshes: &mut Assets<Mesh>,
    mats: &mut Assets<StandardMaterial>,
    assets: &GameAssets,
    def: &crate::data::BossDef,
    pos: Vec2,
    msize: Vec2,
) {
    let key = format!("{}_0", def.sprite_prefix);
    let tex = assets
        .bosses
        .get(&key)
        .cloned()
        .unwrap_or_else(|| assets.bosses["kuisar_0"].clone());
    let (m, mat) = spawn_quad_mat(meshes, mats, 108.0, 108.0, tex, LinearRgba::rgb(0.08, 0.04, 0.12));
    commands.spawn((
        ZoneEntity,
        EnemyEntity {
            pos,
            hp: def.max_hp,
            max_hp: def.max_hp,
            dmg: def.dmg,
            speed: def.speed,
            is_boss: true,
            boss_id: def.id.clone(),
            attack_cd: 2.0,
            telegraph_timer: 0.0,
            stun_timer: 0.0,
            phase2: false,
            sprite_prefix: def.sprite_prefix.clone(),
            anim_t: 0.0,
        },
        Mesh3d(m),
        MeshMaterial3d(mat),
        Transform::from_translation(game_to_world(pos, msize, 4.5))
            .with_rotation(Quat::from_rotation_x(FRAC_PI_8 * 0.5)),
    ));
}

fn update_day_night_lighting(
    time: Res<Time>,
    save: Res<SaveData>,
    db: Res<GameDatabase>,
    mut amb: ResMut<AmbientLight>,
    mut sun_q: Query<&mut DirectionalLight, With<SunLight>>,
    mut torch_q: Query<(&FlickerTorchLight, &mut PointLight)>,
) {
    let s = db.seasons.get(save.season_index());
    let (sr, sg, sb, br) = s
        .map(|d| (d.ambient_r, d.ambient_g, d.ambient_b, d.ambient_brightness))
        .unwrap_or((1.0, 0.95, 0.85, 1.0));

    let (phase_mult, pr, pg, pb) = match save.time_phase() {
        "morning" => (0.92, 1.08, 0.96, 0.84),
        "day" => (1.12, 1.05, 1.00, 0.92),
        "dusk" => (0.76, 1.12, 0.72, 0.56),
        _ => (0.42, 0.54, 0.68, 1.05),
    };
    let indoor_boost = if save.zone == ZoneId::Shop { 0.35 } else { 0.0 };
    amb.color = Color::srgb(
        (sr * pr).clamp(0.25, 1.2),
        (sg * pg).clamp(0.25, 1.2),
        (sb * pb).clamp(0.25, 1.2),
    );
    amb.brightness = (390.0 * br * (phase_mult + indoor_boost)).clamp(150.0, 720.0);
    if let Ok(mut sun) = sun_q.get_single_mut() {
        sun.color = amb.color;
        sun.illuminance = 2800.0 * (phase_mult + indoor_boost * 0.5);
    }

    let t = time.elapsed_secs();
    for (cfg, mut pl) in &mut torch_q {
        let flick = 0.88 + 0.12 * (t * 7.5 + cfg.phase).sin() + 0.06 * (t * 17.0 + cfg.phase * 2.1).cos();
        pl.intensity = cfg.base_intensity * flick;
    }
}

fn animate_npcs_and_dog(
    time: Res<Time>,
    save: Res<SaveData>,
    assets: Res<GameAssets>,
    mut player: ResMut<PlayerRuntime>,
    mut mats: ResMut<Assets<StandardMaterial>>,
    npc_q: Query<(&NpcEntity, &MeshMaterial3d<StandardMaterial>)>,
    mut dog_q: Query<(&mut Transform, &MeshMaterial3d<StandardMaterial>), (With<DogEntity>, Without<HeroEntity>)>,
) {
    let t = time.elapsed_secs();
    let frame_b = ((t * 1.6) as usize) % 2 == 1;
    for (npc, mh) in &npc_q {
        if !npc.sprite_b.is_empty() {
            if let Some(m) = mats.get_mut(&mh.0) {
                let key = if frame_b { &npc.sprite_b } else { &npc.sprite_a };
                m.base_color_texture = Some(assets.npc_tex(key));
            }
        }
    }

    // Companion dog smooth follow
    if let Ok((mut dtf, dmh)) = dog_q.get_single_mut() {
        let target = player.pos + Vec2::new(if player.facing_right { -48.0 } else { 48.0 }, 16.0);
        let diff = target - player.dog_pos;
        let moving = diff.length() > 14.0;
        if moving {
            player.dog_pos += diff * (time.delta_secs() * 4.2).min(1.0);
            player.dog_anim += time.delta_secs() * 7.0;
        }
        let msize = save.zone.map_size();
        dtf.translation = game_to_world(player.dog_pos, msize, 3.5);
        dtf.scale.x = if diff.x < -2.0 { -1.0 } else { 1.0 };
        if let Some(m) = mats.get_mut(&dmh.0) {
            let key = if moving {
                if (player.dog_anim as usize) % 2 == 0 { "dog_run_1" } else { "dog_run_2" }
            } else {
                "dog_sit"
            };
            m.base_color_texture = Some(assets.dog[key].clone());
        }
    }
}

fn refresh_shop_table_sprites(
    mut evs: EventReader<RefreshShopTableEvent>,
    save: Res<SaveData>,
    db: Res<GameDatabase>,
    assets: Res<GameAssets>,
    mut mats: ResMut<Assets<StandardMaterial>>,
    mut q: Query<(&ShopTableSlotSprite, &MeshMaterial3d<StandardMaterial>, &mut Visibility)>,
) {
    if evs.is_empty() {
        return;
    }
    evs.clear();
    for (slot_idx, mh, mut vis) in &mut q {
        if let Some(slot) = save.shop_slots.get(slot_idx.0) {
            if let Some(def) = db.items.get(&slot.item_id) {
                *vis = Visibility::Visible;
                if let Some(m) = mats.get_mut(&mh.0) {
                    m.base_color_texture = Some(assets.item_icon(&def.icon));
                }
            } else {
                *vis = Visibility::Hidden;
            }
        }
    }
}

fn handle_interact_button(
    input: Res<InputState>,
    mut save: ResMut<SaveData>,
    db: Res<GameDatabase>,
    mut player: ResMut<PlayerRuntime>,
    mut ui: ResMut<UiState>,
    mut stage: ResMut<StageMechanics>,
    inter_q: Query<&InteractableEntity>,
    npc_q: Query<&NpcEntity>,
    mut zone_ev: EventWriter<ZoneChangeEvent>,
    mut sfx: EventWriter<SfxEvent>,
    mut save_ev: EventWriter<crate::state::SaveNowEvent>,
) {
    if ui.modal != ActiveModal::None {
        return;
    }
    // Track closest interactable prompt label
    let mut best_label = String::new();
    let mut best_dist = f32::MAX;
    let mut best_kind: Option<InteractKind> = None;
    let mut best_id = String::new();
    let mut best_npc: Option<String> = None;

    for it in &inter_q {
        let d = player.pos.distance(it.pos);
        if d <= it.radius && d < best_dist {
            best_dist = d;
            best_label = it.label.clone();
            best_kind = Some(it.kind.clone());
            best_id = it.id.clone();
            best_npc = None;
        }
    }
    for npc in &npc_q {
        let d = player.pos.distance(npc.pos);
        if d <= 78.0 && d < best_dist {
            best_dist = d;
            best_label = db
                .npcs
                .iter()
                .find(|n| n.id == npc.npc_id)
                .map(|n| format!("Nói với {}", n.name))
                .unwrap_or_else(|| "Nói chuyện".to_string());
            best_kind = None;
            best_npc = Some(npc.npc_id.clone());
        }
    }
    player.pending_interact_label = best_label;

    if !input.interact_pressed {
        return;
    }

    if let Some(npc_id) = best_npc {
        if let Some(npc) = db.npcs.iter().find(|n| n.id == npc_id) {
            let line = if save.flag("kuisar_defeated") && !npc.lines_after_kuisar.is_empty() {
                npc.lines_after_kuisar[0].clone()
            } else if save.season_index() == 3 && !npc.lines_frost.is_empty() {
                npc.lines_frost[0].clone()
            } else {
                let idx = (save.day as usize) % npc.lines.len().max(1);
                npc.lines.get(idx).cloned().unwrap_or_default()
            };
            ui.dialogue_npc_id = npc.id.clone();
            ui.dialogue_title = format!("{} — {}", npc.name, npc.title);
            ui.dialogue_text = line;
            ui.dialogue_sprite = npc.sprite.clone();
            ui.dialogue_role = npc.role.clone();
            ui.modal = ActiveModal::Dialogue;
            ui.modal_dirty = true;
            sfx.send(SfxEvent("ui_click"));
        }
        return;
    }

    let Some(kind) = best_kind else {
        return;
    };
    match kind {
        InteractKind::ShopTable => {
            ui.modal = ActiveModal::ShopTable12;
            ui.modal_dirty = true;
            sfx.send(SfxEvent("ui_click"));
        }
        InteractKind::ShopStove => {
            ui.modal = ActiveModal::Cooking;
            ui.modal_dirty = true;
            sfx.send(SfxEvent("ui_click"));
        }
        InteractKind::ShopBed => {
            save.advance_day(&db, 0.35);
            save_ev.send(crate::state::SaveNowEvent);
            ui.toast(format!("Sáng ngày {} — {}", save.day, db.seasons[save.season_index()].name));
            sfx.send(SfxEvent("quest_chime"));
        }
        InteractKind::Portal { target, spawn } => {
            zone_ev.send(ZoneChangeEvent {
                zone: target,
                spawn: Some(spawn),
                is_revive: false,
            });
        }
        InteractKind::Harvest { item, qty } => {
            if save.can_harvest(&best_id) {
                let left = save.record_harvest(&best_id);
                save.add_item(item, qty);
                let iname = db.items.get(item).map(|i| i.name.as_str()).unwrap_or(item);
                ui.toast(format!("+{qty} {iname} (còn {left} lượt hôm nay)"));
                sfx.send(SfxEvent("coin"));
            } else {
                ui.toast("Hôm nay thu hết rồi. Mai quay lại.");
            }
        }
        InteractKind::SpringSpot(idx) => {
            stage.spring_spots_cleared.insert(idx);
            sfx.send(SfxEvent("quest_chime"));
            if stage.spring_spots_cleared.len() >= 3 {
                save.set_flag("forest_spring_purified", true);
                ui.toast("Mạch nước ngầm đã trong! Nhận thưởng ở Nhiệm vụ.");
            } else {
                ui.toast(format!("Đã khơi {}/3 mạch nước.", stage.spring_spots_cleared.len()));
            }
        }
        InteractKind::GateRune(idx) => {
            // Expected sequence: East(2) -> Center(1) -> West(0)
            let expected = [2, 1, 0];
            let step = stage.gate_rune_order.len();
            if expected.get(step) == Some(&idx) {
                stage.gate_rune_order.push(idx);
                sfx.send(SfxEvent("parry"));
                if stage.gate_rune_order.len() == 3 {
                    save.set_flag("gates_runes_decoded", true);
                    ui.toast("Ba cổ thạch vang lên cùng lúc! Phong ấn Cổng Sa Mạc mở.");
                    sfx.send(SfxEvent("quest_chime"));
                } else {
                    ui.toast(format!("Đúng thứ tự ({}/3)!", stage.gate_rune_order.len()));
                }
            } else {
                stage.gate_rune_order.clear();
                ui.toast("Sai thứ tự! Thử lại: Đông → Giữa → Tây.");
            }
        }
        InteractKind::Lv1Trap(_) => {
            stage.lv1_traps_broken += 1;
            sfx.send(SfxEvent("hit"));
            if stage.lv1_traps_broken >= 2 {
                save.set_flag("lv1_merchant_saved", true);
                ui.toast("Đã phá bẫy & thả thương nhân! (+20 Moli cảm ơn)");
                save.moli += 20;
            } else {
                ui.toast("Phá được 1/2 bẫy đất nung.");
            }
        }
        InteractKind::Lv23Relic(_) => {
            stage.lv23_relics_collected += 1;
            save.add_item("cracked_relic", 1);
            sfx.send(SfxEvent("coin"));
            if stage.lv23_relics_collected >= 2 {
                save.set_flag("lv23_relic_saved", true);
                ui.toast("Giữ trọn 2 Cổ Vật Nứt trước giờ sập cát!");
            }
        }
        InteractKind::Lv4Brazier => {
            save.set_flag("lv4_brazier_lit", true);
            stage.lv4_brazier_fuel = 100.0;
            sfx.send(SfxEvent("quest_chime"));
            ui.toast("Lò than cổ bùng sáng! Vệ Binh Sắt suy yếu nhẹ.");
        }
        InteractKind::Lv57Stele(idx) => {
            stage.lv57_steles_activated.insert(idx);
            sfx.send(SfxEvent("parry"));
            if stage.lv57_steles_activated.len() >= 2 {
                save.set_flag("lv57_steles_decoded", true);
                ui.toast("Hai bia đá Hắc Diện đã mở!");
            }
        }
        InteractKind::KuisarLightRelic(idx) => {
            stage.kuisar_light_relics.insert(idx);
            save.add_item("light_relic", 1);
            sfx.send(SfxEvent("quest_chime"));
            if stage.kuisar_light_relics.len() >= 3 {
                save.set_flag("kuisar_light_relics_done", true);
                ui.toast("3/3 Di vật ánh sáng đã thức tỉnh! Hạ Kuisar mở True Ending!");
            } else {
                ui.toast(format!("Kích hoạt di vật ánh sáng {}/3.", stage.kuisar_light_relics.len()));
            }
        }
        InteractKind::SecretTablet => {
            save.set_flag("has_secret_tablet", true);
            save.add_item("secret_tablet", 1);
            ui.toast("Nhặt được Phiến Đá Mật Ngữ! Mở lối Ốc Đảo Ngầm Ẩn.");
            sfx.send(SfxEvent("quest_chime"));
        }
        InteractKind::SecretChest => {
            save.set_flag("secret_chest_opened", true);
            save.add_item("bronze_amulet", 1);
            save.add_item("double_pistol", 1);
            save.moli += 85;
            ui.toast("Mở rương ẩn! +Súng Nòng Đôi, Bùa Đồng, 85 Moli!");
            sfx.send(SfxEvent("quest_chime"));
        }
    }
}

fn update_weather_particles(
    time: Res<Time>,
    mut q: Query<(&mut WeatherParticle, &mut Transform)>,
) {
    let dt = time.delta_secs();
    for (mut p, mut tf) in &mut q {
        let delta = p.vel * dt;
        p.pos += delta;
        if p.pos.x > p.map_size.x {
            p.pos.x -= p.map_size.x;
        }
        if p.pos.x < 0.0 {
            p.pos.x += p.map_size.x;
        }
        if p.pos.y > p.map_size.y {
            p.pos.y -= p.map_size.y;
        }
        if p.pos.y < 0.0 {
            p.pos.y += p.map_size.y;
        }
        tf.translation = game_to_world(p.pos, p.map_size, 44.0);
    }
}
