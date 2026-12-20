use bevy::ecs::system::SystemParam;
use bevy::prelude::*;
use std::f32::consts::FRAC_PI_8;

use crate::data::GameDatabase;
use crate::plugins::assets_plugin::GameAssets;
use crate::plugins::world_plugin::{game_to_world, EnemyEntity, HeroEntity, ZoneEntity};
use crate::state::{
    ActiveModal, AppMode, CinematicState, InputState, PlayerRuntime, SaveData, SaveNowEvent,
    SfxEvent, StageMechanics, UiState, ZoneChangeEvent, ZoneId,
};

#[derive(Component)]
pub struct Projectile {
    pub pos: Vec2,
    pub vel: Vec2,
    pub dmg: f32,
    pub life: f32,
}

#[derive(Component)]
pub struct SlashVfx {
    pub life: f32,
}

#[derive(Component)]
pub struct TelegraphRing {
    pub owner: Entity,
}

pub struct CombatPlugin;

impl Plugin for CombatPlugin {
    fn build(&self, app: &mut App) {
        app.add_systems(
            Update,
            (
                update_player_move_and_timers,
                handle_player_actions,
                update_enemies_and_bosses,
                update_projectiles_and_vfx,
                update_survival_and_cold,
            )
                .chain()
                .run_if(in_state(AppMode::Playing)),
        );
    }
}

fn update_player_move_and_timers(
    time: Res<Time>,
    input: Res<InputState>,
    ui: Res<UiState>,
    mut save: ResMut<SaveData>,
    mut player: ResMut<PlayerRuntime>,
    cine: Res<CinematicState>,
    assets: Res<GameAssets>,
    mut mats: ResMut<Assets<StandardMaterial>>,
    mut hero_q: Query<(&mut Transform, &MeshMaterial3d<StandardMaterial>), With<HeroEntity>>,
) {
    if cine.hitstop_timer > 0.0 || cine.boss_intro_timer > 0.0 {
        return;
    }
    let dt = time.delta_secs();
    player.attack_cd = (player.attack_cd - dt).max(0.0);
    player.combo_reset_timer = (player.combo_reset_timer - dt).max(0.0);
    if player.combo_reset_timer <= 0.0 {
        player.combo_step = 0;
    }
    player.parry_window = (player.parry_window - dt).max(0.0);
    player.parry_cd = (player.parry_cd - dt).max(0.0);
    player.gun_cd = (player.gun_cd - dt).max(0.0);
    player.dodge_cd = (player.dodge_cd - dt).max(0.0);
    player.iframe_timer = (player.iframe_timer - dt).max(0.0);
    player.hurt_timer = (player.hurt_timer - dt).max(0.0);
    player.shield_timer = (player.shield_timer - dt).max(0.0);
    player.power_buff = (player.power_buff - dt).max(0.0);
    player.speed_buff = (player.speed_buff - dt).max(0.0);
    player.cdr_buff = (player.cdr_buff - dt).max(0.0);
    player.blast_buff = (player.blast_buff - dt).max(0.0);
    player.slash_visual_timer = (player.slash_visual_timer - dt).max(0.0);

    let cdr_mult = if player.cdr_buff > 0.0 { 1.25 } else { 1.0 };
    for cd in &mut player.skill_cds {
        *cd = (*cd - dt * cdr_mult).max(0.0);
    }

    // Stamina passive regen
    save.stamina = (save.stamina + 18.0 * dt).min(save.max_stamina);

    // Move when no modal blocking
    let msize = save.zone.map_size();
    let mut moving = false;
    if ui.modal == ActiveModal::None && input.move_vec.length_squared() > 0.01 {
        let mut speed = 225.0;
        if save.desert_boots {
            speed *= 1.14;
        }
        if player.speed_buff > 0.0 {
            speed *= 1.18;
        }
        player.pos += input.move_vec * speed * dt;
        player.pos.x = player.pos.x.clamp(68.0, msize.x - 68.0);
        player.pos.y = player.pos.y.clamp(120.0, msize.y - 52.0);
        if input.move_vec.x.abs() > 0.1 {
            player.facing_right = input.move_vec.x > 0.0;
        }
        player.anim_timer += dt * 8.0;
        moving = true;
    }

    if let Ok((mut tf, mh)) = hero_q.get_single_mut() {
        tf.translation = game_to_world(player.pos, msize, 4.0);
        tf.scale.x = if player.facing_right { 1.0 } else { -1.0 };
        if let Some(mat) = mats.get_mut(&mh.0) {
            let key = if player.hurt_timer > 0.0 {
                "hero_hurt"
            } else if player.parry_window > 0.0 {
                "hero_guard"
            } else if player.slash_visual_timer > 0.0 {
                "hero_slash"
            } else if player.gun_cd > 0.30 {
                "hero_gun"
            } else if moving {
                if (player.anim_timer as usize) % 2 == 0 {
                    "hero_walk_1"
                } else {
                    "hero_walk_2"
                }
            } else {
                "hero_idle"
            };
            mat.base_color_texture = Some(assets.hero[key].clone());
        }
    }
}

