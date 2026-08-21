# QuestCompleteOnlySound

QuestCompleteOnlySound is a tiny World of Warcraft addon that plays a custom sound when a quest's objectives are completed.

It does only one thing automatically: when a quest changes from incomplete to complete, it plays `QuestComple_Sound.ogg`.

## Features

- Plays a custom OGG sound when a quest is completed
- Includes `/qcos soundtesting` to test the sound manually
- Includes `/qcos help` to show available commands
- No settings
- No automatic chat messages
- No UI changes
- Does not modify the quest tracker
- Does not add, remove, or track quests
- Lightweight and simple

## Installation

1. Download the addon ZIP.
2. Extract it into your World of Warcraft AddOns folder.
3. Make sure the final folder is named:

```text
QuestCompleteOnlySound
```

The folder should contain:

```text
QuestCompleteOnlySound.toc
QuestCompleteOnlySound.lua
QuestComple_Sound.ogg
```

## Notes

The sound plays only after the addon has seen a quest go from incomplete to complete. It should not play when accepting a quest.

Available slash commands:

```text
/qcos soundtesting
/qcos help
```

`/qcos soundtesting` plays the sound manually so you can test that the OGG file is working.

`/qcos help` shows the available commands in chat.

The addon is designed for Retail World of Warcraft.
