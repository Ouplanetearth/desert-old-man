use bevy::prelude::*;
use serde::{Deserialize, Serialize};
use std::collections::{HashMap, HashSet};

use crate::data::GameDatabase;

pub const ZONE_COUNT: usize = 9;
pub const MAX_HARVEST_PER_DAY: i32 = 3;
pub const SHOP_TABLE_SLOTS: usize = 12;

#[derive(States, Debug, Clone, Copy, PartialEq, Eq, Hash, Default)]
pub enum AppMode {
    #[default]
    MainMenu,
    NewGamePrompt,
    IntroCutscene,
    Playing,
    EndingCutscene,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize, Default)]
pub enum ZoneId {
    #[default]
    Shop,
    Town,
    Forest,
    Desert,
    DungeonEasy,
    DungeonNormal,
    DungeonHard,
    DungeonSecret,
    DungeonBoss,
}

impl ZoneId {
    pub fn as_str(&self) -> &'static str {
        match self {
            ZoneId::Shop => "shop",
            ZoneId::Town => "town",
            ZoneId::Forest => "forest",
            ZoneId::Desert => "desert",
            ZoneId::DungeonEasy => "dungeon_easy",
            ZoneId::DungeonNormal => "dungeon_normal",
            ZoneId::DungeonHard => "dungeon_hard",
            ZoneId::DungeonSecret => "dungeon_secret",
            ZoneId::DungeonBoss => "dungeon_boss",
        }
    }

    pub fn from_str_lossy(s: &str) -> Self {
        match s {
            "town" => ZoneId::Town,
            "forest" => ZoneId::Forest,
            "desert" => ZoneId::Desert,
            "dungeon_easy" => ZoneId::DungeonEasy,
            "dungeon_normal" => ZoneId::DungeonNormal,
            "dungeon_hard" => ZoneId::DungeonHard,
            "dungeon_secret" => ZoneId::DungeonSecret,
            "dungeon_boss" => ZoneId::DungeonBoss,
            _ => ZoneId::Shop,
        }
    }

    pub fn display_name(&self) -> &'static str {
        match self {
            ZoneId::Shop => "Cửa Tiệm",
            ZoneId::Town => "Hormaruin",
            ZoneId::Forest => "Rừng Suối Ốc Đảo",
            ZoneId::Desert => "Cổng Sa Mạc",
            ZoneId::DungeonEasy => "Phế Tích Sa Thạch (LV1)",
            ZoneId::DungeonNormal => "Lò Rèn Nham Thạch (LV4)",
            ZoneId::DungeonHard => "Thánh Điện Hắc Diện (LV8)",
            ZoneId::DungeonSecret => "Ốc Đảo Ngầm Ẩn",
            ZoneId::DungeonBoss => "Đền Cổ Kuisar",
        }
    }

    pub fn bg_path(&self) -> &'static str {
        match self {
            ZoneId::Shop => "maps/bg_shop_interior.png",
            ZoneId::Town => "maps/bg_town_hormaruin.png",
            ZoneId::Forest => "maps/bg_forest_spring.png",
            ZoneId::Desert => "maps/bg_desert_gates.png",
            ZoneId::DungeonEasy | ZoneId::DungeonSecret => "maps/bg_dungeon_lv1.png",
            ZoneId::DungeonNormal => "maps/bg_dungeon_lv4.png",
            ZoneId::DungeonHard | ZoneId::DungeonBoss => "maps/bg_dungeon_lv8_kuisar.png",
        }
    }

    pub fn is_combat(&self) -> bool {
        !matches!(self, ZoneId::Shop | ZoneId::Town)
    }

    pub fn is_outdoor(&self) -> bool {
        matches!(self, ZoneId::Town | ZoneId::Forest | ZoneId::Desert)
    }

    pub fn map_size(&self) -> Vec2 {
        match self {
            ZoneId::Town => Vec2::new(1920.0, 1080.0),
            ZoneId::Forest => Vec2::new(1344.0, 756.0),
            ZoneId::Desert => Vec2::new(1600.0, 900.0),
            _ => Vec2::new(1344.0, 756.0),
        }
    }

    pub fn default_spawn(&self) -> Vec2 {
        match self {
            ZoneId::Shop => Vec2::new(672.0, 560.0),
            ZoneId::Town => Vec2::new(960.0, 620.0),
            ZoneId::Forest => Vec2::new(220.0, 420.0),
            ZoneId::Desert => Vec2::new(240.0, 620.0),
            _ => Vec2::new(672.0, 620.0),
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize, Default)]
pub enum PriceTier {
    Cheap,
    #[default]
    Fair,
    High,
}

