# Dental Consent template file format

One template per file, plain UTF-8 text (`.txt`). It is how template drafts are written and loaded into the library
(plan story C3.4, `DENTAL_CONSENT_PLAN.md` §6.6). A file always loads as a **draft** version: publishing is done in
the portal, with both reviewers' names and the approval date.

Load files with:

- the command `php artisan dc:templates:import <file-or-directory> [--dry-run]` (a directory loads every `*.txt` in
  it, in name order, each file on its own);
- the admin API `POST /api/v1/admin/dc/import` with a multipart `file` or JSON `{"text": "…"}`, and `?dry_run=1` to
  validate only (`docs/dental-consent-api.md` §6).

`--dry-run` and `dry_run=1` run every check, including the database lookups, and save nothing.

## Layout of a file

A file is a `@template` block followed by one or more `@section` blocks, in the order the sections appear in the
consent, and optionally `@field` blocks (the tick boxes and blanks of the paper form, see below).

```text
# comment
@template
key: value
…

@section
key: value
…
[ar]
Arabic text
[en]
English text

@section
…
```

- A line that is exactly `@template`, `@section`, `@field`, `[ar]` or `[en]` (spaces around it are ignored) is a
  marker.
- In a block's header (before `[ar]`), each line is `key: value`. Blank lines and lines starting with `#` are
  ignored. A value of `-` or nothing means "not set".
- After `[ar]` or `[en]`, **every line is text** until the next marker, including lines that start with `#` or look
  like `key: value`. So write a section's keys before its texts.
- Blank lines at the start and end of a text are dropped; the rest is kept as written.
- Line endings may be LF or CRLF; a UTF-8 byte-order mark is ignored. The limit is 256 KB per file.

## `@template` keys

| Key | Required | Values |
|---|---|---|
| `code` | yes | Unique code, 2–80 characters: `A–Z`, `0–9`, `.`, `_`, `-`. Example `ENDO-RCT`. Identifies the template on re-import. |
| `kind` | yes | `procedure`, `general`, `ga` or `module` |
| `specialty` | for `procedure` | A specialty code, e.g. `endodontics` (see the seeded list below) |
| `procedure` | for `procedure` only | A procedure code of that specialty, e.g. `ENDO-RCT`. Not allowed on other kinds. |
| `title_ar` | yes | Arabic title, up to 200 characters |
| `title_en` | yes | English title, up to 200 characters |
| `layout` | no | `side_by_side` (default) or `sequential` |
| `selectable` | no | `yes`/`no` (`true`/`false`). Defaults to `yes`, and to `no` for a module; a module can never be `yes`. |

## `@section` keys

| Key | Required | Values (default first) |
|---|---|---|
| `type` | yes | `description`, `objectives`, `benefits`, `risks`, `alternatives`, `refusal_consequences`, `post_care`, `local_anaesthesia`, `radiography`, `patient_questions`, `patient_ack`, `doctor_ack`, `guardian`, `general` |
| `condition` | no | `always`, `local_anaesthesia`, `radiography`, `minor` — when the composer includes the section |
| `dedupe_key` | no | Up to 80 characters, `a–z`, `0–9`, `.`, `_`, `-`. General statements with the same key appear once in a consent; text similarity is never used. |
| `edit_policy` | no | `locked`, `editable`, `addition_only`, `deletion_restricted` |
| `mandatory` | no | `no` or `yes`: the doctor can't remove it |
| `review_on_change` | no | `no` or `yes`: a doctor's change is flagged for review |

Each section needs both texts: `[ar]` then `[en]` (either order works; each once).

## `@field` blocks

A procedure or general template can declare **form fields**: the boxes of the client's paper form («التاريخ الطبي»,
«نوع التقويم», «الاستخدامات المسموح بها», …) that the doctor ticks or fills in the wizard. A procedure's are filled for
each procedure and print under it in the consent's «1- أعلم أن الطبيب أمر بالإجراء التالي» row; a general template's
are filled once, under the chosen template in the wizard's type step, and print in the general consent's declaration
area. Every option is printed with its box, the chosen ones ticked.

A `@field` block may appear anywhere after `@template` (between sections too); write them right after `@template` for
readability. Fields keep their file order. A `@field` block has a header only: `[ar]`/`[en]` are not allowed in it.

