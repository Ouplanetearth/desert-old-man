use bevy::prelude::*;
use std::collections::HashMap;

use crate::data::GameDatabase;

#[derive(Resource)]
pub struct GameAssets {
    pub font: Handle<Font>,
    pub font_bold: Handle<Font>,
    pub maps: HashMap<String, Handle<Image>>,
    pub ui: HashMap<String, Handle<Image>>,
    pub vfx: HashMap<String, Handle<Image>>,
    pub items: HashMap<String, Handle<Image>>,
    pub npcs: HashMap<String, Handle<Image>>,
    pub hero: HashMap<String, Handle<Image>>,
    pub dog: HashMap<String, Handle<Image>>,
    pub bosses: HashMap<String, Handle<Image>>,
    pub monsters: HashMap<String, Handle<Image>>,
    pub skills: HashMap<String, Handle<Image>>,
    pub kuisar_pure: HashMap<String, Handle<Image>>,
    pub props: HashMap<String, Handle<Image>>,
    pub sfx: HashMap<String, Handle<AudioSource>>,
    pub music_wind: Handle<AudioSource>,
    pub music_desert: Handle<AudioSource>,
    pub narration: Vec<Handle<AudioSource>>,
}

impl GameAssets {
    pub fn item_icon(&self, icon: &str) -> Handle<Image> {
        self.items
            .get(icon)
            .cloned()
            .unwrap_or_else(|| self.ui["icon_moli"].clone())
    }

    pub fn ui_tex(&self, key: &str) -> Handle<Image> {
        self.ui
            .get(key)
            .cloned()
            .unwrap_or_else(|| self.ui["panel_wood_brass"].clone())
    }

    pub fn npc_tex(&self, key: &str) -> Handle<Image> {
        self.npcs
            .get(key)
            .cloned()
            .unwrap_or_else(|| self.hero["hero_idle"].clone())
    }

    pub fn map_tex(&self, path: &str) -> Handle<Image> {
        self.maps
            .get(path)
            .cloned()
            .unwrap_or_else(|| self.maps["maps/bg_shop_interior.png"].clone())
    }
}

pub struct AssetsPlugin;

impl Plugin for AssetsPlugin {
    fn build(&self, _app: &mut App) {}

    fn finish(&self, app: &mut App) {
        load_all_assets(app.world_mut());
    }
}

