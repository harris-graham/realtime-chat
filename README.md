# SHUT UP

A realtime 1-to-1 chat: sign up, add people as friends, and talk to them live
(text and pictures) while seeing who is online.

Built with **Elixir + Phoenix LiveView**, Ecto and PostgreSQL. One application
serves the pages, the realtime connection and the API: there is no separate
frontend, socket server or token juggling.

## Running it

You need either Docker alone, or Elixir 1.20 / OTP 29 plus Docker for the
database.

**Only Docker** (nothing else to install):

```sh
docker compose --profile app up
```

**With Elixir installed:**

```sh
docker compose up -d db     # PostgreSQL on :5432
mix setup                   # deps, database, assets
mix phx.server              # or: iex -S mix phx.server
```

Then open <http://localhost:4000>. Open a second private window, sign up with
another account, add each other and start chatting.

| Variable | Used in | Purpose |
|---|---|---|
| `DB_HOST` | dev, test | Database host (default `localhost`) |
| `DATABASE_URL`, `SECRET_KEY_BASE`, `PHX_HOST`, `UPLOADS_DIR` | production | See `config/runtime.exs` |

## Features

- Sign up (first and last name, picture, username, password) and log in,
  with optional "keep me logged in".
- Friend list with live online / offline status and unread markers.
- Text and picture messages (JPEG/PNG, 5 MB max) delivered instantly, with
  relative French timestamps ("il y a 5 minutes").
- Suggestions ranked by number of mutual friends; send, cancel, accept and
  decline friend requests, all updating live on both sides.
- Account settings: names, username, picture and password.
- French interface (Gettext). English strings are the message ids, so another
  language is one `.po` file away.

## How the code is organised

```
lib/
  shut_up/                  Domain. Knows nothing about the web.
    accounts.ex             Registration, login, sessions, profile, password
    social.ex               Invitations, friendships, suggestions
    chat.ex                 Messages
    media.ex (+ media/)     Validated image storage behind a Storage behaviour
    realtime.ex             The only module that knows PubSub topic names
    schema.ex               Shared Ecto conventions (UUID keys, UTC timestamps)
    accounts/ social/ chat/ Schemas and queries of each context
  shut_up_web/              Web layer. Thin: calls contexts, renders.
    live/chat_live.ex       Main screen (wires events to contexts)
    live/user_live/         Register, log in, settings
    components/             Function components, one module per concern
    presence.ex             Who is online
    user_auth.ex            Session plugs and LiveView on_mount hooks
```

The rules that keep it that way are enforced by tools, not by habit:

- **Module boundaries** (`boundary`): the compiler rejects a context reaching
  into another one's internals, or the domain calling the web layer.
- **Scopes**: every context function takes a `%ShutUp.Accounts.Scope{}` and acts
  only for `scope.user`. Reading a conversation, accepting an invitation or
  editing a profile are authorised inside the context, so a LiveView cannot
  forget to check.
- **Typespecs and docs** on every public function; Dialyzer runs clean.
- **One command** runs every check (below), and CI runs the same command.

### Realtime

Contexts broadcast events (`{:message_created, msg}`, `{:invitation_created, ...}`,
`{:friendship_created, ...}`) to the users concerned, on a private
`user:<id>` topic, *after* the database commit. `ChatLive` subscribes to its own
topic and reacts through a single `handle_info`. Presence tracks online users, so
several tabs of one person count as one online user. Every update, including the
author's own, goes through that one path.

### Data

`users`, `users_tokens`, `invitations`, `friendships`, `messages` (UUID keys).
A friendship is stored once with the smaller id first (`user_a_id < user_b_id`),
which makes duplicate pairs impossible, and it *is* the conversation. Database
constraints back the rules (no self-invitation, a message has text or a picture).

## Quality checks

```sh
mix precommit
```

Runs, in order: compile with warnings as errors, unused-dependency check,
`mix format --check-formatted`, `credo --strict`, `sobelow` (security),
`dialyzer`, and the test suite with a **90 % coverage** minimum.

Without Elixir on the host, run any `mix` command in the dev image:

```sh
docker compose run --rm --no-deps -e DB_HOST=db web mix precommit
```

(start the database first with `docker compose up -d db`).

## Security notes

- Passwords: bcrypt, 8-72 characters. Sessions are database-backed tokens, so
  logging out or changing the password revokes them.
- Uploaded files are accepted only if their *content* is a JPEG or PNG, are
  renamed to a random UUID and are served with `X-Content-Type-Options: nosniff`.
  Anyone who knows a picture's (unguessable) URL can view it.
- A strict Content-Security-Policy forbids inline scripts and styles.
- The theme bootstrap lives in `priv/static/theme.js` for that reason.