#[derive(SystemParam)]
struct ActionCtx<'w, 's> {
    meshes: ResMut<'w, Assets<Mesh>>,
    mats: ResMut<'w, Assets<StandardMaterial>>,
    assets: Res<'w, GameAssets>,
    db: Res<'w, GameDatabase>,
    sfx: EventWriter<'w, SfxEvent>,
    save_ev: EventWriter<'w, SaveNowEvent>,
    next_mode: ResMut<'w, NextState<AppMode>>,
    _marker: Local<'s, ()>,
}

fn spawn_vfx_quad(
    commands: &mut Commands,
    meshes: &mut Assets<Mesh>,
    mats: &mut Assets<StandardMaterial>,
    tex: Handle<Image>,
    pos: Vec2,
    msize: Vec2,
    w: f32,
    h: f32,
    flip_x: bool,
    life: f32,
) {
    let mesh = meshes.add(Rectangle::new(w, h));
    let mat = mats.add(StandardMaterial {
        base_color_texture: Some(tex),
        alpha_mode: AlphaMode::Blend,
        unlit: true,
        double_sided: true,
        cull_mode: None,
        ..default()
    });
    let mut tf = Transform::from_translation(game_to_world(pos, msize, 12.0))
        .with_rotation(Quat::from_rotation_x(FRAC_PI_8 * 0.4));
    if flip_x {
        tf.scale.x = -1.0;
    }
    commands.spawn((ZoneEntity, SlashVfx { life }, Mesh3d(mesh), MeshMaterial3d(mat), tf));
}