fn load_all_assets(world: &mut World) {
    let asset_server = world.resource::<AssetServer>().clone();
    let db = world.resource::<GameDatabase>().clone();
    let font: Handle<Font> = asset_server.load("fonts/font_vi.ttf");
    let font_bold: Handle<Font> = asset_server.load("fonts/font_vi_bold.ttf");

    let mut maps = HashMap::new();
    for p in [
        "maps/bg_menu_shop.png",
        "maps/bg_shop_interior.png",
        "maps/bg_town_hormaruin.png",
        "maps/bg_forest_spring.png",
        "maps/bg_desert_gates.png",
        "maps/bg_dungeon_lv1.png",
        "maps/bg_dungeon_lv4.png",
        "maps/bg_dungeon_lv8_kuisar.png",
        "maps/bg_world_map_hormaruin.png",
    ] {
        maps.insert(p.to_string(), asset_server.load(p));
    }

    let mut ui = HashMap::new();
    for name in [
        "panel_wood_brass",
        "panel_parchment",
        "panel_dialogue",
        "panel_obsidian",
        "portrait_frame",
        "btn_wood_normal",
        "btn_wood_pressed",
        "btn_brass_normal",
        "btn_brass_pressed",
        "btn_teal_normal",
        "btn_teal_pressed",
        "btn_danger_normal",
        "btn_danger_pressed",
        "bar_frame",
        "bar_fill_hp",
        "bar_fill_stamina",
        "bar_fill_hunger",
        "bar_fill_thirst",
        "bar_fill_cold",
        "icon_hp",
        "icon_stamina",
        "icon_hunger",
        "icon_thirst",
        "icon_cold",
        "icon_moli",
        "touch_analog_base",
        "touch_analog_knob",
        "touch_sword",
        "touch_parry",
        "touch_gun",
        "touch_dodge",
        "touch_interact",
        "touch_skill_slot",
        "slot_frame_empty",
        "slot_frame_selected",
        "slot_frame_combo",
        "slot_frame_hot",
        "tag_price_cheap",
        "tag_price_fair",
        "tag_price_high",
        "vignette_radial",
    ] {
        ui.insert(
            name.to_string(),
            asset_server.load(format!("sprites/ui_v5/{name}.png")),
        );
    }
    ui.insert(
        "logo_dom".to_string(),
        asset_server.load("sprites/ui/logo_dom.png"),
    );

    let mut vfx = HashMap::new();
    for name in [
        "slash_arc_0",
        "slash_arc_1",
        "slash_arc_2",
        "parry_spark_0",
        "parry_spark_1",
        "parry_spark_2",
        "bullet_trail",
        "boss_telegraph",
        "particle_sand",
        "particle_ember",
        "particle_snow",
        "particle_rain",
        "particle_dust",
        "cloud_shadow",
        "fog_sand_patch",
        "beacon_glow",
        "intro_kuisar_shadow",
    ] {
        vfx.insert(
            name.to_string(),
            asset_server.load(format!("sprites/vfx/{name}.png")),
        );
    }

    let mut items = HashMap::new();
    for it in db.items.values() {
        if !items.contains_key(&it.icon) {
            items.insert(
                it.icon.clone(),
                asset_server.load(format!("sprites/items/{}.png", it.icon)),
            );
        }
    }

    let mut npcs = HashMap::new();
    for npc in &db.npcs {
        if !npcs.contains_key(&npc.sprite) {
            npcs.insert(
                npc.sprite.clone(),
                asset_server.load(format!("sprites/npcs/{}.png", npc.sprite)),
            );
        }
        if !npc.sprite_alt.is_empty() && !npcs.contains_key(&npc.sprite_alt) {
            npcs.insert(
                npc.sprite_alt.clone(),
                asset_server.load(format!("sprites/npcs/{}.png", npc.sprite_alt)),
            );
        }
    }

    let mut hero = HashMap::new();
    for h in [
        "hero_idle",
        "hero_walk_1",
        "hero_walk_2",
        "hero_slash",
        "hero_guard",
        "hero_gun",
        "hero_hurt",
        "hero_sleep",
    ] {
        hero.insert(
            h.to_string(),
            asset_server.load(format!("sprites/hero/{h}.png")),
        );
    }

    let mut dog = HashMap::new();
    for d in ["dog_sit", "dog_run_1", "dog_run_2", "dog_happy"] {
        dog.insert(
            d.to_string(),
            asset_server.load(format!("sprites/dog/{d}.png")),
        );
    }

    let mut bosses = HashMap::new();
    for prefix in [
        "boss_easy",
        "boss_normal",
        "boss_hard",
        "boss_beast",
        "kuisar",
    ] {
        for f in 0..4 {
            let k = format!("{prefix}_{f}");
            bosses.insert(k.clone(), asset_server.load(format!("sprites/bosses/{k}.png")));
        }
    }

    let mut monsters = HashMap::new();
    for m in [
        "bandit", "golem", "scarab", "skeleton", "slime", "snake", "vulture", "wraith",
        "archer_0", "archer_1", "mummy_0", "mummy_1",
    ] {
        monsters.insert(
            m.to_string(),
            asset_server.load(format!("sprites/monsters/{m}.png")),
        );
    }

    let mut skills = HashMap::new();
    for sk in &db.skills {
        for f in 0..4 {
            let k = format!("{}_{f}", sk.sprite_prefix);
            skills.insert(k.clone(), asset_server.load(format!("sprites/skills/{k}.png")));
        }
    }

    let mut kuisar_pure = HashMap::new();
    for k in [
        "body_calm",
        "body_farewell",
        "body_sad",
        "body_struggle",
        "portrait_calm",
        "portrait_farewell",
        "portrait_sad",
        "portrait_struggle",
    ] {
        kuisar_pure.insert(
            k.to_string(),
            asset_server.load(format!("sprites/kuisar_pure/{k}.png")),
        );
    }

    let mut props = HashMap::new();
    for p in [
        "shop_table_12slots",
        "berry_bush",
        "cactus",
        "crates_barrels",
        "dungeon_wall_torch",
        "rune_stele",
        "street_lamp",
        "shop_bed",
        "shop_stove",
        "tree_palm",
    ] {
        props.insert(
            p.to_string(),
            asset_server.load(format!("sprites/props/{p}.png")),
        );
    }

    let mut sfx = HashMap::new();
    for name in [
        "sword_1",
        "sword_2",
        "sword_3",
        "parry",
        "gun",
        "dodge",
        "coin",
        "door_creak",
        "thunder",
        "boss_roar",
        "hit",
        "ui_click",
        "quest_chime",
    ] {
        sfx.insert(
            name.to_string(),
            asset_server.load(format!("audio/sfx/{name}.ogg")),
        );
    }

    let music_wind = asset_server.load("audio/music/wind_ambience.ogg");
    let music_desert = asset_server.load("audio/music/desert_theme.ogg");

    let mut narration = Vec::new();
    for i in 1..=6 {
        narration.push(asset_server.load(format!("audio/narration/intro_0{i}.ogg")));
    }

    world.insert_resource(GameAssets {
        font,
        font_bold,
        maps,
        ui,
        vfx,
        items,
        npcs,
        hero,
        dog,
        bosses,
        monsters,
        skills,
        kuisar_pure,
        props,
        sfx,
        music_wind,
        music_desert,
        narration,
    });
}
