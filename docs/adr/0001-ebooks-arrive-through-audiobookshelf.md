# Ebooks arrive through Audiobookshelf; the Helper fetches them, not Stacks

The app reads books only from Audiobookshelf. Ebook Get is the one other connection: the app asks the Helper (`/ebooks/search`, `/ebooks/get`, `/ebooks/downloads`) to find and fetch an ebook, and the Helper drops the file where Audiobookshelf will pick it up. The app never stores an ebook it fetched outside Audiobookshelf. That way offline downloads, progress sync and read-along keep working the way they already do.

## Considered Options

- **The app downloads straight from Stacks and keeps the EPUB on the device.** Rejected: it adds a second store, a second login and no progress sync.
- **The Helper searches and hands each MD5 to Stacks.** Deferred. Stacks has no search API, and Anna's Archive needs FlareSolverr in Docker, which this machine doesn't have. The Helper already fetches the same MD5s from LibGen. Revisit this only for an Anna's Archive membership (fast downloads).

## Consequences

This build can't go to the App Store: App Review rejects shadow-library search, and upstream AudioBooth is already listed. Distribution is iloader sideloading, later TestFlight internal testing.
