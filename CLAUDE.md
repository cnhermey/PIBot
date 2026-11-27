# PIBot

WoW: Forever addon by cnhermey (CurseForge project 1835840): glows group frames when casters pop
cooldowns so a Discipline priest knows when to cast Power Infusion.
Player's install: `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\PIBot\`.
Follow the `wow-forever-addon-dev` skill's conventions.

Inspired by the retail addon PI Helper (by squided, all rights reserved).
None of its code is used: PIBot is written from scratch. Keep it that way.

## Releasing (automatic)

Every update ships as a release, and GitHub builds it, not Claude: sessions
can't create releases or push tags.

1. Bump `## Version: X.Y.Z` in `PIBot.toc` and the README title
   `# PIBot (vX.Y.Z)` (patch for fixes, minor for features).
2. Add `## X.Y.Z (YYYY-MM-DD)` at the top of `CHANGELOG.md` with bullets
   written for players. This section becomes the release notes.
3. Commit and push to `main`. `.github/workflows/release.yml` then zips the
   addon as `PIBot/` and creates release `vX.Y.Z` with `PIBot-vX.Y.Z.zip`.
   It skips a version that already has a release.
4. Copy the changed files into the player's AddOns folder too, as usual.

After pushing, check the run:
`gh api repos/cnhermey/PIBot/actions/runs --jq '.workflow_runs[0] | {status, conclusion, html_url}'`
and the release: `gh api repos/cnhermey/PIBot/releases/latest --jq '{tag_name, html_url}'`.

The same workflow uploads the zip to CurseForge (Forever, game version
1.60.1) once `CF_API_KEY` is a repository secret and PIBot.toc has
`## X-Curse-Project-ID: <id>`; until then that step skips. Listing text
and logo: `.github/curseforge.md`, `.github/curseforge-logo.png`.

Files that shouldn't be in the zip go in `.gitattributes` as `export-ignore`.
