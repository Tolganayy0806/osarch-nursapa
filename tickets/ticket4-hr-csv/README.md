# Ticket 4 — HR sent a spreadsheet and it is a disaster

## 1. What was asked

```
From: Aliya B. (HR)
Subject: staff list

Attached is our staff list. I need it by department with totals, and
some people are in there twice I think. Also the names look strange
in some places. Could you just clean it up? We will need this every
month from now on.
```

## 2. What was actually needed

**"Every month from now on" means a tool, not a clean-up.** If I fixed the file by hand it would be correct once. So the deliverable is one script with the input and output paths as parameters, so that Aliya (or I, next month) can run it on a new export with no editing.

**"Some people are in there twice, I think" is wrong in two ways.** There are 5 people twice, not "some", and a simple duplicate check would not find most of them: the two rows of the same person differ in letter case (`Қайрат Үсенов` and `ҚАЙРАТ ҮСЕНОВ`), in spaces around the e-mail (1005, 1033), in the department spelling (`HR` and `Human Resources`, `Sales` and `sales`) and in the date format (`2021-03-15` and `15.03.2021`). They only match after the values are normalised, so the script normalises first and compares afterwards.

**"The names look strange" is not an encoding problem.** I checked it: the file is valid UTF-8, with no byte order mark and with normal line endings (`evidence/input-diagnosis.txt`, part 4). The Kazakh and Russian letters are intact. The names look strange because 5 are all lower case, 5 are ALL UPPER CASE and 3 have extra spaces. Treating it as an encoding problem would have found nothing.

**"By department with totals" does not say which totals.** I assumed two: the number of people and the total salary of each department. The file has a Salary column, so both are possible.

**"Clean it up" does not say what clean means, or what to do with rows that cannot be repaired.** I defined it (section 3) and decided that a row that cannot be repaired stays in the output, marked `FLAGGED` with the reason, and is counted. A silent deletion would mean HR could not trust the report.

**Questions I would have asked Aliya, and what I assumed instead:**

| Question | What I assumed |
|---|---|
| Which totals do you need? | Headcount and salary total per department |
| When a person is in twice, which row is right? | The first one; the rest are counted as duplicates |
| Are `4/12/2022` and `12/1/2018` the 4th of December or the 12th of April? | Month first. The four slash dates that can only be read one way (`8/19/2024`, `2/14/2021`, `7/14/2023`, `9/30/2016`) are all month first, so I read the whole column that way and the script prints how many dates relied on this |
| Is `Тест Тестов` (test@company.kz, hire date 31.02.2023) a real person? | He is flagged because the date does not exist; HR decides whether to delete him |
| Should salaries be in a report that may be forwarded? | The report stays inside HR, so salaries are included |
| Will the export always have the same columns? | Yes; if a column is missing the script stops with a message |

## 3. What I did

**Looked before fixing.** I ran commands that change nothing, to find every problem in `input/staff-raw.csv` (47 rows). The full commands and outputs are in `evidence/input-diagnosis.txt`. Summary:

| Problem | Rows | What the script does |
|---|---|---|
| Same person twice | 5 pairs: 1001, 1005, 1011, 1020, 1033 | Normalises, then removes by e-mail; keeps the first row |
| Department spelled 20 ways for 5 departments (`IT`, `it`, `it `, `I.T.`, `Information Technology`, `FIN`, `ops`, `Human Resources` …) | all rows with a department | Lookup table to IT, Finance, HR, Sales, Operations; a spelling not in the table is flagged |
| Empty required field | 1041 (name), 1039 (e-mail), 1040 (department) | Flagged |
| Date as `dd.MM.yyyy` | 13 rows | Repaired to `yyyy-MM-dd` |
| Date as `M/d/yyyy` | 9 rows (2 depend on the month-first assumption) | Repaired to `yyyy-MM-dd`; the script prints how many |
| Date that does not exist | 1042: `31.02.2023` | Flagged |
| Names in lower or UPPER case, extra spaces | 5 + 5 + 3 rows | Spaces trimmed, written as Title Case |
| E-mail in capitals or with a trailing space | 1001, 1020 / 1033, 1005 | Trimmed and lower-cased |

**Wrote `Build-StaffReport.ps1`.** Parameters `-InputPath` and `-OutputDir`, comment-based help, a clear error and exit code 1 when the file is missing or is not the HR export, and a summary line in the console. It writes `staff-clean.csv` (one row per person, flagged rows included, with `Status` and `Issue` columns) and `staff-report.html` (a summary, one section per department with its headcount and salary total, and a list of flagged rows). The export uses `Export-Csv` straight from the objects; there is no `Format-Table` before an export.

**Run from another folder, with my own paths as arguments:**

