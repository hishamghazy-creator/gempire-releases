# The board's queued writes: the server contract

The desktop can make a board write with no line: the card shows it at once and
the write waits in this PC's queue. That half is built and proven on
`desktop/offline-writes` (`docs/offline-writes.md` there). This document is the
other half: the six mutations the server has to declare, the route each one
runs, and the answer the client already reads.

The executable version of this contract is `engine/test/support/fake_server.dart`
and its tests in `engine/test/sync_mutations_test.dart`. That fake is the
reference: if the real server and this document disagree, the tests say which
one moved.

Nothing in this document has been deployed, and none of it has been run against
the live server. The ERP server is not in this repository.

## What the client sends

`POST /sync/mutations`, one operation at a time, in queue order:

```json
{"operations": [{
  "operation_id": "op-3f6c...",
  "entity_type": "workflow",
  "entity_id": "11",
  "action": "move",
  "payload": {
    "changes": {},
    "base_values": {},
    "body": {"stage_name": "تصميم", "approve_current": true, "stage_instance_id": 102}
  },
  "base_version": 4,
  "client_timestamp": "2026-12-20T00:41:07Z"
}]}
```

* `operation_id` is the idempotency key: 128 random bits, made on the client.
  The server remembers it and answers a repeat `duplicate`.
* `changes` and `base_values` are the field merge: what the person typed, and
  what the client last saw in each of those fields.
* `body` is the route's own body for an action verb.
* `shown` may also appear inside `payload`. It is what the card displays while
  the write waits. The server must ignore it: it is not a merge and not an
  instruction.
* `base_version` is advisory. `base_values` is what the merge is decided on.

## The six mutations, and the route each one runs

| `entity_type` / `action` | Route the server runs | Payload it uses |
|---|---|---|
| `workflow` / `update` | `PATCH /workflows/{entity_id}` | `changes` + `base_values` on `title, content_text, planned_date, expected_output, content_links` |
| `workflow` / `move` | `POST /production-board/posts/{entity_id}/move` | `body: {stage_name, approve_current, stage_instance_id?, performer_user_id?}` |
| `workflow` / `add_stage` | `POST /workflows/{entity_id}/stages` | `body: {stage_number, stage_name, status, performer_user_id}` |
| `workflow` / `return` | `POST /production-board/posts/{entity_id}/return-to` | `body: {}` |
| `stage` / `assign` | `PATCH /workflow-stage-instances/{entity_id}` | `changes` + `base_values` on `performer_user_id` |
| `stage` / `submit` | `POST /production-board/stages/{entity_id}/act` | `body: {action: "submit", comments}` |

There is no delete mutation, on purpose. A delete is irreversible, and one
replayed hours later can land on a card somebody else has moved on; no
precondition the server can check makes that safe. Delete stays online-only.

## The answer, field by field

```json
{"operation_id": "op-3f6c...", "status": "applied", "server_version": 5,
 "data": {"workflow_instance_id": 11, "current_stage_instance_id": 103, "...": "..."}}
```

* **`operation_id`** must be the one that was sent. The client refuses an answer
  about a different id and keeps the write queued: that is how a write stops
  being marked sent without having been sent.
* **`status`** is one of `applied`, `duplicate`, `conflict`, `rejected`.
* **`data`** is the row the write changed: the **post** row for every
  `workflow` verb, the **stage** row for every `stage` verb. The client writes
  it back into its mirror and draws the card from it; a write it cannot see in
  `data` (or in the next pull) stays marked as waiting.
* **`server_version`** is that row's version after the write.
* **`error`** carries `code` and a person-readable `message`, plus
  `conflicting_fields` when the code is `version_conflict`.

| Status | When | What the client does |
|---|---|---|
| `applied` | the route ran and changed the row | clears the wait once the row is seen to carry it |
| `duplicate` | this `operation_id` has already run | treats it as done, never applies it twice |
| `conflict` + `code: version_conflict` + `conflicting_fields` | `base_values` no longer match the row | keeps the person's words beside the server's value, offers "take the server's" / "try again" |
| `rejected` + `code: business_rule` | the move, the return or the stage action is not legal from where the card actually stands | shows the server's own sentence; never retries |
| `rejected` + `code: not_found` | the record is gone, or no longer this person's | the write is final, the words stay with the person |
| `rejected` + `code: unsupported` | this server has no handler for the verb | final; the client should not have queued it |

## The rules the reference server enforces

These are the ones a queued write runs into when the card moved while the queue
waited. They are decided from the row the server holds, never from the client's
idea of it.

