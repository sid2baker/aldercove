# Aldercove

A single-organization Ash and SQLite workspace with an English and German Phoenix LiveView interface. This is a new installation with a fresh schema. Keep it separate from an existing [Workspace installation](https://github.com/sid2baker/aldercove).

## Run locally

Tested with Elixir 1.20.4, OTP 29 and Linux. Install Git, Make and a C compiler. Mix builds [argon2_elixir](https://hex.pm/packages/argon2_elixir) with its bundled Argon2 library.

A clean build also needs a C++17 compiler, pkg-config and the Tesseract and Leptonica development packages for [Image OCR](https://github.com/elixir-image/image_ocr). PDF rendering uses Poppler (`pdfinfo` and `pdftoppm`) and GNU `timeout`. On openSUSE install the scanner prerequisites once with `sudo zypper install gcc-c++ pkgconf-pkg-config tesseract-ocr tesseract-ocr-devel leptonica-devel poppler-tools coreutils`.

```sh
mix setup
mix phx.server
```

`mix setup` installs missing dependencies, prepares SQLite and prints a private owner code. Once the owner is active, rerunning setup leaves the account alone.

Open [localhost:4000](http://localhost:4000). Enter the setup code, email and password under **Activate or recover an account**, then sign in. Setup lasts 15 minutes. A new setup code replaces the previous one until the owner activates. For local owner recovery run `mix run -e 'IO.inspect(Aldercove.Identity.reset_owner())'` with the same secrets. Keep terminal output private.

Development stores generated secrets in the owner-only `data/` directory. Back up `data/DATA_ENCRYPTION_KEY` separately. If you already supply `DATA_ENCRYPTION_KEY` or `SECRET_KEY_BASE` through the environment, keep supplying those values on every start. Production requires both environment variables.

Use one instance and local storage. The server binds to loopback. Keep the directory containing the SQLite database and its WAL files owner-only. Use an SQLite-aware backup or stop the app before copying the data directory. Email addresses, role names and organization names use application-level authenticated encryption. Use filesystem encryption to protect the remaining metadata.

For LiveView behind an HTTPS proxy, put the exact browser origin (for example `https://workspace.example.org`, without a path) in `data/PUBLIC_ORIGIN` and restart the server. The `PUBLIC_ORIGIN` environment variable takes precedence. The proxy must forward WebSocket upgrades to the loopback server.

## Access and administration

Sign in to open **Applications** at `/workspace`. Open **Settings** for Accounts, Roles, Activity, Organization and My profile. The **Medication plan** app includes the shared scan inbox. Your permissions determine which options appear. Select **Applications** or the organization name to return. Leaving Accounts clears any one-time code on screen.

- Choose English or Deutsch under **Settings → My profile**. The language links on the sign-in page apply until you save an account preference.
- Deliver invitation codes privately. They last 48 hours and require the invited email. Recovery codes last 15 minutes. Neither flow verifies mailbox ownership.
- The owner is protected. Admins can delegate role permissions. Include the matching view permission for each grant and both account and role visibility for role assignment.
- AshAuthentication verifies passwords on Account with Argon2id. Public registration and sign-in tokens are disabled. The password provider accepts older binary hashes without a reset.
- Workspace LiveViews share the `LiveAuth` mount hook. Ash policies enforce access on each resource. Assigning roles or disabling an account triggers a session check after commit.
- Sessions have no server-side time limit. The browser cookie persists across restarts and renews for 400 days on normal web requests. Sign out before leaving a shared device. Signing out, disabling the account or changing credentials revokes the old session. Clearing cookies removes local access but leaves the server session in place.
- Use the named Ash actions on Account, Role and Brand for administration. Pass the session token as the actor. Policies check access and the action rechecks current grants inside the SQLite write transaction. The audit insert shares that transaction. Internal persistence actions deny ordinary callers.
- The activity table starts with the latest 20 events. Use **Load More** to see earlier entries. Expand an actor or subject to see its full ID. Activity resolves the current email, role name, organization name or filename using your permissions. Deleted and restricted records show a generic label. The audit row stores only the operation, time and identifiers. Codes and credentials stay out of the audit log.

## Data management

Open **Settings → Data management** to delete individual records, selected rows, or records older than a chosen date. Scans use the received date. Medication cases use the last update. The cutoff is exclusive at midnight UTC. Select all applies across pages. Check the count before confirming. There is no automatic deletion.

Owners and administrators have both grants. To delegate scan cleanup, grant `scans.view` and `scans.delete`. For medication cases, grant `medication.review` and `medication.delete`. Authorized users also have delete buttons in the medication inbox and recent cases.

Deleting a scan removes the original and its review. Deleting a medication case removes its copies of the files, review and patient assignment. A scan and a case created from it are independent. If any selected record changes after preview or an audit insert fails, the whole deletion rolls back. Activity retains identifiers. Deletion does not erase backups or guarantee physical erasure from disk.

## Business events

The typed Ash Signals in `lib/aldercove/signals.ex` describe account changes, role creation, organization renames, document receipt and saved reviews. The `Aldercove.Event` resource subscribes through `signals_in`. Its inline listeners write Activity entries in the same SQLite transaction as the change. A failed audit insert rolls back the operation. Activity identifies device uploads as **Scanner** and browser uploads and reviews by account ID. Filenames, document content, OCR output and session credentials stay out of signal payloads.

For a new business event, declare its fields in the owning domain's signal module, add `emit` to the action and register each reaction on the receiving resource. Inline listeners inherit the source action's authorization settings, including those of internal identity operations. Keep external effects outside these transactions. An Ash notifier refreshes the inbox and Activity through Phoenix PubSub after scan writes commit. OCR runs on request through Jido and returns its result to the editor. It creates no Activity entry until a user saves a review.

## Preparing medication scans

PNG, JPEG, GIF, WebP, TIFF and PDF support preview and local OCR. Use the page controls for multi-page scans. The device endpoint accepts arbitrary files up to 20 MiB. Unsupported formats and images over 40 megapixels cannot be previewed. Filenames, originals and saved lines are encrypted in SQLite. Upload processing and PDF rendering use temporary files. The scanner keeps one rendered PDF page in memory for up to two minutes after its last use. Each selection still requires permission to read the original.

Medication prepares the visible page first, then straightens and optimizes the remaining pages one at a time in the background. Use the arrows while optimization runs. Pending pages show their originals. The case saves each page’s settings encrypted in SQLite as soon as optimization finishes, even before you select anything. Reopening the case reuses them. Local OCR compares four orientations in the selected language. The preview and subsequent reads use the same deskewed grayscale image with automatic contrast. Saved highlights retain their original settings. Open **Advanced editor → Image** to override the result or choose **Optimize automatically** to retry. Check the result, especially on pages with little text. Use the 90° buttons and fine rotation slider for manual adjustments. The arrow keys move the focused slider by 0.1°. Choose grayscale or black and white to adjust contrast. A higher black-and-white threshold makes more pixels black.

Adjustments apply to the current page and subsequent OCR. Existing text stays unchanged until you choose **Read again** or edit it. Saved highlights include the page settings. Changing a medication source requires reviewing it again. **Reset page** restores the original view. **Prepare page again** runs optimization again on the uploaded original and clears that page’s extracted rows in the editor after confirmation. Other pages and manual entries stay in place. Draw a new crop, scan all pages, then choose **Review entries** to save the replacement.

Blue dashed lines on the optimized preview show the proposed OCR cuts. The scanner uses table rules or repeated whitespace between columns and entries. Check the lines against the source before reading. Choose **Row** or **Column** and click to insert a separator, drag a line to move it, or click **×** at its end to remove it. **Clear lines** switches to ordinary text reading. **Detect lines** restores the automatic layout. On borderless lists, **Gap sensitivity** recomputes proposed separators and replaces manual cuts.

In the advanced editor choose **Continue to crop**. Each page starts with a full-page crop. Draw a rectangle or drag the handles to resize it. The striped grip moves it. Choose **Scan** to read and display only the selected area. Return to **Crop** for the full page. Selecting an entry from another crop brings its source into view. Open **Adjust table lines** on the results screen to correct the grid. The scanner reads each cell separately. Changing a separator rereads affected cells of the latest unedited selection. Earlier items and manual corrections remain unchanged. Separator edits last while the page is open in this editor and reset when you adjust the image. Saved items keep their highlights. Check merged cells and wrapped lines carefully.

**Recognition language** defaults to your profile language. Choose the language in **Crop** before scanning. It leaves your profile and saved items unchanged. Without a profile preference, the scanner uses `OCR_LANGUAGE` if configured, then the interface language, then the first installed mode.

If OCR returns a single word with low confidence, the scanner tries the installed English + German model once. It uses the second reading only for a single high-confidence word. An amber **Check** label marks readings where a word scored below 50 out of 100 or the two models disagreed. A dotted underline marks scores from 50 to below 75. Open the entry to see its lowest word score. When the two OCR passes disagree on a single word, the editor shows both readings with their language and score. Selecting one fills the text field. Choose **Save** to acknowledge a reading even when the text is already correct. **Cancel** leaves the warning unchanged. A new scan evaluates confidence again. The score is a review aid, not a probability. Verify all readings against the image.

English is bundled. For German and English + German, install both models in the same directory. The scanner checks Image OCR’s trained data and `/usr/share/tessdata`. Set `TESSDATA_PREFIX` to use a specific directory. If German is missing, run `mix image.ocr.tessdata.add de` and restart Phoenix. Only installed modes appear.

### Optional scanner connection

Browser uploads work without a device token. To enable direct uploads, generate a random token once with `openssl rand -hex 32`. Store the same value securely on the scanner and in the server's `SCANNER_TOKEN` environment variable before startup. The endpoint stays disabled for missing tokens or values shorter than 32 bytes. Use HTTPS for network connections. To test locally with the variable set in your shell, run

```sh
curl -H "Authorization: Bearer $SCANNER_TOKEN" -F "file=@page.pdf" http://localhost:4000/api/scans
```

A scanner can also POST raw bytes with an optional `X-Filename` header. A successful upload returns HTTP 201 and a JSON object with an `id`. The token only allows uploads. Open inboxes refresh automatically.

## Medication plan

After updating an existing installation, run `mix ecto.migrate` and restart Phoenix. Open **Applications → Medication plan**. Owners, administrators and roles with **Review medication plans** (`medication.review`) can open all cases in this workspace. The scanner permission alone does not grant access.

1. Paste screenshots, choose up to eight images or PDFs (20 MiB combined), or open a scan from the inbox. The inbox requires **Review scans** as well as medication access. Opening a scan copies the full original into a new encrypted case accessible to medication reviewers. Opening the editor uses local OCR to check orientation. New cases open on the optimized page with a full-page selection.
2. Draw a rectangle around the medication list, including its headings. Accept each page with **Next page**, then choose **Extract medication**. Watch the selected area on the left. Blue lines show detected boundaries, green marks the current cell, and amber marks uncertain cells. **Pause** finishes the current OCR or analysis step. **Stop** interrupts the local model or stops OCR between cells. Both preserve the most recent checkpoint. **Resume** continues from that checkpoint. **Edit this page** interrupts the run and opens just this page in the advanced editor. **Save page and continue** keeps your changes and proceeds to the remaining pages. You can close the tab after extraction starts. Reopen the case from **Recent cases** to see progress or resume after an interruption. If a page fails, retry it or open the advanced editor. Compare each question with the highlighted source. Save your answer or leave it unclear. Answers stay unconfirmed.
3. Review each remaining row. Exclude unrelated rows, add any missed entries and save uncertain rows as **Unclear**. Confirmation requires a trade name or an active ingredient and either a written dosage or all four time slots. No missing slot is filled in. Use additional numbered ingredient and strength fields to preserve combinations. Keep unknown values blank and verify any PZN as eight digits. Every row must be confirmed or excluded and at least one must be confirmed before patient assignment.
4. Verify the patient manually or select a UTF-8 text file under 4 KiB with the full name and birth date on separate lines or separated by a tab. Use YYYY-MM-DD or DD.MM.YYYY. The browser reads the file locally. Check both fields before confirming.
5. Review the draft and print from the browser. The output is a review copy only. It has no standardized BMP encoding or DURIA barcode. Changing a saved entry clears the patient assignment.

### Advanced editor

Choose **Advanced editor** before extraction or **Edit selections** during review to adjust the image, table lines and column assignments.

Use the previous and next buttons or the left and right arrow keys to view one page at a time. Check the automatically straightened page in **Image** and choose **Continue to crop**. Keep the full page selected or adjust the crop to include the medication list and its headings. For a multi-page case, choose **Next page** to accept each crop, then **Scan all pages** on the last page. For a single page choose **Scan**. The local Jido flow reads each crop in page order. All cropped images appear together beside the results. Drag the divider or focus it and use the arrow keys to resize the panes. **Hide images** gives the results the full width. The editor remembers the current step and crop for each page while you navigate. Choose **Edit** above a preview to adjust table lines. **Apply** rereads that crop if its lines changed. **Cancel** or Escape discards the changes. Each result appears as plain text. Select it to highlight its source. Double-click a result, press Enter while it has focus, or tap on a touchscreen to open the editor with its image section. **Read again** replaces the text in the open editor. **Save** applies the edit to the list. **Cancel** discards it. The blue separators stay available after editing or deleting entries. Choose **Rescan all pages** in **Scan** to reread each page using its current crop and separators. This replaces previous OCR results and their corrections on each successfully read page. Separate manual entries stay in place. If a page fails or has no readable text, its previous entries remain with a warning. Redrawing or adjusting the crop keeps its previous entries until you reread it. Click a box to focus its cell or focus a field to jump to its source. **Review entries** saves the selection. **Edit selections** returns to the editor. Changed rows need fresh review. Recognized German or English headings suggest column mappings. Assign a field to a column, then use **+ Add field** for each additional attribute in the same column. For example, assign **Active ingredient**, **Strength** and **Dosage form** to a combined column. Clear an assignment with **Unassigned**. Simple name, strength and form combinations are split locally. Check the values beneath the source text. Use **Edit** to correct them or fill in missing values. Combined cells never generate a dosage automatically. Use **Combined description** for unsplit text, **Ignore** for irrelevant cells and **Unassigned** for unknowns. The first row is marked as a heading when at least two distinct labels match, including a medication identifier. Check the highlighted headings in **Scan**. They are skipped during review and search. Changing a mapping applies to that crop and requires fresh review. Check the original reading beside each correction.

In the result editor, expand **Add a medication name to the dictionary** and type a verified name before choosing **Save**. Leave it blank for an ordinary edit. This shared list accepts one word at a time (letters and internal hyphens). Keep patient details out of it. Reviewers can add names, and the operator can edit or remove them in `data/medications.txt` (local plain text, UTF-8, one word per line). Names survive case deletion.

**Read again** and the agent’s retry of an uncertain cell use the local Tesseract command with this list when it has entries. The cropped image is written to a private temporary file and removed after recognition. Initial scans and full rescans continue to use Image OCR. The list supplies spelling hints. Always check the result against the image.

Images, entries and patient details are encrypted in SQLite. Saved cases reopen from the recent list. Concurrent updates are version checked. The activity feed records the case ID and actor without medication or patient text.

### Optional local package catalog

Supply a trusted UTF-8 file at `data/medications.tsv` without a header. Each line contains a PZN, product name and package size separated by tabs. Optionally append active ingredient, strength and dosage form in that order. The search prioritizes exact PZNs and compares the first words of product and ingredient names. It flags differences where comparable data is available. N3 breaks ties between equally ranked candidates. Select a package manually and verify the source. Search cannot establish clinical equivalence. The draft printout has eight primary columns and shows additional recorded information beneath each row.

## Jido agents

The application starts one Jido v3 instance under `Aldercove.AgentSupervisor`. Each active extraction runs a temporary `ExtractionAgent`. Its only AshJido tool is `extract_page`. Each turn resolves a session reference, reads the saved crop, runs the local `Extraction` flow, and commits the unconfirmed rows and next page together under an optimistic lock. The agent can retry the least certain cell once per page. It preserves conflicting readings, looks up local packages and records unresolved questions. The queue, OCR draft, layout, pause or stop state and questions live in the encrypted case. The live preview receives geometry and progress over case-specific Phoenix PubSub. Text is loaded through authorized case reads. Closing the browser leaves work running. After a server restart, explicitly paused or stopped runs wait for **Resume**. Reopening an active case restarts unfinished pages under the current reviewer's session. Revoking access prevents the next checkpoint. Only reviewers can confirm, exclude, assign a patient or teach the dictionary.

The separate `RecognitionAgent` remains available for internal AshJido calls on inbox documents. The advanced editor uses `Recognize` for interactive scans and shares row reconstruction with the guided flow.

### Optional offline language model

For unmapped medication names, install llama.cpp’s `llama-completion` on PATH (a project-local build in `_build/local/bin` also works). Set `ALDERCOVE_MEDICATION_MODEL` to a trusted local Qwen3 Instruct GGUF file or place it at `data/medication.gguf`. Restart Phoenix after changing the environment. No downloads or HTTP inference are used.

One CPU invocation per page considers up to 12 unnamed rows of up to 500 bytes each. A private temporary prompt file contains just those OCR rows and is removed after the call. The model may suggest literal spans for product, active ingredient, strength and form. It cannot invoke tools, change an existing field or supply a dose. Model suggestions require human review. Further rows, missing models, timeouts and invalid responses fall back to ordinary extraction and questions. Check the original scan for omissions and spelling errors even if no question appears.

For another workflow, expose only the required Ash actions in its domain's `jido` block and register its agent under the same supervisor. Each Ash action has its own transaction boundary. Keep changes that must commit together inside one transactional Ash action.

The published Jido 3 beta 3 and AshJido 3 beta 1 require incompatible Zoi versions. The Git revisions in `mix.exs` pair AshJido's v3 branch with the exact Jido revision it requires. Upgrade and test them together.

## Medication editor code

`lib/web/scan_editor.ex` routes LiveView events. In `lib/web/scan_editor/`, `pages.ex` handles preparation and cropping, `recognition.ex` queues OCR jobs and applies their results, and `components.ex` renders the editor.

In `lib/aldercove/medication/`, `Recognize` turns OCR output into rows. `Draft` handles corrections, column assignments and which rows a rescan replaces. `Plan` owns the Ash actions and policies for saved plans.

## Check

```sh
mix format --check-formatted
MIX_ENV=test mix compile --warnings-as-errors
MIX_ENV=test mix ash_sqlite.generate_migrations --check
mix test
```

For local German deskew regression tests, put upright JPEG examples in the ignored directory `test/fixtures/private/` with names matching `example*.jpeg`. Run `mix test --only private_scan` with German OCR installed. Tests rotate each example in memory and check the recovered orientation and residual tilt. Use `mix test --exclude private_scan` for the faster suite.

Tests use an in-memory SQLite database and temporary secrets. To update translations run `mix gettext.extract --merge`.

## Scope

This version supports display names, role creation and assignment, account controls, credential rotation and an activity feed. Logo and avatar uploads, editing role definitions, migrating existing data and deployment packaging remain open. Mishka Gervaz drives the sortable accounts and activity tables through the Ash `:browse` actions. Account row actions declare visibility and confirmations on the resource. The table hosts the invitation and role forms, which call the named Ash actions through LiveView. LiveView handles account settings, one-time codes and administrative commands. The rate limit is local to the process and groups requests by peer IP. Review TLS, trusted proxy configuration, secret handling and recovery before network deployment.
