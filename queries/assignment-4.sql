-- Task 01
SELECT c.Code, c.Title, d.Name AS Department, c.CreditHours, c.Price
FROM academic.Courses AS c
INNER JOIN academic.Departments AS d ON d.Id = c.DepartmentId
WHERE c.IsActive = 1
ORDER BY c.Price DESC, c.Code ASC;

-- Task 02
SELECT d.Code AS DeptCode,
       d.Name AS Department,
       c.Code AS CourseCode,
       COALESCE(c.Title, 'No Courses Available') AS Course
FROM academic.Departments AS d
LEFT JOIN academic.Courses AS c ON c.DepartmentId = d.Id
ORDER BY d.Code ASC, Course ASC;

-- Task 03
SELECT s.StudentNumber,
       u.FirstName + ' ' + u.LastName AS FullName,
       u.Email,
       COALESCE(NULLIF(LTRIM(RTRIM(u.PhoneNumber)), ''), 'Not Provided') AS Phone,
       s.AdmissionDate,
       DATEDIFF(DAY, s.AdmissionDate, CAST(SYSUTCDATETIME() AS date)) AS DaysSinceAdmission,
       s.CurrentGpa AS GPA
FROM [identity].StudentProfiles AS s
INNER JOIN [identity].Users AS u ON u.Id = s.UserId
ORDER BY s.AdmissionDate DESC, s.StudentNumber ASC;

-- Task 04
SELECT c.Code, c.Title AS Course, c.CreditHours, c.Price
FROM academic.Courses AS c
WHERE c.IsActive = 1
  AND NOT EXISTS (SELECT 1 FROM content.CourseModules AS m WHERE m.CourseId = c.Id)
ORDER BY c.CreditHours DESC, c.Code ASC;

-- Task 05
SELECT s.StudentNumber,
       i.InvoiceNumber,
       i.TotalAmount AS Total,
       i.PaidAmount AS Paid,
       i.TotalAmount - i.PaidAmount AS Remaining,
       CONVERT(varchar(16), i.DueAtUtc, 120) AS DueAtUtc,
       DATEDIFF(DAY, CAST(SYSUTCDATETIME() AS date), CAST(i.DueAtUtc AS date)) AS DaysUntilDue
FROM finance.Invoices AS i
INNER JOIN [identity].StudentProfiles AS s ON s.Id = i.StudentId
WHERE i.PaidAmount < i.TotalAmount
ORDER BY Remaining DESC, i.InvoiceNumber ASC;

-- Task 06
SELECT i.InvoiceNumber,
       i.TotalAmount AS InvoiceTotal,
       ISNULL(p.Amount, 0) AS Payment,
       CONVERT(varchar(16), p.PaidAtUtc, 120) AS PaidAtUtc,
       CASE WHEN p.Id IS NULL THEN 'No Qualifying Payment' ELSE 'Payment Recorded' END AS Status
FROM finance.Invoices AS i
LEFT JOIN finance.Payments AS p ON p.InvoiceId = i.Id AND p.Amount >= 500
ORDER BY i.InvoiceNumber ASC, p.PaidAtUtc DESC;

-- Task 07
SELECT c.Title AS Course,
       c.Code + '-' + s.SectionCode AS Section,
       t.Name AS Term,
       s.Capacity AS Seats,
       DATEDIFF(DAY, t.StartDate, t.EndDate) AS TermLengthDays
FROM delivery.Sections AS s
INNER JOIN academic.Courses AS c ON c.Id = s.CourseId
INNER JOIN delivery.AcademicTerms AS t ON t.Id = s.TermId
WHERE c.IsActive = 1
ORDER BY t.StartDate DESC, Section ASC;

-- Task 08
SELECT s.StudentNumber,
       u.FirstName + ' ' + u.LastName AS FullName,
       sec.SectionCode AS Section,
       CONVERT(varchar(16), e.EnrolledAtUtc, 120) AS EnrolledAtUtc,
       e.FinalScore,
       ISNULL(e.FinalGrade, 'Pending') AS Grade
FROM delivery.Enrollments AS e
INNER JOIN [identity].StudentProfiles AS s ON s.Id = e.StudentId
INNER JOIN [identity].Users AS u ON u.Id = s.UserId
INNER JOIN delivery.Sections AS sec ON sec.Id = e.SectionId
ORDER BY e.FinalScore DESC, s.StudentNumber ASC;

