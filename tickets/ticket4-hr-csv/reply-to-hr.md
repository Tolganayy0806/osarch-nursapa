# Reply to Aliya B. (HR)

**Subject:** Re: staff list — clean file, department report, and 3 questions

Hello Aliya,

I cleaned up the staff list. Two files are attached: `staff-clean.csv` (one row per person) and `staff-report.html` (by department, with the number of people and the salary total for each).

**What I found in the file (47 rows):**
- 5 people were in the list twice (IDs 1001, 1005, 1011, 1020, 1033). The two rows differed only in capital letters, spaces and the date format, so they were hard to see. I kept the first row of each and removed the second.
- The names look strange because of capital letters and spaces: some were all lower case, some ALL UPPER CASE, some had extra spaces. The file itself is not damaged and the letters are intact. I wrote the names in the usual form.
- The departments were typed in 20 different ways (for example `IT`, `it`, `I.T.`, `Information Technology`). I made them five: IT, Finance, HR, Sales, Operations.
- Dates came in three formats; all are now `yyyy-MM-dd`.

**4 rows I could not repair. They are in the file, marked FLAGGED, and need your decision:**
| ID | Problem |
|---|---|
| 1039 | no e-mail |
| 1040 | no department |
| 1041 | no name |
| 1042 | the hire date 31.02.2023 does not exist (this looks like a test record, `Тест Тестов`) |

**Three questions:**
1. Dates like `4/12/2022` (ID 1003) and `12/1/2018` (ID 1016) can be read two ways. I read them as month/day, because other dates in the same column (for example `8/19/2024`) can only be read that way. Is that right?
2. Is ID 1042 a real person or a test? If it is a test, I will leave it out.
3. The report includes salaries. Will it stay inside HR? If not, I can make a version without them.

**For every month:** save the new export as a CSV and run the script with two paths, the file and an output folder (instructions are at the top of the script; `Get-Help .\Build-StaffReport.ps1 -Full` shows them). You get the same two files and a line like `Rows in: 47 | duplicates removed: 5 | flagged: 4 | OK: 38`. If a row cannot be repaired, it is counted there and not hidden.

Thank you,
Tolganay
