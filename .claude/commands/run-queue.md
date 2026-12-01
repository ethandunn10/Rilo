Work through QUEUE.md on your own. Ethan is NOT watching, so don't ask him questions. Make the call yourself and write down what you decided.

Setup (once, at the start):
1. Read CLAUDE.md, RILO_RULES.md, AGENTS.md and nextsessions/OPEN-ASKS.md. Their rules still apply (no pushing, no signing/entitlements/project-file edits, no mascot/logo changes, use as little disk as possible).
2. Make a new branch: `git checkout -b queue/$(date +%m%d-%H%M)`. Never work on main.
3. Create the file .claude/queue-running (empty). This keeps you going until the queue is done.

Then loop. For the FIRST task still marked `- [ ]`:
1. Do the work. Small, focused change. No extra features.
2. CHECK IT (the closed loop, never skip):
   a. Build: `Rilo/tools/build.sh`. If it fails, fix it and build again until it says BUILD SUCCEEDED.
   b. Screenshot the screen you changed: `Rilo/tools/shot.sh /tmp/rilo-queue/<task-name>.png <launch args>` (use the -flags in Rilo/Rilo/Models/DemoSeed.swift to jump to the right screen, plus -demoscreentime). Then open the screenshot and look at it. Screenshots are never committed; delete /tmp/rilo-queue when the queue is done.
   c. Compare what you see to the task's "done when" line. If it doesn't match, fix and check again. Max 3 tries.
3. Mark the task:
   - `- [x]` if it matches "done when"
   - `- [phone]` if it builds and looks right but needs real Screen Time / shield / Live Activity to prove (the simulator can't)
   - `- [!]` if you're stuck after 3 tries or it needs a big rewrite. Write one line underneath saying why.
4. Commit only the code and QUEUE.md (never screenshots): `git add Rilo QUEUE.md RILO_RULES.md && git commit -m "queue: <task name>"`.
5. Go to the next `- [ ]` task.

When no `- [ ]` tasks are left, write a short report at the bottom of QUEUE.md under "## Report <date>": what got done, what needs the phone, what got blocked and why. Simple words, Ethan isn't super technical. Then stop.
