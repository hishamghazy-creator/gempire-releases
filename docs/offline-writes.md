# Writes with no line: what queues, what does not, and what the server must add

The owner's words: he wants to work with the internet off and have his work catch up when it
returns. This is the write half of that. The read half (the local store holding everything the
pages draw) is a separate change.

The rule this document works from: **a write is queued only when the server declares the
mutation.** `GET /sync/capabilities` is the authority. The client caches the answer, so it can
say "yes" or "no" with no line, and it never queues a write the server would refuse on reconnect.

A second rule narrows it further: a queued write can only sit over a record the sync feed
actually carries. The protocol declares nine entity types — `employee`, `client`, `service`,
`project`, `monthly_plan`, `workflow`, `stage`, `task`, `notification` — and everything outside
them (departments, roles, the finance suite, KPI, reports, SLA, communication rooms and mail, the
attendance register) is not an entity type at all. There is no client-side workaround for those:
they stay online-only until the server adds the type, and the app refuses the write and says why
rather than queueing something that can never be sent. Both board types this change queues,
`workflow` and `stage`, are on that list.

## What the queue guarantees

* **Saved first, then shown.** The write goes into the outbox in the same SQLite file as the
  mirror, in the order the person made it (`outbox.seq`, a counter, never a clock). The card is
  drawn from the mirror with the person's own words laid over the server's copy, so the screen
  reflects the change before any line exists.
* **One idempotency key.** `operation_id` is 128 random bits made in memory. The server remembers
  it; a repeat after a lost answer is answered `duplicate` and the write runs once.
* **Order preserved.** The outbox is replayed oldest first, one at a time, and a write that cannot
  be delivered stops the queue behind it rather than letting a later write overtake it.
* **The overlay clears on evidence, not on an answer.** A write that the server accepted stops
  being drawn over the record only when the server's own copy is seen to contain it (the
  mutation's `data`, or the next pull). An answer that says `applied` is not proof the row shows
  it.
* **Refusals are kept.** A write the server refuses stays in the outbox in a final state with the
  server's own reason and is never retried forever. The person sees their words and the server's
  answer side by side.

## The mutation-by-mutation table

### Queued today (the server declares these)

| What the person does | Mutation | Where |
|---|---|---|
| Edits a task's title, description or status | `task` / `update` | task card |
| Moves a task to another status | `task` / `transition` | task card |
| Comments on a task | `task_comment` / `create` | task card |
| Requests leave | `hr_leave_request` / `create` | leave page |
| Claims a day's punch | `attendance_correction` / `create` | attendance |
| Marks a notification read | `notification` / `read` | notifications |

### Queued by this change, the moment the server declares them

These are the board's verbs, the screen the owner looks at most. The client half is built and
proven; the server half is the five entries in the next section.

| What the person does | Route the server runs | Mutation | Wire body |
|---|---|---|---|
| Saves a post's own fields | `PATCH /workflows/{id}` | `workflow` / `update` | `changes` + `base_values` on `title, content_text, planned_date, expected_output, content_links` |
| Moves a card, or sends it to review | `POST /production-board/posts/{id}/move` | `workflow` / `move` | `body: {stage_name, approve_current, stage_instance_id?, performer_user_id?}` |
| Returns a card one stage ("رجّع للتنفيذ") | `POST /production-board/posts/{id}/return-to` | `workflow` / `return` | `body: {}` |
| Names the person on a stage the card does not carry yet | `POST /workflows/{id}/stages` | `workflow` / `add_stage` | `body: {stage_number, stage_name, status, performer_user_id}` |
| Names the person on a stage the card already carries | `PATCH /workflow-stage-instances/{id}` | `stage` / `assign` | `changes` + `base_values` on `performer_user_id` |
| Hands a stage in ("المرحلة خلصت", and the second half of "البوست خلص") | `POST /production-board/stages/{id}/act` | `stage` / `submit` | `body: {action: "submit", comments}` |

Two of these cannot be drawn exactly offline, and the screen says so rather than guessing:

* **Move to a stage the card does not carry yet.** The server creates that stage row, so its id
  does not exist on this PC. The move is still queued and the card is marked as waiting, but it
  keeps its column until the server answers. When the card already carries the destination stage,
  the move is drawn in the destination column at once.
* **Handing a stage in** marks that stage done on the card at once, because the stage row's id is
  already known.

### Not queued, and the precise reason

