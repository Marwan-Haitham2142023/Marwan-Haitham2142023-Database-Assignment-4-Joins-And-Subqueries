# Database Assignment 4 - Joins and Subqueries

- **Name:** Marwan Haitham
- **ID:** 2142023
- **Track:** Backend .NET

## Overview

This repository contains the full solution for Database Assignment 4 on the `LmsTrainingLab` database:

- `queries/assignment-4.sql` - all 20 tasks in order, labeled `-- Task 01` through `-- Task 20`.
- `performance/TASK-20.md` - the Developer A vs Developer B performance investigation, including measurements, execution plan analysis, and the five alternating runs.
- `performance/screenshots/` - execution plan and statistics screenshots referenced by the report.

## How to Run

1. Restore or open a fresh copy of the `LmsTrainingLab` database in SQL Server.
2. Open `queries/assignment-4.sql` in SQL Server Management Studio, or run it from a terminal:

   ```bash
   sqlcmd -S "localhost\SQL2025" -E -d LmsTrainingLab -i queries/assignment-4.sql
   ```

3. Execute the script from top to bottom. Every task is separated in order and the script raises no errors on a fresh copy of `LmsTrainingLab`.
4. For Task 20, enable **Actual Execution Plan** (`Ctrl + M`) in SSMS and keep `SET STATISTICS IO ON;` and `SET STATISTICS TIME ON;` enabled. The two Task 20 queries and the statistics statements are included at the end of `queries/assignment-4.sql`.
5. Open `performance/TASK-20.md` on GitHub and verify that all screenshots load.

## Notes

- All temporary lookup values such as current UTC date, current year, average price, credit-hour levels, and second-highest price are calculated from the data at runtime.
- Schema qualifiers for `identity` are written as `[identity]` because `IDENTITY` is a reserved keyword on SQL Server 2025.