-- Task 09
SELECT c.Title AS Course,
       m.Title AS Module,
       l.Title AS Lesson,
       COALESCE(l.EstimatedMinutes, 0) AS Minutes,
       CASE WHEN m.Id IS NULL THEN 'Module Missing'
            WHEN l.Id IS NULL THEN 'Lesson Missing'
            WHEN l.IsPublished = 0 THEN 'Draft'
            ELSE 'Ready' END AS Status
FROM academic.Courses AS c
LEFT JOIN content.CourseModules AS m ON m.CourseId = c.Id
LEFT JOIN content.Lessons AS l ON l.ModuleId = m.Id
ORDER BY c.Title ASC, m.SortOrder ASC, l.SortOrder ASC;

-- Task 10
SELECT ip.EmployeeNumber,
       u.FirstName + ' ' + u.LastName AS Instructor,
       ip.AcademicTitle AS Title,
       c.Title AS Course,
       s.SectionCode AS Section,
       DATEDIFF(MONTH, ip.HireDate, CAST(SYSUTCDATETIME() AS date)) AS MonthsOfService,
       CASE WHEN si.IsPrimary = 1 THEN 'Lead Instructor' ELSE 'Supporting Instructor' END AS Responsibility
FROM delivery.SectionInstructors AS si
INNER JOIN [identity].InstructorProfiles AS ip ON ip.Id = si.InstructorId
INNER JOIN [identity].Users AS u ON u.Id = ip.UserId
INNER JOIN delivery.Sections AS s ON s.Id = si.SectionId
INNER JOIN academic.Courses AS c ON c.Id = s.CourseId
ORDER BY ip.HireDate ASC, Instructor ASC, s.SectionCode ASC;

-- Task 11
SELECT s.StudentNumber,
       u.FirstName + ' ' + u.LastName AS Name,
       c.Code,
       c.Title AS Course,
       sec.SectionCode AS Section,
       c.PassingScore AS PassMark,
       e.FinalScore AS Score,
       e.FinalScore - c.PassingScore AS Difference,
       CASE WHEN e.FinalScore IS NULL THEN 'Pending'
            WHEN e.FinalScore >= c.PassingScore THEN 'Passed'
            ELSE 'Failed' END AS Result
FROM delivery.Enrollments AS e
INNER JOIN [identity].StudentProfiles AS s ON s.Id = e.StudentId
INNER JOIN [identity].Users AS u ON u.Id = s.UserId
INNER JOIN delivery.Sections AS sec ON sec.Id = e.SectionId
INNER JOIN academic.Courses AS c ON c.Id = sec.CourseId
ORDER BY c.Title ASC, e.FinalScore DESC, s.StudentNumber ASC;

-- Task 12
SELECT c.Title AS Course,
       s.SectionCode AS Section,
       s.Capacity,
       COUNT(*) AS SeatsTaken,
       s.Capacity - COUNT(*) AS SeatsLeft,
       CAST(COUNT(*) * 100.0 / NULLIF(s.Capacity, 0) AS decimal(9, 2)) AS OccupancyPct
FROM delivery.Sections AS s
INNER JOIN academic.Courses AS c ON c.Id = s.CourseId
INNER JOIN delivery.Enrollments AS e ON e.SectionId = s.Id
INNER JOIN ref.EnrollmentStatuses AS es ON es.Id = e.EnrollmentStatusId AND es.CountsTowardCapacity = 1
WHERE c.IsActive = 1
GROUP BY s.Id, c.Title, s.SectionCode, s.Capacity
HAVING COUNT(*) >= 20
ORDER BY OccupancyPct DESC, Section ASC;

-- Task 13
SELECT c.Code,
       c.Title AS Course,
       COUNT(*) AS Graded,
       MAX(e.FinalScore) AS Highest,
       MIN(e.FinalScore) AS Lowest,
       CAST(AVG(e.FinalScore) AS decimal(5, 2)) AS Average,
       SUM(CASE WHEN e.FinalScore >= c.PassingScore THEN 1 ELSE 0 END) AS Passed,
       SUM(CASE WHEN e.FinalScore < c.PassingScore THEN 1 ELSE 0 END) AS Failed
FROM academic.Courses AS c
INNER JOIN delivery.Sections AS s ON s.CourseId = c.Id
INNER JOIN delivery.Enrollments AS e ON e.SectionId = s.Id
WHERE c.IsActive = 1
  AND e.FinalScore IS NOT NULL
