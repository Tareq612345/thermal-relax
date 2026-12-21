# Release checklist

Work through this before every tag. The workflow checks the first four items and fails the run if any of them is out of step.

1. Bump `version` and `versionCode` in `module.prop`. `versionCode` always goes up by one, never down and never stays the same.
2. Add the entry at the top of `CHANGELOG.md`.
3. Update `update.json`: `version` and `versionCode` to match `module.prop`, `zipUrl` to the new tag's asset, and leave `changelog` pointing at `CHANGELOG.md` on main.
4. Commit all of it to `main` before tagging, so the raw `update.json` the managers read is already the new one when the release goes out.
5. Tag `vX.Y` and publish the release with the built zip attached. The workflow builds `Thermal-Relax-<tag>.zip` from the tag and attaches it.
6. Open the release page and check the asset is there and downloads.
7. Open the raw `update.json` URL and check it serves the new `versionCode`.
8. Install the release on a device and confirm the module card shows the new version.

The update button only appears for people already on a build that has `updateJson` in its `module.prop`. Builds before v1.2 do not, so those users update by hand once.
