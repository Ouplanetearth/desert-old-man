use bevy::prelude::*;
use rand::Rng;

use crate::data::GameDatabase;
use crate::state::{
    AppMode, PriceTier, RefreshShopTableEvent, SaveData, SaveNowEvent, SfxEvent, UiState,
    ZoneId, SHOP_TABLE_SLOTS,
};

#[derive(Resource)]
pub struct ShopSimState {
    pub customer_timer: f32,
}

impl Default for ShopSimState {
    fn default() -> Self {
        Self {
            customer_timer: 9.0,
        }
    }
}

pub struct ShopPlugin;

impl Plugin for ShopPlugin {
    fn build(&self, app: &mut App) {
        app.insert_resource(ShopSimState::default())
            .add_systems(
                Update,
                (tick_shop_customers, tick_haggle_timer, tick_pending_build)
                    .run_if(in_state(AppMode::Playing)),
            );
    }
}

pub fn place_item_on_slot(
    save: &mut SaveData,
    db: &GameDatabase,
    idx: usize,
    item_id: &str,
    tier: PriceTier,
) -> Result<(), &'static str> {
    if idx >= SHOP_TABLE_SLOTS {
        return Err("Ô không hợp lệ.");
    }
    let Some(def) = db.items.get(item_id) else {
        return Err("Không tìm thấy vật phẩm.");
    };
    if def.story {
        return Err("Đồ cốt truyện không bày bán.");
    }
    let old = save.shop_slots[idx].item_id.clone();
    if !old.is_empty() {
        save.add_item(&old, 1);
    }
    if !save.remove_item(item_id, 1) {
        if !old.is_empty() {
            save.remove_item(&old, 1);
        }
        return Err("Hết hàng trong túi.");
    }
    save.shop_slots[idx].item_id = item_id.to_string();
    save.shop_slots[idx].tier = tier;
    Ok(())
}

pub fn clear_slot(save: &mut SaveData, idx: usize) -> bool {
    if idx >= SHOP_TABLE_SLOTS {
        return false;
    }
    let old = std::mem::take(&mut save.shop_slots[idx].item_id);
    if old.is_empty() {
        return false;
    }
    save.add_item(&old, 1);
    true
}

pub fn finalize_sale(
    save: &mut SaveData,
    db: &GameDatabase,
    idx: usize,
    haggled: bool,
) -> i32 {
    if idx >= SHOP_TABLE_SLOTS || save.shop_slots[idx].item_id.is_empty() {
        return 0;
    }
    let mut price = save.compute_slot_price(idx, db);
    if haggled {
        price = ((price as f32) * 0.85).round().max(1.0) as i32;
    }
    save.moli += price;
    save.total_sales += 1;
    save.reputation += 1;
    save.shop_slots[idx].item_id.clear();
    save.shop_slots[idx].tier = PriceTier::Fair;
    price
}

fn tick_shop_customers(
    time: Res<Time>,
    mut st: ResMut<ShopSimState>,
    mut save: ResMut<SaveData>,
    db: Res<GameDatabase>,
    mut ui: ResMut<UiState>,
    mut refresh: EventWriter<RefreshShopTableEvent>,
    mut save_ev: EventWriter<SaveNowEvent>,
    mut sfx: EventWriter<SfxEvent>,
) {
    // Allow sales while inside Shop (or slower passive when away)
    if ui.haggle_slot.is_some() {
        return;
    }
    let rate = if save.zone == ZoneId::Shop { 1.0 } else { 0.35 };
    st.customer_timer -= time.delta_secs() * rate;
    if st.customer_timer > 0.0 {
        return;
    }
    st.customer_timer = 11.0;

    let stocked: Vec<usize> = save
        .shop_slots
        .iter()
        .enumerate()
        .filter(|(_, s)| !s.item_id.is_empty())
        .map(|(i, _)| i)
        .collect();
    if stocked.is_empty() {
        return;
    }

    let mut rng = rand::thread_rng();
    let idx = stocked[rng.gen_range(0..stocked.len())];
    let chance = save.compute_sell_chance(idx, &db);
    let roll: f32 = rng.gen();
    let item_name = db
        .items
        .get(&save.shop_slots[idx].item_id)
        .map(|i| i.name.clone())
        .unwrap_or_default();

    if roll < chance {
        // 30% chance customer tries to haggle -15% with 3s countdown!
        if save.zone == ZoneId::Shop && rng.gen_bool(0.32) {
            let full_price = save.compute_slot_price(idx, &db);
            ui.haggle_slot = Some(idx);
            ui.haggle_offer_price = ((full_price as f32) * 0.85).round().max(1.0) as i32;
            ui.haggle_timer = 3.0;
            ui.haggle_item_name = item_name;
            sfx.send(SfxEvent("ui_click"));
        } else {
            let earned = finalize_sale(&mut save, &db, idx, false);
            ui.toast(format!("Bán xong {item_name}! +{earned} Moli"));
            refresh.send(RefreshShopTableEvent);
            save_ev.send(SaveNowEvent);
            sfx.send(SfxEvent("coin"));
        }
    }
}

fn tick_haggle_timer(time: Res<Time>, mut ui: ResMut<UiState>) {
    if ui.haggle_slot.is_some() {
        ui.haggle_timer -= time.delta_secs();
        if ui.haggle_timer <= 0.0 {
            ui.haggle_slot = None;
            ui.toast("Khách bỏ đi vì đợi quá 3 giây.");
        }
    }
}

fn tick_pending_build(
    time: Res<Time>,
    mut save: ResMut<SaveData>,
    mut ui: ResMut<UiState>,
    mut sfx: EventWriter<SfxEvent>,
    mut save_ev: EventWriter<SaveNowEvent>,
) {
    let finished = if let Some(pb) = &mut save.pending_build {
        pb.remaining_secs -= time.delta_secs();
        if pb.remaining_secs <= 0.0 {
            Some(pb.upgrade_id.clone())
        } else {
            None
        }
    } else {
        None
    };

    if let Some(uid) = finished {
        save.pending_build = None;
        if !save.upgrades.contains(&uid) {
            save.upgrades.push(uid.clone());
        }
        let name = crate::data::BUILDER_UPGRADES
            .iter()
            .find(|u| u.id == uid)
            .map(|u| u.name)
            .unwrap_or("Công trình");
        ui.toast(format!("Dorian hoàn tất: {name}!"));
        sfx.send(SfxEvent("quest_chime"));
        save_ev.send(SaveNowEvent);
    }
}
