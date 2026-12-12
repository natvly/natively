{{layout-figure:overview}}

The captures show the Dart examples running on an iPhone 17e simulator. In the finished app, the trailing icon opens or closes the contact details.

## Lay out a screen

Build the contact row in steps. Each Dart excerpt comes from a widget's `build` method. The [complete app](#run-the-contact-example) includes the avatar and contact details action.

### Start with one widget

Start with a single `Text` child. It displays the contact name by itself.

{{layout-step:name}}

### Add padding

Wrap the text in `Padding` to leave space around it. Directional insets follow the reading direction. Here the start and end each get 16 units, and the top and bottom each get 12.

{{layout-step:padding}}

### Place the avatar beside the name

Replace the padded child with a `Row`. Place the avatar first and the name second. `spacing: 12` leaves a gap between children, and `crossAxisAlignment: CrossAxisAlignment.center` lines up their vertical centers.

{{layout-step:row}}

### Put the subtitle below the name

Replace the name in the row with a `Column`. Use `CrossAxisAlignment.start` to line up the two labels at their leading edge, `spacing: 2` for the gap, and `MainAxisSize.min` to keep the column as short as its content permits.

{{layout-step:column}}

### Keep the trailing action visible

Add an `IconButton` after the labels, with a tooltip that names the action. Wrap the text column in `Expanded`. The row gives the avatar and action their space, then the text uses the remaining width. Set each label to one line with an ellipsis.

{{layout-step:finished}}

## Test a long name

Both runs use the name **Alexandria Montgomery-Wellington** in a 300-unit-wide frame. Without a flex wrapper, the labels take their natural width and push the action past the frame. With `Expanded`, the labels get the width left over after the avatar, gaps, and action. `TextOverflow.ellipsis` shortens the name to fit.

{{layout-figure:overflow}}

## Flexible and Expanded

Both widgets give a child a share of the remaining space in a `Row` or `Column`. `Flexible` defaults to `FlexFit.loose`. Its child can use less than its share, so a short name and its trailing action can sit closer together. `Expanded` makes the child fill its share, which keeps the action at the trailing edge of this row. These runs use the same 300-unit-wide frame and the same short name.

{{layout-figure:fit}}

The comparison uses the same label widget in all runs and changes only its flex wrapper.

{{layout-excerpt:fit}}

## Main axis and cross axis

The main axis is the direction children are arranged. It runs horizontally in a `Row` and vertically in a `Column`. The cross axis runs across that direction. In the contact row, main-axis spacing separates the avatar, labels and action. Cross-axis centering aligns them vertically.

{{layout-step:axis-row}}

{{layout-step:axis-column}}

Use `mainAxisAlignment` to distribute spare room after sizing the children. `start` places them together at the starting edge, `center` groups them in the middle, and `spaceBetween` puts the spare room between the children. All three runs use the same 300-unit-wide row and set `spacing` to zero.

{{layout-figure:alignment}}

## Choose a layout

| If you need to | Use | Example |
| --- | --- | --- |
| Keep a few widgets above one another | `Column` | The name and subtitle in the contact row |
| Scroll through a sequence of items | `ListView` | A contact directory that builds rows on demand |
| Arrange a scrollable collection in rows and columns | `GridView` | A gallery with three tiles across |
| Place one widget over another | `Stack` and `Positioned` | An online badge near the corner of an avatar |

{{layout-step:grid}}

{{layout-step:stack}}

## Build a scrolling list

`ListView.builder` creates rows as needed. Supply an item count and a builder. This example gives each row room for a number and uses `Expanded` horizontally for the task label.

{{layout-figure:list}}

{{example:task_list.dart}}

If you want your own spacing at the start and end of a list, set its `padding`. For iOS navigation-bar and keyboard behavior, see [Scrolling and keyboard](/contracts/supported-surface/#scrolling-and-keyboard).

## Debug tight and unbounded space

The parent supplies allowed sizes, the child reports a size, and the parent sets the position. In the [constraints example](/contracts/layout/#why-a-widget-is-a-different-size), the inner box asks for 100 units, but the parent requires 80. The box is 80 units wide. When a row overflows, check which children reserve width and which can use the remaining space.

A vertical list lets each row grow to fit its content. An `Expanded` inside a `Column` in one of those rows has no finite height to fill. Remove `Expanded` and let the column fit its children, or give the row a finite height if a child needs to fill the remaining height. See [Unbounded flex](/contracts/layout/#unbounded-flex).

## Run the contact example

Replace `lib/main.dart` in a generated app with this example. Tap the trailing icon to show or hide the email address. Change the name to **Alexandria Montgomery-Wellington** to try a longer label on your device.

{{example:contact_row.dart}}

The staged and comparison captures use the [layout examples](/examples/layout_steps.dart) and [capture app](/examples/layout_capture.dart). To run them, place those two files beside `contact_row.dart` and `task_list.dart` under `lib/`. Select a case from `layout_capture.dart`, such as `overflow`.

```sh
natively run -d DEVICE_ID --target lib/layout_capture.dart --dart-define=NATIVELY_LAYOUT_CASE=overflow
```

Next, [adapt this layout to the window](/adaptive-layout/), [add controls to a scrolling list](/scrolling/), or [load images and style text](/text-and-images/).
