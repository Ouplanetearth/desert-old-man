use bevy::prelude::*;
use serde::{Deserialize, Serialize};
use std::collections::HashMap;

#[derive(Debug, Clone, Deserialize, Serialize)]
pub struct ItemDef {
    pub id: String,
    pub name: String,
    pub category: String,
    pub rarity: String,
    pub price: i32,
    pub icon: String,
    #[serde(default)]
    pub dmg: i32,
    #[serde(default)]
    pub cd: f32,
    #[serde(default)]
    pub range: f32,
    #[serde(default)]
    pub def: i32,
    #[serde(default)]
    pub hp: i32,
    #[serde(default)]
    pub hunger: i32,
    #[serde(default)]
    pub thirst: i32,
    #[serde(default)]
    pub cold_resist: bool,
    #[serde(default)]
    pub story: bool,
    #[serde(default)]
    pub combo_group: String,
    #[serde(default)]
    pub desc: String,
    #[serde(default)]
    pub lore: String,
}

#[derive(Debug, Deserialize)]
pub struct ItemsFile {
    pub items: Vec<ItemDef>,
}

#[derive(Debug, Clone, Deserialize, Serialize)]
pub struct NpcDef {
    pub id: String,
    pub name: String,
    pub title: String,
    pub group: String,
    pub sprite: String,
    #[serde(default)]
    pub sprite_alt: String,
    pub x: f32,
    pub y: f32,
    pub role: String,
    pub lines: Vec<String>,
    #[serde(default)]
    pub lines_frost: Vec<String>,
    #[serde(default)]
    pub lines_after_kuisar: Vec<String>,
}

#[derive(Debug, Deserialize)]
pub struct NpcsFile {
    pub npcs: Vec<NpcDef>,
}

#[derive(Debug, Clone, Deserialize, Serialize)]
pub struct BossDef {
    pub id: String,
    pub name: String,
    pub subtitle: String,
    pub zone: String,
    pub sprite_prefix: String,
    pub max_hp: f32,
    pub dmg: f32,
    pub speed: f32,
    pub telegraph_sec: f32,
    pub skill_1: String,
    pub skill_2: String,
    pub phase2_ratio: f32,
    pub drop_item: String,
    pub drop_moli: i32,
    pub drop_xp: i32,
    pub unlock_skill: String,
    pub flag: String,
}

#[derive(Debug, Deserialize)]
pub struct BossesFile {
    pub bosses: Vec<BossDef>,
}

#[derive(Debug, Clone, Deserialize, Serialize)]
pub struct SkillDef {
    pub id: String,
    pub name: String,
    pub unlock_level: i32,
    pub cd: f32,
    pub dmg: f32,
    pub radius: f32,
    pub sprite_prefix: String,
    pub desc: String,
}

#[derive(Debug, Deserialize)]
pub struct SkillsFile {
    pub skills: Vec<SkillDef>,
}

#[derive(Debug, Clone, Deserialize, Serialize)]
pub struct QuestDef {
    pub id: String,
    pub tier: String,
    pub stage: String,
    pub title: String,
    pub desc: String,
    pub objective_type: String,
    #[serde(default)]
    pub flag: String,
    #[serde(default)]
    pub target: i32,
    pub moli: i32,
    pub xp: i32,
    #[serde(default)]
    pub reward_item: String,
    #[serde(default)]
    pub reward_skill: String,
    #[serde(default)]
    pub memory_id: String,
}

#[derive(Debug, Deserialize)]
pub struct QuestsFile {
    pub quests: Vec<QuestDef>,
}

#[derive(Debug, Clone, Deserialize, Serialize)]
pub struct SeasonDef {
    pub id: String,
    pub name: String,
    pub ambient_r: f32,
    pub ambient_g: f32,
    pub ambient_b: f32,
    pub ambient_brightness: f32,
    pub particle: String,
    pub hot_pool: Vec<String>,
}

#[derive(Debug, Deserialize)]
pub struct SeasonsFile {
    pub seasons: Vec<SeasonDef>,
}

#[derive(Debug, Clone, Deserialize, Serialize)]
pub struct IntroSceneDef {
    pub id: String,
    pub bg: String,
    pub audio: String,
    pub sfx: String,
    pub duration: f32,
    pub zoom_start: f32,
    pub zoom_end: f32,
    pub pan_x: f32,
    pub pan_y: f32,
    pub tint: [f32; 3],
    #[serde(default)]
    pub flash_purple: bool,
    #[serde(default)]
    pub show_kuisar_shadow: bool,
    #[serde(default)]
    pub show_table_overlay: bool,
    #[serde(default)]
    pub show_logo: bool,
    pub particle: String,
    pub subtitle: String,
}

