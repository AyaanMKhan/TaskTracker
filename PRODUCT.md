# Product

<!-- impeccable:product-schema 1 -->

## Platform

ios

## Stack
delegated: native SwiftUI on Swift Package Manager, JSON file storage. Runs only on the owner's Mac.

## Users
One person, tracking their own daily tasks on a Mac, with alerts reaching their iPhone.

## Product Purpose
Enter the day's tasks, finish them, and see consistency build over a year. Replaces Google Tasks, which felt bland, hid progress, had weak reminders and made dates clunky.

## Capabilities and Constraints
- Tasks: title, optional time, optional note. One-off, or repeating daily, on weekdays or on chosen days. Future dates allowed, and any future day can be opened to see and plan it.
- Days end at midnight. Unfinished tasks are missed. Missed one-offs can be moved to today by choice.
- A streak day means everything due was finished. Days with nothing due are neutral.
- Every 7 perfect days earns a freeze, 2 held at most, spent automatically on a missed day.
- Yesterday can be corrected. Older days are locked, except for late-arriving ticks from the iPhone.
- Graph shade is tasks completed: 0, 1-2, 3-4, 5-6, 7+. Perfect days carry a mark.
- Check-ins at 10:00, 14:00, 18:00 and 21:00 by default, only while tasks remain. Timed tasks alert once at their time.
- iPhone alerts go through a "Task Tracker" list in Apple Reminders, which holds today only: each open task and the remaining check-ins. Ticking a task there completes it on the Mac, counted at the time it was ticked, however late the Mac syncs. Ticking a check-in does nothing.

## Product Principles
- Progress stays visible.
- Reminders persist until the work is done.
- Moving a task never repairs the past.
- Setting a date takes one click.

## Accessibility & Inclusion
Follow system appearance, Reduce Motion and VoiceOver.
