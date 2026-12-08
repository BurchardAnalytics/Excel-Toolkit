// =====================================================================
// Duplicate invoice check
// excel-toolkit | Burchard Analytics LLC | MIT License
//
// Takes a bill list exported from your accounting system (one row per
// bill) and flags every bill that has the same vendor, the same amount
// and the same bill date as another bill on the list.
//
// Vendor names match even when capitals or spaces differ.
// Amounts match even when one says $1,950.00 and another says 1950.
//
// Run it before you pay the bills. Check each flagged group with the
// vendor before you pay more than one of them.
//
// Change only the lines in the SETTINGS block. See README.md.
// =====================================================================
let
    // ------------------ SETTINGS: change these lines ------------------

    // 1. Full path to your bill list CSV file. Keep the quote marks.
    FilePath = "C:\Users\YourName\Downloads\bill-export.csv",

    // 2. The column that holds the vendor name.
    VendorColumn = "Vendor",

    // 3. The column that holds the bill date.
    DateColumn = "Bill Date",

    // 4. The column that holds the bill amount.
    AmountColumn = "Amount",

    // 5. true shows only the bills that look like duplicates.
    //    false shows every bill, with a count on each one.
    ShowOnlyDuplicates = true,

    // 6. How dates and numbers are written. "en-US" reads 11/02/2026
    //    as November 2. Use "en-GB" if your dates are day first.
    Culture = "en-US",

    // ------------------------ END OF SETTINGS -------------------------


    // ---- Helpers ----

    // Trim a cell. An empty cell becomes a true blank (null).
    CleanText = (value as any) as any =>
        if value = null then null
        else
            let trimmed = Text.Trim(Text.From(value))
            in if trimmed = "" then null else trimmed,

    // Text to date. Anything it can't read comes out blank.
    ToDate = (value as any) as any =>
        let cleaned = CleanText(value)
        in if cleaned = null then null
           else try Date.FromText(cleaned, Culture) otherwise null,

    // Text to amount, rounded to the cent. Dollar signs and thousands
    // commas are removed first. Anything it can't read comes out blank.
    ToAmount = (value as any) as any =>
        let cleaned = CleanText(value)
        in if cleaned = null then null
           else try Number.Round(Number.FromText(Text.Remove(cleaned, {"$", ","}), Culture), 2)
                otherwise null,

    // A vendor name for matching: lower case, single spaces.
    // "Harbor  Fuel Supply " and "harbor fuel supply" match.
    MatchName = (value as any) as any =>
        if value = null then null
        else Text.Lower(Text.Combine(List.Select(Text.Split(value, " "), each _ <> ""), " ")),


    // ---- Steps ----

    // Read the file and use its first row as the header.
    Source = Csv.Document(
        File.Contents(FilePath),
        [Delimiter = ",", Encoding = 65001, QuoteStyle = QuoteStyle.Csv]
    ),
    Promoted = Table.PromoteHeaders(Source, [PromoteAllScalars = true]),

    // Stop with a plain message if a column name in SETTINGS is wrong.
    NeededColumns = {VendorColumn, DateColumn, AmountColumn},
    MissingColumns = List.Difference(NeededColumns, Table.ColumnNames(Promoted)),
    HasColumns =
        if List.IsEmpty(MissingColumns) then Promoted
        else error ("Column not found: " & Text.Combine(MissingColumns, ", ")
            & ". Check the column names in SETTINGS."),

    // Drop rows with nothing in them.
    RealRows = Table.SelectRows(
        HasColumns,
        each List.NonNullCount(List.Transform(Record.FieldValues(_), CleanText)) > 0
    ),

    // Trim the vendor. Turn dates and amounts into real dates and numbers.
    Typed = Table.TransformColumns(
        RealRows,
        {
            {VendorColumn, CleanText, type nullable text},
            {DateColumn, ToDate, type nullable date},
            {AmountColumn, ToAmount, type nullable number}
        }
    ),

    // Number the rows so each group keeps the export's order.
    Numbered = Table.AddIndexColumn(Typed, "Row", 1, 1),

    // Build one match key from vendor, date and amount. A bill missing
    // any of the three gets no key and is never matched.
    WithKey = Table.AddColumn(
        Numbered,
        "Match Key",
        each
            let
                vendor = MatchName(Record.Field(_, VendorColumn)),
                billDate = Record.Field(_, DateColumn),
                amount = Record.Field(_, AmountColumn)
            in
                if vendor = null or billDate = null or amount = null then null
                else vendor & "|" & Date.ToText(billDate, "yyyy-MM-dd") & "|" & Number.ToText(amount, "F2"),
        type nullable text
    ),

    // Count how many bills share each key.
    Counts = Table.Group(
        Table.SelectRows(WithKey, each [Match Key] <> null),
        {"Match Key"},
        {{"Copies", each Table.RowCount(_), Int64.Type}}
    ),

    // Put the count on every bill.
    Joined = Table.NestedJoin(WithKey, {"Match Key"}, Counts, {"Match Key"}, "Count", JoinKind.LeftOuter),
    WithCopies = Table.ExpandTableColumn(Joined, "Count", {"Copies"}),

    // Keep each group together, in the order the bills appear in the export.
    Sorted = Table.Sort(WithCopies, {{"Match Key", Order.Ascending}, {"Row", Order.Ascending}}),
    Tidy = Table.RemoveColumns(Sorted, {"Match Key", "Row"}),

    // Keep only the duplicates if you asked for that.
    Result =
        if ShowOnlyDuplicates
        then Table.SelectRows(Tidy, each [Copies] <> null and [Copies] > 1)
        else Tidy
in
    Result
