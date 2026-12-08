# Duplicate invoice check

A vendor emails the same bill twice. Someone enters it once from the email and once from the paper copy. The bill numbers don't quite match, so your accounting system doesn't catch it, and you pay twice. This recipe reads your bill list and flags every bill with the same vendor, the same amount and the same date as another one, so you can check before you pay. Set it up once. After that, save the new export over the old one and click **Refresh All**.

## What it does

- **Matches bills on vendor, amount and bill date.** All three must match. The bill number doesn't have to, because a re-sent bill often comes back as 4471A or 4471-2.
- **Matches vendor names loosely.** `Harbor Fuel Supply` and `harbor fuel supply ` are the same vendor. Capitals and extra spaces don't count.
- **Matches amounts loosely.** `$1,950.00`, `1950.00` and `1950` are the same amount.
- **Counts the copies.** The **Copies** column says how many bills are in each group.
- **Keeps each group together,** in the order the bills appear in your export.
- **Drops blank rows.** A bill with a blank or unreadable vendor, date or amount is never matched.

## Before and after

**Before.** The sample file, `sample-data/bill-export.csv`, has 13 bills from five vendors, plus one blank row. The first lines, opened in Notepad:

```text
Vendor,Bill No,Bill Date,Amount,Memo
Harbor Fuel Supply,HF-4471,11/02/2026,1284.50,Diesel delivery
Coastal Linen Co,CL-1102,11/02/2026,312.00,Weekly linen
Bayside Produce,BP-8810,11/03/2026,486.25,Produce order
Bayside Produce,BP-8811,11/03/2026,212.40,Produce order
Tri-County Electric,TCE-0931,11/05/2026,"1,950.00",Panel repair
```

Harbor Fuel's re-sent copy is six rows further down, typed in lower case with a dollar sign. It's easy to miss.

**After.** Five rows. Two groups of bills that look paid twice, or three times.

| Vendor | Bill No | Bill Date | Amount | Memo | Copies |
|---|---|---|---:|---|---:|
| Harbor Fuel Supply | HF-4471 | 11/2/2026 | 1284.5 | Diesel delivery | 2 |
| harbor fuel supply | HF-4471A | 11/2/2026 | 1284.5 | Diesel delivery (re-sent) | 2 |
| Tri-County Electric | TCE-0931 | 11/5/2026 | 1950 | Panel repair | 3 |
| Tri-County Electric | TCE-0931 | 11/5/2026 | 1950 | Panel repair | 3 |
| Tri-County Electric | TCE-0931-2 | 11/5/2026 | 1950 | Panel repair copy | 3 |

Tri-County's $1,950 bill is on the list three times. Two copies even share a bill number.

Some bills look alike and aren't flagged, because one of the three doesn't match:

- **Coastal Linen,** $312 every week. Same vendor and amount, different dates.
- **Marsh Point Plumbing,** $640 on 11/10 and again on 11/12. Different dates.
- **Bayside Produce,** two bills on 11/3. Different amounts.

## Steps

Try it on the sample file first. Then point it at your own.

You need Excel 2016 or later, or Microsoft 365, on Windows. Power Query is built in.

1. Download `sample-data/bill-export.csv` from this repository. Save it in your Downloads folder.
2. Open `duplicate-invoice-check.pq` in this folder on GitHub. Click the **Copy raw file** button at the top right of the code (two overlapping squares).
3. Open a blank workbook in Excel.
4. Go to **Data > Get Data > From Other Sources > Blank Query**. In older Excel 2016, it's **Data > New Query > From Other Sources > Blank Query**.
5. The Power Query Editor opens. Click **Home > Advanced Editor**.
6. Delete everything in the box. Press **Ctrl+V** to paste the recipe.
7. Find the line that starts with `FilePath =`. Point it at your file:
   - In File Explorer, right-click the CSV and choose **Copy as path**. On Windows 10, hold **Shift** while you right-click.
   - Back in the editor, select everything between `FilePath = ` and the comma at the end of the line, including the quote marks.
   - Press **Ctrl+V**. The copied path brings its own quote marks.
8. Click **Done**. The preview shows the bills that look like duplicates. With the sample file, you should see five rows.
9. On the right, under **Query Settings**, type a name in the **Name** box, like `Duplicate Bills`.
10. Click **Home > Close & Load**. The table lands on a new sheet.

Next time: save the new export with the same name, in the same place. Then go to **Data > Refresh All**.

## Use it on your own bills

Every line you change is in the SETTINGS block at the top. Nothing below it needs touching.

| Setting | What to put there | Sample value |
|---|---|---|
| `FilePath` | Full path to your bill list CSV file | `"C:\Users\YourName\Downloads\bill-export.csv"` |
| `VendorColumn` | The column with the vendor name | `"Vendor"` |
| `DateColumn` | The column with the bill date | `"Bill Date"` |
| `AmountColumn` | The column with the bill amount | `"Amount"` |
| `ShowOnlyDuplicates` | `true` to show only the bills that look like duplicates. `false` to show every bill. | `true` |
| `Culture` | `"en-US"` for month-first dates. `"en-GB"` for day-first. | `"en-US"` |

Column names must match your header row exactly. Capitals and spaces count.

Every other column in your export comes along as it is. You don't have to list them.

Want to see every bill with its count? Change `ShowOnlyDuplicates` to `false`. A bill that can't be matched shows a blank count.

## Check the result

Set `ShowOnlyDuplicates` to `false` and refresh. The row count should match the bills in your export, not counting blank rows. If it does, nothing was dropped.

Then take one flagged group and look up each bill in your accounting system. If two of them were both paid, or both waiting to be paid, you found one.

Not every flag is a mistake. A vendor can send two real bills on the same day for the same amount, like two identical deliveries. Ask the vendor before you void anything.

## If something goes wrong

- **"Column not found."** A column name in SETTINGS doesn't match your header row. The message names the column.
- **Nothing is flagged, and you know there's a duplicate.** One of the dates or amounts didn't read. Set `ShowOnlyDuplicates` to `false` and look for blanks in the date or amount column.
- **Dates look wrong.** November 2 shows as February 11. Your export writes day first. Change `Culture` to `"en-GB"`.
- **The same vendor is spelled two ways,** like `Tri-County Electric` and `Tri County Electric`. The recipe sees two vendors. Fix the vendor name at the source.
- **"Could not find file."** The path in `FilePath` is wrong, or the file was moved or renamed.

## What this recipe doesn't do

It finds bills that look alike. It doesn't decide which copy is the real one, void anything, or check whether a bill was paid. It won't catch a duplicate entered with a different date or a slightly different amount. Fix duplicates in your accounting system, so the record matches what you pay.
