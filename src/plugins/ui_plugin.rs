use bevy::input::keyboard::KeyboardInput;
use bevy::input::ButtonState;
use bevy::prelude::*;
use bevy::ui::widget::NodeImageMode;

use crate::data::{
    BuilderUpgradeDef, GameDatabase, BEARD_STYLES, BUILDER_UPGRADES, HAIR_STYLES, MEMORIES, RECIPES,
};
use crate::plugins::assets_plugin::GameAssets;
use crate::plugins::quest_plugin::{claim_quest, is_quest_complete};
use crate::plugins::save_plugin::SaveAvailability;
use crate::plugins::shop_plugin::{clear_slot, finalize_sale, place_item_on_slot};
use crate::plugins::world_plugin::EnemyEntity;
use crate::state::{
    ActiveModal, AppMode, InputState, PendingBuild, PlayerRuntime, PriceTier,
    RefreshShopTableEvent, SaveData, SaveNowEvent, SfxEvent, UiState, SHOP_TABLE_SLOTS,
};

#[derive(Component)]
struct MenuRoot;

#[derive(Component)]
struct NewGameRoot;

#[derive(Component)]
struct HudRoot;

#[derive(Component)]
struct ModalRoot;

#[derive(Component)]
struct HudHpFill;
#[derive(Component)]
struct HudStamFill;
#[derive(Component)]
struct HudHungerFill;
#[derive(Component)]
struct HudThirstFill;
#[derive(Component)]
struct HudStatsText;
#[derive(Component)]
struct HudObjText;
#[derive(Component)]
struct HudToastBox;
#[derive(Component)]
struct HudToastText;
#[derive(Component)]
struct HudInteractLabel;
#[derive(Component)]
struct HudAnalogKnob;
#[derive(Component)]
struct HudBossBox;
#[derive(Component)]
struct HudBossName;
#[derive(Component)]
struct HudBossFill;
#[derive(Component)]
struct HudHaggleBox;
#[derive(Component)]
struct HudHaggleText;
#[derive(Component)]
struct NewHeroText;
#[derive(Component)]
struct NewShopText;
#[derive(Component)]
struct ModalNamePreview;

