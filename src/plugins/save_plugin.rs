use bevy::prelude::*;
use std::fs;
use std::path::PathBuf;

use crate::state::{SaveData, SaveNowEvent};

#[derive(Resource)]
pub struct SaveAvailability {
    pub has_existing_save: bool,
    pub path: PathBuf,
}

pub struct SavePlugin;

impl Plugin for SavePlugin {
    fn build(&self, app: &mut App) {
        let path = resolve_save_path();
        let has_existing_save = path.exists();
        app.insert_resource(SaveAvailability {
            has_existing_save,
            path,
        })
        .add_systems(Startup, load_on_startup)
        .add_systems(Update, handle_save_events);
    }
}

fn resolve_save_path() -> PathBuf {
    #[cfg(target_os = "android")]
    {
        for base in [
            "/data/user/0/com.phatnguyen.desertoldman/files",
            "/data/data/com.phatnguyen.desertoldman/files",
        ] {
            let dir = PathBuf::from(base);
            if fs::create_dir_all(&dir).is_ok() {
                return dir.join("dom_save_v5.json");
            }
        }
        warn!("Could not create Android internal files dir; falling back to relative save path");
    }
    if let Ok(home) = std::env::var("HOME") {
        let dir = PathBuf::from(home).join(".desert_old_man");
        let _ = fs::create_dir_all(&dir);
        return dir.join("dom_save_v5.json");
    }
    PathBuf::from("dom_save_v5.json")
}

fn load_on_startup(mut save: ResMut<SaveData>, mut avail: ResMut<SaveAvailability>) {
    if avail.path.exists() {
        if let Ok(text) = fs::read_to_string(&avail.path) {
            if let Ok(parsed) = serde_json::from_str::<SaveData>(&text) {
                *save = parsed;
                avail.has_existing_save = true;
            }
        }
    }
}

fn handle_save_events(
    mut ev: EventReader<SaveNowEvent>,
    save: Res<SaveData>,
    mut avail: ResMut<SaveAvailability>,
) {
    if ev.is_empty() {
        return;
    }
    ev.clear();
    if let Some(parent) = avail.path.parent() {
        let _ = fs::create_dir_all(parent);
    }
    if let Ok(json) = serde_json::to_string_pretty(&*save) {
        match fs::write(&avail.path, json) {
            Ok(()) => avail.has_existing_save = true,
            Err(err) => warn!("Failed to write save file {:?}: {err}", avail.path),
        }
    }
}
