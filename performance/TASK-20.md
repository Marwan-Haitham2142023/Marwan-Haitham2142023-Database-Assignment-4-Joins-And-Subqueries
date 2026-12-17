# Task 20 - Developer A vs. Developer B

## 1. Same result?

Rows returned by A: **187,965**

Rows returned by B: **187,965**

How I proved they are identical: I ran both queries against `LmsTrainingLab` and compared their result sets with `EXCEPT` in both directions. `A EXCEPT B` returned **0 rows** and `B EXCEPT A` returned **0 rows**, and both queries used the same `ORDER BY s.StudentNumber, s.Id`. Therefore both return exactly the same 187,965 students, each appearing once.

## 2. Actual execution plans

![Developer A plan](screenshots/01-dev-a-actual-plan.png)

![Developer B plan](screenshots/02-dev-b-actual-plan.png)

Both statements were optimized into the same physical operator tree. The only difference is the internal NodeId numbering shown in the two plans. Developer A has NodeIds `8, 7, 6, 5, 4, 3, 1, 0`; Developer B has NodeIds `7, 6, 5, 4, 3, 2, 1, 0`.

## 3. Operators            (every operator: what it does, why SQL Server chose it)

The plans contain these operators in both queries. "Physical" is the algorithm that actually runs; "logical" is the relational operation it implements.

| Logical operation | Physical operator | Developer A node | Developer B node | What it does and why SQL Server chose it |
|---|---|---|---|---|
| Gather Streams | Parallelism | 0 | 0 | Combines rows produced by the parallel threads into one ordered stream for the client. SQL Server chose a parallel plan because both base indexes are large and the final sort can be parallelized. |
| Sort | Sort | 1 | 1 | Sorts the 187,965 semi-joined rows by `StudentNumber, Id` to satisfy `ORDER BY`. The hash semi join does not produce rows in that order, so an explicit sort is required. The estimated subtree cost is 12.3122 (A) and 12.3103 (B). |
| Left Semi Join | Hash Match | 3 | 2 | Builds a hash table on `StudentProfiles.Id` and probes it with `Enrollments.StudentId`. It emits a `StudentProfiles` row once if at least one matching enrollment exists. SQL Server chose a hash semi join because it must test existence against 2,444,224 enrollment rows and because the query only needs existence, not matched enrollment rows. |
| Bitmap Create | Bitmap | 4 | 3 | Creates a bitmap of the build-side `StudentProfiles.Id` values to filter probe-side rows before the hash match. SQL Server chose this semi-join bitmap optimization to reduce the work done on the large `Enrollments` input. |
| Repartition Streams | Parallelism | 5 | 4 | Redistributes the `StudentProfiles` rows across parallel threads by the join key before the hash build. Required to run the hash semi join in parallel. |
| Repartition Streams | Parallelism | 7 | 6 | Redistributes the `Enrollments` rows across parallel threads by `StudentId` before probing the hash table. Required to run the hash semi join in parallel. |
| Index Scan | Index Scan | 6 | 5 | Scans `identity.StudentProfiles` using `UQ_StudentProfiles_StudentNumber`, reading `Id` and `StudentNumber` (203,523 estimated rows). No useful seek predicate exists because the query asks for every student profile, and the narrow nonclustered index covers the requested columns. |
| Index Scan | Index Scan | 8 | 7 | Scans `delivery.Enrollments` using `UQ_Enrollments_SectionStudent`, reading `StudentId` for all 2,444,224 enrollment rows. SQL Server chose a covering ordered scan because the query needs every student's enrollments, and scanning the narrow index is cheaper than scanning the clustered table or doing seeks for every student. |

There is no physical operator separate from `Hash Match` that performs the `DISTINCT`: the optimizer recognized that `DISTINCT` over the join key is equivalent to a semi join and produced the same `Hash Match Left Semi Join` for both queries.

## 4. Duplicate enrollments (where each plan removes them)

`delivery.Enrollments` contains **2,444,224** enrollment rows for **203,523** student profiles, while the result contains **187,965** students. A student with 20 enrollments must still appear once.

Both plans remove duplicates and non-matching students at the **Hash Match (Left Semi Join)** operator:

- For Developer A, `SELECT DISTINCT s.Id, s.StudentNumber ... INNER JOIN ...` is simplified by SQL Server into a semi join, so the join never multiplies a student by their enrollment rows in the first place. There is no separate `Hash Match Aggregate` or `Stream Aggregate` above the join.
- For Developer B, `WHERE EXISTS (...)` is already a semi join. The Hash Match returns the outer `StudentProfiles` row once as soon as the first matching `Enrollments.StudentId` is found.
- The `Bitmap Create` operator also filters the probe-side enrollment rows using the student-id bitmap before the hash match.
- The **Sort** above the Hash Match only orders the already-unique 187,965 rows; it is not doing duplicate removal.

## 5. Seek / Scan / Sort / Aggregate (which ones, on which table)

| Item | Present? | Where / details |
|---|---|---|
| Index Seek | No | No seek operator appears in either plan. The queries must inspect all students and all enrollments. |
| Index Scan | Yes, two per plan | 1. `identity.StudentProfiles` on `UQ_StudentProfiles_StudentNumber` (203,523 rows). 2. `delivery.Enrollments` on `UQ_Enrollments_SectionStudent` (2,444,224 rows). |
| Table Scan | No | Neither plan scans a clustered table or heap directly; both use covering nonclustered indexes. |
| Sort | Yes, one per plan | Sorts the 187,965 output rows by `s.StudentNumber, s.Id`. |
| Aggregate | No explicit aggregate operator | There is no `Stream Aggregate` and no `Hash Match Aggregate`. Duplicate removal/existence is handled by the `Hash Match Left Semi Join`. |
| Bitmap | Yes, one per plan | `Bitmap Create` on the `StudentProfiles.Id` build side of the semi join. |
| Parallelism | Yes | One `Gather Streams` and two `Repartition Streams` operators in each plan. |

