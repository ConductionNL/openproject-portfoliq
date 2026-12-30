# Changelog

All notable changes to the plugin. The numbers follow [semantic versioning](https://semver.org/); until 1.0 a minor version may change what an administrator sees.

## Unreleased

- The planniq plugin, built by Gina, brought in with its full history as the starting point of this repository. It still carries the name planniq (gem, engine, tables); the rename to portfoliq is a story under epic #2.
- OpenSpec changes for the portfolio area, in `openspec/changes/`.

## 0.1.0, not yet released

- The skeleton: the plugin registers itself in OpenProject 17.9.1, warns in the log on an untested release, and reports its health with `rake planniq:health`.
- A development image, alone or with openproject-thematiq next to it.
- Unit tests and a syntax check that need only Docker and the OpenProject image.