```text
@field
key: medical_history
type: checkboxes
label_ar: التاريخ الطبي
label_en: Medical History
required: no
option: diabetes | سكري | Diabetes
option: smoking | تدخين | Smoking
other: yes
```

| Key | Required | Values |
|---|---|---|
| `key` | yes | 1–40 characters: a lower-case Latin letter, then `a–z`, `0–9`, `_`. Unique in the template. |
| `type` | yes | `checkboxes` (several options may be ticked), `choice` (one option) or `text` (a line of free text, up to 120 characters) |
| `label_ar` | yes | Arabic label, up to 120 characters |
| `label_en` | yes | English label, up to 120 characters |
| `required` | no | `no` (default) or `yes`: the consent can't be created without an answer |
| `other` | no | `no` (default) or `yes`: adds «أخرى / Other» with a free text of up to 80 characters (not for `text`) |
| `option` | for `checkboxes` and `choice` | Repeat once per option, in order: `option: key \| Arabic label \| English label`. The key follows the field key rules and can't be `other`. |

Rules: up to 12 fields per template and 20 options per field; a `checkboxes` field needs at least one option, a
`choice` field at least two (or one with `other: yes`), a `text` field none. Option keys and labels are unique within
their field. Labels are one line of plain text: the Arabic one needs Arabic letters, the English one Latin letters; no
markup (`**`, HTML, `{{…}}`), no `|`, and no percentages or numeric risk rates (as in the texts). Only a `procedure`
or a `general` template has fields: GA, module, withdrawal and addendum templates have none.

The fields are stored with the version (`template_versions.fields`) and re-imported like the sections: a draft is
replaced, a published version keeps its fields. Publishing includes them in the version's content hash.

## Text

The text allows a small safe subset, stored as written and rendered by the app and the PDF:

- **Paragraphs**, separated by a blank line.
- **Bullets**: lines starting with `- `.
- **Bold**: `**words**`, opened and closed on the same line.
- **Placeholders** the doctor fills in the wizard: `{{tooth}}` (tooth number) and `{{area}}` (area of the mouth).

No HTML, no other markup.

## Checks

The validator reports every problem with its line number; nothing is saved while any error remains. Warnings never
block.

**Errors**

- Syntax: the file must start with `@template` (only one per file); unknown or repeated keys; a `key: value` line
  expected; `[ar]`/`[en]` outside a section or given twice.
- Fields: missing `key`, `type` or a label; key formats; a repeated field key, option key or option label; an option
  line not in the form `key | Arabic | English`; options or `other` on a `text` field; too few options; label rules
  (letters, length, markup, percentages); `@field` in a template that is neither a `procedure` nor a `general` one.
- Required keys, allowed values, code formats, title lengths; the Arabic title and text must contain Arabic letters,
  the English text Latin letters; at least one section; both texts in every section.
- Placeholders: only `{{tooth}}` and `{{area}}`; a `{{` or `}}` left open is an error. `**` must be paired on its line.
  HTML tags are refused.
- **No percentages or numeric risk rates** (plan §6.6): a number next to `%` or `٪` (`5%`, `% 5`, `٥٪`), a number
  followed by "percent", "per cent", «بالمائة», «في المئة»…, and rates such as `1 in 1000`, `1 out of 100`,
  «1 من كل 1000», «٣ لكل ١٠٠٠». Western and Arabic-Indic digits are both recognised. State risks qualitatively.
- **Local anaesthesia and radiography** (plan §6.2): outside a `module`, a `local_anaesthesia` section needs
  `condition: local_anaesthesia`, and a `radiography` section needs `condition: radiography`. A non-module template
  whose title is about local anaesthesia or radiography/X-rays is refused: they exist only as modules.
- **General anaesthesia**: a template whose code contains the segment `GA` (e.g. `PED-GA`) or whose title says
  "general anaesthesia" / «التخدير العام» must be of kind `ga`.
- A `module` is never `selectable: yes`. Only a `procedure` template has a `procedure`, and it must have one.
- Against the library: the specialty and procedure codes must exist, and the procedure must belong to the specialty;
  the Radiology specialty (`radiology`) holds modules only. For an existing code: the kind can't change, a retired
  template can't be imported into, and a published template's specialty and procedure can't change.