## 6. STATISTICS IO and TIME

![Developer A statistics](screenshots/03-dev-a-statistics-io-time.png)

![Developer B statistics](screenshots/04-dev-b-statistics-io-time.png)

Representative warm-run `SET STATISTICS IO ON; SET STATISTICS TIME ON;` output:

**Developer A**

```text
(187965 rows affected)
Table 'StudentProfiles'. Scan count 11, logical reads 777, physical reads 3, ...
Table 'Enrollments'. Scan count 11, logical reads 9241, physical reads 1, ...
Table 'Worktable'. Scan count 0, logical reads 0, physical reads 0, ...
Table 'Workfile'. Scan count 0, logical reads 0, physical reads 0, ...

 SQL Server Execution Times:
   CPU time = 1325 ms,  elapsed time = 1064 ms.
```

**Developer B**

```text
(187965 rows affected)
Table 'StudentProfiles'. Scan count 11, logical reads 777, physical reads 3, ...
Table 'Enrollments'. Scan count 11, logical reads 9241, physical reads 1, ...
Table 'Worktable'. Scan count 0, logical reads 0, physical reads 0, ...
Table 'Workfile'. Scan count 0, logical reads 0, physical reads 0, ...

 SQL Server Execution Times:
   CPU time = 1280 ms,  elapsed time = 1076 ms.
```

Both queries perform the same **10,018 logical reads** (777 + 9,241), with the same read-ahead pattern (`729` + `9,121` read-ahead reads). The captured warm-run physical reads are **4** in total for each query (3 on `StudentProfiles` + 1 on `Enrollments`).

## 7. Five runs after warm-up

The database was already warm from earlier executions of both queries. Then they were run 5 times in one SSMS batch under the same conditions, alternating which query ran first. The numbers below are SQL Server elapsed execution times from `STATISTICS TIME`.

| Run | Order  | A elapsed (ms) | B elapsed (ms) |
|-----|--------|----------------|----------------|
| 1   | A -> B  | 956            | 987            |
| 2   | B -> A  | 868            | 811            |
| 3   | A -> B  | 783            | 849            |
| 4   | B -> A  | 908            | 780            |
| 5   | A -> B  | 897            | 783            |
| Avg |        | 882.4          | 842.0          |

Average CPU time over the same five runs: Developer A = **913.8 ms**, Developer B = **913.8 ms**.

![Five runs results](screenshots/05-five-runs-results.png)

## 8. Comparison

| Metric                    | Developer A | Developer B |
|---------------------------|-------------|-------------|
| Returned rows             | 187,965 | 187,965 |
| Logical reads             | 10,018 (777 + 9,241) | 10,018 (777 + 9,241) |
| Physical reads            | 4 (3 + 1) | 4 (3 + 1) |
| Average CPU time (ms)     | 913.8 | 913.8 |
| Average elapsed time (ms) | 882.4 | 842.0 |
| Main logical operators    | Left Semi Join, Sort, Index Scan (x2), Bitmap Create, Repartition Streams (x2), Gather Streams | Left Semi Join, Sort, Index Scan (x2), Bitmap Create, Repartition Streams (x2), Gather Streams |
| Main physical operators   | Parallelism (Gather Streams + 2 Repartition Streams), Sort, Hash Match, Bitmap, Index Scan (x2) | Parallelism (Gather Streams + 2 Repartition Streams), Sort, Hash Match, Bitmap, Index Scan (x2) |
| Estimated subtree cost    | 13.0392 | 13.0373 |
| Final conclusion          | Effectively tied: measured average elapsed was 882.4 ms and average CPU was 913.8 ms, using the same physical plan as B. | Effectively tied: measured average elapsed was 842.0 ms and average CPU was 913.8 ms, using the same physical plan as A. |

## 9. Conclusion

Developer A and Developer B return the same **187,965** rows and SQL Server compiles both queries into essentially the **same parallel physical plan**: two covering index scans, repartition streams, a bitmap, a hash semi join, a sort, and a gather stream. Both perform the same **10,018 logical reads** and the same **4 physical reads** in the captured warm run.

The five alternating runs make Developer B look slightly faster on average elapsed time (**842.0 ms** versus **882.4 ms**, about 4.6% lower), while both had the same average CPU time (**913.8 ms** each). Because the operators, row counts, reads, and plans are identical, that difference is measurement/parallel-scheduling noise rather than a structural advantage. The honest answer from the measurements is that **neither query is reliably faster in this database state**.

That could change if the data or indexes change. For example, if an index led with `Enrollments.StudentId`, a nested-loops semi join using an **Index Seek** per student could make `EXISTS` (Developer B) especially efficient for selective data. Conversely, if the optimizer stopped simplifying Developer A's `DISTINCT` join into a semi join, Developer A would need an explicit aggregate or sort to remove duplicates. Changes in enrollment cardinality, statistics, memory grants, parallelism thresholds, or the number of students with many enrollments could also change the chosen join type and make the two forms diverge. The conclusion must therefore come from re-measuring actual execution plans and reads after any such change, not from the estimated cost alone.