GROUP BY c.Id, c.Code, c.Title, c.PassingScore
HAVING COUNT(*) >= 10
   AND AVG(e.FinalScore) >= 85
ORDER BY Average DESC, c.Code ASC;

-- Task 14
SELECT YEAR(e.EnrolledAtUtc) AS Year,
       MONTH(e.EnrolledAtUtc) AS MonthNumber,
       DATENAME(MONTH, e.EnrolledAtUtc) AS Month,
       COUNT(*) AS Enrollments,
       COUNT(DISTINCT e.StudentId) AS Students,
       COUNT(DISTINCT s.CourseId) AS Courses
FROM delivery.Enrollments AS e
INNER JOIN delivery.Sections AS s ON s.Id = e.SectionId
WHERE YEAR(e.EnrolledAtUtc) = YEAR(SYSUTCDATETIME())
GROUP BY YEAR(e.EnrolledAtUtc), MONTH(e.EnrolledAtUtc), DATENAME(MONTH, e.EnrolledAtUtc)
HAVING COUNT(*) >= 20
ORDER BY Year ASC, MonthNumber ASC;

-- Task 15
SELECT c.Code, c.Title, c.Price
FROM academic.Courses AS c
WHERE c.IsActive = 1
  AND c.Price > (SELECT AVG(Price) FROM academic.Courses WHERE IsActive = 1)
ORDER BY c.Price DESC, c.Code ASC;

-- Task 16
SELECT c.Code, c.Title AS Course, c.CreditHours, c.Price
FROM academic.Courses AS c
WHERE c.IsActive = 1
  AND c.CreditHours IN (
      SELECT DISTINCT TOP 2 CreditHours
      FROM academic.Courses
      WHERE IsActive = 1
      ORDER BY CreditHours DESC
  )
ORDER BY c.CreditHours DESC, c.Price DESC, c.Code ASC;

-- Task 17
SELECT c.Code, c.Title AS Course, c.CreditHours, c.Price
FROM academic.Courses AS c
WHERE c.IsActive = 1
  AND c.Price = (
      SELECT MAX(Price)
      FROM academic.Courses
      WHERE IsActive = 1
        AND Price < (SELECT MAX(Price) FROM academic.Courses WHERE IsActive = 1)
  )
ORDER BY c.CreditHours DESC, c.Title ASC, c.Code ASC;

-- Task 18
SELECT d.Name AS Department, c.Code, c.Title, c.Price
FROM academic.Courses AS c
INNER JOIN academic.Departments AS d ON d.Id = c.DepartmentId
WHERE c.IsActive = 1
  AND c.Price = (
      SELECT MAX(c2.Price)
      FROM academic.Courses AS c2
      WHERE c2.DepartmentId = c.DepartmentId
        AND c2.IsActive = 1
  )
ORDER BY Department ASC, Title ASC, Code ASC;

-- Task 19
SELECT d.Name AS Department,
       COUNT(*) AS GradedCourses,
       CAST(AVG(ca.CourseAverage) AS decimal(5, 2)) AS DepartmentAverage
FROM (
    SELECT c.DepartmentId, c.Id, AVG(e.FinalScore) AS CourseAverage
    FROM academic.Courses AS c
    INNER JOIN delivery.Sections AS s ON s.CourseId = c.Id
    INNER JOIN delivery.Enrollments AS e ON e.SectionId = s.Id
    WHERE e.FinalScore IS NOT NULL
    GROUP BY c.DepartmentId, c.Id
) AS ca
INNER JOIN academic.Departments AS d ON d.Id = ca.DepartmentId
GROUP BY d.Id, d.Name
ORDER BY DepartmentAverage DESC, Department ASC;

-- Task 20
SET STATISTICS IO ON;
SET STATISTICS TIME ON;

SELECT DISTINCT s.Id, s.StudentNumber
FROM [identity].StudentProfiles AS s
INNER JOIN delivery.Enrollments AS e ON e.StudentId = s.Id
ORDER BY s.StudentNumber, s.Id;

SELECT s.Id, s.StudentNumber
FROM [identity].StudentProfiles AS s
WHERE EXISTS (
    SELECT 1
    FROM delivery.Enrollments AS e
    WHERE e.StudentId = s.Id
)
ORDER BY s.StudentNumber, s.Id;

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;
