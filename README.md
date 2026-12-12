# Sonic 2 Remake — Mobile Prototype (Godot 4)

A playable Sonic-style speed platformer for Android, built on the open-source
[MoonCast](https://github.com/Moonlight-Team/MoonCast) 360° physics engine.
One act with slopes and a loop, springs, badniks, rings (with scatter on
damage), a goal sign and semi-transparent touch controls.

## Run locally

Engine: **Godot 4.4.1** (GL Compatibility renderer). Open `project.godot` and
press F5, or headless:

```bash
godot --headless --path . --import
godot --headless --path . --quit-after 300        # boot check
godot --headless --fixed-fps 60 --path . res://Game/tools/SmokeTest.tscn
```

The smoke test drives the player through the level, teleports into the spring,
badnik, loop and goal, and exits with `[SMOKE] PASS` (code 0) or `FAIL` (code 1).

## Android APK via GitHub Actions

`.github/workflows/build.yml` builds a debug APK in the cloud on every push to
`main` (and on pull requests / manual dispatch) using
`barichello/godot-ci:4.4.1`. No local Android SDK or export templates are
needed:

1. Push the repository to GitHub.
2. Open **Actions → Build Android APK**.
3. Download the `sonic2-remake-debug-apk` artifact.

The job imports the project, runs the headless smoke test, then exports the
committed `export_presets.cfg` preset **Android Debug** (arm64-v8a +
armeabi-v7a, package `com.example.sonic2remake`). Debug signing uses the debug
keystore that ships with the CI image; release signing keys are not committed.

## Controls (touch)

| Button | Action |
| --- | --- |
| `<` / `>` | run left / right (`left`, `right`) |
| `ROLL` | roll and charge a spindash (`down`) |
| `A` | jump (`a`) |

Keyboard follows the MoonCast demo bindings (arrows, `A`/jump, `S`/roll).

## Credits and licensing

* Engine, physics, Sonic sprites, level tiles and sound effects come from
  MoonCast (MIT) and its bundled Sonic 2 demo assets.
* Badnik, spring and goal flag art: Kenney (CC0), see
  `Game/assets/kenney/LICENSE.txt`.
* Sonic the Hedgehog is a trademark of SEGA. This is a non-commercial fan
  prototype; do not ship it as an official product. Verify asset rights before
  any public release.

---

# MoonCast Engine (upstream)

#### A 2D and 3D Sonic physics engine for Godot 4, aiming to be modular, robust, and easy to use. 

![logo](https://github.com/Moonlight-Team/MoonCast/blob/main/mooncastlogo.svg)

#### DISCLAIMER: THIS SOFTWARE IS IN A PRE-RELEASE STATE AND IS SUBJECT TO POTENTIALLY LARGE AND BACKWARDS COMPATIBILITY BREAKING CHANGES DURING DEVELOPMENT

[Discord Server](https://discord.gg/EdVgkaaxzH)

## Features:
* Seperate physics state implemented as a custom Resource type for easily making customized player node implementations.
* Pre-made 2D and 3D player node types:
  * Vector based velocity systems that supports any direction of gravity.
  * Tight and complementary integration into Godot's physics engines
  * Easy to use script API for adding and extending player abilities in a modular way.
  * Simple player Node setup similar to CharacterBody2D and CharacterBody3D, without any scene inheritance or hard-coded Node paths.
  * Configurable animation wrapper system that allows for code executed in tandem with specific animations.
* A framework of commonly used and useful game objects, that are simple and configurable

## Overview:

MoonCast uses a physics state, currently stored in `MoonCastPhysicsTable`, which is a custom Resource type. This handles the state and *generic* calculations of physics. This Resource type is then used in *implementations* of the player, of which MoonCast has two: `MoonCastPlayer2D` and `MoonCastPlayer3D`, which are for 2D and 3D respectively. This system allows for seamlessly matching physics behavior between 2D and 3D, as well as the ability for users to write custom player nodes that can still utilize the same underlying physics calculations.

The MoonCast physics state handles the the following systems:
* Ground state 
  * Walking/running (including slope calculations)
  * Rolling
  * Jumping
* Air state
  * Movement
  * Gravity
  * Air drag
* Determining which animations to be played

The player implementation classes, `MoonCastPlayer2D` and `MoonCastPlayer3D`, are the custom `CharacterBody`-based classes with which player nodes are built. On their own, they contain the code for:
* Polling player input.
* The `MoonCastAbility` system.
* The `MoonCastAnimation` system.
* Playing sound effects

**Intentionally, no other abilities, including spindashing, super forms, the drop dash, etc, are included in these base `MoonCastPlayer` classes.**

For those, MoonCast has a `MoonCastAbility` system. Inheriting instances of this `Node`-based class are added as children of a `MoonCastPlayer2D`/`MoonCastPlayer3D` node. This class provides several virtual function overrides called during various events in the physics processes of the player, while still having the access to the full scope of Godot Engine, allowing for near infinite and easy to configure runtime code additions to the character to which they are children of. 

Additionally, MoonCast also implements its own `MoonCastAnimation` resource used as a wrapper for all animations in the MoonCastPlayer implementations. This wrapper includes parameters for animation playback speed, customizing rotation parameters, and defining a custom collision shape that will be active during the animation, as well as other extendability options.

## Using MoonCast In Your Projects:

To add MoonCast to your project, simply copy the `MoonCast/` folder the root of your Godot 4.4+ project. 

Most information pertaining to specifics of the engine, such as the use of variables or functions, can be viewed within the Godot editor, via the in-engine (Class Reference) docs.

Furthermore, in `addons/`, there is a Godot editor plugin that adds a `MoonCast Docs` main screen to your editor, which contains supplementary information about things not described in the Godot Class Reference documentation, such as more detailed explanations of MoonCast's systems, and how to perform basic setup of player nodes. This plugin is entirely optional and can be removed or disabled if not needed, and you do *not* need this plugin to have the documentation that shows up natively in Godot's documentation system.

## The MoonCast Demo:

In this repository, under the `Demo/` folder, is a demo for MoonCast, demonstrating a basic 2D and basic 3D utilization of the engine. Also in this repo is a `Framework/` folder, which has a lot of extra files that will be useful for those looking for "framework-like" things, like pre-made objects. __*Nothing in the framework or demo is required for MoonCast Engine to function, and is merely provided for example and convenience.*__

The scripts/code of the demo are licensed under the same license as MoonCast Engine (MIT), and require no further crediting then that of MoonCast itself. 

The sprites, tiles, audio, etc. of the demo are **NOT** licensed under the same license as the code. Please refrain from using those in your project without getting explicit prior permission from the Moonlight Team.

The one exception is the splash video found in `video/`, which can be used as an option for crediting MoonCast.

## Credits:
### MoonCast Engine:
* The [Sonic Retro Sonic Physics Guide](https://info.sonicretro.org/Sonic_Physics_Guide), for a LOT (and I mean a **LOT**) of physics behavior referencing. 
* [Flow Engine (and by extension, coderman64)](https://github.com/coderman64/flow-engine/tree/godot-4): Some code used as a basis for the legacy 2D engine physics, as well as general inspiration on project organization.
* [Hyper Framework (and by extension, Time209)](https://github.com/Time-rgb-dev): A reference for the handling of certain things in the 3D portion of the Engine, and also inspiration for the general 2nd iteration of the Engine's internal design.
* [Sonic Worlds Next](https://github.com/Techokami/SonicWorldsNext): Motivation for the creation of this engine, and the derivation of some ideas/concepts (such as the physics tables).
* [Godot Engine](https://github.com/godotengine/godot): Being an excellent basis for projects like this.
* Sonic Moonlight: The fangame that served as a catalyst for this engine to come into fruition.
* [KlashiCola](https://github.com/Klashicola): Engine assets, programming.
* [c08oprkiua](https://github.com/c08oprkiua): Main programmer.
* [GhoulX](https://github.com/Ghoul-webp): Editor icons, tweaked spindash speeds.
* [FrostyFoxTeals](https://github.com/Real-FrostyFoxTeals): Playtesting.
### Demo/Framework:
* [KlashiCola](https://github.com/Klashicola): 3D modeling.
* [SS](https://github.com/SS-SoStupid): Sonic sprites, level art, 3D modeling.
* .[GhoulX](https://github.com/Ghoul-webp) Concept Art, promotional art.
* [FrostyFoxTeals](https://github.com/Real-FrostyFoxTeals): Playtesting, level design.
* [c08oprkiua](https://github.com/c08oprkiua): Level design, ability programmer.
