# 🔊 Volume Concierge

✨ A lightweight Windows utility that automatically adjusts system volume on a
schedule. Written in AutoHotkey, it stores its rules in an INI file beside the
script.

![Volume Concierge showing two scheduled volume rules](docs/volume-concierge.png)

## 🧰 Requirements

- Windows (64-bit for the packaged executable)
- No separate AutoHotkey installation is needed to run `VolumeConcierge.exe`;
  it includes the AutoHotkey runtime.
- [AutoHotkey v1.1.33](https://www.autohotkey.com/) or later in the v1 series
  is needed only if you run the `.ahk` source directly.

This script uses AutoHotkey v1 syntax and does not require external libraries.

## 🏗️ Build

GitHub Actions builds a 64-bit Windows executable with AutoHotkey v1.1.37.02
when changes reach `main` and when a `v*` version tag is pushed. Pull request
updates do not trigger builds. Download
`VolumeConcierge-windows-x64` from the workflow run's **Artifacts** section.
Push a version tag such as `v1.0.0` to create a GitHub Release with the EXE
attached:

```shell
git tag v1.0.0
git push origin v1.0.0
```

## 🚀 Run

1. Download [`VolumeConcierge.exe` from the latest release](https://github.com/teebu/Volume-Concierge/releases/latest)
   and run it. No AutoHotkey installation is required.
2. To run the source instead, install AutoHotkey v1.1.33 or later and run
   `VolumeConcierge.ahk`.
3. Use **Add New Volume Rule** to add a schedule, then choose its day, time,
   and target volume.

The application starts with two example rules if no settings file exists.
Rules are saved to `VolumeConcierge.ini` in the same folder as the program.
Keep that file beside the script or executable so saved schedules are loaded
on the next run.

## 🎛️ Using the application

- Enable or disable each rule independently. Enabled rules adjust the volume
  when their day and time match; disabled rules are skipped without affecting
  the other schedules.
- Choose one day option per rule: **Every Day**, **Weekdays**, **Weekends**, or
  an individual day from Sunday through Saturday.
- To cover multiple day options, add a rule for each one. For example, create a
  **Weekends** rule and a **Monday** rule with the same time and volume. Each
  rule can still be enabled or disabled independently.
- Set each rule's time and target volume from 0% to 100%.
- Remove a rule with **Remove**.
- The application checks schedules every 15 seconds and applies a matching
  enabled rule once per day.
- Close or hide the window to keep the application in the notification area.
  Select **Show Volume Concierge** from its tray menu to reopen it.
- Press **Ctrl+Alt+V** to show the window.
- Choose **Exit** from the tray menu to quit.

## ⚙️ Configuration

`VolumeConcierge.ini` is managed by the application and records each rule's
own enabled state (`1` or `0`), day, time, volume, and last-applied date. You
can delete the file to restore the example rules on the next launch.

## 📄 License

This project is licensed under the [MIT License](LICENSE).