impl PriceTier {
    pub fn mult(&self) -> f32 {
        match self {
            PriceTier::Cheap => 0.80,
            PriceTier::Fair => 1.00,
            PriceTier::High => 1.25,
        }
    }

    pub fn base_chance(&self) -> f32 {
        match self {
            PriceTier::Cheap => 0.60,
            PriceTier::Fair => 0.45,
            PriceTier::High => 0.30,
        }
    }

    pub fn label(&self) -> &'static str {
        match self {
            PriceTier::Cheap => "Rẻ (-20%)",
            PriceTier::Fair => "Vừa",
            PriceTier::High => "Đắt (+25%)",
        }
    }

    pub fn short_label(&self) -> &'static str {
        match self {
            PriceTier::Cheap => "Rẻ",
            PriceTier::Fair => "Vừa",
            PriceTier::High => "Đắt",
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct ShopSlot {
    pub item_id: String,
    pub tier: PriceTier,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PendingBuild {
    pub upgrade_id: String,
    pub remaining_secs: f32,
}

#[derive(Resource, Debug, Clone, Serialize, Deserialize)]
pub struct SaveData {
    pub hero_name: String,
    pub shop_name: String,
    pub dog_name: String,
    pub zone: ZoneId,
    pub day: i32,
    pub time_of_day: f32, // 0.0..1.0
    pub hp: f32,
    pub max_hp: f32,
    pub stamina: f32,
    pub max_stamina: f32,
    pub hunger: f32,
    pub thirst: f32,
    pub moli: i32,
    pub xp: i32,
    pub level: i32,
    pub reputation: i32,
    pub total_sales: i32,
    pub cooked_count: i32,
    pub parry_count: i32,
    pub weapon: String,
    pub ranged: String,
    pub armor_town: String,
    pub armor_dungeon: String,
    pub fleece_coat: bool,
    pub desert_boots: bool,
    pub hair: String,
    pub beard: String,
    pub inventory: HashMap<String, i32>,
    pub shop_slots: Vec<ShopSlot>,
    pub hot_item: String,
    pub upgrades: Vec<String>,
    pub pending_build: Option<PendingBuild>,
    pub unlocked_skills: Vec<String>,
    pub completed_quests: Vec<String>,
    pub harvest_today: HashMap<String, i32>,
    pub flags: HashMap<String, bool>,
    pub memories: Vec<String>,
}

impl Default for SaveData {
    fn default() -> Self {
        Self::new_game("Ông Lão", "Tiệm Gió Cát")
    }
}

impl SaveData {
    pub fn new_game(hero_name: &str, shop_name: &str) -> Self {
        let mut inventory = HashMap::new();
        inventory.insert("bread".to_string(), 1);
        inventory.insert("spring_water".to_string(), 1);

        let mut flags = HashMap::new();
        for key in [
            "dog_rescued",
            "forest_spring_purified",
            "gates_runes_decoded",
            "lv1_merchant_saved",
            "lv23_relic_saved",
            "lv4_brazier_lit",
            "lv57_steles_decoded",
            "kuisar_light_relics_done",
            "seal1_cleared",
            "seal2_cleared",
            "seal3_cleared",
            "beast_defeated",
            "kuisar_defeated",
            "has_secret_tablet",
            "secret_chest_opened",
            "has_pistol",
        ] {
            flags.insert(key.to_string(), false);
        }

        let hn = if hero_name.trim().is_empty() {
            "Ông Lão".to_string()
        } else {
            hero_name.trim().to_string()
        };
        let sn = if shop_name.trim().is_empty() {
            "Tiệm Gió Cát".to_string()
        } else {
            shop_name.trim().to_string()
        };

        Self {
            hero_name: hn,
            shop_name: sn,
            dog_name: String::new(),
            zone: ZoneId::Shop,
            day: 1,
            time_of_day: 0.28,
            hp: 100.0,
            max_hp: 100.0,
            stamina: 100.0,
            max_stamina: 100.0,
            hunger: 92.0,
            thirst: 92.0,
            moli: 15,
            xp: 0,
            level: 1,
            reputation: 0,
            total_sales: 0,
            cooked_count: 0,
            parry_count: 0,
            weapon: "old_sword".to_string(),
            ranged: String::new(),
            armor_town: "tattered_cloth".to_string(),
            armor_dungeon: "starter_leather".to_string(),
            fleece_coat: false,
            desert_boots: false,
            hair: "short_silver".to_string(),
            beard: "full_beard".to_string(),
            inventory,
            shop_slots: (0..SHOP_TABLE_SLOTS).map(|_| ShopSlot::default()).collect(),
            hot_item: "mint_tea".to_string(),
            upgrades: Vec::new(),
            pending_build: None,
            unlocked_skills: Vec::new(),
            completed_quests: Vec::new(),
            harvest_today: HashMap::new(),
            flags,
            memories: vec!["mem_intro".to_string()],
        }
    }

    pub fn flag(&self, key: &str) -> bool {
        *self.flags.get(key).unwrap_or(&false)
    }

    pub fn set_flag(&mut self, key: &str, val: bool) {
        self.flags.insert(key.to_string(), val);
    }

    pub fn season_index(&self) -> usize {
        ((self.day.max(1) - 1) as usize) % 4
    }

    pub fn time_phase(&self) -> &'static str {
        let t = self.time_of_day;
        if t < 0.22 || t >= 0.84 {
            "night"
        } else if t < 0.34 {
            "morning"
        } else if t < 0.72 {
            "day"
        } else {
            "dusk"
        }
    }

    pub fn phase_label(&self) -> &'static str {
        match self.time_phase() {
            "morning" => "Sáng",
            "day" => "Trưa",
            "dusk" => "Chiều",
            _ => "Đêm",
        }
    }

    pub fn is_night(&self) -> bool {
        self.time_phase() == "night"
    }

    pub fn item_qty(&self, id: &str) -> i32 {
        *self.inventory.get(id).unwrap_or(&0)
    }

    pub fn add_item(&mut self, id: &str, qty: i32) {
        if id.is_empty() || qty <= 0 {
            return;
        }
        let e = self.inventory.entry(id.to_string()).or_insert(0);
        *e += qty;
        if id == "flint_pistol" || id == "double_pistol" {
            self.set_flag("has_pistol", true);
            if self.ranged.is_empty() {
                self.ranged = id.to_string();
            }
        }
    }

    pub fn remove_item(&mut self, id: &str, qty: i32) -> bool {
        let cur = self.item_qty(id);
        if cur < qty {
            return false;
        }
        let left = cur - qty;
        if left <= 0 {
            self.inventory.remove(id);
        } else {
            self.inventory.insert(id.to_string(), left);
        }
        true
    }

    pub fn unlock_memory(&mut self, id: &str) {
        if !id.is_empty() && !self.memories.iter().any(|m| m == id) {
            self.memories.push(id.to_string());
        }
    }

    pub fn grant_xp(&mut self, amount: i32, db: &GameDatabase) -> Vec<String> {
        self.xp += amount;
        let mut unlocked_msgs = Vec::new();
        while self.xp >= self.level * 50 {
            self.xp -= self.level * 50;
            self.level += 1;
            self.hp = self.max_hp;
            unlocked_msgs.push(format!("Lên LV{}!", self.level));
            for sk in &db.skills {
                if self.level >= sk.unlock_level && !self.unlocked_skills.contains(&sk.id) {
                    self.unlocked_skills.push(sk.id.clone());
                    unlocked_msgs.push(format!("Mở kỹ năng: {}", sk.name));
                }
            }
        }
        unlocked_msgs
    }

    pub fn has_adjacent_combo(&self, idx: usize, db: &GameDatabase) -> bool {
        if idx >= self.shop_slots.len() {
            return false;
        }
        let iid = &self.shop_slots[idx].item_id;
        if iid.is_empty() {
            return false;
        }
        let Some(def) = db.items.get(iid) else {
            return false;
        };
        if def.combo_group.is_empty() {
            return false;
        }
        let col = idx % 6;
        let mut neighbors = Vec::new();
        if col > 0 {
            neighbors.push(idx - 1);
        }
        if col < 5 {
            neighbors.push(idx + 1);
        }
        if idx >= 6 {
            neighbors.push(idx - 6);
        }
        if idx + 6 < self.shop_slots.len() {
            neighbors.push(idx + 6);
        }
        for ni in neighbors {
            let nid = &self.shop_slots[ni].item_id;
            if let Some(ndef) = db.items.get(nid) {
                if ndef.combo_group == def.combo_group {
                    return true;
                }
            }
        }
        false
    }

    pub fn compute_slot_price(&self, idx: usize, db: &GameDatabase) -> i32 {
        if idx >= self.shop_slots.len() {
            return 0;
        }
        let slot = &self.shop_slots[idx];
        let Some(def) = db.items.get(&slot.item_id) else {
            return 0;
        };
        let mut price = def.price as f32 * slot.tier.mult();
        if slot.item_id == self.hot_item {
            price *= 1.25;
        }
        if self.has_adjacent_combo(idx, db) {
            price *= 1.10;
        }
        if self.upgrades.iter().any(|u| u == "shop_grand") {
            price *= 1.12;
        }
        price.round().max(1.0) as i32
    }

    pub fn compute_sell_chance(&self, idx: usize, db: &GameDatabase) -> f32 {
        if idx >= self.shop_slots.len() {
            return 0.0;
        }
        let slot = &self.shop_slots[idx];
        if slot.item_id.is_empty() {
            return 0.0;
        }
        let mut chance = slot.tier.base_chance();
        if slot.item_id == self.hot_item {
            chance += 0.12;
        }
        if self.has_adjacent_combo(idx, db) {
            chance += 0.06;
        }
        if self.upgrades.iter().any(|u| u == "shop_awning") {
            chance += 0.15;
        }
        chance += (self.reputation as f32 * 0.02).min(0.15);
        chance.clamp(0.10, 0.95)
    }

    pub fn defense(&self, db: &GameDatabase) -> i32 {
        let aid = if self.zone.is_combat() {
            &self.armor_dungeon
        } else {
            &self.armor_town
        };
        let mut d = db.items.get(aid).map(|i| i.def).unwrap_or(0);
        if self.fleece_coat {
            d += 2;
        }
        d
    }

    pub fn can_harvest(&self, node_id: &str) -> bool {
        *self.harvest_today.get(node_id).unwrap_or(&0) < MAX_HARVEST_PER_DAY
    }

    pub fn record_harvest(&mut self, node_id: &str) -> i32 {
        let e = self.harvest_today.entry(node_id.to_string()).or_insert(0);
        *e += 1;
        (MAX_HARVEST_PER_DAY - *e).max(0)
    }

    pub fn advance_day(&mut self, db: &GameDatabase, heal_ratio: f32) {
        self.day += 1;
        self.time_of_day = 0.26;
        self.harvest_today.clear();
        let si = self.season_index();
        if let Some(season) = db.seasons.get(si) {
            if !season.hot_pool.is_empty() {
                let pick = (self.day as usize) % season.hot_pool.len();
                self.hot_item = season.hot_pool[pick].clone();
            }
        }
        self.hp = (self.hp + self.max_hp * heal_ratio).min(self.max_hp);
        self.stamina = self.max_stamina;
        self.hunger = (self.hunger + 12.0).min(100.0);
        self.thirst = (self.thirst + 12.0).min(100.0);
        if self.upgrades.iter().any(|u| u == "town_well") {
            self.add_item("spring_water", 2);
        }
    }

    pub fn active_objective(&self) -> &'static str {
        if self.total_sales < 1 {
            "Đặt & bán 1 món trên bàn 12 ô"
        } else if !self.flag("dog_rescued") {
            "Cứu chú chó giữa bão đêm ở Rừng Suối"
        } else if !self.flag("forest_spring_purified") {
            "Thanh tẩy mạch nước ngầm Rừng Suối"
        } else if !self.flag("seal1_cleared") {
            "Phá ấn Tầng I — Cua Đá Đất Nung"
        } else if !self.flag("seal2_cleared") {
            "Phá ấn Tầng IV — Vệ Binh Sắt"
        } else if !self.flag("seal3_cleared") {
            "Phá ấn Tầng VIII — Song Đao"
        } else if !self.flag("kuisar_defeated") {
            "Kích 3 di vật ánh sáng & cứu Kuisar"
        } else {
            "Khôi phục Hormaruin & buôn bán"
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Default)]
pub enum ActiveModal {
    #[default]
    None,
    ShopTable12,
    Dialogue,
    Bag,
    Quests,
    Blacksmith,
    Builder,
    Barber,
    Merchant,
    Cooking,
    WorldMap,
    DogNaming,
    Memories,
    Settings,
    RenameShop,
}

