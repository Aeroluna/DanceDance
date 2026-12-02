# DanceDance

Dance with your friends!

## Features:

 - Syncing animations with your friends
 - Playing animations from data (infinite animations!)
 - Sharing animations between players (only one person needs the animation for everyone to join)
 - An action wheel for selecting animations

## Credits:

 - [zlib](https://safeteewow.github.io/LibDeflate/source/LibDeflate.lua.html) (heavily modified)
 - [ping++ by NotAModerator](https://github.com/NotAModerator/pingpp/tree/main) (slightly modified)

## Installation:

All config is set in `dancedance/config.lua`

Your .bbmodel must have a root that your model is parented to. This allows for DanceDance to move your character around and lock it for group animations. This is separate from any parts used in animation.

If you have SillyPlugin installed, it will also be used to move your actual position.

```
 └─ dancedance_root
    └─ root
      ├─ Head
      ├─ Body
      ├─ LeftArm
      ├─ RightArm
      ├─ LeftLeg
      └─ RightLeg
```

## Usage

Joining another player's animation is as simple as walking up to them and pressing `G` (or whatever your keybind is). Pressing `G` again will stop your current animation.

The UI can be accessed by requiring `ui` and calling `createAction`.
Example:

```lua
local ui = require("dancedance.ui")
local page = action_wheel:newPage()
page:setAction(-1, ui:createAction())
```

Animations are loaded from `.json` files in the `data/DanceDance` directory by default.

## Creating Animations

By default, the encoder is left out of the main folder and zlib is heavily stripped to save on file space. When building animations, move `extras/encoder.lua` to `dancedance/encoder.lua` and the unmodified `extras/zlib.lua` to `libs/zlib.lua`.

See `encoder.lua` for further instructions. Just as a warning, Bezier interpolation takes a lot of render instructions!
