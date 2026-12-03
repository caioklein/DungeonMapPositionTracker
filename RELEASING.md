# Releasing Dungeon Map Position Tracker

## CurseForge listing

**Summary**

> Live 2D and 3D dungeon and raid maps with player tracking, stair links, boss routes, and loot for WoW Forever.

Use **World of Warcraft**, class **Addons**, and category **Map & Minimap**. For a manual upload, select game version **1.60.1** under **Forever** and choose the **Release** file type. The full description can use the features and installation sections of the README. Include the map artwork credits. The project can link to the GitHub repository for source and issues. [Create a project](https://authors.curseforge.com/#/projects/create/choose-game) · [Submission guide](https://support.curseforge.com/support/solutions/articles/9000197241-creating-and-submitting-a-project)

## Enable automatic uploads

Once the CurseForge project exists, open the GitHub repository's **Settings → Secrets and variables → Actions**. Add its numeric project ID as a repository variable named `CURSEFORGE_PROJECT_ID`. Generate a CurseForge upload token and store it as a repository secret named `CF_API_TOKEN`. [GitHub Actions settings](https://github.com/caioklein/DungeonMapPositionTracker/settings/secrets/actions) · [CurseForge API tokens](https://authors.curseforge.com/#/api-tokens)

## Publish a version

Update `## Version` in `DungeonMapPositionTracker.toc` and the first entry in `CHANGELOG.md`. Commit and push the changes. An annotated tag with the matching version starts the release. For example, after setting the version to `1.0.1`:

```sh
git tag -a v1.0.1 -m "Dungeon Map Position Tracker 1.0.1"
git push origin v1.0.1
```

GitHub Actions runs BigWigs Packager and attaches the addon ZIP to the GitHub release. When both CurseForge settings are present, the same job uploads the ZIP to that project for review. BigWigs Packager reads `## Interface: 16001` from the TOC to select Forever **1.60.1**. [Release workflow](https://github.com/caioklein/DungeonMapPositionTracker/actions/workflows/release.yml) · [BigWigs Packager](https://github.com/BigWigsMods/packager)