fn handle_player_actions(
    mut commands: Commands,
    input: Res<InputState>,
    mut ui: ResMut<UiState>,
    mut save: ResMut<SaveData>,
    mut player: ResMut<PlayerRuntime>,
    mut cine: ResMut<CinematicState>,
    stage: Res<StageMechanics>,
    mut enemy_q: Query<(Entity, &mut EnemyEntity)>,
    mut ctx: ActionCtx,
) {
    if ui.modal != ActiveModal::None || cine.boss_intro_timer > 0.0 {
        return;
    }
    let msize = save.zone.map_size();
    let dir = if player.facing_right { 1.0 } else { -1.0 };

    // 1. 3-hit Sword Combo (25 base dmg / 0.5s, hit 3 knockback + crit!)
    if input.attack_pressed && player.attack_cd <= 0.0 && save.stamina >= 12.0 {
        let wdef = ctx.db.items.get(&save.weapon);
        let base_dmg = wdef.map(|w| w.dmg as f32).unwrap_or(25.0);
        let cd = wdef.map(|w| w.cd.max(0.28)).unwrap_or(0.50);
        let range = wdef.map(|w| w.range.max(68.0)).unwrap_or(72.0);
        let step = player.combo_step;
        let is_finisher = step == 2;

        save.stamina = (save.stamina - 12.0).max(0.0);
        player.attack_cd = cd;
        player.slash_visual_timer = 0.22;
        player.combo_step = (step + 1) % 3;
        player.combo_reset_timer = 1.25;

        let mut dmg = base_dmg * if is_finisher { 1.45 } else { 1.0 };
        if player.power_buff > 0.0 {
            dmg *= 1.20;
        }
        if player.blast_buff > 0.0 && is_finisher {
            dmg += 50.0;
        }

        let slash_key = format!("slash_arc_{step}");
        spawn_vfx_quad(
            &mut commands,
            &mut ctx.meshes,
            &mut ctx.mats,
            ctx.assets.vfx[&slash_key].clone(),
            player.pos + Vec2::new(dir * 38.0, 0.0),
            msize,
            if is_finisher { 108.0 } else { 86.0 },
            if is_finisher { 108.0 } else { 86.0 },
            !player.facing_right,
            0.18,
        );
        ctx.sfx.send(SfxEvent(match step {
            0 => "sword_1",
            1 => "sword_2",
            _ => "sword_3",
        }));

        let mut killed_list = Vec::new();
        for (ent, mut en) in &mut enemy_q {
            let d = en.pos.distance(player.pos + Vec2::new(dir * 26.0, 0.0));
            if d <= range + if en.is_boss { 46.0 } else { 22.0 } {
                let mult = if en.stun_timer > 0.0 { 1.8 } else { 1.0 };
                let final_dmg = dmg * mult;
                en.hp -= final_dmg;
                en.pos.x = (en.pos.x + dir * if is_finisher { 42.0 } else { 16.0 })
                    .clamp(70.0, msize.x - 70.0);
                ctx.sfx.send(SfxEvent("hit"));
                if is_finisher || en.hp <= 0.0 {
                    cine.hitstop_timer = 0.04; // crisp 40ms hit-stop!
                    cine.shake_mag = 5.5;
                    cine.shake_timer = 0.14;
                }
                if en.hp <= 0.0 {
                    killed_list.push((ent, en.is_boss, en.boss_id.clone()));
                }
            }
        }
        process_kills(killed_list, &mut commands, &mut save, &mut ui, &stage, &mut ctx);
    }

    // 2. Perfect Parry (0.22s window)
    if input.parry_pressed && player.parry_cd <= 0.0 && save.stamina >= 10.0 {
        save.stamina = (save.stamina - 10.0).max(0.0);
        player.parry_window = 0.22;
        player.parry_cd = 0.55;
        ctx.sfx.send(SfxEvent("ui_click"));
    }

    // 3. Pistol Shot (15 / 22 dmg)
    if input.gun_pressed && player.gun_cd <= 0.0 {
        if save.ranged.is_empty() {
            ui.toast("Chưa có súng! Mua Súng Lục ở Bram.");
        } else {
            let dmg = ctx
                .db
                .items
                .get(&save.ranged)
                .map(|r| r.dmg as f32)
                .unwrap_or(15.0);
            player.gun_cd = 0.45;
            ctx.sfx.send(SfxEvent("gun"));
            let mesh = ctx.meshes.add(Rectangle::new(36.0, 10.0));
            let mat = ctx.mats.add(StandardMaterial {
                base_color_texture: Some(ctx.assets.vfx["bullet_trail"].clone()),
                alpha_mode: AlphaMode::Blend,
                unlit: true,
                double_sided: true,
                cull_mode: None,
                ..default()
            });
            let mut tf = Transform::from_translation(game_to_world(player.pos + Vec2::new(dir * 26.0, -8.0), msize, 10.0));
            if dir < 0.0 {
                tf.scale.x = -1.0;
            }
            commands.spawn((
                ZoneEntity,
                Projectile {
                    pos: player.pos + Vec2::new(dir * 26.0, -8.0),
                    vel: Vec2::new(dir * 520.0, 0.0),
                    dmg,
                    life: 1.0,
                },
                Mesh3d(mesh),
                MeshMaterial3d(mat),
                tf,
            ));
        }
    }

    // 4. Dodge Roll (3s CD, i-frames!)
    if input.dodge_pressed && player.dodge_cd <= 0.0 && save.stamina >= 18.0 {
        save.stamina = (save.stamina - 18.0).max(0.0);
        player.dodge_cd = 3.0;
        player.iframe_timer = 0.42;
        let move_dir = if input.move_vec.length_squared() > 0.05 {
            input.move_vec.normalize()
        } else {
            Vec2::new(dir, 0.0)
        };
        player.pos = (player.pos + move_dir * 112.0).clamp(
            Vec2::new(68.0, 120.0),
            Vec2::new(msize.x - 68.0, msize.y - 52.0),
        );
        ctx.sfx.send(SfxEvent("dodge"));
    }

    // 5. 5 Old Man Skills
    if let Some(slot_idx) = input.skill_pressed {
        if let Some(sk) = ctx.db.skills.get(slot_idx).cloned() {
            if !save.unlocked_skills.contains(&sk.id) {
                ui.toast(format!("Cần LV{} hoặc phá ấn để mở {}.", sk.unlock_level, sk.name));
            } else if player.skill_cds[slot_idx] <= 0.0 {
                player.skill_cds[slot_idx] = sk.cd;
                if sk.id == "buoc_cat_lang" {
                    player.iframe_timer = 1.0;
                    player.pos.x = (player.pos.x + dir * 130.0).clamp(68.0, msize.x - 68.0);
                } else if sk.id == "vay_sat_sa_mac" {
                    player.shield_timer = 5.0;
                }
                let fx_key = format!("{}_0", sk.sprite_prefix);
                if let Some(tex) = ctx.assets.skills.get(&fx_key) {
                    spawn_vfx_quad(&mut commands, &mut ctx.meshes, &mut ctx.mats, tex.clone(), player.pos, msize, 150.0, 150.0, !player.facing_right, 0.42);
                }
                cine.shake_mag = 6.5;
                cine.shake_timer = 0.25;
                ctx.sfx.send(SfxEvent("sword_3"));
                let mut killed_list = Vec::new();
                for (ent, mut en) in &mut enemy_q {
                    if en.pos.distance(player.pos) <= sk.radius + if en.is_boss { 45.0 } else { 20.0 } {
                        en.hp -= sk.dmg;
                        if sk.id == "du_anh_dem_lanh" {
                            en.stun_timer = 1.5;
                        }
                        if en.hp <= 0.0 {
                            killed_list.push((ent, en.is_boss, en.boss_id.clone()));
                        }
                    }
                }
                process_kills(killed_list, &mut commands, &mut save, &mut ui, &stage, &mut ctx);
                ui.toast(format!("Tuyệt kỹ: {}!", sk.name));
            }
        }
    }
}

