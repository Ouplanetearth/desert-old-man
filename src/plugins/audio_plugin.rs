use bevy::audio::Volume;
use bevy::prelude::*;

use crate::plugins::assets_plugin::GameAssets;
use crate::state::{NarrationDuckEvent, SfxEvent, UiState};

#[derive(Component)]
pub struct AmbientWindTrack;

#[derive(Component)]
pub struct AmbientMusicTrack;

#[derive(Resource)]
pub struct AudioDuckState {
    pub ducked: bool,
    pub wind_vol: f32,
    pub music_vol: f32,
}

impl Default for AudioDuckState {
    fn default() -> Self {
        Self {
            ducked: false,
            wind_vol: 0.35,
            music_vol: 0.25,
        }
    }
}

pub struct AudioPlugin;

impl Plugin for AudioPlugin {
    fn build(&self, app: &mut App) {
        app.insert_resource(AudioDuckState::default())
            .add_systems(Startup, spawn_ambient_loops.after(crate::spawn_main_camera))
            .add_systems(Update, (play_sfx_events, handle_duck_events, update_duck_volumes));
    }
}

fn spawn_ambient_loops(mut commands: Commands, assets: Res<GameAssets>) {
    commands.spawn((
        AmbientWindTrack,
        AudioPlayer::new(assets.music_wind.clone()),
        PlaybackSettings::LOOP.with_volume(Volume::new(0.32)),
    ));
    commands.spawn((
        AmbientMusicTrack,
        AudioPlayer::new(assets.music_desert.clone()),
        PlaybackSettings::LOOP.with_volume(Volume::new(0.22)),
    ));
}

fn play_sfx_events(
    mut commands: Commands,
    mut events: EventReader<SfxEvent>,
    assets: Res<GameAssets>,
    ui: Res<UiState>,
) {
    if ui.mute_audio {
        events.clear();
        return;
    }
    for ev in events.read() {
        if let Some(handle) = assets.sfx.get(ev.0) {
            commands.spawn((
                AudioPlayer::new(handle.clone()),
                PlaybackSettings::DESPAWN.with_volume(Volume::new(0.75)),
            ));
        }
    }
}

fn handle_duck_events(
    mut events: EventReader<NarrationDuckEvent>,
    mut duck: ResMut<AudioDuckState>,
) {
    for ev in events.read() {
        duck.ducked = ev.0;
    }
}

fn update_duck_volumes(
    time: Res<Time>,
    ui: Res<UiState>,
    mut duck: ResMut<AudioDuckState>,
    mut wind_q: Query<&mut AudioSink, (With<AmbientWindTrack>, Without<AmbientMusicTrack>)>,
    mut mus_q: Query<&mut AudioSink, (With<AmbientMusicTrack>, Without<AmbientWindTrack>)>,
) {
    let dt = time.delta_secs();
    // Audio ducking -10dB (~0.316x) when narrator speaks
    let (target_wind, target_music) = if ui.mute_audio {
        (0.0, 0.0)
    } else if duck.ducked {
        (0.11, 0.06)
    } else {
        (0.34, 0.24)
    };
    duck.wind_vol += (target_wind - duck.wind_vol) * (dt * 4.5).min(1.0);
    duck.music_vol += (target_music - duck.music_vol) * (dt * 4.0).min(1.0);

    for mut sink in &mut wind_q {
        sink.set_volume(duck.wind_vol);
    }
    for mut sink in &mut mus_q {
        sink.set_volume(duck.music_vol);
    }
}
