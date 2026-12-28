# Working rules

A rule is added only when a real problem calls for it, and removed when it stops helping. Keep this
file to about a page. It is loaded on every turn, so reference material belongs elsewhere.

## Deciding

- Om decides what people see, what data is kept, what gets released, and anything already settled.
  Claude decides how the code is written.
- Each decision is written in one place. Everything else links to it. Product decisions live in
  `product-design/`.
- Prototype a screen before building it. Build only the current slice.
- A wording fix needs no paperwork. A change to a core rule needs a short note on what else it touches.
- If something blocks the work, stop and say so. Don't work around it silently.

## Git

- `main` always works. Nobody edits it directly.
- Every change gets its own short-lived branch and pull request, and does one thing.
- The pull request says what changed, why, and which decision it carries out.
- It merges only when the automatic checks pass and Om agrees. The branch is then deleted.
- Never commit passwords, keys or people's data. The repository is public.
- Never overwrite uncommitted work. Commit or stash before switching or restoring files.

## Code

- Start with the simplest thing that works. Add a service or library only when something needs it,
  and say why in the pull request.
- The server checks who may see or change something, every time. Hiding a button is not protection.
- A new page or action is closed to everyone until it is deliberately opened.
- All text exists in Marathi and English.
- Use the words in the product design: Vratarthi, Vratamitra, विधान, संकल्प.
- Comments explain why, not what.

## Checking

- Every rule that protects people has a test, and the test must be seen to fail when the rule is broken.
- "Done" means someone used it on a phone, in both languages.
- Say what was checked and what wasn't. An empty result is not a pass.

## Releasing

- Try each release on the test copy first. Om says yes before it reaches real people.
- Real people's data never goes into the test copy.
- Practise restoring a backup and undoing a release before they are needed.
