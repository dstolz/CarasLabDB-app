# Ask the database

**Ask…** (Ctrl+Shift+A) opens a window where a language model answers questions
about the database, for example *How many recordings does SUBJ-ID-0123 have?*

## What it can and cannot do

- It only reads. It has a login of its own that cannot write, and the window does
  not start with one that can.
- It answers from what the database returned. Each look-up is listed on the right:
  select one to see exactly what was asked and what came back.
- An answer is the model's account of those results. Check every value you use
  against them.
- **TRUNCATED** means that more rows matched than were returned, so a count from
  them is not a total.

## Where your questions go

Your questions, and the rows that are looked up for them, are sent to the service
named in the line at the top. With Ollama on this computer they stay here.

## Use it

Type a question and press **Ask** (Enter). **Stop** (Esc) ends it. **New conversation**
(Ctrl+N) makes the model forget the questions so far. **Export → WS** (Ctrl+E) puts
the look-ups and the conversation in the MATLAB workspace.

## Set it up

Once per computer. The
[README](https://github.com/dstolz/CarasLabDB-app/blob/main/README.md) lists what
has to be installed. **Settings…** then asks for:

| Field | What it is |
|---|---|
| **API** | the kind of service |
| **Model** | the model's name, as the service spells it |
| **Base URL** | the service's address; empty for its own |
| **Database tools** | the program that reads the database |
| **Read-only connection** | the server, database and read-only login, without a password |
| **Time-out (s)**, **Rounds of tool calls** | how long, and how many look-ups, one question may take |

The password of the read-only login goes in your password file. The key of the
service is set with **API key…** and kept in the MATLAB vault, never in the
settings.
