# Sync (Phase 3)

Offline-first: SQLite is the source of truth. UI never calls the network.

- Every write goes through a repository that, in one Drift transaction,
  writes the row (bumping `updatedAt`) and calls `db.enqueue(entity, id)`.
- `SyncEngine` (to be written) runs on app start, app resume, after writes
  (debounced) and on "ซิงก์ตอนนี้":
  1. **push** — drain `outbox`, send rows to Supabase RPC `push_changes`,
     server upserts by `id` with last-write-wins on `updated_at`.
  2. **pull** — call `pull_changes(since: cursor)`, upsert returned rows,
     store new cursor in `kv['pull_cursor']`.
- Guest → signed in: set `userId` on all local rows, enqueue everything,
  push. Client UUIDs make the merge idempotent.
