# Missed punches

Someone forgets to clock out. Someone else forgets to clock in. The export doesn't tell you. Payroll pays the wrong hours, or no hours, and you hear about it on payday. This recipe reads a time clock export and lists every punch that doesn't pair up, so you can fix it before payroll runs. Set it up once. After that, save the new export over the old one and click **Refresh All**.

## What it does

- **Pairs each employee's punches in time order.** Every In should be followed by an Out.
- **Flags a clock-in with no clock-out.** The next punch is another In, or there is no next punch.
- **Flags a clock-out with no clock-in.** The punch before it is another Out, or there is none.
- **Flags a shift over 16 hours.** In Monday morning, Out Tuesday afternoon looks like a pair. It's really a missed Out and a missed In.
- **Flags a punch it can't read.** A blank time, a bad date, or a punch that says something other than In or Out.
- **Handles overnight shifts.** In at 10:00 PM, Out at 6:30 AM the next morning pairs up fine.
- **Drops blank rows** and trims stray spaces from names and IDs.

## Before and after

**Before.** The sample file, `sample-data/punch-export.csv`, has 33 punches: four employees, one week, one row per punch. The first lines, opened in Notepad:

```text
Employee ID,Employee,Date,Time,Punch
E101,Dana Whitlock,11/16/2026,7:00 AM,In
E101,Dana Whitlock,11/16/2026,3:30 PM,Out
E101,Dana Whitlock,11/17/2026,7:02 AM,In
E101,Dana Whitlock,11/18/2026,6:58 AM,In
E101,Dana Whitlock,11/18/2026,3:31 PM,Out
```

Dana clocked in on Tuesday and never clocked out. It's easy to miss in a file this long.

**After.** Five rows. Only the punches that need a look.

| Employee ID | Employee | Date | Time | Punch | Problem |
|---|---|---|---|---|---|
| E101 | Dana Whitlock | 11/17/2026 | 7:02:00 AM | In | Clock-in with no clock-out |
| E102 | Marcus Bell | 11/19/2026 | 4:30:00 PM | Out | Clock-out with no clock-in |
| E103 | Priya Sandoval | 11/16/2026 | 8:01:00 AM | In | Clock-in with no clock-out |
| E104 | Theo Grant | 11/16/2026 | 9:00:00 AM | In | Shift over 16 hours |
| E104 | Theo Grant | 11/17/2026 | 5:00:00 PM | Out | Shift over 16 hours |

Four problems, five rows. Theo's long shift shows both ends, so you can see the 32 hours between them.

Priya's Monday is a double tap. She punched In at 8:01 and again at 8:02. The 8:02 punch pairs with her Out. The 8:01 punch is the extra one.

Priya's Friday night shift, 10:00 PM to 6:30 AM Saturday, isn't flagged. It crosses midnight, but it pairs.

## Steps

Try it on the sample file first. Then point it at your own.

You need Excel 2016 or later, or Microsoft 365, on Windows. Power Query is built in.

1. Download `sample-data/punch-export.csv` from this repository. Save it in your Downloads folder.
2. Open `missed-punches.pq` in this folder on GitHub. Click the **Copy raw file** button at the top right of the code (two overlapping squares).
3. Open a blank workbook in Excel.
4. Go to **Data > Get Data > From Other Sources > Blank Query**. In older Excel 2016, it's **Data > New Query > From Other Sources > Blank Query**.
5. The Power Query Editor opens. Click **Home > Advanced Editor**.
6. Delete everything in the box. Press **Ctrl+V** to paste the recipe.
7. Find the line that starts with `FilePath =`. Point it at your file:
   - In File Explorer, right-click the CSV and choose **Copy as path**. On Windows 10, hold **Shift** while you right-click.
   - Back in the editor, select everything between `FilePath = ` and the comma at the end of the line, including the quote marks.
   - Press **Ctrl+V**. The copied path brings its own quote marks.
8. Click **Done**. The preview shows the punches with a problem. With the sample file, you should see five rows.
9. On the right, under **Query Settings**, type a name in the **Name** box, like `Missed Punches`.
10. Click **Home > Close & Load**. The table lands on a new sheet.

Next time: save the new export with the same name, in the same place. Then go to **Data > Refresh All**.

## Use it on your own punches

Every line you change is in the SETTINGS block at the top. Nothing below it needs touching.

| Setting | What to put there | Sample value |
|---|---|---|
| `FilePath` | Full path to your punch CSV file | `"C:\Users\YourName\Downloads\punch-export.csv"` |
| `EmployeeColumns` | The column or columns that identify an employee | `{"Employee ID", "Employee"}` |
| `DateColumn` | The column with the punch date | `"Date"` |
| `TimeColumn` | The column with the punch time, like `7:02 AM` or `15:30` | `"Time"` |
| `PunchColumn` | The column that says In or Out | `"Punch"` |
| `InWord` | The word your export uses for a clock-in | `"In"` |
| `OutWord` | The word your export uses for a clock-out | `"Out"` |
| `LongShiftHours` | A shift longer than this gets flagged | `16` |
| `ShowOnlyProblems` | `true` to show only the flagged punches. `false` to show every punch. | `true` |
| `Culture` | `"en-US"` for month-first dates. `"en-GB"` for day-first. | `"en-US"` |

Column names must match your header row exactly. Capitals and spaces count.

Use an employee ID if your export has one. Two people can share a name. If your export has only names, change the line to `EmployeeColumns = {"Employee"},`.

If your export says `Clock In` and `Clock Out`, change `InWord` and `OutWord` to match. Capitals don't matter.

Set `LongShiftHours` just above your longest real shift. Too low and every double flags. Too high and a missed pair slips through.

Want to see every punch with the problems marked? Change `ShowOnlyProblems` to `false`.

## Check the result

Set `ShowOnlyProblems` to `false` and refresh. The row count should match the punches in your export. If it does, nothing was dropped.

Then take one flagged employee and read their punches in the export, in time order. If you see the same gap the recipe found, you can trust the rest.

The last punch in the file can be a clock-in for someone still on shift. If the export ran mid-shift, that flag is fine. Check it before you call it a miss.

## If something goes wrong

- **"Column not found."** A column name in SETTINGS doesn't match your header row. The message names the column.
- **Every punch says "Missing or unreadable."** Your punch column doesn't say In or Out. Change `InWord` and `OutWord` to the words your export uses. Or your times are in a format Excel can't read.
- **Dates look wrong.** November 2 shows as February 11. Your export writes day first. Change `Culture` to `"en-GB"`.
- **One employee shows flags that make no sense.** Their name or ID is spelled two ways in the export, so their punches got split into two people. Fix it at the source, or use the ID column only.
- **"Could not find file."** The path in `FilePath` is wrong, or the file was moved or renamed.

## What this recipe doesn't do

It finds punches that don't pair up. It doesn't fix them, add up hours, or apply break and meal rules. It expects the date and the time in two separate columns. If your export puts them in one column, split it first. Fix missed punches in your time clock system, with the employee's sign-off, so the record matches what you pay.
