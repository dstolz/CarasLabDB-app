# Starting the app and signing in

## What you need

- MATLAB R2024b or later with the Database Toolbox.
- The app's repository, cloned with its submodules (the
  [README](https://github.com/dstolz/CarasLabDB-app/blob/main/README.md) has the
  command).
- A database login of your own. The administrator creates it; see
  [Members and logins](https://github.com/dstolz/CarasLabDB/wiki/Members-and-Logins).

## Start

In MATLAB, in the app's folder:

```matlab
startCarasLabDBApp
```

If it says that the client is missing, run the command it shows
(`git submodule update --init`) and start again.

A script that already holds a connection can open the app on it:
`startCarasLabDBApp(db)`. That connection stays open when the app is closed.

## Sign in

The window *Connect to CarasLabDB* asks for:

| Field | What to type |
|---|---|
| **Server**, **Port**, **Database** | where the database is, as the administrator gave it |
| **Username**, **Password** | your own login |
| **Your email (person)** | leave it empty if your login is linked to you; otherwise your email as the lab has it |

Press **Connect** (Enter). Everything but the password is remembered for the
next time. The password is never stored.

If the app cannot tell who you are, it asks. **Go back** lets you type your
email. **Continue without a person** works too, but then nothing you add names
you; the database still records the login.

## Close

Close the window. Its place, the tab, the **Active only** setting, the tag
filter and your queries are remembered.