fn process_kills(
    killed: Vec<(Entity, bool, String)>,
    commands: &mut Commands,
    save: &mut SaveData,
    ui: &mut UiState,
    stage: &StageMechanics,
    ctx: &mut ActionCtx,
) {
    for (ent, is_boss, boss_id) in killed {
        commands.entity(ent).despawn_recursive();
        if is_boss {
            if let Some(b) = ctx.db.bosses.get(&boss_id) {
                save.set_flag(&b.flag, true);
                save.moli += b.drop_moli;
                if !b.drop_item.is_empty() {
                    save.add_item(&b.drop_item, 1);
                }
                if !b.unlock_skill.is_empty() && !save.unlocked_skills.contains(&b.unlock_skill) {
                    save.unlocked_skills.push(b.unlock_skill.clone());
                }
                let msgs = save.grant_xp(b.drop_xp, &ctx.db);
                ui.toast(format!("Hạ {}! +{} Moli {}", b.name, b.drop_moli, msgs.join(" ")));
                ctx.sfx.send(SfxEvent("quest_chime"));
                ctx.save_ev.send(SaveNowEvent);

                if boss_id == "kuisar" {
                    if stage.kuisar_light_relics.len() >= 3 || save.flag("kuisar_light_relics_done") {
                        ctx.next_mode.set(AppMode::EndingCutscene);
                    } else {
                        ui.toast("Đã hạ Kuisar! Kích hoạt đủ 3 di vật ánh sáng để mở True Ending Thanh Khiết.");
                    }
                }
            }
        } else {
            save.moli += 14;
            save.add_item("desert_hide", 1);
            let _ = save.grant_xp(24, &ctx.db);
            ctx.sfx.send(SfxEvent("coin"));
            // Check dog rescue in Forest night/combat!
            if save.zone == ZoneId::Forest && !save.flag("dog_rescued") {
                save.set_flag("dog_rescued", true);
                save.unlock_memory("mem_dog");
                ui.modal = ActiveModal::DogNaming;
                ui.modal_dirty = true;
                ui.toast("Đã cứu được chú chó dưới bão cát đêm! Hãy đặt tên cho nó.");
            }
        }
    }
}

