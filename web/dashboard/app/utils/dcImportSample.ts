// A short template file shown on the import page as a format hint, and used by the tests. The full format is
// docs/dental-consent-template-format.md (written with the back end); this sample keeps to its basic shape.
export const DC_IMPORT_SAMPLE = `code: GEN-FLUORIDE
kind: procedure
specialty: GEN
procedure: GEN-FLUORIDE
title_ar: تطبيق الفلورايد
title_en: Fluoride application
selectable: yes
layout: side_by_side

## description
condition: always
edit_policy: locked
mandatory: yes
[ar]
تطبيق طبقة من الفلورايد على الأسنان لتقويتها.
[en]
A layer of fluoride is applied to strengthen the teeth.

## risks
[ar]
- طعم غير مستحب مؤقت.
[en]
- A temporary unpleasant taste.
`
