use bevy::core_pipeline::bloom::Bloom;
use bevy::core_pipeline::tonemapping::Tonemapping;
use bevy::prelude::*;
use bevy::window::{PresentMode, WindowMode};

pub mod data;
pub mod plugins;
pub mod state;

use data::GameDatabase;
use plugins::{
    assets_plugin::AssetsPlugin, audio_plugin::AudioPlugin, cinematic_plugin::CinematicPlugin,
    combat_plugin::CombatPlugin, input_plugin::InputPlugin,
    intro_cutscene_plugin::IntroCutscenePlugin, quest_plugin::QuestPlugin,
    save_plugin::SavePlugin, shop_plugin::ShopPlugin, ui_plugin::UiPlugin,
    world_map_plugin::WorldMapPlugin, world_plugin::WorldPlugin,
};
use state::{
    AppMode, BossIntroEvent, CinematicState, InputState, NarrationDuckEvent, PlayerRuntime,
    RefreshShopTableEvent, SaveData, SaveNowEvent, SfxEvent, StageMechanics, UiState,
    ZoneChangeEvent,
};

#[derive(Component)]
pub struct MainCamera3d;

#[cfg_attr(target_os = "android", bevy_main)]
pub fn main() {
    let mut app = App::new();

    app.insert_resource(ClearColor(Color::srgb(0.08, 0.05, 0.04)))
        .add_plugins(
            DefaultPlugins
                .set(ImagePlugin::default_nearest())
                .set(WindowPlugin {
                    primary_window: Some(Window {
                        title: "Desert Old Man (D O M) v0.5-beta-rust".to_string(),
                        mode: if cfg!(target_os = "android") {
                            WindowMode::BorderlessFullscreen(MonitorSelection::Primary)
                        } else {
                            WindowMode::Windowed
                        },
                        resolution: (1280.0_f32, 720.0_f32).into(),
                        present_mode: PresentMode::AutoVsync,
                        resizable: true,
                        ..default()
                    }),
                    ..default()
                }),
        )
        .init_state::<AppMode>()
        .insert_resource(GameDatabase::load_embedded())
        .insert_resource(SaveData::default())
        .insert_resource(UiState {
            new_hero_name: "Ông Lão".to_string(),
            new_shop_name: "Tiệm Gió Cát".to_string(),
            new_dog_name: "Bụi".to_string(),
            ..default()
        })
        .insert_resource(InputState::default())
        .insert_resource(PlayerRuntime::default())
        .insert_resource(StageMechanics::default())
        .insert_resource(CinematicState::default())
        .add_event::<ZoneChangeEvent>()
        .add_event::<SfxEvent>()
        .add_event::<NarrationDuckEvent>()
        .add_event::<BossIntroEvent>()
        .add_event::<RefreshShopTableEvent>()
        .add_event::<SaveNowEvent>()
        .add_systems(Startup, spawn_main_camera)
        .add_plugins((
            AssetsPlugin,
            SavePlugin,
            AudioPlugin,
            InputPlugin,
            CinematicPlugin,
            IntroCutscenePlugin,
            WorldPlugin,
            WorldMapPlugin,
            CombatPlugin,
            ShopPlugin,
            QuestPlugin,
            UiPlugin,
        ));

    app.run();
}

fn spawn_main_camera(mut commands: Commands) {
    commands.spawn((
        MainCamera3d,
        Camera3d::default(),
        Camera {
            hdr: true,
            ..default()
        },
        Tonemapping::TonyMcMapface,
        Bloom {
            intensity: 0.14,
            low_frequency_boost: 0.35,
            high_pass_frequency: 1.0,
            ..default()
        },
        Msaa::Off,
        Projection::Perspective(PerspectiveProjection {
            fov: 38.0_f32.to_radians(),
            near: 1.0,
            far: 4000.0,
            ..default()
        }),
        Transform::from_xyz(0.0, -260.0, 960.0).looking_at(Vec3::ZERO, Vec3::Y),
    ));
}