#[derive(Resource, Default)]
pub struct UiState {
    pub modal: ActiveModal,
    pub selected_slot: usize,
    pub dialogue_npc_id: String,
    pub dialogue_title: String,
    pub dialogue_text: String,
    pub dialogue_sprite: String,
    pub dialogue_role: String,
    pub toast_text: String,
    pub toast_timer: f32,
    pub new_hero_name: String,
    pub new_shop_name: String,
    pub new_dog_name: String,
    pub input_focus: usize, // 0 hero, 1 shop
    pub modal_dirty: bool,
    pub mute_audio: bool,
    pub haggle_slot: Option<usize>,
    pub haggle_offer_price: i32,
    pub haggle_timer: f32,
    pub haggle_item_name: String,
}

impl UiState {
    pub fn toast(&mut self, msg: impl Into<String>) {
        self.toast_text = msg.into();
        self.toast_timer = 2.8;
    }

    pub fn close_modal(&mut self) {
        self.modal = ActiveModal::None;
        self.modal_dirty = true;
    }
}

#[derive(Resource, Default)]
pub struct InputState {
    pub move_vec: Vec2,
    pub attack_pressed: bool,
    pub parry_pressed: bool,
    pub gun_pressed: bool,
    pub dodge_pressed: bool,
    pub interact_pressed: bool,
    pub skill_pressed: Option<usize>,
    // Independent Android touch tracking by touch.id
    pub analog_touch_id: Option<u64>,
    pub analog_origin: Vec2,
    pub analog_current: Vec2,
    pub active_touches: HashMap<u64, Vec2>,
    pub pinch_prev_dist: Option<f32>,
    pub map_pan_delta: Vec2,
    pub map_zoom_delta: f32,
    pub screen_tap: bool,
    pub screen_tap_pos: Vec2,
}