#[derive(Component, Clone)]
enum UiAction {
    StartNewGamePrompt,
    ContinueGame,
    ReplayIntro,
    OpenMemories,
    OpenSettings,
    ConfirmNewGame,
    CancelToMenu,
    FocusNewField(usize),
    SetHeroPreset(&'static str),
    SetShopPreset(&'static str),
    SetDogPreset(&'static str),
    ConfirmDogName,
    OpenModal(ActiveModal),
    CloseModal,
    TouchAttack,
    TouchParry,
    TouchGun,
    TouchDodge,
    TouchInteract,
    TouchSkill(usize),
    HaggleAccept,
    HaggleReject,
    SelectShopSlot(usize),
    CycleSlotTier(usize),
    RemoveShopSlot(usize),
    PlaceItemOnSelected(String),
    UseOrEquipItem(String),
    ClaimQuest(String),
    BuyItem(String, i32),
    SellItem(String, i32),
    HireUpgrade(&'static str),
    FinishBuildFast,
    SetHair(&'static str, i32),
    SetBeard(&'static str, i32),
    CookRecipe(&'static str),
    ToggleMute,
    OpenRenameShop,
    ConfirmRenameShop(&'static str),
    DialogueOpenRole(String),
}

pub struct UiPlugin;

impl Plugin for UiPlugin {
    fn build(&self, app: &mut App) {
        app.add_systems(OnEnter(AppMode::MainMenu), spawn_main_menu)
            .add_systems(OnExit(AppMode::MainMenu), despawn_by::<MenuRoot>)
            .add_systems(OnEnter(AppMode::NewGamePrompt), spawn_new_game_prompt)
            .add_systems(OnExit(AppMode::NewGamePrompt), despawn_by::<NewGameRoot>)
            .add_systems(OnEnter(AppMode::Playing), spawn_hud)
            .add_systems(OnExit(AppMode::Playing), cleanup_playing_ui)
            .add_systems(
                Update,
                (
                    handle_ui_buttons,
                    handle_text_keys,
                    update_hud_readouts,
                    sync_modal_ui,
                ),
            );
    }
}

fn despawn_by<T: Component>(mut commands: Commands, q: Query<Entity, With<T>>) {
    for e in &q {
        commands.entity(e).despawn_recursive();
    }
}

fn cleanup_playing_ui(
    mut commands: Commands,
    hud: Query<Entity, With<HudRoot>>,
    modal: Query<Entity, With<ModalRoot>>,
) {
    for e in &hud {
        commands.entity(e).despawn_recursive();
    }
    for e in &modal {
        commands.entity(e).despawn_recursive();
    }
}

fn nine_slice(tex: Handle<Image>, border: f32) -> ImageNode {
    ImageNode::new(tex).with_mode(NodeImageMode::Sliced(TextureSlicer {
        border: BorderRect::square(border),
        ..default()
    }))
}

fn spawn_styled_btn(
    parent: &mut ChildBuilder,
    assets: &GameAssets,
    action: UiAction,
    label: impl Into<String>,
    tex_key: &str,
    text_color: Color,
    font_size: f32,
    pad_x: f32,
    pad_y: f32,
) {
    parent
        .spawn((
            action,
            Button,
            nine_slice(assets.ui_tex(tex_key), 10.0),
            Node {
                padding: UiRect::axes(Val::Px(pad_x), Val::Px(pad_y)),
                justify_content: JustifyContent::Center,
                align_items: AlignItems::Center,
                ..default()
            },
        ))
        .with_children(|b| {
            b.spawn((
                Text::new(label.into()),
                TextFont {
                    font: assets.font_bold.clone(),
                    font_size,
                    ..default()
                },
                TextColor(text_color),
            ));
        });
}

fn spawn_main_menu(
    mut commands: Commands,
    assets: Res<GameAssets>,
    avail: Res<SaveAvailability>,
) {
    commands
        .spawn((
            MenuRoot,
            Node {
                position_type: PositionType::Absolute,
                width: Val::Percent(100.0),
                height: Val::Percent(100.0),
                justify_content: JustifyContent::Center,
                align_items: AlignItems::Center,
                flex_direction: FlexDirection::Column,
                row_gap: Val::Px(14.0),
                ..default()
            },
            GlobalZIndex(40),
        ))
        .with_children(|root| {
            root.spawn((
                ImageNode::new(assets.map_tex("maps/bg_menu_shop.png")),
                Node {
                    position_type: PositionType::Absolute,
                    width: Val::Percent(100.0),
                    height: Val::Percent(100.0),
                    ..default()
                },
                PickingBehavior::IGNORE,
            ));
            root.spawn((
                ImageNode::new(assets.ui_tex("vignette_radial")),
                Node {
                    position_type: PositionType::Absolute,
                    width: Val::Percent(100.0),
                    height: Val::Percent(100.0),
                    ..default()
                },
                PickingBehavior::IGNORE,
            ));
            root.spawn((
                ImageNode::new(assets.ui_tex("logo_dom")),
                Node {
                    width: Val::Px(220.0),
                    height: Val::Px(220.0),
                    ..default()
                },
            ));
            root.spawn((
                Text::new("DESERT OLD MAN · v0.5-beta-rust (Bevy 0.15 Vulkan HD-2D)"),
                TextFont {
                    font: assets.font_bold.clone(),
                    font_size: 13.0,
                    ..default()
                },
                TextColor(Color::srgb(0.96, 0.85, 0.58)),
            ));

            root.spawn((
                nine_slice(assets.ui_tex("panel_wood_brass"), 14.0),
                Node {
                    padding: UiRect::axes(Val::Px(24.0), Val::Px(18.0)),
                    column_gap: Val::Px(12.0),
                    row_gap: Val::Px(10.0),
                    flex_wrap: FlexWrap::Wrap,
                    justify_content: JustifyContent::Center,
                    ..default()
                },
            ))
            .with_children(|row| {
                spawn_styled_btn(
                    row,
                    &assets,
                    UiAction::StartNewGamePrompt,
                    "CHƠI MỚI",
                    "btn_brass_normal",
                    Color::srgb(0.16, 0.08, 0.03),
                    17.0,
                    22.0,
                    12.0,
                );
                if avail.has_existing_save {
                    spawn_styled_btn(
                        row,
                        &assets,
                        UiAction::ContinueGame,
                        "TIẾP TỤC",
                        "btn_teal_normal",
                        Color::srgb(0.96, 0.98, 1.0),
                        17.0,
                        22.0,
                        12.0,
                    );
                }
                spawn_styled_btn(
                    row,
                    &assets,
                    UiAction::ReplayIntro,
                    "XEM LẠI MỞ ĐẦU",
                    "btn_wood_normal",
                    Color::srgb(0.98, 0.90, 0.72),
                    14.0,
                    16.0,
                    12.0,
                );
                spawn_styled_btn(
                    row,
                    &assets,
                    UiAction::OpenMemories,
                    "KÝ ỨC",
                    "btn_wood_normal",
                    Color::srgb(0.98, 0.90, 0.72),
                    14.0,
                    16.0,
                    12.0,
                );
                spawn_styled_btn(
                    row,
                    &assets,
                    UiAction::OpenSettings,
                    "CÀI ĐẶT",
                    "btn_wood_normal",
                    Color::srgb(0.98, 0.90, 0.72),
                    14.0,
                    16.0,
                    12.0,
                );
            });
        });
}

fn spawn_new_game_prompt(mut commands: Commands, assets: Res<GameAssets>, ui: Res<UiState>) {
    commands
        .spawn((
            NewGameRoot,
            Node {
                position_type: PositionType::Absolute,
                width: Val::Percent(100.0),
                height: Val::Percent(100.0),
                justify_content: JustifyContent::Center,
                align_items: AlignItems::Center,
                ..default()
            },
            BackgroundColor(Color::srgba(0.05, 0.03, 0.02, 0.88)),
            GlobalZIndex(50),
        ))
        .with_children(|root| {
            root.spawn((
                nine_slice(assets.ui_tex("panel_wood_brass"), 16.0),
                Node {
                    width: Val::Px(640.0),
                    max_width: Val::Percent(92.0),
                    padding: UiRect::all(Val::Px(24.0)),
                    flex_direction: FlexDirection::Column,
                    row_gap: Val::Px(12.0),
                    ..default()
                },
            ))
            .with_children(|panel| {
                panel.spawn((
                    Text::new("KHỞI ĐẦU MỚI — HỒI SINH TIỆM CŨ HORMARUIN"),
                    TextFont {
                        font: assets.font_bold.clone(),
                        font_size: 20.0,
                        ..default()
                    },
                    TextColor(Color::srgb(0.98, 0.86, 0.52)),
                ));
                panel.spawn((
                    Text::new("Hành trang: Kiếm mẻ LV1 · Áo vải rách · Giáp hầm LV1 · 15 Moli · 1 Bánh mì · 1 Nước suối · Bàn 12 ô trống."),
                    TextFont {
                        font: assets.font.clone(),
                        font_size: 13.0,
                        ..default()
                    },
                    TextColor(Color::srgb(0.88, 0.80, 0.66)),
                ));

                // Field 1: Tên Ông Lão
                panel.spawn((
                    UiAction::FocusNewField(0),
                    Button,
                    nine_slice(assets.ui_tex("panel_parchment"), 12.0),
                    Node {
                        padding: UiRect::axes(Val::Px(14.0), Val::Px(10.0)),
                        justify_content: JustifyContent::SpaceBetween,
                        ..default()
                    },
                ))
                .with_children(|f| {
                    f.spawn((
                        Text::new("Tên Ông Lão:"),
                        TextFont { font: assets.font_bold.clone(), font_size: 14.0, ..default() },
                        TextColor(Color::srgb(0.24, 0.14, 0.06)),
                    ));
                    f.spawn((
                        NewHeroText,
                        Text::new(ui.new_hero_name.clone()),
                        TextFont { font: assets.font_bold.clone(), font_size: 15.0, ..default() },
                        TextColor(Color::srgb(0.45, 0.18, 0.06)),
                    ));
                });
                panel.spawn(Node { column_gap: Val::Px(8.0), flex_wrap: FlexWrap::Wrap, ..default() }).with_children(|chips| {
                    for preset in ["Ông Lão", "Lão Kiếm", "Bác Hải", "Lão Khang"] {
                        spawn_styled_btn(chips, &assets, UiAction::SetHeroPreset(preset), preset, "btn_wood_normal", Color::srgb(0.98, 0.90, 0.72), 12.0, 10.0, 5.0);
                    }
                });

                // Field 2: Tên Cửa Tiệm
                panel.spawn((
                    UiAction::FocusNewField(1),
                    Button,
                    nine_slice(assets.ui_tex("panel_parchment"), 12.0),
                    Node {
                        padding: UiRect::axes(Val::Px(14.0), Val::Px(10.0)),
                        justify_content: JustifyContent::SpaceBetween,
                        ..default()
                    },
                ))
                .with_children(|f| {
                    f.spawn((
                        Text::new("Tên Cửa Tiệm:"),
                        TextFont { font: assets.font_bold.clone(), font_size: 14.0, ..default() },
                        TextColor(Color::srgb(0.24, 0.14, 0.06)),
                    ));
                    f.spawn((
                        NewShopText,
                        Text::new(ui.new_shop_name.clone()),
                        TextFont { font: assets.font_bold.clone(), font_size: 15.0, ..default() },
                        TextColor(Color::srgb(0.45, 0.18, 0.06)),
                    ));
                });
                panel.spawn(Node { column_gap: Val::Px(8.0), flex_wrap: FlexWrap::Wrap, ..default() }).with_children(|chips| {
                    for preset in ["Tiệm Gió Cát", "Tiệm Đèn Cũ", "Góc Hormaruin", "Bàn Gỗ Đỏ"] {
                        spawn_styled_btn(chips, &assets, UiAction::SetShopPreset(preset), preset, "btn_wood_normal", Color::srgb(0.98, 0.90, 0.72), 12.0, 10.0, 5.0);
                    }
                });

                panel.spawn(Node { column_gap: Val::Px(12.0), justify_content: JustifyContent::FlexEnd, margin: UiRect::top(Val::Px(8.0)), ..default() }).with_children(|btns| {
                    spawn_styled_btn(btns, &assets, UiAction::CancelToMenu, "QUAY LẠI", "btn_danger_normal", Color::srgb(1.0, 0.94, 0.88), 14.0, 16.0, 10.0);
                    spawn_styled_btn(btns, &assets, UiAction::ConfirmNewGame, "BẮT ĐẦU (XEM MỞ ĐẦU)", "btn_brass_normal", Color::srgb(0.16, 0.08, 0.03), 15.0, 20.0, 10.0);
                });
            });
        });
}

fn spawn_bar(parent: &mut ChildBuilder, assets: &GameAssets, icon_key: &str, fill_key: &str, marker: impl Component) {
    parent.spawn(Node { align_items: AlignItems::Center, column_gap: Val::Px(4.0), ..default() }).with_children(|row| {
        row.spawn((
            ImageNode::new(assets.ui_tex(icon_key)),
            Node { width: Val::Px(16.0), height: Val::Px(16.0), ..default() },
        ));
        row.spawn((
            nine_slice(assets.ui_tex("bar_frame"), 6.0),
            Node { width: Val::Px(112.0), height: Val::Px(14.0), padding: UiRect::all(Val::Px(3.0)), ..default() },
        ))
        .with_children(|frame| {
            frame.spawn((
                marker,
                ImageNode::new(assets.ui_tex(fill_key)),
                Node { width: Val::Percent(100.0), height: Val::Percent(100.0), ..default() },
            ));
        });
    });
}

fn spawn_hud(mut commands: Commands, assets: Res<GameAssets>) {
    commands
        .spawn((
            HudRoot,
            Node {
                position_type: PositionType::Absolute,
                width: Val::Percent(100.0),
                height: Val::Percent(100.0),
                ..default()
            },
            PickingBehavior::IGNORE,
            GlobalZIndex(20),
        ))
        .with_children(|root| {
            // Top-left vitals card (wood-brass 9-slice)
            root.spawn((
                nine_slice(assets.ui_tex("panel_wood_brass"), 10.0),
                Node {
                    position_type: PositionType::Absolute,
                    top: Val::Px(8.0),
                    left: Val::Px(10.0),
                    padding: UiRect::axes(Val::Px(10.0), Val::Px(7.0)),
                    flex_direction: FlexDirection::Column,
                    row_gap: Val::Px(4.0),
                    ..default()
                },
            ))
            .with_children(|col| {
                spawn_bar(col, &assets, "icon_hp", "bar_fill_hp", HudHpFill);
                spawn_bar(col, &assets, "icon_stamina", "bar_fill_stamina", HudStamFill);
                col.spawn(Node { column_gap: Val::Px(8.0), ..default() }).with_children(|mini| {
                    spawn_bar(mini, &assets, "icon_hunger", "bar_fill_hunger", HudHungerFill);
                    spawn_bar(mini, &assets, "icon_thirst", "bar_fill_thirst", HudThirstFill);
                });
            });

            // Top-center zone, clock, Moli & objective
            root.spawn((
                nine_slice(assets.ui_tex("panel_dialogue"), 10.0),
                Node {
                    position_type: PositionType::Absolute,
                    top: Val::Px(8.0),
                    left: Val::Percent(29.0),
                    width: Val::Percent(40.0),
                    padding: UiRect::axes(Val::Px(12.0), Val::Px(6.0)),
                    flex_direction: FlexDirection::Column,
                    align_items: AlignItems::Center,
                    ..default()
                },
            ))
            .with_children(|mid| {
                mid.spawn((
                    HudStatsText,
                    Text::new(""),
                    TextFont { font: assets.font_bold.clone(), font_size: 13.0, ..default() },
                    TextColor(Color::srgb(0.99, 0.89, 0.60)),
                ));
                mid.spawn((
                    HudObjText,
                    Text::new(""),
                    TextFont { font: assets.font.clone(), font_size: 11.0, ..default() },
                    TextColor(Color::srgb(0.90, 0.86, 0.78)),
                ));
            });

            // Top-right quick buttons
            root.spawn(Node {
                position_type: PositionType::Absolute,
                top: Val::Px(8.0),
                right: Val::Px(10.0),
                column_gap: Val::Px(6.0),
                ..default()
            })
            .with_children(|bar| {
                spawn_styled_btn(bar, &assets, UiAction::OpenModal(ActiveModal::WorldMap), "BẢN ĐỒ", "btn_teal_normal", Color::srgb(0.96, 0.99, 1.0), 12.0, 10.0, 8.0);
                spawn_styled_btn(bar, &assets, UiAction::OpenModal(ActiveModal::Bag), "TÚI", "btn_wood_normal", Color::srgb(0.98, 0.90, 0.72), 12.0, 10.0, 8.0);
                spawn_styled_btn(bar, &assets, UiAction::OpenModal(ActiveModal::Quests), "NV", "btn_brass_normal", Color::srgb(0.16, 0.08, 0.03), 12.0, 10.0, 8.0);
                spawn_styled_btn(bar, &assets, UiAction::OpenModal(ActiveModal::Settings), "MENU", "btn_wood_normal", Color::srgb(0.98, 0.90, 0.72), 12.0, 10.0, 8.0);
            });

            // Boss HP Bar
            root.spawn((
                HudBossBox,
                nine_slice(assets.ui_tex("panel_obsidian"), 10.0),
                Node {
                    position_type: PositionType::Absolute,
                    top: Val::Px(62.0),
                    left: Val::Percent(25.0),
                    width: Val::Percent(50.0),
                    padding: UiRect::axes(Val::Px(14.0), Val::Px(6.0)),
                    flex_direction: FlexDirection::Column,
                    row_gap: Val::Px(4.0),
                    align_items: AlignItems::Center,
                    ..default()
                },
                Visibility::Hidden,
            ))
            .with_children(|bb| {
                bb.spawn((
                    HudBossName,
                    Text::new(""),
                    TextFont { font: assets.font_bold.clone(), font_size: 13.0, ..default() },
                    TextColor(Color::srgb(0.96, 0.76, 1.0)),
                ));
                bb.spawn((
                    Node { width: Val::Percent(100.0), height: Val::Px(10.0), ..default() },
                    BackgroundColor(Color::srgb(0.12, 0.06, 0.16)),
                ))
                .with_children(|trk| {
                    trk.spawn((
                        HudBossFill,
                        Node { width: Val::Percent(100.0), height: Val::Percent(100.0), ..default() },
                        BackgroundColor(Color::srgb(0.84, 0.25, 0.32)),
                    ));
                });
            });

            // Haggle prompt (-15% / 3s countdown)
            root.spawn((
                HudHaggleBox,
                nine_slice(assets.ui_tex("panel_parchment"), 12.0),
                Node {
                    position_type: PositionType::Absolute,
                    top: Val::Px(68.0),
                    right: Val::Px(14.0),
                    padding: UiRect::all(Val::Px(10.0)),
                    flex_direction: FlexDirection::Column,
                    row_gap: Val::Px(6.0),
                    ..default()
                },
                Visibility::Hidden,
            ))
            .with_children(|hb| {
                hb.spawn((
                    HudHaggleText,
                    Text::new(""),
                    TextFont { font: assets.font_bold.clone(), font_size: 12.0, ..default() },
                    TextColor(Color::srgb(0.24, 0.12, 0.05)),
                ));
                hb.spawn(Node { column_gap: Val::Px(8.0), ..default() }).with_children(|btns| {
                    spawn_styled_btn(btns, &assets, UiAction::HaggleAccept, "CHỐT (-15%)", "btn_teal_normal", Color::WHITE, 12.0, 10.0, 5.0);
                    spawn_styled_btn(btns, &assets, UiAction::HaggleReject, "TỪ CHỐI", "btn_danger_normal", Color::WHITE, 12.0, 10.0, 5.0);
                });
            });

            // Toast notification banner
            root.spawn((
                HudToastBox,
                nine_slice(assets.ui_tex("panel_wood_brass"), 10.0),
                Node {
                    position_type: PositionType::Absolute,
                    bottom: Val::Px(146.0),
                    left: Val::Percent(22.0),
                    width: Val::Percent(56.0),
                    padding: UiRect::axes(Val::Px(14.0), Val::Px(7.0)),
                    justify_content: JustifyContent::Center,
                    ..default()
                },
                Visibility::Hidden,
                PickingBehavior::IGNORE,
            ))
            .with_children(|tb| {
                tb.spawn((
                    HudToastText,
                    Text::new(""),
                    TextFont { font: assets.font_bold.clone(), font_size: 13.0, ..default() },
                    TextColor(Color::srgb(0.99, 0.90, 0.62)),
                    TextLayout::new_with_justify(JustifyText::Center),
                ));
            });

            // Left leather & brass Analog Joystick visual pad
            root.spawn((
                ImageNode::new(assets.ui_tex("touch_analog_base")),
                Node {
                    position_type: PositionType::Absolute,
                    bottom: Val::Px(22.0),
                    left: Val::Px(28.0),
                    width: Val::Px(118.0),
                    height: Val::Px(118.0),
                    justify_content: JustifyContent::Center,
                    align_items: AlignItems::Center,
                    ..default()
                },
                PickingBehavior::IGNORE,
            ))
            .with_children(|pad| {
                pad.spawn((
                    HudAnalogKnob,
                    ImageNode::new(assets.ui_tex("touch_analog_knob")),
                    Node {
                        position_type: PositionType::Relative,
                        width: Val::Px(54.0),
                        height: Val::Px(54.0),
                        ..default()
                    },
                    PickingBehavior::IGNORE,
                ));
            });

            // Right leather & brass Action Medallion Cluster + 5 Skill Slots
            root.spawn(Node {
                position_type: PositionType::Absolute,
                bottom: Val::Px(16.0),
                right: Val::Px(18.0),
                flex_direction: FlexDirection::Column,
                align_items: AlignItems::FlexEnd,
                row_gap: Val::Px(8.0),
                ..default()
            })
            .with_children(|cluster| {
                // Interact prompt badge
                cluster.spawn((
                    HudInteractLabel,
                    Text::new(""),
                    TextFont { font: assets.font_bold.clone(), font_size: 12.0, ..default() },
                    TextColor(Color::srgb(0.99, 0.90, 0.60)),
                ));

                // 5 Skill slots row
                cluster.spawn(Node { column_gap: Val::Px(6.0), ..default() }).with_children(|sks| {
                    for i in 0..5 {
                        sks.spawn((
                            UiAction::TouchSkill(i),
                            Button,
                            ImageNode::new(assets.ui_tex("touch_skill_slot")),
                            Node {
                                width: Val::Px(42.0),
                                height: Val::Px(42.0),
                                justify_content: JustifyContent::Center,
                                align_items: AlignItems::Center,
                                ..default()
                            },
                        ))
                        .with_children(|b| {
                            b.spawn((
                                Text::new(format!("{}", i + 1)),
                                TextFont { font: assets.font_bold.clone(), font_size: 13.0, ..default() },
                                TextColor(Color::srgb(0.98, 0.88, 0.62)),
                            ));
                        });
                    }
                });

                // Combat / Interact Medallions
                cluster.spawn(Node { column_gap: Val::Px(8.0), align_items: AlignItems::FlexEnd, ..default() }).with_children(|acts| {
                    for (act, tex, sz) in [
                        (UiAction::TouchInteract, "touch_interact", 58.0),
                        (UiAction::TouchDodge, "touch_dodge", 56.0),
                        (UiAction::TouchGun, "touch_gun", 56.0),
                        (UiAction::TouchParry, "touch_parry", 62.0),
                        (UiAction::TouchAttack, "touch_sword", 76.0),
                    ] {
                        acts.spawn((
                            act,
                            Button,
                            ImageNode::new(assets.ui_tex(tex)),
                            Node { width: Val::Px(sz), height: Val::Px(sz), ..default() },
                        ));
                    }
                });
            });
        });
}

fn handle_ui_buttons(
    q: Query<(&UiAction, &Interaction), Changed<Interaction>>,
    mut next_mode: ResMut<NextState<AppMode>>,
    mut save: ResMut<SaveData>,
    db: Res<GameDatabase>,
    mut ui: ResMut<UiState>,
    mut input: ResMut<InputState>,
    mut sfx: EventWriter<SfxEvent>,
    mut save_ev: EventWriter<SaveNowEvent>,
    mut refresh: EventWriter<RefreshShopTableEvent>,
) {
    for (act, inter) in &q {
        if *inter != Interaction::Pressed {
            continue;
        }
        match act {
            UiAction::StartNewGamePrompt => {
                sfx.send(SfxEvent("ui_click"));
                next_mode.set(AppMode::NewGamePrompt);
            }
            UiAction::ContinueGame => {
                sfx.send(SfxEvent("door_creak"));
                next_mode.set(AppMode::Playing);
            }
            UiAction::ReplayIntro => {
                sfx.send(SfxEvent("ui_click"));
                next_mode.set(AppMode::IntroCutscene);
            }
            UiAction::OpenMemories => {
                ui.modal = ActiveModal::Memories;
                ui.modal_dirty = true;
                sfx.send(SfxEvent("ui_click"));
            }
            UiAction::OpenSettings => {
                ui.modal = ActiveModal::Settings;
                ui.modal_dirty = true;
                sfx.send(SfxEvent("ui_click"));
            }
            UiAction::CancelToMenu => {
                ui.close_modal();
                next_mode.set(AppMode::MainMenu);
            }
            UiAction::FocusNewField(idx) => {
                ui.input_focus = *idx;
            }
            UiAction::SetHeroPreset(p) => {
                ui.new_hero_name = (*p).to_string();
                sfx.send(SfxEvent("ui_click"));
            }
            UiAction::SetShopPreset(p) => {
                ui.new_shop_name = (*p).to_string();
                sfx.send(SfxEvent("ui_click"));
            }
            UiAction::SetDogPreset(p) => {
                ui.new_dog_name = (*p).to_string();
                ui.modal_dirty = true;
            }
            UiAction::ConfirmDogName => {
                save.dog_name = if ui.new_dog_name.trim().is_empty() {
                    "Bụi".to_string()
                } else {
                    ui.new_dog_name.trim().to_string()
                };
                ui.close_modal();
                ui.toast(format!("{} đã về sống cùng tiệm!", save.dog_name));
                save_ev.send(SaveNowEvent);
                sfx.send(SfxEvent("quest_chime"));
            }
            UiAction::ConfirmNewGame => {
                let h = ui.new_hero_name.clone();
                let s = ui.new_shop_name.clone();
                *save = SaveData::new_game(&h, &s);
                save_ev.send(SaveNowEvent);
                sfx.send(SfxEvent("door_creak"));
                next_mode.set(AppMode::IntroCutscene);
            }
            UiAction::OpenModal(m) => {
                ui.modal = m.clone();
                ui.modal_dirty = true;
                sfx.send(SfxEvent("ui_click"));
            }
            UiAction::CloseModal => {
                ui.close_modal();
                sfx.send(SfxEvent("ui_click"));
            }
            UiAction::TouchAttack => input.attack_pressed = true,
            UiAction::TouchParry => input.parry_pressed = true,
            UiAction::TouchGun => input.gun_pressed = true,
            UiAction::TouchDodge => input.dodge_pressed = true,
            UiAction::TouchInteract => input.interact_pressed = true,
            UiAction::TouchSkill(i) => input.skill_pressed = Some(*i),
            UiAction::HaggleAccept => {
                if let Some(idx) = ui.haggle_slot.take() {
                    let earned = finalize_sale(&mut save, &db, idx, true);
                    ui.toast(format!("Đã chốt giá -15%! +{earned} Moli"));
                    refresh.send(RefreshShopTableEvent);
                    save_ev.send(SaveNowEvent);
                    sfx.send(SfxEvent("coin"));
                }
            }
            UiAction::HaggleReject => {
                ui.haggle_slot = None;
                ui.toast("Giữ nguyên giá niêm yết.");
                sfx.send(SfxEvent("ui_click"));
            }
            UiAction::SelectShopSlot(idx) => {
                ui.selected_slot = *idx;
                ui.modal_dirty = true;
                sfx.send(SfxEvent("ui_click"));
            }
            UiAction::CycleSlotTier(idx) => {
                if let Some(slot) = save.shop_slots.get_mut(*idx) {
                    slot.tier = match slot.tier {
                        PriceTier::Cheap => PriceTier::Fair,
                        PriceTier::Fair => PriceTier::High,
                        PriceTier::High => PriceTier::Cheap,
                    };
                    ui.modal_dirty = true;
                    save_ev.send(SaveNowEvent);
                    sfx.send(SfxEvent("ui_click"));
                }
            }
            UiAction::RemoveShopSlot(idx) => {
                if clear_slot(&mut save, *idx) {
                    refresh.send(RefreshShopTableEvent);
                    save_ev.send(SaveNowEvent);
                    ui.modal_dirty = true;
                    sfx.send(SfxEvent("ui_click"));
                }
            }
            UiAction::PlaceItemOnSelected(item_id) => {
                let tier = save.shop_slots[ui.selected_slot].tier;
                match place_item_on_slot(&mut save, &db, ui.selected_slot, item_id, tier) {
                    Ok(()) => {
                        refresh.send(RefreshShopTableEvent);
                        save_ev.send(SaveNowEvent);
                        ui.toast("Đã đặt lên mặt bàn 12 ô.");
                        ui.modal_dirty = true;
                        sfx.send(SfxEvent("coin"));
                    }
                    Err(e) => ui.toast(e),
                }
            }
            UiAction::UseOrEquipItem(item_id) => {
                if let Some(def) = db.items.get(item_id) {
                    match def.category.as_str() {
                        "weapon" => {
                            save.weapon = item_id.clone();
                            ui.toast(format!("Trang bị: {}", def.name));
                        }
                        "ranged" => {
                            save.ranged = item_id.clone();
                            ui.toast(format!("Trang bị súng: {}", def.name));
                        }
                        "armor" => {
                            save.armor_dungeon = item_id.clone();
                            ui.toast(format!("Mặc giáp: {}", def.name));
                        }
                        "coat" => {
                            save.fleece_coat = true;
                            ui.toast("Đã mặc Áo Lông Cừu — chống rét đêm!");
                        }
                        "food" | "water" | "potion" => {
                            if save.remove_item(item_id, 1) {
                                save.hp = (save.hp + def.hp as f32).min(save.max_hp);
                                save.hunger = (save.hunger + def.hunger as f32).min(100.0);
                                save.thirst = (save.thirst + def.thirst as f32).min(100.0);
                                ui.toast(format!("Đã dùng {}", def.name));
                            }
                        }
                        _ => ui.toast(format!("{}: {}", def.name, def.desc)),
                    }
                    ui.modal_dirty = true;
                    save_ev.send(SaveNowEvent);
                    sfx.send(SfxEvent("ui_click"));
                }
            }
            UiAction::ClaimQuest(qid) => match claim_quest(qid, &mut save, &db) {
                Ok(msg) => {
                    ui.toast(msg);
                    ui.modal_dirty = true;
                    save_ev.send(SaveNowEvent);
                    sfx.send(SfxEvent("quest_chime"));
                }
                Err(e) => ui.toast(e),
            },
            UiAction::BuyItem(item_id, price) => {
                if save.moli < *price {
                    ui.toast("Không đủ Moli.");
                } else {
                    save.moli -= *price;
                    if item_id == "fleece_coat" {
                        save.fleece_coat = true;
                    } else if item_id == "desert_boots" {
                        save.desert_boots = true;
                    } else {
                        save.add_item(item_id, 1);
                    }
                    ui.toast("Mua xong!");
                    ui.modal_dirty = true;
                    save_ev.send(SaveNowEvent);
                    sfx.send(SfxEvent("coin"));
                }
            }
            UiAction::SellItem(item_id, price) => {
                if save.remove_item(item_id, 1) {
                    save.moli += *price;
                    ui.toast(format!("Đã bán +{price} Moli."));
                    ui.modal_dirty = true;
                    save_ev.send(SaveNowEvent);
                    sfx.send(SfxEvent("coin"));
                } else {
                    ui.toast("Không có món này để bán.");
                }
            }
            UiAction::HireUpgrade(uid) => {
                if save.pending_build.is_some() {
                    ui.toast("Dorian đang làm hạng mục khác.");
                } else if let Some(u) = BUILDER_UPGRADES.iter().find(|x| x.id == *uid) {
                    if save.moli < u.cost {
                        ui.toast("Chưa đủ Moli.");
                    } else {
                        save.moli -= u.cost;
                        save.pending_build = Some(PendingBuild {
                            upgrade_id: u.id.to_string(),
                            remaining_secs: (u.build_minutes * 60) as f32,
                        });
                        ui.toast(format!("Dorian bắt đầu: {} ({} phút).", u.name, u.build_minutes));
                        ui.modal_dirty = true;
                        save_ev.send(SaveNowEvent);
                        sfx.send(SfxEvent("coin"));
                    }
                }
            }
            UiAction::FinishBuildFast => {
                if let Some(pb) = &mut save.pending_build {
                    pb.remaining_secs = 0.0;
                    ui.modal_dirty = true;
                }
            }
            UiAction::SetHair(id, cost) => {
                if save.moli >= *cost {
                    save.moli -= *cost;
                    save.hair = (*id).to_string();
                    ui.toast("Elena vừa tỉa gọn tóc!");
                    ui.modal_dirty = true;
                    save_ev.send(SaveNowEvent);
                } else {
                    ui.toast("Không đủ Moli.");
                }
            }
            UiAction::SetBeard(id, cost) => {
                if save.moli >= *cost {
                    save.moli -= *cost;
                    save.beard = (*id).to_string();
                    ui.toast("Đã sửa râu mới!");
                    ui.modal_dirty = true;
                    save_ev.send(SaveNowEvent);
                } else {
                    ui.toast("Không đủ Moli.");
                }
            }
            UiAction::CookRecipe(rid) => {
                if let Some(r) = RECIPES.iter().find(|x| x.id == *rid) {
                    let can = r.ingredients.iter().all(|(iid, qty)| save.item_qty(iid) >= *qty);
                    if can {
                        for (iid, qty) in r.ingredients {
                            save.remove_item(iid, *qty);
                        }
                        save.add_item(r.output, r.qty);
                        save.cooked_count += 1;
                        ui.toast(format!("Nấu xong: {}!", r.label));
                        ui.modal_dirty = true;
                        save_ev.send(SaveNowEvent);
                        sfx.send(SfxEvent("quest_chime"));
                    } else {
                        ui.toast("Thiếu nguyên liệu.");
                    }
                }
            }
            UiAction::ToggleMute => {
                ui.mute_audio = !ui.mute_audio;
                ui.modal_dirty = true;
            }
            UiAction::OpenRenameShop => {
                ui.modal = ActiveModal::RenameShop;
                ui.modal_dirty = true;
            }
            UiAction::ConfirmRenameShop(name) => {
                if save.moli < 100 {
                    ui.toast("Đổi tên tiệm cần 100 Moli.");
                } else {
                    save.moli -= 100;
                    save.shop_name = (*name).to_string();
                    ui.toast(format!("Tên tiệm mới: {name}"));
                    ui.close_modal();
                    save_ev.send(SaveNowEvent);
                }
            }
            UiAction::DialogueOpenRole(role) => {
                ui.modal = match role.as_str() {
                    "blacksmith" => ActiveModal::Blacksmith,
                    "builder" => ActiveModal::Builder,
                    "barber" => ActiveModal::Barber,
                    "merchant" | "merchant_herb" => ActiveModal::Merchant,
                    _ => ActiveModal::None,
                };
                ui.modal_dirty = true;
                sfx.send(SfxEvent("ui_click"));
            }
        }
    }
}

fn handle_text_keys(
    mut kb: EventReader<KeyboardInput>,
    mode: Res<State<AppMode>>,
    mut ui: ResMut<UiState>,
    mut hero_q: Query<&mut Text, (With<NewHeroText>, Without<NewShopText>)>,
    mut shop_q: Query<&mut Text, (With<NewShopText>, Without<NewHeroText>)>,
) {
    if *mode.get() != AppMode::NewGamePrompt && ui.modal != ActiveModal::DogNaming {
        kb.clear();
        return;
    }
    for ev in kb.read() {
        if ev.state != ButtonState::Pressed {
            continue;
        }
        let target = if ui.modal == ActiveModal::DogNaming {
            &mut ui.new_dog_name
        } else if ui.input_focus == 0 {
            &mut ui.new_hero_name
        } else {
            &mut ui.new_shop_name
        };
        if ev.key_code == KeyCode::Backspace {
            target.pop();
            ui.modal_dirty = true;
        } else if let bevy::input::keyboard::Key::Character(ref s) = ev.logical_key {
            if target.chars().count() < 22 {
                target.push_str(s.as_str());
                ui.modal_dirty = true;
            }
        }
    }
    if let Ok(mut t) = hero_q.get_single_mut() {
        **t = ui.new_hero_name.clone();
    }
    if let Ok(mut t) = shop_q.get_single_mut() {
        **t = ui.new_shop_name.clone();
    }
}

fn update_hud_readouts(
    time: Res<Time>,
    save: Res<SaveData>,
    db: Res<GameDatabase>,
    player: Res<PlayerRuntime>,
    input: Res<InputState>,
    mut ui: ResMut<UiState>,
    enemy_q: Query<&EnemyEntity>,
    mut bars: ParamSet<(
        Query<&mut Node, With<HudHpFill>>,
        Query<&mut Node, With<HudStamFill>>,
        Query<&mut Node, With<HudHungerFill>>,
        Query<&mut Node, With<HudThirstFill>>,
        Query<&mut Node, With<HudBossFill>>,
        Query<&mut Node, With<HudAnalogKnob>>,
    )>,
    mut texts: ParamSet<(
        Query<&mut Text, With<HudStatsText>>,
        Query<&mut Text, With<HudObjText>>,
        Query<&mut Text, With<HudToastText>>,
        Query<&mut Text, With<HudInteractLabel>>,
        Query<&mut Text, With<HudBossName>>,
        Query<&mut Text, With<HudHaggleText>>,
    )>,
    mut vis_set: ParamSet<(
        Query<&mut Visibility, With<HudToastBox>>,
        Query<&mut Visibility, With<HudBossBox>>,
        Query<&mut Visibility, With<HudHaggleBox>>,
    )>,
) {
    let dt = time.delta_secs();
    if ui.toast_timer > 0.0 {
        ui.toast_timer = (ui.toast_timer - dt).max(0.0);
    }

    if let Ok(mut n) = bars.p0().get_single_mut() {
        n.width = Val::Percent((save.hp / save.max_hp.max(1.0) * 100.0).clamp(0.0, 100.0));
    }
    if let Ok(mut n) = bars.p1().get_single_mut() {
        n.width = Val::Percent((save.stamina / save.max_stamina.max(1.0) * 100.0).clamp(0.0, 100.0));
    }
    if let Ok(mut n) = bars.p2().get_single_mut() {
        n.width = Val::Percent(save.hunger.clamp(0.0, 100.0));
    }
    if let Ok(mut n) = bars.p3().get_single_mut() {
        n.width = Val::Percent(save.thirst.clamp(0.0, 100.0));
    }
    if let Ok(mut n) = bars.p5().get_single_mut() {
        n.left = Val::Px(input.move_vec.x * 30.0);
        n.top = Val::Px(input.move_vec.y * 30.0);
    }

    if let Ok(mut t) = texts.p0().get_single_mut() {
        let sname = db.seasons.get(save.season_index()).map(|s| s.name.as_str()).unwrap_or("Nắng");
        let cold = if save.zone.is_outdoor() && save.is_night() && !save.fleece_coat { " · ❄ RÉT" } else { "" };
        **t = format!(
            "{} · Ngày {} ({} · {}) · {} Moli · LV{}{}",
            save.zone.display_name(),
            save.day,
            sname,
            save.phase_label(),
            save.moli,
            save.level,
            cold
        );
    }
    if let Ok(mut t) = texts.p1().get_single_mut() {
        **t = format!("{} | Mục tiêu: {}", save.shop_name, save.active_objective());
    }
    if let Ok(mut t) = texts.p3().get_single_mut() {
        **t = player.pending_interact_label.clone();
    }

    // Toast
    let show_toast = ui.toast_timer > 0.0 && !ui.toast_text.is_empty();
    if let Ok(mut v) = vis_set.p0().get_single_mut() {
        *v = if show_toast { Visibility::Visible } else { Visibility::Hidden };
    }
    if let Ok(mut t) = texts.p2().get_single_mut() {
        **t = ui.toast_text.clone();
    }

    // Boss HP bar
    let boss = enemy_q.iter().find(|e| e.is_boss);
    if let Ok(mut v) = vis_set.p1().get_single_mut() {
        *v = if boss.is_some() { Visibility::Visible } else { Visibility::Hidden };
    }
    if let Some(b) = boss {
        if let Ok(mut t) = texts.p4().get_single_mut() {
            let bname = db.bosses.get(&b.boss_id).map(|d| d.name.as_str()).unwrap_or("Boss");
            **t = format!("{}{} ({:.0}/{:.0})", bname, if b.phase2 { " · GIAI ĐOẠN 2" } else { "" }, b.hp.max(0.0), b.max_hp);
        }
        if let Ok(mut n) = bars.p4().get_single_mut() {
            n.width = Val::Percent((b.hp / b.max_hp.max(1.0) * 100.0).clamp(0.0, 100.0));
        }
    }

    // Haggle banner
    if let Ok(mut v) = vis_set.p2().get_single_mut() {
        *v = if ui.haggle_slot.is_some() { Visibility::Visible } else { Visibility::Hidden };
    }
    if ui.haggle_slot.is_some() {
        if let Ok(mut t) = texts.p5().get_single_mut() {
            **t = format!(
                "Trả giá {}: {} Moli ({:.1}s)",
                ui.haggle_item_name,
                ui.haggle_offer_price,
                ui.haggle_timer.max(0.0)
            );
        }
    }
}

fn sync_modal_ui(
    mut commands: Commands,
    mut ui: ResMut<UiState>,
    assets: Res<GameAssets>,
    db: Res<GameDatabase>,
    save: Res<SaveData>,
    old_q: Query<Entity, With<ModalRoot>>,
) {
    if !ui.modal_dirty {
        return;
    }
    ui.modal_dirty = false;
    for e in &old_q {
        commands.entity(e).despawn_recursive();
    }
    if matches!(ui.modal, ActiveModal::None | ActiveModal::WorldMap) {
        return;
    }

    commands
        .spawn((
            ModalRoot,
            Node {
                position_type: PositionType::Absolute,
                width: Val::Percent(100.0),
                height: Val::Percent(100.0),
                justify_content: JustifyContent::Center,
                align_items: AlignItems::Center,
                ..default()
            },
            BackgroundColor(Color::srgba(0.04, 0.02, 0.02, 0.72)),
            GlobalZIndex(60),
        ))
        .with_children(|bg| {
            let panel_tex = if ui.modal == ActiveModal::Dialogue {
                "panel_dialogue"
            } else {
                "panel_wood_brass"
            };
            bg.spawn((
                nine_slice(assets.ui_tex(panel_tex), 14.0),
                Node {
                    width: Val::Px(780.0),
                    max_width: Val::Percent(94.0),
                    max_height: Val::Percent(88.0),
                    padding: UiRect::all(Val::Px(18.0)),
                    flex_direction: FlexDirection::Column,
                    row_gap: Val::Px(10.0),
                    overflow: Overflow::clip(),
                    ..default()
                },
            ))
            .with_children(|panel| {
                // Header
                panel.spawn(Node { justify_content: JustifyContent::SpaceBetween, align_items: AlignItems::Center, ..default() }).with_children(|hdr| {
                    let title = match ui.modal {
                        ActiveModal::ShopTable12 => format!("{} — BÀN GỖ 12 Ô (Hot hôm nay: {})", save.shop_name, db.items.get(&save.hot_item).map(|i| i.name.as_str()).unwrap_or("")),
                        ActiveModal::Dialogue => ui.dialogue_title.clone(),
                        ActiveModal::Bag => "TÚI ĐỒ & TRANG BỊ".to_string(),
                        ActiveModal::Quests => "TUYẾN NHIỆM VỤ & ĐẶC BIỆT TỪNG MÀN".to_string(),
                        ActiveModal::Blacksmith => "LÒ RÈN CỦA BRAM".to_string(),
                        ActiveModal::Builder => "XÂY DỰNG CÙNG DORIAN".to_string(),
                        ActiveModal::Barber => "TIỆM TÓC & MAY CỦA ELENA".to_string(),
                        ActiveModal::Merchant => "GIAO DỊCH THƯƠNG BUÔN".to_string(),
                        ActiveModal::Cooking => "BẾP NẤU GÓC TIỆM".to_string(),
                        ActiveModal::DogNaming => "ĐẶT TÊN CHÚ CHÓ ĐỒNG HÀNH".to_string(),
                        ActiveModal::Memories => "KÝ ỨC HORMARUIN".to_string(),
                        ActiveModal::Settings => "CÀI ĐẶT".to_string(),
                        ActiveModal::RenameShop => "ĐỔI TÊN TIỆM (100 MOLI)".to_string(),
                        _ => String::new(),
                    };
                    hdr.spawn((
                        Text::new(title),
                        TextFont { font: assets.font_bold.clone(), font_size: 16.0, ..default() },
                        TextColor(Color::srgb(0.99, 0.87, 0.56)),
                    ));
                    spawn_styled_btn(hdr, &assets, UiAction::CloseModal, "ĐÓNG", "btn_danger_normal", Color::WHITE, 12.0, 12.0, 5.0);
                });

                // Body per modal
                match ui.modal {
                    ActiveModal::ShopTable12 => {
                        panel.spawn((
                            Text::new("Combo liền kề cùng nhóm: +10% giá · Món Hot: +25% giá · Chọn ô rồi chạm món bên dưới để đặt."),
                            TextFont { font: assets.font.clone(), font_size: 11.0, ..default() },
                            TextColor(Color::srgb(0.92, 0.84, 0.68)),
                        ));
                        // 6x2 grid matching top-down table
                        panel.spawn(Node { flex_direction: FlexDirection::Row, flex_wrap: FlexWrap::Wrap, column_gap: Val::Px(8.0), row_gap: Val::Px(8.0), justify_content: JustifyContent::Center, ..default() }).with_children(|grid| {
                            for i in 0..SHOP_TABLE_SLOTS {
                                let slot = &save.shop_slots[i];
                                let is_sel = ui.selected_slot == i;
                                let is_hot = !slot.item_id.is_empty() && slot.item_id == save.hot_item;
                                let has_combo = save.has_adjacent_combo(i, &db);
                                let frame_key = if is_sel {
                                    "slot_frame_selected"
                                } else if is_hot {
                                    "slot_frame_hot"
                                } else if has_combo {
                                    "slot_frame_combo"
                                } else {
                                    "slot_frame_empty"
                                };
                                grid.spawn((
                                    UiAction::SelectShopSlot(i),
                                    Button,
                                    nine_slice(assets.ui_tex(frame_key), 8.0),
                                    Node {
                                        width: Val::Px(108.0),
                                        height: Val::Px(82.0),
                                        flex_direction: FlexDirection::Column,
                                        align_items: AlignItems::Center,
                                        justify_content: JustifyContent::Center,
                                        row_gap: Val::Px(2.0),
                                        ..default()
                                    },
                                ))
                                .with_children(|cell| {
                                    if let Some(def) = db.items.get(&slot.item_id) {
                                        cell.spawn((
                                            ImageNode::new(assets.item_icon(&def.icon)),
                                            Node { width: Val::Px(32.0), height: Val::Px(32.0), ..default() },
                                        ));
                                        let price = save.compute_slot_price(i, &db);
                                        let tag = if is_hot { "HOT " } else if has_combo { "+10% " } else { "" };
                                        cell.spawn((
                                            Text::new(format!("{tag}{price}m ({})", slot.tier.short_label())),
                                            TextFont { font: assets.font_bold.clone(), font_size: 10.0, ..default() },
                                            TextColor(Color::srgb(0.20, 0.10, 0.04)),
                                        ));
                                    } else {
                                        cell.spawn((
                                            Text::new(format!("Ô {}", i + 1)),
                                            TextFont { font: assets.font.clone(), font_size: 11.0, ..default() },
                                            TextColor(Color::srgb(0.35, 0.22, 0.12)),
                                        ));
                                    }
                                });
                            }
                        });
                        // Selected slot controls
                        panel.spawn(Node { column_gap: Val::Px(10.0), align_items: AlignItems::Center, ..default() }).with_children(|ctrl| {
                            let sidx = ui.selected_slot;
                            let tier_lbl = format!("Đổi giá: {}", save.shop_slots[sidx].tier.label());
                            spawn_styled_btn(ctrl, &assets, UiAction::CycleSlotTier(sidx), tier_lbl, "btn_teal_normal", Color::WHITE, 12.0, 12.0, 6.0);
                            spawn_styled_btn(ctrl, &assets, UiAction::RemoveShopSlot(sidx), "Gỡ khỏi bàn", "btn_danger_normal", Color::WHITE, 12.0, 12.0, 6.0);
                            let ch = (save.compute_sell_chance(sidx, &db) * 100.0).round() as i32;
                            ctrl.spawn((
                                Text::new(format!("Tỷ lệ khách mua: {ch}%")),
                                TextFont { font: assets.font_bold.clone(), font_size: 12.0, ..default() },
                                TextColor(Color::srgb(0.98, 0.88, 0.62)),
                            ));
                        });
                        // Bag quick-place row
                        panel.spawn(Node { flex_wrap: FlexWrap::Wrap, column_gap: Val::Px(6.0), row_gap: Val::Px(6.0), ..default() }).with_children(|inv| {
                            for (iid, qty) in &save.inventory {
                                if *qty <= 0 { continue; }
                                if let Some(def) = db.items.get(iid) {
                                    if def.story { continue; }
                                    spawn_styled_btn(inv, &assets, UiAction::PlaceItemOnSelected(iid.clone()), format!("{} x{qty}", def.name), "btn_wood_normal", Color::srgb(0.98, 0.90, 0.72), 11.0, 10.0, 6.0);
                                }
                            }
                        });
                    }
                    ActiveModal::Dialogue => {
                        panel.spawn(Node { column_gap: Val::Px(14.0), align_items: AlignItems::Center, ..default() }).with_children(|row| {
                            row.spawn((
                                nine_slice(assets.ui_tex("portrait_frame"), 10.0),
                                Node { width: Val::Px(82.0), height: Val::Px(82.0), justify_content: JustifyContent::Center, align_items: AlignItems::Center, ..default() },
                            ))
                            .with_children(|pf| {
                                pf.spawn((
                                    ImageNode::new(assets.npc_tex(&ui.dialogue_sprite)),
                                    Node { width: Val::Px(60.0), height: Val::Px(60.0), ..default() },
                                ));
                            });
                            row.spawn((
                                Text::new(ui.dialogue_text.clone()),
                                TextFont { font: assets.font.clone(), font_size: 16.0, ..default() },
                                TextColor(Color::srgb(0.96, 0.92, 0.82)),
                                Node { max_width: Val::Px(600.0), ..default() },
                            ));
                        });
                        if ui.dialogue_role != "talk" {
                            let lbl = match ui.dialogue_role.as_str() {
                                "blacksmith" => "MỞ LÒ RÈN",
                                "builder" => "THUÊ XÂY DỰNG",
                                "barber" => "CHỈNH TÓC / RÂU",
                                _ => "MUA BÁN",
                            };
                            spawn_styled_btn(panel, &assets, UiAction::DialogueOpenRole(ui.dialogue_role.clone()), lbl, "btn_brass_normal", Color::srgb(0.16, 0.08, 0.03), 14.0, 18.0, 9.0);
                        }
                    }
                    ActiveModal::Bag => {
                        panel.spawn((
                            Text::new(format!("Vũ khí: {} · Súng: {} · Giáp hầm: {} · Áo lông cừu: {}", save.weapon, if save.ranged.is_empty() { "Chưa có" } else { &save.ranged }, save.armor_dungeon, if save.fleece_coat { "Có" } else { "Không" })),
                            TextFont { font: assets.font.clone(), font_size: 12.0, ..default() },
                            TextColor(Color::srgb(0.94, 0.86, 0.68)),
                        ));
                        panel.spawn(Node { flex_wrap: FlexWrap::Wrap, column_gap: Val::Px(8.0), row_gap: Val::Px(8.0), ..default() }).with_children(|list| {
                            for (iid, qty) in &save.inventory {
                                if let Some(def) = db.items.get(iid) {
                                    spawn_styled_btn(list, &assets, UiAction::UseOrEquipItem(iid.clone()), format!("{} x{qty}", def.name), "btn_wood_normal", Color::srgb(0.98, 0.92, 0.78), 12.0, 12.0, 8.0);
                                }
                            }
                        });
                    }
                    ActiveModal::Quests => {
                        panel.spawn(Node {
                            flex_direction: FlexDirection::Row,
                            flex_wrap: FlexWrap::Wrap,
                            column_gap: Val::Px(10.0),
                            row_gap: Val::Px(5.0),
                            max_height: Val::Px(460.0),
                            overflow: Overflow::clip(),
                            ..default()
                        }).with_children(|list| {
                            for q in &db.quests {
                                let claimed = save.completed_quests.contains(&q.id);
                                let done = is_quest_complete(q, &save);
                                list.spawn((
                                    Node {
                                        width: Val::Percent(48.5),
                                        justify_content: JustifyContent::SpaceBetween,
                                        align_items: AlignItems::Center,
                                        column_gap: Val::Px(6.0),
                                        padding: UiRect::axes(Val::Px(6.0), Val::Px(3.0)),
                                        ..default()
                                    },
                                    BackgroundColor(Color::srgba(0.12, 0.07, 0.04, 0.45)),
                                )).with_children(|row| {
                                    row.spawn((
                                        Text::new(format!("[{}] {}", q.stage.to_uppercase(), q.title)),
                                        TextFont { font: assets.font.clone(), font_size: 10.5, ..default() },
                                        TextColor(if claimed { Color::srgb(0.55, 0.85, 0.55) } else { Color::srgb(0.96, 0.90, 0.76) }),
                                        Node { max_width: Val::Px(260.0), ..default() },
                                    ));
                                    if claimed {
                                        row.spawn((Text::new("XONG"), TextFont { font: assets.font_bold.clone(), font_size: 10.0, ..default() }, TextColor(Color::srgb(0.55, 0.90, 0.55))));
                                    } else if done {
                                        spawn_styled_btn(row, &assets, UiAction::ClaimQuest(q.id.clone()), format!("+{}m", q.moli), "btn_brass_normal", Color::srgb(0.16, 0.08, 0.03), 10.0, 8.0, 3.0);
                                    } else {
                                        row.spawn((Text::new(format!("{}m", q.moli)), TextFont { font: assets.font.clone(), font_size: 10.0, ..default() }, TextColor(Color::srgb(0.84, 0.72, 0.46))));
                                    }
                                });
                            }
                        });
                    }
                    ActiveModal::Blacksmith => {
                        panel.spawn(Node { flex_wrap: FlexWrap::Wrap, column_gap: Val::Px(8.0), row_gap: Val::Px(8.0), ..default() }).with_children(|list| {
                            for (iid, p) in [("sand_sabre", 62), ("forge_blade", 96), ("flint_pistol", 110), ("iron_mail", 76), ("desert_scale", 120), ("fleece_coat", 68), ("desert_boots", 64)] {
                                let name = db.items.get(iid).map(|i| i.name.as_str()).unwrap_or(iid);
                                spawn_styled_btn(list, &assets, UiAction::BuyItem(iid.to_string(), p), format!("Mua {name} ({p}m)"), "btn_brass_normal", Color::srgb(0.16, 0.08, 0.03), 12.0, 12.0, 8.0);
                            }
                            spawn_styled_btn(list, &assets, UiAction::SellItem("desert_hide".to_string(), 38), "Bán Da Thú (+38m)", "btn_teal_normal", Color::WHITE, 12.0, 12.0, 8.0);
                        });
                    }
                    ActiveModal::Builder => {
                        if let Some(pb) = &save.pending_build {
                            let mins = (pb.remaining_secs / 60.0).ceil() as i32;
                            panel.spawn(Node { column_gap: Val::Px(10.0), align_items: AlignItems::Center, ..default() }).with_children(|r| {
                                r.spawn((Text::new(format!("Đang xây {} — còn ~{} phút", pb.upgrade_id, mins)), TextFont { font: assets.font_bold.clone(), font_size: 13.0, ..default() }, TextColor(Color::srgb(0.98, 0.86, 0.52))));
                                spawn_styled_btn(r, &assets, UiAction::FinishBuildFast, "Tua nhanh xong ngay", "btn_teal_normal", Color::WHITE, 12.0, 10.0, 6.0);
                            });
                        }
                        for u in BUILDER_UPGRADES {
                            let owned = save.upgrades.iter().any(|x| x == u.id);
                            panel.spawn(Node { justify_content: JustifyContent::SpaceBetween, align_items: AlignItems::Center, ..default() }).with_children(|r| {
                                let lbl = BuilderUpgradeDef::desc;
                                let _ = lbl;
                                r.spawn((Text::new(format!("{} ({} phút) — {}", u.name, u.build_minutes, u.desc)), TextFont { font: assets.font.clone(), font_size: 12.0, ..default() }, TextColor(Color::srgb(0.96, 0.90, 0.76))));
                                if owned {
                                    r.spawn((Text::new("ĐÃ XÂY"), TextFont { font: assets.font_bold.clone(), font_size: 12.0, ..default() }, TextColor(Color::srgb(0.55, 0.90, 0.55))));
                                } else {
                                    spawn_styled_btn(r, &assets, UiAction::HireUpgrade(u.id), format!("Thuê {}m", u.cost), "btn_brass_normal", Color::srgb(0.16, 0.08, 0.03), 12.0, 12.0, 6.0);
                                }
                            });
                        }
                    }
                    ActiveModal::Barber => {
                        panel.spawn(Node { flex_wrap: FlexWrap::Wrap, column_gap: Val::Px(8.0), row_gap: Val::Px(8.0), ..default() }).with_children(|r| {
                            for (id, name, p) in HAIR_STYLES {
                                spawn_styled_btn(r, &assets, UiAction::SetHair(id, *p), format!("Tóc: {name} ({p}m)"), "btn_wood_normal", Color::srgb(0.98, 0.90, 0.72), 12.0, 10.0, 6.0);
                            }
                            for (id, name, p) in BEARD_STYLES {
                                spawn_styled_btn(r, &assets, UiAction::SetBeard(id, *p), format!("Râu: {name} ({p}m)"), "btn_teal_normal", Color::WHITE, 12.0, 10.0, 6.0);
                            }
                        });
                    }
                    ActiveModal::Merchant => {
                        panel.spawn(Node { flex_wrap: FlexWrap::Wrap, column_gap: Val::Px(8.0), row_gap: Val::Px(8.0), ..default() }).with_children(|list| {
                            for (iid, p) in [("hp_potion", 32), ("power_potion", 58), ("speed_potion", 55), ("cdr_potion", 60), ("double_pistol", 165), ("mint_tea", 36), ("sand_fan", 24)] {
                                let name = db.items.get(iid).map(|i| i.name.as_str()).unwrap_or(iid);
                                spawn_styled_btn(list, &assets, UiAction::BuyItem(iid.to_string(), p), format!("Mua {name} ({p}m)"), "btn_brass_normal", Color::srgb(0.16, 0.08, 0.03), 12.0, 10.0, 6.0);
                            }
                            for (iid, p) in [("ancient_shard", 85), ("bronze_amulet", 110), ("copper_lamp", 70)] {
                                let name = db.items.get(iid).map(|i| i.name.as_str()).unwrap_or(iid);
                                spawn_styled_btn(list, &assets, UiAction::SellItem(iid.to_string(), p), format!("Bán {name} (+{p}m)"), "btn_teal_normal", Color::WHITE, 12.0, 10.0, 6.0);
                            }
                        });
                    }
                    ActiveModal::Cooking => {
                        for r in RECIPES {
                            spawn_styled_btn(panel, &assets, UiAction::CookRecipe(r.id), r.label, "btn_brass_normal", Color::srgb(0.16, 0.08, 0.03), 13.0, 16.0, 9.0);
                        }
                    }
                    ActiveModal::DogNaming => {
                        panel.spawn((
                            Text::new("Chú chó đã vượt bão cát theo ông về tiệm. Đặt tên cho nó:"),
                            TextFont { font: assets.font.clone(), font_size: 14.0, ..default() },
                            TextColor(Color::srgb(0.96, 0.90, 0.78)),
                        ));
                        panel.spawn((
                            ModalNamePreview,
                            Text::new(format!("Tên hiện tại: {}", ui.new_dog_name)),
                            TextFont { font: assets.font_bold.clone(), font_size: 18.0, ..default() },
                            TextColor(Color::srgb(0.98, 0.85, 0.50)),
                        ));
                        panel.spawn(Node { column_gap: Val::Px(8.0), ..default() }).with_children(|chips| {
                            for p in ["Bụi", "Nắng", "Cát", "Mực"] {
                                spawn_styled_btn(chips, &assets, UiAction::SetDogPreset(p), p, "btn_wood_normal", Color::srgb(0.98, 0.90, 0.72), 13.0, 14.0, 7.0);
                            }
                        });
                        spawn_styled_btn(panel, &assets, UiAction::ConfirmDogName, "XÁC NHẬN TÊN CHÓ", "btn_brass_normal", Color::srgb(0.16, 0.08, 0.03), 14.0, 18.0, 9.0);
                    }
                    ActiveModal::Memories => {
                        for m in MEMORIES {
                            let unlocked = save.memories.iter().any(|id| id == m.id);
                            panel.spawn((
                                Text::new(if unlocked {
                                    format!("• {} ({}) — {}", m.title, m.subtitle, m.text)
                                } else {
                                    format!("• [Chưa mở] {}", m.subtitle)
                                }),
                                TextFont { font: assets.font.clone(), font_size: 12.0, ..default() },
                                TextColor(if unlocked { Color::srgb(0.96, 0.90, 0.76) } else { Color::srgb(0.60, 0.54, 0.45) }),
                            ));
                        }
                    }
                    ActiveModal::Settings => {
                        panel.spawn(Node { flex_wrap: FlexWrap::Wrap, column_gap: Val::Px(10.0), row_gap: Val::Px(10.0), ..default() }).with_children(|r| {
                            spawn_styled_btn(r, &assets, UiAction::ReplayIntro, "XEM LẠI MỞ ĐẦU", "btn_teal_normal", Color::WHITE, 13.0, 16.0, 10.0);
                            spawn_styled_btn(r, &assets, UiAction::ToggleMute, if ui.mute_audio { "BẬT ÂM THANH" } else { "TẮT ÂM THANH" }, "btn_wood_normal", Color::srgb(0.98, 0.90, 0.72), 13.0, 16.0, 10.0);
                            spawn_styled_btn(r, &assets, UiAction::OpenRenameShop, "ĐỔI TÊN TIỆM (100m)", "btn_brass_normal", Color::srgb(0.16, 0.08, 0.03), 13.0, 16.0, 10.0);
                            spawn_styled_btn(r, &assets, UiAction::OpenMemories, "KÝ ỨC", "btn_wood_normal", Color::srgb(0.98, 0.90, 0.72), 13.0, 16.0, 10.0);
                            spawn_styled_btn(r, &assets, UiAction::CancelToMenu, "VỀ MENU CHÍNH", "btn_danger_normal", Color::WHITE, 13.0, 16.0, 10.0);
                        });
                    }
                    ActiveModal::RenameShop => {
                        panel.spawn(Node { flex_wrap: FlexWrap::Wrap, column_gap: Val::Px(10.0), ..default() }).with_children(|r| {
                            for name in ["Tiệm Gió Cát", "Tiệm Đèn Cũ", "Góc Hormaruin", "Bàn Gỗ Đỏ", "Ốc Đảo Cổ Vật"] {
                                spawn_styled_btn(r, &assets, UiAction::ConfirmRenameShop(name), name, "btn_brass_normal", Color::srgb(0.16, 0.08, 0.03), 13.0, 14.0, 8.0);
                            }
                        });
                    }
                    _ => {}
                }
            });
        });
}