* **The card's current stage** is the stage row named by
  `post.current_stage_instance_id`. Only if that names nothing does the server
  fall back to the first stage not finished.
* **`move`**: the named stage must be on the board's template, and its number
  must be **greater** than the current stage's (a card only moves forward; a
  skip forward is legal, which is how a video goes straight to Review). When
  `body.stage_instance_id` is present it must equal the current stage, or the
  move was made against a board that no longer exists. The stage left becomes
  `Completed`, the destination `InProgress`, the post's pointer moves, and the
  post's version bumps. Assignee policy (who must be named before a card may
  move) is the screen's rule today; this contract does not enforce it.
* **`return`**: one stage back, and the server owns which row that is: the
  highest-numbered stage row below the current one. That row becomes
  `InProgress`, the one the card leaves becomes `Pending`, the post's pointer
  moves, and the post's version bumps. A card on its first stage is refused.
  One stage, never two: a card on Design comes back to Media Production, not to
  Content.
* **`add_stage`**: refused when the card already carries a stage row with that
  name (naming a person on an existing stage is `assign`, and creating a second
  row is the duplicate the web fixed on 2026-12-09). The server allocates the
  stage id. The card does not move. The post's version bumps.
* **`assign`**: `performer_user_id` is the only writable field; a stage's status
  moves through `submit`, never through an assignment. Three-way merge on
  `base_values`; the stage's version bumps.
* **`submit`**: only `action: "submit"`; only the stage the card actually stands
  on; refused if that stage is already `Completed`. The stage becomes
  `Completed` and its version bumps.
* **`update`**: the five post fields are the only writable ones. Three-way merge
  on `base_values`; the post's version bumps.

The three-way merge in both directions: a field the person changed and nobody
else did lands; a field that changed since `base_values` is a conflict, named
field by field, and the server keeps its own copy.

## What the real backend still needs

The ERP server is a separate private repository (`gempire-backend-git`); it is
not in this tree and this sandbox has no access to it. So this is a port, not a
patch. Five edits, in the server's own sync module (`app/sync/merge.py` is the
file the engine's README names):

1. **Declare them.** `GET /sync/capabilities` adds the six entries above to
   `mutations`. Nothing else changes there; `pull_entity_types` already carries
   `workflow` and `stage`.
2. **Dispatch them.** In the `/sync/mutations` handler, map each
   `(entity_type, action)` to the existing route function for that route — the
   same function the direct route calls, not a copy of its logic. `update` and
   `assign` pass `changes` merged against `base_values`; `move`, `add_stage`,
   `return` and `submit` pass `payload.body` straight through.
3. **Assemble the answer.** Return the row the handler changed (`data`) and its
   `server_version`. The route already knows both; the sync answer is that row,
   not a status line.
4. **Map the refusals.** A handler's 409 (someone changed the row) becomes
   `status: "conflict"`, `code: "version_conflict"`, `conflicting_fields` from
   the handler. A handler's 422/400 for an illegal move, return or stage action
   becomes `status: "rejected"`, `code: "business_rule"`, with the handler's own
   message. A 404 becomes `not_found`.
5. **Keep the idempotency.** The operation id is already remembered for the six
   existing mutation types; the six new ones must be recorded in the same
   transaction that applies them, so a retry after a lost answer is answered
   `duplicate` rather than applied twice.

Then the desktop's board buttons queue instead of hiding, with no client change:
the client asks the server what it accepts and only offers what it hears back.

## How this is proven

`engine/test/sync_mutations_test.dart`, 24 cases against the reference server:

* the six are declared, delete is not, and a server that withholds them declares
  nothing;
* a queued save and a queued stage hand-in each apply **once**; the replay is
  answered `duplicate` and `applications[operation_id]` stays 1;
* a move backwards, a move from a stage the card has already left, and a move
  to a stage that is not on the board each come back `rejected` /
  `business_rule`, with the card and its stages untouched;
* a legal move applies, answers with the post row, and finishes the stage it
  leaves; a video may skip Design on its way to Review;
* a stale `base_values` on a post field or on `performer_user_id` comes back
  `conflict` with the field named, and the server keeps its own copy;
* a hand-in for a stage the card is not standing on, a second hand-in of the
  same stage, and a stage status smuggled through an assignment are all refused;
* `return` goes back exactly one stage, and not past the first;
* `add_stage` creates the row with the server's id, answers with the post row,
  and the next pull carries the new stage; adding a stage the card already
  carries is refused;
* the direct route and the queued write reach the same handler and the same row;
* the documented JSON reads back through the client's own parser with the field
  names it expects (`server_version`, `conflicting_fields`, `error.code`).
