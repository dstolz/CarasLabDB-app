# Export and custom SQL

## Export a table

**Export → WS** (Ctrl+E) puts the table of the tab you are on, with its filters, in
the MATLAB workspace. Give a variable name and press **Export**. An existing
variable is replaced only after asking.

If more than 5000 rows match, only the first 5000 are exported and the app says so.
Narrow the filters to get all of them.

## Custom SQL

The **Custom SQL** tab runs a query of your own. Type one SELECT or WITH statement
and press **Run** (Ctrl+Enter). For example:

```sql
SELECT subject_id, sex, date_of_birth
FROM lab.subject
ORDER BY subject_id;
```

It runs in a read-only transaction and is stopped after 60 seconds. That keeps you
from changing something by accident. What you may read is decided by your login.

**Recall:** lists the queries that worked, also from earlier days.
**Export → WS** (Ctrl+E) exports the result.