#[derive(Debug, Deserialize)]
pub struct IntroCutsceneFile {
    pub scenes: Vec<IntroSceneDef>,
}

#[derive(Debug, Clone, Deserialize, Serialize)]
pub struct WorldMapNodeDef {
    pub zone_id: String,
    pub name: String,
    pub map_x: f32,
    pub map_y: f32,
    #[serde(default)]
    pub unlock_flag: String,
    pub danger: String,
    pub fog_radius: f32,
}

#[derive(Debug, Deserialize)]
pub struct WorldMapFile {
    pub nodes: Vec<WorldMapNodeDef>,
}

#[derive(Resource, Clone)]
pub struct GameDatabase {
    pub items: HashMap<String, ItemDef>,
    pub item_order: Vec<String>,
    pub npcs: Vec<NpcDef>,
    pub bosses: HashMap<String, BossDef>,
    pub skills: Vec<SkillDef>,
    pub quests: Vec<QuestDef>,
    pub seasons: Vec<SeasonDef>,
    pub intro_scenes: Vec<IntroSceneDef>,
    pub world_nodes: Vec<WorldMapNodeDef>,
}

impl GameDatabase {
    pub fn load_embedded() -> Self {
        let items_file: ItemsFile =
            serde_json::from_str(include_str!("../assets/data/items.json"))
                .expect("items.json must be valid");
        let npcs_file: NpcsFile =
            serde_json::from_str(include_str!("../assets/data/npcs.json"))
                .expect("npcs.json must be valid");
        let bosses_file: BossesFile =
            serde_json::from_str(include_str!("../assets/data/bosses.json"))
                .expect("bosses.json must be valid");
        let skills_file: SkillsFile =
            serde_json::from_str(include_str!("../assets/data/skills.json"))
                .expect("skills.json must be valid");
        let quests_file: QuestsFile =
            serde_json::from_str(include_str!("../assets/data/quests.json"))
                .expect("quests.json must be valid");
        let seasons_file: SeasonsFile =
            serde_json::from_str(include_str!("../assets/data/seasons.json"))
                .expect("seasons.json must be valid");
        let intro_file: IntroCutsceneFile =
            serde_json::from_str(include_str!("../assets/data/intro_cutscene.json"))
                .expect("intro_cutscene.json must be valid");
        let world_file: WorldMapFile =
            serde_json::from_str(include_str!("../assets/data/world_map.json"))
                .expect("world_map.json must be valid");

        let mut items = HashMap::new();
        let mut item_order = Vec::new();
        for it in items_file.items {
            item_order.push(it.id.clone());
            items.insert(it.id.clone(), it);
        }

        let mut bosses = HashMap::new();
        for b in bosses_file.bosses {
            bosses.insert(b.id.clone(), b);
        }

        Self {
            items,
            item_order,
            npcs: npcs_file.npcs,
            bosses,
            skills: skills_file.skills,
            quests: quests_file.quests,
            seasons: seasons_file.seasons,
            intro_scenes: intro_file.scenes,
            world_nodes: world_file.nodes,
        }
    }

    pub fn boss_for_zone(&self, zone_id: &str) -> Option<&BossDef> {
        self.bosses.values().find(|b| b.zone == zone_id)
    }

    pub fn skill_by_id(&self, id: &str) -> Option<&SkillDef> {
        self.skills.iter().find(|s| s.id == id)
    }
}

#[derive(Debug, Clone)]
pub struct MemoryEntry {
    pub id: &'static str,
    pub title: &'static str,
    pub subtitle: &'static str,
    pub text: &'static str,
}

pub const MEMORIES: &[MemoryEntry] = &[
    MemoryEntry {
        id: "mem_intro",
        title: "Sáng Đẩy Cửa Tiệm",
        subtitle: "Mở đầu · Hormaruin",
        text: "Gió cát tạm lắng. Trên chiếc bàn gỗ mười hai ô chỉ còn lớp bụi, mười lăm đồng Moli lẻ và thanh kiếm mẻ.",
    },
    MemoryEntry {
        id: "mem_dog",
        title: "Tiếng Sủa Dưới Bão Cát Đêm",
        subtitle: "Hồi I · Bạn đồng hành",
        text: "Nó run bần bật dưới gốc cây gai sát hồ suối, miệng vẫn ngậm góc khăn cũ. Đưa về tiệm sưởi lửa, từ đó hai bóng đi chung.",
    },
    MemoryEntry {
        id: "mem_seal1",
        title: "Mảnh Ký Ức: Mái Đá",
        subtitle: "Hồi II · Tầng I",
        text: "Dorian từng đứng dưới cơn mưa đầu tiên sau bảy năm và chỉ nói một câu: 'Còn mái nhà là còn chỗ về.'",
    },
    MemoryEntry {
        id: "mem_seal2",
        title: "Mảnh Ký Ức: Lò Rèn",
        subtitle: "Hồi II · Tầng IV",
        text: "Đêm phong ấn nứt, Bram giơ chiếc khiên nóng đỏ chắn trước cổng để Kuisar kịp lùi vào sâu.",
    },
    MemoryEntry {
        id: "mem_seal3",
        title: "Mảnh Ký Ức: Nỗi Sợ Cũ",
        subtitle: "Hồi II · Tầng VIII",
        text: "Kuisar không thù ai. Ông ta chỉ sợ một ngày ốc đảo cạn sạch và bốn người bạn tan rã.",
    },
    MemoryEntry {
        id: "mem_ending",
        title: "Kuisar Thanh Khiết",
        subtitle: "Hồi III · True Ending",
        text: "Ba di vật ánh sáng xé tan lớp tro tím. Ông bạn cũ khẽ thở phào, mỉm cười tan vào rạng sáng đầu tiên của Hormaruin.",
    },
];