```
cd ~
pwsh -NoProfile -File C:\Users\Asus\Desktop\Githubrepo\tickets\ticket4-hr-csv\Build-StaffReport.ps1 -InputPath C:\Users\Asus\Desktop\Githubrepo\tickets\ticket4-hr-csv\input\staff-raw.csv -OutputDir C:\Users\Asus\Desktop\Githubrepo\tickets\ticket4-hr-csv\output
```

```
Rows in: 47 | duplicates removed: 5 | flagged: 4 | OK: 38
Note: 2 date(s) with a slash were read as month/day/year (M/d/yyyy).
```

**Rows add up:** in = OK + flagged + duplicates, so 47 = 38 + 4 + 5. The script stops with an error if they do not add up. The 4 flagged rows:

| EmployeeID | Reason |
|---|---|
| 1039 | empty Email |
| 1040 | empty Department |
| 1041 | empty FullName |
| 1042 | invalid HireDate `31.02.2023` |

The report counts 42 people (the 38 OK rows plus the 4 flagged rows, which stay visible): Finance 8, HR 7, IT 11, Operations 7, Sales 8, and 1 with no department (row 1040). Flagged people are counted in their department, so HR sees them in the totals and can fix them.

**Decisions and alternatives:**
- **Duplicates by e-mail vs by EmployeeID.** In this file both find the same 5 people. I chose the e-mail because an ID can be mistyped or reused while the address identifies the person; the cost is that a row with an empty e-mail cannot be matched, so it is flagged instead.
- **Slash dates: read as month first vs flag them all.** Flagging all 9 would have been the safest, but it would put 9 correct rows into the "problem" list every month and Aliya would stop reading it. The four dates that can only be read one way give evidence for month first, so I repair them, and the script prints how many dates relied on the assumption. If Aliya says the export changed format, the rule is one line.
- **Flag a bad row vs delete it.** Deleting the test person would make the report cleaner, but the report would then have fewer rows than the file with no trace. I keep the row and say why.
- **Title Case for names vs leaving them as they are.** Leaving them would keep the "strange" look the ticket complains about. The risk is a name that should keep unusual capitals; there is none in this file, and the original is still in `input/`.
- **`Write-Error` and `exit 1` vs `throw`.** `throw` prints a stack trace; the ticket asks for a clear message and a non-zero exit code.

**Another machine.** I sent only the script and `staff-raw.csv` to a classmate. Her run produced the same numbers (`evidence/run-on-another-machine.txt`).

## 4. Evidence

- [input/staff-raw.csv](input/staff-raw.csv): the file as received, unmodified; the thing the script was written against.
- [output/staff-clean.csv](output/staff-clean.csv): the result; 42 rows, 38 `OK` and 4 `FLAGGED` with the reason in `Issue`.
- [output/staff-report.html](output/staff-report.html): the report by department, with headcount, salary totals and the flagged rows.
- [evidence/input-diagnosis.txt](evidence/input-diagnosis.txt): the commands and real output that found every problem in the input, and the check that the file is valid UTF-8.
- [evidence/get-help-output.txt](evidence/get-help-output.txt): `Get-Help` works on my own script, so the comment-based help is real.
- [evidence/missing-file-error.txt](evidence/missing-file-error.txt): a wrong path gives `Input file not found` and exit code 1, with no stack trace.
- [evidence/run-on-another-machine.txt](evidence/run-on-another-machine.txt): a classmate ran the script on her own computer; same numbers as mine. Her first attempt is included, because it failed (files not in her folder).
- [reply-to-hr.md](reply-to-hr.md): the answer to Aliya, with the findings and the 3 open questions.

## What did not work the first time

- On the other computer the first attempt failed before the script started: the script and the CSV were not in her folder, so PowerShell said the path did not exist. I only sent two files, and files sent by chat do not always arrive where the other person looks. The second attempt worked.
- My own check of departments missed the spaces at the beginning of a value, such as ` Information Technology`: `Import-Csv` drops leading spaces by itself, so they were invisible in my output, while trailing spaces (`hr `, `it `) were visible. The script trims everything, so the result is the same, but my count of spellings was lower than the count of what was actually typed.

## 5. What I would do differently

- I would send the script and the data together in one zip with a one-page instruction, so file names and folders do not change on the way, and I would ask for the other person's run before I wrote the README, because that is the step most likely to fail.
- I would ask Aliya about the two slash dates that depend on my assumption (`4/12/2022` and `12/1/2018`) before the first monthly run, instead of building the rule into the script.
- The script prints a summary, but it does not save it. Next time I would also write a small log file with the same summary in the output folder, so that next month's run can be compared with this month's.
- I would keep salaries out of the HTML report by default and add them with a switch, because a department report is more likely to be forwarded than the clean CSV.
