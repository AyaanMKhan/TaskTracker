---
name: Task Tracker
description: A personal scoreboard for daily tasks.
colors:
  board: "#000000"
  chalk: "#FFFFFF"
  fill: "#000000"
  fill-dark: "#FFFFFF"
  on-fill: "#FFFFFF"
  on-fill-dark: "#000000"
  control: "#000000"
  control-dark: "#8C8C8C"
  canvas: "#FFFFFF"
  canvas-dark: "#1C1C1C"
  side: "#F2F2F2"
  side-dark: "#262626"
  field: "#F2F2F2"
  field-dark: "#2B2B2B"
  text: "#000000"
  text-dark: "#F5F5F5"
  text-secondary: "#616161"
  text-secondary-dark: "#A6A6A6"
  line: "#D6D6D6"
  line-dark: "#454545"
typography:
  numeral:
    fontFamily: "Anybody"
    fontWeight: 900
    fontVariation: "'wdth' 50 to 150, fitted to the block"
  day-title:
    fontFamily: "SF Pro, system-ui"
    fontSize: "24px"
    fontWeight: 700
  streak-title:
    fontFamily: "SF Pro, system-ui"
    fontSize: "22px"
    fontWeight: 700
  side-heading:
    fontFamily: "SF Pro, system-ui"
    fontSize: "17px"
    fontWeight: 700
  task:
    fontFamily: "SF Pro, system-ui"
    fontSize: "15px"
    fontWeight: 500
  body:
    fontFamily: "SF Pro, system-ui"
    fontSize: "14px"
    fontWeight: 400
  detail:
    fontFamily: "SF Pro, system-ui"
    fontSize: "13px"
    fontWeight: 400
  graph-label:
    fontFamily: "SF Pro, system-ui"
    fontSize: "11px"
    fontWeight: 500
rounded:
  control: "6px"
  panel: "10px"
  numeral-block: "12px"
spacing:
  option-gap: "8px"
  row-gap: "12px"
  side-inset: "22px"
  window-inset: "28px"
components:
  button-primary:
    backgroundColor: "{colors.fill}"
    textColor: "{colors.on-fill}"
    rounded: "{rounded.control}"
    padding: "0 14px"
    height: "28px"
  tick-box:
    size: "22px"
    rounded: "22%"
  tick-box-done:
    backgroundColor: "{colors.fill}"
    textColor: "{colors.on-fill}"
    size: "22px"
    rounded: "22%"
  composer:
    backgroundColor: "{colors.field}"
    textColor: "{colors.text}"
    typography: "{typography.task}"
    rounded: "{rounded.panel}"
    padding: "8px 8px 8px 12px"
  task-row:
    typography: "{typography.task}"
    padding: "9px 28px"
  weekday-toggle:
    backgroundColor: "{colors.field}"
    textColor: "{colors.text}"
    rounded: "{rounded.control}"
    width: "38px"
    height: "28px"
  weekday-toggle-on:
    backgroundColor: "{colors.fill}"
    textColor: "{colors.on-fill}"
  graph-tooltip:
    backgroundColor: "{colors.chalk}"
    textColor: "{colors.board}"
    rounded: "{rounded.control}"
    padding: "6px 10px"
---

# Design System: Task Tracker

## Overview

**Creative North Star: "The Scoreboard"**

The streak is the score, the year is the record, and today is the game in play. A black band runs edge to edge across the top of the window and holds all three. Everything below it is a calm, standard Mac list.

The boldness is spent in one place. The streak numeral is enormous and nothing else competes with it. Lists, menus, forms and settings use native controls and the system font, so the tool is familiar on first use.

**Key Characteristics:**
- Black and white only, with black used as a whole region
- One oversized numeral
- Tick boxes and graph squares share a shape
- Flat surfaces separated by tone
- Light and dark follow the Mac

## Colors

Black, white and neutral greys. Names ending in `-dark` are the dark appearance of the same colour.