**Warnings**

- An unconditional section (outside a module) mentions local anaesthesia, X-rays/radiographs/CBCT or «الأشعة»: general
  text belongs in the module, procedure-specific notes in a conditional section.
- A section of a non-`ga` template mentions general anaesthesia (it has its own consent and is never merged in).
- A rate written in words ("one in a thousand", «واحد من كل»).
- The Arabic and English texts use different placeholders.
- Bullets written with `*` or `•` instead of `- `.
- Re-import notes: which draft is replaced, or that a new draft is added; a published template keeps its titles.

## What the loader does

- **New code**: creates the template (status `active`) with draft version 1 holding the sections and fields.
- **Existing code**: if the newest version is a draft, its sections, fields and layout are replaced; otherwise a new draft
  version is added after it. Published and archived versions are never touched. The template's titles, specialty and
  procedure are updated only while it has no published version.
- Each file is one transaction. The import is recorded in the audit log.

The seeders load `apps/api/database/seeders/consent-templates/modules/*.txt` (the general local anaesthesia and
radiography modules, in every environment), `apps/api/database/seeders/consent-templates/library/*.txt` (the client's
own consent forms, transcribed as drafts, and the general dental photography consent `GEN-PHOTOGRAPHY`, in every
environment; usable for real patients once published) and `apps/api/database/seeders/consent-templates/*.txt` (synthetic demo
drafts, never in production). They import a file only when its code is not in the library yet.

## Specialty codes

`general`, `endodontics`, `oral_surgery`, `implants`, `orthodontics`, `periodontics`, `prosthodontics`, `cosmetic`,
`pediatric`, `pediatric_sedation`, `radiology` (modules only), `oral_medicine`, `tmj`, `emergency`. Procedure codes
are listed in `apps/api/database/seeders/ConsentLibrarySeeder.php` and by `GET /api/v1/admin/dc/procedures`.

## Full example

The wording below is a synthetic placeholder, not approved clinical text.

```text
# SYNTHETIC EXAMPLE - DRAFT, NOT APPROVED.

@template
code: ENDO-RCT
kind: procedure
specialty: endodontics
procedure: ENDO-RCT
title_ar: إقرار علاج قناة الجذر
title_en: Root canal treatment consent
layout: side_by_side
selectable: yes

@section
type: description
condition: always
edit_policy: addition_only
mandatory: yes
review_on_change: no

[ar]
**مسودة غير معتمدة.**

يشمل العلاج تنظيف قنوات جذر السن رقم {{tooth}} وتشكيلها ثم حشوها.

[en]
**Draft, not approved.**

The treatment cleans, shapes and fills the root canals of tooth {{tooth}}.

@section
type: risks
edit_policy: deletion_restricted
mandatory: yes
review_on_change: yes

[ar]
قد يحدث ما يلي، ويختلف من حالة لأخرى:

- ألم أو تورم مؤقت بعد العلاج.
- الحاجة إلى إعادة العلاج لاحقًا.

[en]
The following may happen, and varies from case to case:

- Temporary pain or swelling after treatment.
- A later need for retreatment.

@section
type: local_anaesthesia
condition: local_anaesthesia
edit_policy: locked

[ar]
قد يحتاج السن الملتهب إلى جرعة إضافية من التخدير الموضعي.

[en]
An inflamed tooth may need an additional dose of local anaesthesia.

@section
type: radiography
condition: radiography
edit_policy: locked

[ar]
تُلتقط صور أشعة للسن {{tooth}} قبل العلاج وبعده.

[en]
Radiographs of tooth {{tooth}} are taken before and after treatment.

@section
type: patient_ack
dedupe_key: general.patient_ack
edit_policy: locked
mandatory: yes

[ar]
أقرّ بأن الطبيب شرح لي الإجراء وبدائله ومخاطره، وأُتيحت لي فرصة طرح الأسئلة.

[en]
I confirm that the dentist explained the procedure, its alternatives and its risks, and that I had the chance to ask questions.
```

An error report looks like this (command line; the API returns the same as `details.errors: [{line, message}]`):

```text
endo-rct.txt:31: Percentages are not allowed: state risks qualitatively.
endo-rct.txt:44: A local_anaesthesia section outside a module needs condition local_anaesthesia.
```