fn update_enemies_and_bosses(
    mut commands: Commands,
    time: Res<Time>,
    db: Res<GameDatabase>,
    mut save: ResMut<SaveData>,
    mut player: ResMut<PlayerRuntime>,
    mut cine: ResMut<CinematicState>,
    assets: Res<GameAssets>,
    mut meshes: ResMut<Assets<Mesh>>,
    mut mats: ResMut<Assets<StandardMaterial>>,
    mut sfx: EventWriter<SfxEvent>,
    mut zone_ev: EventWriter<ZoneChangeEvent>,
    mut ui: ResMut<UiState>,
    mut enemy_q: Query<(Entity, &mut EnemyEntity, &mut Transform, &MeshMaterial3d<StandardMaterial>)>,
    ring_q: Query<(Entity, &TelegraphRing)>,
) {
    if cine.hitstop_timer > 0.0 || cine.boss_intro_timer > 0.0 || ui.modal != ActiveModal::None {
        return;
    }
    let dt = time.delta_secs();
    let msize = save.zone.map_size();
    let night_mult = if save.is_night() { 1.10 } else { 1.0 };

    // Remove orphan telegraph rings
    for (re, tr) in &ring_q {
        if enemy_q.get(tr.owner).is_err() {
            commands.entity(re).despawn_recursive();
        }
    }

    for (ent, mut en, mut tf, mh) in &mut enemy_q {
        en.anim_t += dt * 4.5;
        if en.is_boss {
            if !en.phase2 && en.hp <= en.max_hp * 0.5 {
                en.phase2 = true;
                en.speed *= 1.25;
                ui.toast("Boss vào GIAI ĐOẠN 2!");
                cine.shake_mag = 7.0;
                cine.shake_timer = 0.35;
                sfx.send(SfxEvent("boss_roar"));
            }
            if let Some(m) = mats.get_mut(&mh.0) {
                let f = ((en.anim_t as usize) % 4).to_string();
                let key = format!("{}_{}", en.sprite_prefix, f);
                if let Some(tex) = assets.bosses.get(&key) {
                    m.base_color_texture = Some(tex.clone());
                }
            }
        }

        if en.stun_timer > 0.0 {
            en.stun_timer = (en.stun_timer - dt).max(0.0);
            tf.translation = game_to_world(en.pos, msize, if en.is_boss { 4.5 } else { 3.0 });
            continue;
        }

        let to_p = player.pos - en.pos;
        let dist = to_p.length();
        en.attack_cd = (en.attack_cd - dt).max(0.0);

        if en.telegraph_timer > 0.0 {
            en.telegraph_timer -= dt;
            if en.telegraph_timer <= 0.0 {
                // Clean ring
                for (re, tr) in &ring_q {
                    if tr.owner == ent {
                        commands.entity(re).despawn_recursive();
                    }
                }
                // Strike!
                let hit_range = if en.is_boss { 126.0 } else { 68.0 };
                if dist <= hit_range {
                    if player.parry_window > 0.0 {
                        // PERFECT PARRY! 1.5s stun + 40ms hit-stop + flash!
                        en.stun_timer = 1.5;
                        en.hp -= 12.0;
                        save.parry_count += 1;
                        cine.hitstop_timer = 0.04;
                        cine.flash_color = Color::srgb(1.0, 0.92, 0.55);
                        cine.flash_alpha = 0.45;
                        cine.shake_mag = 6.0;
                        cine.shake_timer = 0.16;
                        sfx.send(SfxEvent("parry"));
                        spawn_vfx_quad(
                            &mut commands,
                            &mut meshes,
                            &mut mats,
                            assets.vfx["parry_spark_0"].clone(),
                            player.pos + to_p.normalize_or_zero() * -24.0,
                            msize,
                            92.0,
                            92.0,
                            false,
                            0.24,
                        );
                        ui.toast("PERFECT PARRY! Phản đòn 1.8x!");
                    } else if player.iframe_timer <= 0.0 {
                        let def = save.defense(&db) as f32;
                        let mut dmg = (en.dmg * night_mult - def * 0.45).max(3.0);
                        if player.shield_timer > 0.0 {
                            dmg *= 0.5;
                            en.hp -= 18.0;
                        }
                        save.hp = (save.hp - dmg).max(0.0);
                        player.hurt_timer = 0.24;
                        cine.flash_color = Color::srgb(0.95, 0.22, 0.18);
                        cine.flash_alpha = 0.28;
                        sfx.send(SfxEvent("hit"));
                        if save.hp <= 0.0 {
                            // Safe non-crashing fade 0.8s -> revive in Shop at 50% HP!
                            zone_ev.send(ZoneChangeEvent {
                                zone: ZoneId::Shop,
                                spawn: None,
                                is_revive: true,
                            });
                            return;
                        }
                    }
                }
                en.attack_cd = if en.phase2 { 1.35 } else { 2.0 };
            }
        } else if dist <= if en.is_boss { 112.0 } else { 62.0 } && en.attack_cd <= 0.0 {
            en.telegraph_timer = 0.6; // Red 0.6s telegraph!
            let r = if en.is_boss { 138.0 } else { 78.0 };
            let mesh = meshes.add(Rectangle::new(r, r));
            let mat = mats.add(StandardMaterial {
                base_color_texture: Some(assets.vfx["boss_telegraph"].clone()),
                alpha_mode: AlphaMode::Blend,
                unlit: true,
                double_sided: true,
                cull_mode: None,
                ..default()
            });
            commands.spawn((
                ZoneEntity,
                TelegraphRing { owner: ent },
                Mesh3d(mesh),
                MeshMaterial3d(mat),
                Transform::from_translation(game_to_world(en.pos, msize, 0.6)),
            ));
        } else if dist > 48.0 && dist < 560.0 {
            let step = to_p.normalize_or_zero() * en.speed * dt;
            en.pos += step;
            en.pos.x = en.pos.x.clamp(70.0, msize.x - 70.0);
            en.pos.y = en.pos.y.clamp(120.0, msize.y - 52.0);
        }

        tf.translation = game_to_world(en.pos, msize, if en.is_boss { 4.5 } else { 3.0 });
        tf.scale.x = if to_p.x < 0.0 { -1.0 } else { 1.0 };
    }
}

