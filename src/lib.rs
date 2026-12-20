#[cfg(not(target_os = "android"))]
use bevy::core_pipeline::bloom::Bloom;
use bevy::core_pipeline::tonemapping::Tonemapping;
use bevy::log::{Level, LogPlugin};
use bevy::prelude::*;
#[cfg(not(target_os = "android"))]
use bevy::window::WindowMode;
use bevy::window::PresentMode;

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
    #[cfg(target_os = "android")]
    {
        let prev_hook = std::panic::take_hook();
        std::panic::set_hook(Box::new(move |info| {
            bevy::log::error!("PANIC: {info}");
            prev_hook(info);
        }));
    }

    let mut app = App::new();

    #[cfg(target_os = "android")]
    let primary_window = Window {
        title: "Desert Old Man (D O M) v0.5.1-beta-rust".to_string(),
        resizable: false,
        present_mode: PresentMode::AutoVsync,
        ..default()
    };

    #[cfg(not(target_os = "android"))]
    let primary_window = Window {
        title: "Desert Old Man (D O M) v0.5.1-beta-rust".to_string(),
        mode: WindowMode::Windowed,
        resolution: (1280.0_f32, 720.0_f32).into(),
        present_mode: PresentMode::AutoVsync,
        resizable: true,
        ..default()
    };

    app.insert_resource(ClearColor(Color::srgb(0.08, 0.05, 0.04)))
        .add_plugins(
            DefaultPlugins
                .set(LogPlugin {
                    level: Level::INFO,
                    filter: "wgpu=warn,naga=warn,bevy_render=info,desert_old_man=debug".to_string(),
                    ..default()
                })
                .set(ImagePlugin::default_nearest())
                .set(WindowPlugin {
                    primary_window: Some(primary_window),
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
    #[cfg(target_os = "android")]
    commands.spawn((
        MainCamera3d,
        Camera3d::default(),
        Camera {
            hdr: false,
            ..default()
        },
        Tonemapping::ReinhardLuminance,
        Msaa::Off,
        Projection::Perspective(PerspectiveProjection {
            fov: 38.0_f32.to_radians(),
            near: 1.0,
            far: 4000.0,
            ..default()
        }),
        Transform::from_xyz(0.0, -260.0, 960.0).looking_at(Vec3::ZERO, Vec3::Y),
    ));

    #[cfg(not(target_os = "android"))]
    commands.spawn((
        MainCamera3d,
        Camera3d::default(),
        Camera {
            hdr: true,
            ..default()
        },
        Tonemapping::ReinhardLuminance,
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
