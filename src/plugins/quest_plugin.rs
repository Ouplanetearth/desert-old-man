use bevy::prelude::*;

use crate::data::{GameDatabase, QuestDef};
use crate::state::SaveData;

pub struct QuestPlugin;

impl Plugin for QuestPlugin {
    fn build(&self, _app: &mut App) {}
}

pub fn is_quest_complete(q: &QuestDef, save: &SaveData) -> bool {
    match q.objective_type.as_str() {
        "flag" => save.flag(&q.flag),
        "sales" => save.total_sales >= q.target,
        "cooked" => save.cooked_count >= q.target,
        "parry" => save.parry_count >= q.target,
        "upgrades" => save.upgrades.len() as i32 >= q.target,
        "bram_coat" => save.item_qty("desert_hide") >= 2 || save.fleece_coat,
        _ => false,
    }
}

pub fn claim_quest(qid: &str, save: &mut SaveData, db: &GameDatabase) -> Result<String, &'static str> {
    if save.completed_quests.iter().any(|id| id == qid) {
        return Err("Đã nhận thưởng rồi.");
    }
    let Some(q) = db.quests.iter().find(|q| q.id == qid) else {
        return Err("Không tìm thấy nhiệm vụ.");
    };
    if !is_quest_complete(q, save) {
        return Err("Chưa xong điều kiện.");
    }
    save.completed_quests.push(q.id.clone());
    save.moli += q.moli;
    if !q.reward_item.is_empty() {
        save.add_item(&q.reward_item, 1);
    }
    if !q.reward_skill.is_empty() && !save.unlocked_skills.contains(&q.reward_skill) {
        save.unlocked_skills.push(q.reward_skill.clone());
    }
    if !q.memory_id.is_empty() {
        save.unlock_memory(&q.memory_id);
    }
    let lv_msgs = save.grant_xp(q.xp, db);
    Ok(format!("Xong '{}'! +{} Moli {}", q.title, q.moli, lv_msgs.join(" ")))
}