fn update_projectiles_and_vfx(
    mut commands: Commands,
    time: Res<Time>,
    mut save: ResMut<SaveData>,
    mut ui: ResMut<UiState>,
    stage: Res<StageMechanics>,
    mut proj_q: Query<(Entity, &mut Projectile, &mut Transform)>,
    mut vfx_q: Query<(Entity, &mut SlashVfx)>,
    mut enemy_q: Query<(Entity, &mut EnemyEntity)>,
    mut ctx: ActionCtx,
) {
    let dt = time.delta_secs();
    let msize = save.zone.map_size();

    for (e, mut v) in &mut vfx_q {
        v.life -= dt;
        if v.life <= 0.0 {
            commands.entity(e).despawn_recursive();
        }
    }

    let mut killed = Vec::new();
    for (pe, mut p, mut tf) in &mut proj_q {
        p.life -= dt;
        let delta = p.vel * dt;
        p.pos += delta;
        tf.translation = game_to_world(p.pos, msize, 10.0);
        let mut hit = false;
        for (ee, mut en) in &mut enemy_q {
            if en.pos.distance(p.pos) <= if en.is_boss { 52.0 } else { 32.0 } {
                en.hp -= p.dmg;
                en.telegraph_timer = 0.0; // interrupt ranged/telegraph lightly
                ctx.sfx.send(SfxEvent("hit"));
                if en.hp <= 0.0 {
                    killed.push((ee, en.is_boss, en.boss_id.clone()));
                }
                hit = true;
                break;
            }
        }
        if hit || p.life <= 0.0 {
            commands.entity(pe).despawn_recursive();
        }
    }
    process_kills(killed, &mut commands, &mut save, &mut ui, &stage, &mut ctx);
}

fn update_survival_and_cold(
    time: Res<Time>,
    mut save: ResMut<SaveData>,
    mut player: ResMut<PlayerRuntime>,
    mut ui: ResMut<UiState>,
    mut zone_ev: EventWriter<ZoneChangeEvent>,
) {
    let dt = time.delta_secs();
    // Advance clock gently (~5.5 min per full day)
    save.time_of_day += dt * 0.003;
    if save.time_of_day >= 1.0 {
        save.time_of_day -= 1.0;
        save.day += 1;
        save.harvest_today.clear();
    }

    // Mild hunger/thirst decay
    player.survival_tick_timer += dt;
    if player.survival_tick_timer >= 8.0 {
        player.survival_tick_timer = 0.0;
        save.hunger = (save.hunger - 0.8).max(0.0);
        save.thirst = (save.thirst - 1.1).max(0.0);
    }

    // Desert night cold: -2% HP every 15s outdoors without fleece coat
    if save.zone.is_outdoor() && save.is_night() && !save.fleece_coat {
        player.cold_tick_timer += dt;
        if player.cold_tick_timer >= 15.0 {
            player.cold_tick_timer = 0.0;
            let dmg = (save.max_hp * 0.02).max(2.0);
            save.hp = (save.hp - dmg).max(0.0);
            ui.toast("Đêm sa mạc lạnh buốt (-2% HP)! Mặc Áo Lông Cừu.");
            if save.hp <= 0.0 {
                zone_ev.send(ZoneChangeEvent {
                    zone: ZoneId::Shop,
                    spawn: None,
                    is_revive: true,
                });
            }
        }
    } else {
        player.cold_tick_timer = 0.0;
    }
}