| Route | Why it cannot wait in a queue |
|---|---|
| `POST /workflows/{id}/delete-forever` | Irreversible, and the record it lands on can change while the queue waits. A delete replayed hours later can destroy work somebody else did on that card, and no precondition the server can check makes that safe. Needs the line; the button stays and says so. |
| `POST /attendance/check-in`, `/check-out` | The server's clock is the record of when the person arrived. A queued punch would claim a time the server never saw. Online-only by design, and the screen says it in Arabic. |
| `POST /attendance/manual`, `/attendance/settings`, `/attendance/office-code` | Coordinator and office-machine authority; the server decides from state the client cannot hold. |
| `POST /communications/rooms/*`, `/sessions/*`, `/internal/mail/*` | A message that arrives hours later claims to have been said then. Ordering and delivery are the server's; a queued send is a different act from a send. |
| `POST /invoices`, `/projects/*/monthly-plans`, `/hr/leave` (approval side) | The server assigns the document's number and date. A client-invented number is a duplicate or a lie. |
| `POST/PATCH/DELETE /internal/clients/*`, `/internal/projects/*`, `/internal/services/*` | Admin authority over records that other people are editing at the same time, with server-computed fields. Queueable in principle, not tonight: they are not the screen he works on, and each needs its own merge rules. |
| `POST /internal/employees`, `/departments`, `/kpi/*` | HR and performance authority; a delayed promotion or KPI change is worse than a refused one. |
| `POST /internal-auth/change-password`, `PUT /internal-auth/username`, `/sessions/*/revoke` | Credentials and sessions. These are security decisions with a clock on them. |

## The exact server change

Two things, both in the ERP server (not this repository).

**1. `GET /sync/capabilities` must declare the six mutations:**

```json
"mutations": [
  {"entity_type": "workflow", "action": "update"},
  {"entity_type": "workflow", "action": "move"},
  {"entity_type": "workflow", "action": "add_stage"},
  {"entity_type": "workflow", "action": "return"},
  {"entity_type": "stage",    "action": "assign"},
  {"entity_type": "stage",    "action": "submit"}
]
```

**2. `POST /sync/mutations` must run these through the real route handlers**, exactly as it
already does for `task.update` and the rest:

| entity_type / action | Handler call |
|---|---|
| `workflow` / `update` | `PATCH /workflows/{entity_id}` with `payload.changes`, merged three-way against `payload.base_values` |
| `workflow` / `move` | `POST /production-board/posts/{entity_id}/move` with `payload.body` |
| `workflow` / `add_stage` | `POST /workflows/{entity_id}/stages` with `payload.body` |
| `workflow` / `return` | `POST /production-board/posts/{entity_id}/return-to` with `payload.body` |
| `stage` / `assign` | `PATCH /workflow-stage-instances/{entity_id}` with `payload.changes`, merged against `payload.base_values` |
| `stage` / `submit` | `POST /production-board/stages/{entity_id}/act` with `payload.body` |

Each answer must carry:

* `data`: the row it changed — the **post** row for `workflow/*`, the **stage** row for `stage/*` —
  because that is what the client lays the person's remaining words over and what confirms the
  write. The client already writes `workflow` and `stage` rows back into its mirror from this.
* `server_version`: the row's version after the write.
* `status: "duplicate"` for an `operation_id` it has already run (already the behaviour for the
  six existing types).
* `status: "rejected"` with `error.code = "business_rule"` and a person-readable `message` when
  the move or the stage action is not legal from where the card actually stands. This is the
  ordering only the server can enforce: the card may have moved while the queue waited.
* `status: "conflict"` with `error.conflicting_fields` when `base_values` no longer match for
  `workflow/update` or `stage/assign`. The client already shows the person their own words beside
  the server's value, and offers "take the server's" and "try again".

`pull_entity_types` must keep sending `workflow` and `stage` (it already does), or a queued board
write would have nothing local to sit over.

## How this is proven

`engine/test/board_offline_writes_test.dart` runs the real store and the real engine against a
server that implements the contract above, with the line off:

1. every one of the five writes is made with `online = false`, and the card (the mirror's post or
   stage row) shows it before any line exists;
2. the line returns, `push()` runs the queue in order, each write is applied **once**
   (`applications[operation_id] == 1`), the queue returns to empty, and the pull that follows
   leaves no overlay behind;
3. a write whose answer is lost after the server applied it stays queued, and the retry is
   answered `duplicate`: the row changed once, not twice;
4. a mutation the server does not declare is refused **before** it is queued.

## What is left, and where to start

* **A plain reason instead of a hidden button.** The engine refuses an undeclared write honestly
  (`StateError` naming the mutation), but several pages draw nothing at all offline rather than a
  line saying why. The model to copy is the task card's attach control
  (`app/lib/src/screens/task_card.dart`, `_AttachControl`): offline it draws an amber box that says
  an upload cannot be replayed later, with the button disabled, and no file chooser ever opens.
  The board's delete and add-link are the two that still vanish; they should say the same kind of
  sentence.
* **The rest of the verbs** — clients, projects, services, finance, HR, mail, communication. Each
  needs its own merge rules and, for most of them, a new entity type on the server before it can be
  queued at all. The table above says which and why.
* **A widget test for the queued mark on the wide card**, which does not draw the chip yet: the
  grid card does, the opened panel does not.