impl InputState {
    pub fn clear_edge_flags(&mut self) {
        self.attack_pressed = false;
        self.parry_pressed = false;
        self.gun_pressed = false;
        self.dodge_pressed = false;
        self.interact_pressed = false;
        self.skill_pressed = None;
        self.screen_tap = false;
        self.map_pan_delta = Vec2::ZERO;
        self.map_zoom_delta = 0.0;
    }
}

#[derive(Resource)]
pub struct PlayerRuntime {
    pub pos: Vec2,
    pub facing_right: bool,
    pub anim_timer: f32,
    pub attack_cd: f32,
    pub combo_step: usize,
    pub combo_reset_timer: f32,
    pub parry_window: f32,
    pub parry_cd: f32,
    pub gun_cd: f32,
    pub dodge_cd: f32,
    pub iframe_timer: f32,
    pub hurt_timer: f32,
    pub shield_timer: f32,
    pub power_buff: f32,
    pub speed_buff: f32,
    pub cdr_buff: f32,
    pub blast_buff: f32,
    pub skill_cds: [f32; 5],
    pub cold_tick_timer: f32,
    pub survival_tick_timer: f32,
    pub pending_interact_label: String,
    pub slash_visual_timer: f32,
    pub dog_pos: Vec2,
    pub dog_anim: f32,
}

