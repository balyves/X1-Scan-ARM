# Scan journal

X1 Scan notes each scan and each export in a readable file.

## The file X1Scan-journal.csv {#journal}

- Each folder where X1 Scan writes holds a file X1Scan-journal.csv. It opens in Numbers or Excel.
- One line per scan or export: date, files, holder, resolution, duration and result.
- The result is “completed”, “stopped” or “error”. The Message column then gives the message’s identifier, e.g. disk-full or stopped-by-user (see [Troubleshooting](troubleshooting.md)).
- “error” with a master: the master is written, but not the raw TIFF asked for.
- If Excel puts everything in one column: Data › Text to Columns, semicolon separator.
- A scan that stopped or failed has its line too.
- The journal is never rewritten: lines are added at the end.
- If it could not be written, the status bar shows “Journal not written”. Its tooltip gives the reason. The warning stays until the next line written or the next scan.
