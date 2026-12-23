# When a save fails

An error does not always mean that nothing was stored. After an error with an
event the app asks the database before it says anything. Read the message: it says
which of these it is.

When a project, an animal, a session or a colony record is refused, the message is
the database's reason, and the form stays open with what you typed.

## Nothing was saved

The message starts with *Nothing was saved* and gives the reason, usually a value
the database does not accept. The form is still open. Change it and save again.

A message that begins with *colony records are entered in the master log until
cut-over* means that nothing was written either:
[enter it in the master log](Colony-and-Protocols#while-the-master-log-is-in-use).

## The event was saved after all

The connection can drop just as the answer comes back. The app then looks, finds
the event and says that it *was* saved. Do not enter it again.

## It is not known

The database could not be asked. Leave the form open and save again when the
connection is back: the same event cannot be recorded twice from one form. If you
have to close it, look for the event on the Events tab before you enter it again.

For the husbandry sheet see
[Daily husbandry](Daily-Husbandry#if-saving-reports-an-error).

## Someone else changed it

While your form was open, another person changed a field you were about to write.
Nothing of yours is written. This holds for every record that is changed in place:
a project with its people and links, an animal, a session, a colony record, an
approved number and a scan directory. Only the fields you write are compared, so a
change to another field does not stop your save.

Usually the app sees it before it sends anything, and shows what you started from
and what it is now:

- **Reload form** shows the current values. What you typed is not kept.
- **Go back** keeps your form, so that you can compare or copy first.

A change that arrives in the very moment of saving is refused by the database
itself. The message then starts with *Somebody changed this record while you had it
open* and shows, for each field that differs, what you started from, what is stored
now and what you typed:

- **Reload form** shows what is stored. What you typed is dropped.
- **Keep editing** keeps what you typed in the form. It cannot be saved over the
  other change until the form is reloaded.

Two people who add the first approved number of a species do not overwrite each
other either: the second is told. A time in the hour that the clocks repeat in
autumn can be reported as changed when it was not; reload the form and check it.

## The connection is lost

If every action fails, close the app and start it again. Tell the administrator if
you still cannot sign in.
