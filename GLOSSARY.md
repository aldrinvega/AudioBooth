# AudioBooth (personal fork)

An iOS companion for Audiobookshelf, extended so ebooks can be found, fetched and read alongside the audiobooks they belong to.

## Language

### Sources

**Audiobookshelf**:
The server that holds every audiobook and ebook the app shows. It is the only place the app reads books from.
_Avoid_: ABS server, backend

**Helper**:
The personal server that searches the ebook catalog and fetches ebooks onto the same machine as Audiobookshelf.
_Avoid_: retro helper, proxy, Stacks

**Stacks**:
An Anna's Archive download queue that may later sit behind the Helper. It is not part of the current design.
_Avoid_: using it as a name for the Helper or for ebook fetching in general

### Ebooks

**Ebook Get**:
Finding an ebook in the catalog from inside the app and asking the Helper to fetch it.
_Avoid_: download (that word means saving a book to the device for offline use), request, queue

**Companion ebook**:
An ebook stored with the audiobook of the same work, so both open as one book and read-along works.
_Avoid_: supplementary ebook, paired ebook

**Standalone ebook**:
An ebook with no matching audiobook, kept in the Ebooks library for reading only.
_Avoid_: orphan ebook, ebook-only item

**Match**:
The one audiobook whose work is the same as a fetched ebook's, judged by title and author. No match, or more than one, means there is no Match.
_Avoid_: pair, link

**Summary audiobook**:
A short audiobook that summarises another book (the "Key Ideas" titles). It is never a Match.
_Avoid_: Key Ideas book, abridged

**Ebooks library**:
The Audiobookshelf library that holds standalone ebooks.
_Avoid_: ebook shelf, reading library

### Reading

**Reader**:
The screen where an ebook is read, with or without audio playing.
_Avoid_: ebook viewer, read-along screen

**Read-along**:
Reading a companion ebook while its audiobook plays, with the narrated sentence highlighted.
_Avoid_: sync mode, immersion reading

**Earmark**:
The visual design the Reader and its sheets follow (the "Glass Audiobook Reader" design).
_Avoid_: glass UI, new design
