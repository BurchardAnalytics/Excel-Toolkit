// =====================================================================
// Missed punches
// excel-toolkit | Burchard Analytics LLC | MIT License
//
// Takes a time clock export (one row per punch, In or Out) and
// flags every punch that doesn't pair up:
//   - a clock-in with no clock-out after it
//   - a clock-out with no clock-in before it
//   - a shift so long it usually means two missed punches
//   - a punch with a blank or unreadable date, time or In/Out
//
// Run it before payroll. Fix the flagged punches at the clock.
//
// Change only the lines in the SETTINGS block. See README.md.
// =====================================================================
let
    // ------------------ SETTINGS: change these lines ------------------

    // 1. Full path to your punch CSV file. Keep the quote marks.
    FilePath = "C:\Users\YourName\Downloads\punch-export.csv",

    // 2. The column or columns that identify an employee.
    //    Punches are paired up for each one. An ID is safer than a name.
    EmployeeColumns = {"Employee ID", "Employee"},

    // 3. The column that holds the punch date.
    DateColumn = "Date",

    // 4. The column that holds the punch time, like 7:02 AM or 15:30.
    TimeColumn = "Time",

    // 5. The column that says whether the punch is in or out.
    PunchColumn = "Punch",

    // 6. The words your export uses for a clock-in and a clock-out.
    //    Capitals don't matter.
    InWord = "In",
    OutWord = "Out",

    // 7. A shift longer than this many hours gets flagged.
    LongShiftHours = 16,

    // 8. true shows only the punches with a problem.
    //    false shows every punch, with problems marked.
    ShowOnlyProblems = true,

    // 9. How dates and times are written. "en-US" reads 11/02/2026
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

    // Text to time. Anything it can't read comes out blank.
    ToTime = (value as any) as any =>
        let cleaned = CleanText(value)
        in if cleaned = null then null
           else try Time.FromText(cleaned, Culture) otherwise null,

    // The wording of each problem.
    NoClockOut = "Clock-in with no clock-out",
    NoClockIn = "Clock-out with no clock-in",
    LongShift = "Shift over " & Text.From(LongShiftHours) & " hours",
    CantRead = "Missing or unreadable date, time or punch",


    // ---- Steps ----

    // Read the file and use its first row as the header.
    Source = Csv.Document(
        File.Contents(FilePath),
        [Delimiter = ",", Encoding = 65001, QuoteStyle = QuoteStyle.Csv]
    ),
    Promoted = Table.PromoteHeaders(Source, [PromoteAllScalars = true]),

    // Stop with a plain message if a column name in SETTINGS is wrong.
    NeededColumns = EmployeeColumns & {DateColumn, TimeColumn, PunchColumn},
    MissingColumns = List.Difference(NeededColumns, Table.ColumnNames(Promoted)),
    HasColumns =
        if List.IsEmpty(MissingColumns) then Promoted
        else error ("Column not found: " & Text.Combine(MissingColumns, ", ")
            & ". Check the column names in SETTINGS."),

    // Trim the text columns. Turn dates and times into real dates
    // and times.
    Typed = Table.TransformColumns(
        HasColumns,
        List.Transform(EmployeeColumns & {PunchColumn}, each {_, CleanText, type nullable text})
            & {
                {DateColumn, ToDate, type nullable date},
                {TimeColumn, ToTime, type nullable time}
            }
    ),

    // Drop rows with nothing in them.
    RealRows = Table.SelectRows(
        Typed,
        each List.NonNullCount(Record.FieldValues(Record.SelectFields(_, NeededColumns))) > 0
    ),

    // Join date and time into one moment, so overnight shifts
    // pair up across midnight.
    WithMoment = Table.AddColumn(
        RealRows,
        "Punch At",
        each
            let
                punchDate = Record.Field(_, DateColumn),
                punchTime = Record.Field(_, TimeColumn)
            in
                if punchDate = null or punchTime = null then null
                else punchDate & punchTime,
        type nullable datetime
    ),

    // Read each punch as "In" or "Out". Anything else comes out blank.
    WithKind = Table.AddColumn(
        WithMoment,
        "Kind",
        each
            let punch = Record.Field(_, PunchColumn)
            in
                if punch = null then null
                else if Text.Lower(punch) = Text.Lower(InWord) then "In"
                else if Text.Lower(punch) = Text.Lower(OutWord) then "Out"
                else null,
        type nullable text
    ),

    // Punches that can be paired, and punches that can't be read.
    Readable = Table.SelectRows(WithKind, each [Punch At] <> null and [Kind] <> null),
    Unreadable = Table.SelectRows(WithKind, each [Punch At] = null or [Kind] = null),

    // Walk one employee's punches in time order. Each In should be
    // followed by an Out, and each Out should come right after an In.
    CheckOneEmployee = (punches as table) as table =>
        let
            InOrder = Table.Buffer(Table.Sort(punches, {{"Punch At", Order.Ascending}})),
            Kinds = InOrder[Kind],
            Moments = InOrder[Punch At],
            LastRow = List.Count(Kinds) - 1,
            Numbered = Table.AddIndexColumn(InOrder, "Row", 0, 1),
            Flagged = Table.AddColumn(
                Numbered,
                "Problem",
                each
                    let
                        i = [Row],
                        kind = Kinds{i},
                        before = if i = 0 then null else Kinds{i - 1},
                        after = if i = LastRow then null else Kinds{i + 1},
                        shiftHours =
                            if kind = "In" and after = "Out"
                                then Duration.TotalHours(Moments{i + 1} - Moments{i})
                            else if kind = "Out" and before = "In"
                                then Duration.TotalHours(Moments{i} - Moments{i - 1})
                            else null
                    in
                        if kind = "In" and after <> "Out" then NoClockOut
                        else if kind = "Out" and before <> "In" then NoClockIn
                        else if shiftHours <> null and shiftHours > LongShiftHours then LongShift
                        else null,
                type nullable text
            )
        in
            Table.RemoveColumns(Flagged, {"Row"}),

    // Check every employee's punches.
    ByEmployee = Table.Group(
        Readable,
        EmployeeColumns,
        {{"Punches", CheckOneEmployee, type table}}
    ),
    CheckedPunches =
        if Table.IsEmpty(Readable)
        then Table.AddColumn(Readable, "Problem", each null, type nullable text)
        else Table.Combine(ByEmployee[Punches]),

    // Rows that couldn't be read get their own flag.
    UnreadableFlagged = Table.AddColumn(Unreadable, "Problem", each CantRead, type nullable text),

    // Put everything back together, sorted by employee, then time.
    AllPunches = Table.Combine({CheckedPunches, UnreadableFlagged}),
    SortedAll = Table.Sort(
        AllPunches,
        List.Transform(EmployeeColumns & {"Punch At"}, each {_, Order.Ascending})
    ),
    Ordered = Table.SelectColumns(SortedAll, NeededColumns & {"Problem"}),

    // Keep only the problem punches if you asked for that.
    Result =
        if ShowOnlyProblems
        then Table.SelectRows(Ordered, each [Problem] <> null)
        else Ordered
in
    Result