### Primary
- **Board** (#000000 in both appearances): The top band.
- **Chalk** (#FFFFFF in both appearances): Everything drawn on the board, and the graph tooltip's background.
- **Fill** (#000000, dark #FFFFFF): Finished ticks, main buttons, chosen weekdays and the undo message.
- **On Fill** (#FFFFFF, dark #000000): Ticks and text drawn on a fill.

### Neutral
- **Canvas** (#FFFFFF, dark #1C1C1C): Behind the day's list.
- **Side** (#F2F2F2, dark #262626): The Upcoming column and the problem message.
- **Field** (#F2F2F2, dark #2B2B2B): The add box, hovered rows and unchosen weekdays.
- **Text** (#000000, dark #F5F5F5): Titles and task names.
- **Secondary Text** (#616161, dark #A6A6A6): Dates, notes, details and finished task names.
- **Line** (#D6D6D6, dark #454545): The outline around missed tasks, and hovered rows in the Upcoming column at half strength.
- **Control** (#000000, dark #8C8C8C): The tint of native switches and calendars.

### Named Rules
**The No Hue Rule.** Every colour is black, white or a neutral grey, with no warm or cool tint.

**The Constant Board Rule.** The band stays black in light and dark. Only what sits below it changes.

**The Quiet Miss Rule.** A missed task is a dash in a faint box. It is never red.

## Typography

**Display Font:** Anybody Black, for the streak numeral only.
**Body Font:** SF Pro, the system font, for everything else.

### Hierarchy
- **Numeral** (900, sized to fit): The streak. Its height runs from the top of "day streak" to the last row of the graph.
- **Day title** (700, 24px): "Today", or the day being viewed.
- **Streak title** (700, 22px): "day streak".
- **Side heading** (700, 17px): Upcoming, Repeating, Get reminded.
- **Task** (500, 15px): Task names, and the add box at regular weight.
- **Body** (400, 14px): The full date, the streak sentence and empty messages.
- **Detail** (400, 13px): Notes, times and side column text. Semibold on buttons.
- **Graph label** (500, 11px): Months, weekdays and the legend.

### Named Rules
**The Full Block Rule.** The numeral always fills a block 212px wide. The font's width axis changes with the number of digits, and very long streaks shrink to fit.

**The One Loud Thing Rule.** Anybody appears nowhere except the streak numeral.

## Layout

One window, at least 940 by 640 and 1080 by 760 by default. The black band spans the top. Below it, the day's list takes the flexible width and the Upcoming column is fixed at 300px.

Content in the band and list is inset 28px, and the side column 22px. The numeral sits 32px from the graph. The year graph always shows whole weeks and scales its squares to the available width. Dates always include the year, except Today, Tomorrow, Yesterday and weekday names within the next six days.

## Elevation & Depth

Flat. Regions are separated by tone, not shadows. The one exception is the undo message, which floats over the list.

### Shadow Vocabulary
- **Floating message** (`0 5px 12px rgba(0,0,0,0.25)`): The undo message only.

## Shapes

Corners grow with the size of the object: 6px on controls and tooltips, 10px on the add box and message panels, 12px on the numeral's flash block. The black band has square corners and meets the window edges.

### Named Rules
**The Same Square Rule.** A tick box and a graph square share one shape, with a corner radius of 22% of its size. Ticking a task visibly belongs to the year above it.

## Components

### Buttons
- **Main:** Solid fill with on-fill text, 28px high with 14px side padding and 6px corners. Fades to 70% when pressed and 40% when disabled. Reversed on the undo message. There is no hover change.
- **Everything else:** Native Mac buttons and menus.

### Tick box
22px in the list, 18px in the menu bar. Empty is a 1.5px secondary-text outline. Done is a solid fill with a heavy tick that springs in. Missed is a fainter outline with a dash. Locked days can't be ticked and appear dimmed.

### Add box
A field-coloured box that gains a 1.5px text-coloured outline when focused. The note, day, time and repeat options appear only once a name is typed. It appears on today and future days, and adds to the day being viewed.

### Task row
Tick box, name and optional note on the left. Days late, repeat symbol, time and the edit button on the right. Hovering tints the whole row. Finished tasks are struck through and sink below open ones, but stay visible.

### Weekday toggle
38 by 28px. Field-coloured when off, solid fill when on.

### Year graph
Squares are chalk at 13, 34, 54, 76 and 100 percent for 0, 1-2, 3-4, 5-6 and 7 or more tasks. Perfect days carry a small black dot. A white outline marks the hovered or chosen day, and today until something is done. The tooltip is white with black text.

### Streak numeral
Rolls to its new value. Finishing the whole day inverts the block to black on white for 0.9 seconds, once.

## Do's and Don'ts

### Do:
- **Do** keep the band black (#000000) with white (#FFFFFF) markings in both appearances.
- **Do** use native Mac controls for menus, dates, toggles and settings.
- **Do** keep finished tasks visible for the day.
- **Do** remove the flash and the rolling number when Reduce Motion is on.

### Don't:
- **Don't** add any hue, including red for missed tasks or problems.
- **Don't** tint the greys warm or cool.
- **Don't** set anything but the streak in Anybody.
- **Don't** add shadows to panels, rows or buttons.
- **Don't** add motion that isn't a response to something the user did.
