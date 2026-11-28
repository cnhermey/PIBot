# PIBot (v0.2.1)

Power Infusion is best when a caster has their own cooldown up. PIBot watches your group and shows you who to give it to, right now. It never casts anything for you: you still press Power Infusion yourself.

- **Group frames glow.** When a mage, shaman, warlock, druid or priest in your group has a big cooldown up (Combustion, Elemental Mastery, Berserking, caster trinkets like Talisman of Ephemeral Power or Zandalarian Hero Charm, and Rage of the Farseer if you tick it), their raid or party frame gets a gold border. It works in combat: the game itself draws it.
- **Arcane Power warning.** Power Infusion doesn't stack with Arcane Power. A mage with Arcane Power up gets a red X on their frame instead.
- **Only when it's ready.** After you cast Power Infusion the glows go away until it's ready again (3 minutes). "Show early" brings them back a few seconds before.
- **Alert.** When your focus (and the top 5 names on your list) uses a watched cooldown, its icon and countdown show near the middle of the screen with their name, plus the raid warning sound. Move it with `/pib move`.
- **Whispers.** In a group, a whisper asks for Power Infusion: the sender's frame glows and the alert says "<name> wants Power Infusion". If the game hides who whispered, it goes to the first name on your list who is in the group.
- **Priority list.** One name per line. Used for alerts, for "Only my listed players", and for whispers the addon can't read.
- **Focus reminder.** In a dungeon or raid with no friendly focus, a small dialog offers a "Focus target" button.
- **Learns what Forever has.** Many classic spell IDs are different or missing on Forever. PIBot checks every listed spell against the game, learns new IDs from group members' buffs, and remembers new short self-buffs casters use ("Seen in your group") so you can tick them and watch them too.
- **Settings** in Esc → Options → AddOns → PIBot (or `/pib`).

PIBot runs on priests who know Power Infusion (Discipline talent). On other characters it stays quiet unless you turn on Demo mode.

### Looks like Blizzard's UI
- The glow is the border Blizzard's raid frames use for aggro, tinted gold. The Arcane Power mark is the loot window's red Pass X.
- The alert is a spell icon with Blizzard's gold action-button border and the game's own countdown.
- The focus reminder is a standard dialog box with Blizzard buttons. The settings page uses Blizzard checkboxes, sliders and buttons.
- Chat messages look like system messages, with a short "PIBot:" prefix.

### Combat and secret values
- In combat Forever hides which buff is which from addons. PIBot never reads buffs in combat: it hands the spell IDs to the game's aura containers, and the game shows the glow and the alert icon while a matching buff is up.
- The cooldown API can be hidden in combat too, so PIBot times Power Infusion from your own cast (3 minutes) and checks the real cooldown out of combat.
- Group frames don't accept new parts in combat, so frames that appear mid-fight get their glow when combat ends.
- Learning (new IDs, seen cooldowns) only happens out of combat. Units whose buffs changed during a fight are read right after it, while 15-20 second buffs are often still up. The surest way: ask your casters to use their cooldowns once out of combat.
- The focus sound is played by the game itself, so it can also play while Power Infusion is on cooldown.

### Works with
- Blizzard's raid-style party and raid frames.
- EllesmereUI Raid Frames.

## Install
1. Copy the `PIBot` folder to `World of Warcraft\_forever_\Interface\AddOns\`.
   **Copy the folder; don't symlink it.** On Forever, a symlinked addon folder silently resets its SavedVariables.
2. Restart the game, or `/reload` if it's already running, and enable the addon on the character screen.
3. The TOC says `## Interface: 16001`. If the addon shows as out of date, check the real number with
   `/run print(select(4, GetBuildInfo()))` and update the TOC line.

