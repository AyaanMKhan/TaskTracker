# Task Tracker

A personal Mac task tracker with a streak, a year graph and alerts on Mac and iPhone.

```sh
swift test                          # rules for streaks, repeats, midnight and alerts
./scripts/build-app.sh --install    # build and copy to /Applications
```

- `Sources/TaskCore`: data and rules, with no interface or clock.
- `Sources/TaskTracker`: the app.
- Tasks are saved in `~/Library/Application Support/TaskTracker/tasks.json`, with daily backups for the last 14 days beside it.

The numerals use [Anybody](https://github.com/google/fonts/tree/main/ofl/anybody) under the SIL Open Font License.