impl Default for PlayerRuntime {
    fn default() -> Self {
        Self {
            pos: Vec2::new(672.0, 560.0),
            facing_right: true,
            anim_timer: 0.0,
            attack_cd: 0.0,
            combo_step: 0,
            combo_reset_timer: 0.0,
            parry_window: 0.0,
            parry_cd: 0.0,
            gun_cd: 0.0,
            dodge_cd: 0.0,
            iframe_timer: 0.0,
            hurt_timer: 0.0,
            shield_timer: 0.0,
            power_buff: 0.0,
            speed_buff: 0.0,
            cdr_buff: 0.0,
            blast_buff: 0.0,
            skill_cds: [0.0; 5],
            cold_tick_timer: 0.0,
            survival_tick_timer: 0.0,
            pending_interact_label: String::new(),
            slash_visual_timer: 0.0,
            dog_pos: Vec2::new(620.0, 560.0),
            dog_anim: 0.0,
        }
    }
}

#[derive(Resource, Default)]
pub struct StageMechanics {
    pub dog_wave: i32,
    pub spring_spots_cleared: HashSet<usize>,
    pub gate_rune_order: Vec<usize>, // expects [2, 1, 0] (Dong -> Giua -> Tay)
    pub lv1_traps_broken: i32,
    pub lv23_relics_collected: i32,
    pub lv23_timer: f32,
    pub lv4_brazier_fuel: f32,
    pub lv57_steles_activated: HashSet<usize>,
    pub kuisar_light_relics: HashSet<usize>,
}

#[derive(Resource, Default)]
pub struct CinematicState {
    pub hitstop_timer: f32,
    pub shake_mag: f32,
    pub shake_timer: f32,
    pub flash_color: Color,
    pub flash_alpha: f32,
    pub boss_intro_timer: f32,
    pub boss_intro_name: String,
    pub boss_intro_sub: String,
    pub transition_fade: f32, // 0..1 black alpha
    pub transition_dir: f32,  // >0 fading to black, <0 fading in
    pub pending_zone: Option<(ZoneId, Vec2)>,
    pub pending_revive: bool,
    pub camera_zoom_offset: f32,
    pub ending_timer: f32,
    pub ending_step: usize,
}

#[derive(Event)]
pub struct ZoneChangeEvent {
    pub zone: ZoneId,
    pub spawn: Option<Vec2>,
    pub is_revive: bool,
}

#[derive(Event)]
pub struct SfxEvent(pub &'static str);

#[derive(Event)]
pub struct NarrationDuckEvent(pub bool);

#[derive(Event)]
pub struct BossIntroEvent {
    pub name: String,
    pub subtitle: String,
}

#[derive(Event)]
pub struct RefreshShopTableEvent;

#[derive(Event)]
pub struct SaveNowEvent;