pub struct RecipeDef {
    pub id: &'static str,
    pub output: &'static str,
    pub qty: i32,
    pub ingredients: &'static [(&'static str, i32)],
    pub label: &'static str,
}

pub const RECIPES: &[RecipeDef] = &[
    RecipeDef {
        id: "r_skewer",
        output: "cooked_skewer",
        qty: 1,
        ingredients: &[("raw_meat", 1), ("firewood", 1), ("desert_chili", 1)],
        label: "Thịt Nướng Ớt Cát (1 Thịt + 1 Củi + 1 Ớt)",
    },
    RecipeDef {
        id: "r_stew",
        output: "oasis_stew",
        qty: 1,
        ingredients: &[
            ("raw_meat", 2),
            ("spring_water", 1),
            ("firewood", 1),
            ("desert_chili", 1),
        ],
        label: "Súp Ốc Đảo (2 Thịt + 1 Nước + 1 Củi + 1 Ớt)",
    },
    RecipeDef {
        id: "r_tea",
        output: "mint_tea",
        qty: 2,
        ingredients: &[("spring_water", 1), ("firewood", 1)],
        label: "Trà Bạc Hà x2 (1 Nước + 1 Củi)",
    },
];

pub struct BuilderUpgradeDef {
    pub id: &'static str,
    pub name: &'static str,
    pub cost: i32,
    pub build_minutes: i32,
    pub desc: &'static str,
}

pub const BUILDER_UPGRADES: &[BuilderUpgradeDef] = &[
    BuilderUpgradeDef {
        id: "shop_lanterns",
        name: "Đèn dầu phố cũ",
        cost: 65,
        build_minutes: 5,
        desc: "Thắp sáng Hormaruin, +1 uy tín mỗi ngày.",
    },
    BuilderUpgradeDef {
        id: "shop_awning",
        name: "Mái che trước tiệm",
        cost: 95,
        build_minutes: 10,
        desc: "Tăng +15% tỷ lệ khách mua hàng.",
    },
    BuilderUpgradeDef {
        id: "town_well",
        name: "Khơi thông giếng đá",
        cost: 140,
        build_minutes: 18,
        desc: "Mỗi sáng tự nhận 2 bình Nước Suối Đá.",
    },
    BuilderUpgradeDef {
        id: "shop_grand",
        name: "Mặt bàn gỗ quý 12 ô",
        cost: 210,
        build_minutes: 30,
        desc: "Tăng +12% giá bán toàn bộ 12 ô.",
    },
];

pub const HAIR_STYLES: &[(&str, &str, i32)] = &[
    ("short_silver", "Bạc ngắn gọn", 0),
    ("swept_silver", "Bạc vuốt ngược", 25),
    ("sand_braid", "Buộc dây cát", 40),
    ("desert_hood", "Khăn cát trán", 48),
];

pub const BEARD_STYLES: &[(&str, &str, i32)] = &[
    ("full_beard", "Râu quai nón", 0),
    ("curl_mustache", "Ria mép uốn", 20),
    ("pointed_beard", "Râu kiếm khách", 32),
    ("clean_chin", "Cạo gọn", 28),
];

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn load_embedded_parses_all_json() {
        let db = GameDatabase::load_embedded();
        assert!(!db.items.is_empty(), "items.json empty");
        assert!(!db.npcs.is_empty(), "npcs.json empty");
        assert!(!db.bosses.is_empty(), "bosses.json empty");
        assert!(!db.skills.is_empty(), "skills.json empty");
        assert!(!db.quests.is_empty(), "quests.json empty");
        assert!(!db.seasons.is_empty(), "seasons.json empty");
        assert!(!db.intro_scenes.is_empty(), "intro_cutscene.json empty");
        assert!(!db.world_nodes.is_empty(), "world_map.json empty");
    }
}
