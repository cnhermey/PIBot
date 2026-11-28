# CurseForge listing for PIBot

Copy these into the CurseForge project form (Author Console → Create Project).

- **Name:** PIBot
- **Game / flavor:** World of Warcraft → Forever
- **Summary** (one line): Know exactly when to cast Power Infusion in WoW: Forever: your group's frames glow gold while a caster has a big cooldown up, even in combat.
- **Main category:** Combat
- **Extra categories:** Healer, Unit Frames, Buffs & Debuffs
- **License:** All Rights Reserved (matches LICENSE)
- **Logo:** `.github/curseforge-logo.png` (400×400)
- **Source / issues:** https://github.com/cnhermey/PIBot

## Description (Markdown)

**PIBot** helps Discipline priests in WoW: Forever time **Power Infusion**. Power Infusion is best when a caster already has their own cooldown up, so PIBot watches your group and shows you who to give it to, right now.

PIBot never casts anything for you: you still press Power Infusion yourself.

### Group frames glow
When a mage, shaman, warlock, druid or priest in your group has a big cooldown up (Combustion, Elemental Mastery, Berserking, or a caster trinket like Talisman of Ephemeral Power or Zandalarian Hero Charm; Rage of the Farseer if you tick it), their raid or party frame gets a gold border. It works in combat: the game itself draws it.

### Arcane Power warning
Power Infusion doesn't stack with Arcane Power. A mage with Arcane Power up gets a red X on their frame instead of a glow.

### Only when it's ready
After you cast Power Infusion the glows go away until it's ready again (3 minutes). "Show early" can bring them back a few seconds before.

### Alert
When your focus, or one of the top names on your list, uses a cooldown, its icon and countdown show near the middle of the screen with their name, plus the raid warning sound. Drag it wherever you like.

### Whispers
In a group, a whisper asks for Power Infusion: the sender's frame glows and the alert shows their name. If the game hides who whispered, it goes to the first name on your list who is in the group.

### Priority list
Add your casters, one name per line. Use it for alerts, to glow only your listed players, and for whispers. Tanks and healers can be skipped.

### Focus reminder
In a dungeon or raid with no friendly focus, a small dialog offers a "Focus target" button.

### Learns what Forever has
Many spells are numbered differently on Forever, or don't exist. PIBot checks every listed cooldown against the game, learns new spell IDs from your group's buffs, and remembers new short cooldowns your casters use ("Seen in your group") so you can tick them and watch them too.

### Looks like Blizzard's UI
The glow is the border Blizzard's raid frames use, tinted gold. The alert uses the game's own icon and countdown with a gold action-button border, and the settings use Blizzard's checkboxes and sliders.

### Works with
Blizzard's raid-style party and raid frames, and EllesmereUI Raid Frames.

### Commands
- `/pib`: settings
- `/pib test`: test the glow and the alert
- `/pib whisper`: test a whisper request
- `/pib demo`: see everything on any character
- `/pib move`, `/pib lock`: move the alert
- `/pib seen`: new cooldowns seen in your group
- `/pib probe`: a report to paste into bug reports

Bug reports and ideas: https://github.com/cnhermey/PIBot/issues
