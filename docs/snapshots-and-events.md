# Snapshots, events and the move ID, explained simply

## The short version

- A **snapshot** is a **photo**: which files are in the folder *right now*.
- An **event** is a **line in a diary**: one thing that *just happened*.
- A **move ID** is a **matching ticket**: it connects the two diary lines that belong to one rename.

## Imagine a room

You want to know what happens in a room while you are away.

**Way 1: photos.** You take a photo at 14:00 and another at 15:00, then compare them. The chair is gone
and there is a new lamp. But you do not know *when* that happened. And if someone came in at 14:20 and left
at 14:40, you will never know: they are in neither photo.

**Way 2: a diary.** Someone sits in the room and writes down everything:

```
14:10  the chair was taken out
14:20  Ana came in
14:40  Ana left
14:50  a lamp was brought in
```

Now you know every step and its time. But the diary does not list what was already in the room at the start.

In our project, the room is the folder, the photos are **snapshots** and the diary is the **event log**.

## The same thing with files

At 14:00 the folder contains `homework.txt` and `old.txt`. Then you do this:

| Time | You do |
|---|---|
| 14:10 | create `photo.jpg` |
| 14:20 | create `temp.txt` |
| 14:30 | delete `temp.txt` |
| 14:40 | delete `old.txt` |

**The snapshots** (simplified, only the names):

| Photo at 14:00 | Photo at 15:00 |
|---|---|
| `homework.txt` | `homework.txt` |
| `old.txt` | |
| | `photo.jpg` |

Comparing them tells us: `old.txt` disappeared and `photo.jpg` appeared. **There is no sign of `temp.txt`.**

**The events** (simplified):

```
14:10  CREATE  photo.jpg
14:20  CREATE  temp.txt
14:30  DELETE  temp.txt
14:40  DELETE  old.txt
```

Here we see `temp.txt`, and the time of everything. But **`homework.txt` is not here**, because nothing
happened to it.

## Side by side

| | Snapshot | Event |
|---|---|---|
| Like | a photo | a line in a diary |
| Says | what **is** in the folder | what **happened** |
| One line means | one file that exists | one thing that happened |
| Saved | at start, at stop, and when you ask | every time something changes |
| Shows files that did not change | yes | no |
| Shows a file created and then deleted | no | yes |
| Shows when something happened | no | yes |
| Where | `snapshots/TIME.tsv`, a new file each time | `events.tsv`, one file that keeps growing |

We need both. The snapshots give the short summary ("1 file appeared, 1 disappeared"), and the events
give the story, with times.

## What is the move ID?

### The problem

You rename **one** file: `draft.txt` becomes `final.txt`. Linux does not say "renamed". It reports
**two** events:

```
MOVED_FROM  draft.txt      "draft.txt left"
MOVED_TO    final.txt      "final.txt arrived"
```

Now imagine two renames at almost the same time:

```
MOVED_FROM  draft.txt
MOVED_FROM  cat.jpg
MOVED_TO    dog.jpg
MOVED_TO    final.txt
```

Which one became which? The names alone cannot tell us for sure.

### The solution

Linux puts the **same number** on both halves of a rename. That number is the move ID:

```
MOVED_FROM  draft.txt  5
MOVED_FROM  cat.jpg    6
MOVED_TO    dog.jpg    6
MOVED_TO    final.txt  5
```

Match the numbers:

- 5 and 5: `draft.txt` became `final.txt`
- 6 and 6: `cat.jpg` became `dog.jpg`

It is like a cloakroom: you get a ticket with a number, and the coat has the same number. The number has no
meaning of its own. It only says "these two belong together". We do not choose it, Linux does, and real ones
are usually bigger, like `48213`.

### What if there is only one half?

We only watch one folder, so sometimes we see just one side of the move:

| What we see | What happened | What we tell the user |
|---|---|---|
| `MOVED_FROM` and `MOVED_TO` with the same ID | the file stayed in our folder with a new name or place | renamed |
| only `MOVED_FROM` | it went to a folder we do not watch | moved out |
| only `MOVED_TO` | it came from a folder we do not watch | moved in |

### And when the ID is 0?

Then the event is not a move. Creating, changing or deleting a file is a single event, so there is
nothing to match:

```
CREATE  photo.jpg  0
DELETE  old.txt    0
```

## See it yourself

This is the best way to understand it. It needs Linux and `sudo apt install inotify-tools`.

**Terminal 1**, the diary:

```bash
mkdir -p /tmp/play
inotifywait -m -e create,delete,moved_from,moved_to --format '%e  %f  %c' /tmp/play
```

`%e` is the event, `%f` is the file name and `%c` is the move ID.

**Terminal 2**, make some changes one at a time and watch terminal 1:

```bash
cd /tmp/play
touch draft.txt            # CREATE, with ID 0
mv draft.txt final.txt     # MOVED_FROM and MOVED_TO, with the same ID
mv final.txt ..            # only MOVED_FROM: it left the folder
mv ../final.txt .          # only MOVED_TO: it came back
rm final.txt               # DELETE, with ID 0
```

For a "snapshot", just run `ls -l /tmp/play` at any moment. It shows what is there now, and nothing about
how it got there.

Press `Ctrl+C` in terminal 1 to stop.

## Check yourself

1. You create `a.txt` and delete it one minute later, between two snapshots. Where can you see it?
2. You see `MOVED_FROM a.txt 9` and `MOVED_TO b.txt 9`. What happened?
3. You see only `MOVED_FROM a.txt 12`. What happened?

<details>
<summary>Answers</summary>

1. Only in the events. It is in neither photo.
2. `a.txt` was renamed to `b.txt`, because both have the ID 9.
3. `a.txt` was moved out of the folder, because no `MOVED_TO` has the ID 12.

</details>
