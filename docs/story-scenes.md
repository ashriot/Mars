# Writing story scenes

Cutscenes are plain text inside a `StoryScript` resource in
`data/story/scenes/`. Open one in Godot and edit its **Text** field, or edit the
`.tres` file directly. In the raw file, write a double quote as `\"`.

```text
# A comment. Blank lines are ignored.
@wake street
@show asher left
ASHER: ...Ow.
(Narration goes in brackets.)
@name echo ???
@show echo right
ECHO: Can you stand?
```

| Command | What it does |
|---|---|
| `@black` | Cuts to black |
| `@wake street` | Opens on a background out of a blur, like eyes opening |
| `@background street` | Cuts straight to a background |
| `@show asher left` | Brings a character in on the `left` or `right` |
| `@hide asher` | Fades a character out |
| `@name echo ???` | Changes the name shown for a character from here on |
| `@sfx pistol` | Plays a sound from `AudioManager` |
| `@shake` | Shakes the characters, respecting the shake setting |

Mistakes are reported with their line number, and an automated test checks every
scene in the folder.

## Swapping in final art

- **Backgrounds:** each is one file in `data/story/backgrounds/`. Point it at the
  new image and every scene using it updates. The current street image is a
  placeholder, cropped to hide its dark side bands; reset the region for new art.
- **Portraits:** set `portrait` for the character in `src/story/story_cast.gd`.
  Until then they appear as a silhouette in their colour. Draw portraits at 3:4,
  facing right; the game mirrors them on the right-hand side.

## Playing a scene

The Alleyway opening plays after **New Game**. To preview any scene alone, open
`src/story/story_scene.tscn`, set **Script Resource**, and press F6.