## First in-game test (solo)
1. On your priest, type `/pib probe`. The "Power Infusion:" line should say `knows true` and `on true`.
2. Type `/pib test`: your frame (or your player frame when solo) glows for a few seconds and the alert shows.
3. Type `/pib move`, drag the blue box where you want the alert, then `/pib lock`.
4. Type `/pib whisper`: a test whisper request.
5. Turn on **Watch myself** in the settings. If you're a Troll, use Berserking: your own frame should glow for real (you need a party or raid frame showing yourself).
6. Cast Power Infusion on someone: the glows go away, and `/pib probe` shows about 3:00 left.
7. In a group with casters, ask them to use a cooldown out of combat. Their frame should glow, and `/pib probe` shows the spell under "On Forever" or "Learned".
8. Type `/pib probe` and send the output.

## Commands
- `/pib` or `/pibot`: open the settings
- `/pib test`: test glow and alert
- `/pib whisper`: test a whisper request
- `/pib demo`: demo mode on or off (any character)
- `/pib move`, `/pib lock`: move the alert, then lock it
- `/pib focus`: show the focus reminder
- `/pib seen`: new cooldowns seen in your group
- `/pib on`, `/pib off`: turn it on or off
- `/pib probe`: developer report (APIs, Power Infusion state, aura containers, group frames found, which spells exist on Forever, learned and seen cooldowns, whispers, errors)

## How it works
| File | Role |
|---|---|
| `Util.lua` | Helpers: secret-value guards, safe API calls, chat output, timers, combat queue, name matching |
| `Core.lua` | Event frame, internal message bus, SavedVariables (`PIBotDB`) |
| `UI_Common.lua` | Blizzard colors, icon and sounds |
| `Spells.lua` | Power Infusion and the watch list; checks which IDs exist on this client; learns IDs by name and new "seen" cooldowns from group buffs out of combat |
| `State.lua` | On/off (priest who knows Power Infusion) and ready/cooldown, timed from your own cast and corrected out of combat |
| `Frames.lua` | Finds visible Blizzard and EllesmereUI group frames and their units; post-hooks unit changes |
| `Glow.lua` | The gold border and the Arcane Power mark |
| `Tracker.lua` | Per group frame: our host frame and aura containers (watched IDs, Arcane Power) that the game shows while the buff is up; whisper glow |
| `Alerts.lua` | The movable alert: aura containers for your focus and listed players; whisper and test alert; focus aura sound |
| `Whispers.lua` | Whisper requests: sender matching, priority-list fallback, timeout |
| `FocusReminder.lua` | The "set a focus" dialog with a secure Focus target button |
| `Options.lua` | Settings page in Esc → Options → AddOns, through one setter (`ns.Options:Set`) |
| `Demo.lua` | Test glow, test whisper, demo mode |
| `Commands.lua` | `/pib` and the `/pib probe` report |

The watch list is `S.WATCH` at the top of `Spells.lua`.

## Needs in-game verification
- That `CustomAuraContainerTemplate` containers work on group frames' units (party1, raid5), not just "player", and that `SetUnit` can be called again when a frame gets a new unit. Probe: "Aura containers" line, engine buttons count, tracker errors.
- Which watched spells exist on Forever and their IDs. Probe: "On Forever", "Learned" and "Not found" lines. Combustion's buff may be 11129 or 28682.
- That Power Infusion is spell 10060 here and `UNIT_SPELLCAST_SUCCEEDED` gives its ID for your own cast. Probe: "Casts seen".
- That `C_Spell.GetSpellCooldown` is readable out of combat. Probe: "cooldown reads" goes up.
- That aura data (name, spellId, duration, sourceUnit) of group members is readable out of combat, so learning works. Probe: "buff scans", "seen cooldowns".
- That `CHAT_MSG_WHISPER` text and sender are readable (or secret). Probe: "Whispers: heard · secret".
- That `C_UnitAuras.AddAuraSound` exists and takes the raid warning sound. Probe: "aura sounds".
- That the Raid-FrameHighlights texture and its aggro texture coordinates look right on Forever's raid frames.
- That EllesmereUI's group headers are still named `ERFGroupHeader1-8`, `ERFFlatHeader`, `ERFPartyHeader`. Probe: "Group frames: EllesmereUI n".
- That the secure "Focus target" button works with one click (it listens to both key down and key up).
