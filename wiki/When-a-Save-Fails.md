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
Nothing of yours is written, and the message shows what you started from and what
it is now.

- **Reload form** shows the current values. What you typed is not kept.
- **Go back** keeps your form, so that you can compare or copy first.

## The connection is lost

If every action fails, close the app and start it again. Tell the administrator if
you still cannot sign in.
